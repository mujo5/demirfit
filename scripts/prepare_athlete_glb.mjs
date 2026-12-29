import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');
const SOURCE_URL = 'https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/models/gltf/Xbot.glb';
const OUT_WEB = path.join(ROOT, 'web/public/models/athlete_rigged.glb');
const OUT_IOS = path.join(ROOT, 'apple/DemirFitApp/Resources/athlete_rigged.glb');

function align4(n) {
  return (n + 3) & ~3;
}

async function main() {
  console.log('Downloading Xbot.glb...');
  const res = await fetch(SOURCE_URL);
  if (!res.ok) throw new Error(`HTTP ${res.status} downloading ${SOURCE_URL}`);
  const src = Buffer.from(await res.arrayBuffer());

  // Parse GLB header
  const magic = src.readUInt32LE(0);
  const version = src.readUInt32LE(4);
  if (magic !== 0x46546c67 || version !== 2) {
    throw new Error(`Invalid GLB header: magic=0x${magic.toString(16)} version=${version}`);
  }

  const jsonChunkLen = src.readUInt32LE(12);
  const jsonChunkType = src.readUInt32LE(16);
  if (jsonChunkType !== 0x4e4f534a) throw new Error('Expected JSON chunk first');
  const gltf = JSON.parse(src.subarray(20, 20 + jsonChunkLen).toString('utf8'));

  const binHeaderOffset = 20 + jsonChunkLen;
  const binChunkLen = src.readUInt32LE(binHeaderOffset);
  const binChunkType = src.readUInt32LE(binHeaderOffset + 4);
  if (binChunkType !== 0x004e4942) throw new Error('Expected BIN chunk second');
  const srcBin = src.subarray(binHeaderOffset + 8, binHeaderOffset + 8 + binChunkLen);

  // Strip unused animation clips and compact ONLY referenced bufferViews
  const keptAccessors = new Set();
  for (const mesh of gltf.meshes || []) {
    for (const prim of mesh.primitives || []) {
      if (prim.indices !== undefined) keptAccessors.add(prim.indices);
      for (const accIdx of Object.values(prim.attributes || {})) {
        keptAccessors.add(accIdx);
      }
    }
  }
  for (const skin of gltf.skins || []) {
    if (skin.inverseBindMatrices !== undefined) keptAccessors.add(skin.inverseBindMatrices);
  }

  const usedBufferViews = new Set();
  for (const accIdx of keptAccessors) {
    const acc = gltf.accessors[accIdx];
    if (acc && acc.bufferView !== undefined) usedBufferViews.add(acc.bufferView);
  }

  // Repack bufferViews in deterministic order, 4-byte aligned
  const oldToNewBv = new Map();
  const newBufferViews = [];
  const binParts = [];
  let cursor = 0;

  for (const oldBvIdx of [...usedBufferViews].sort((a, b) => a - b)) {
    const bv = gltf.bufferViews[oldBvIdx];
    const start = bv.byteOffset || 0;
    const len = bv.byteLength;
    const slice = srcBin.subarray(start, start + len);
    const paddedLen = align4(len);
    const chunk = Buffer.alloc(paddedLen);
    slice.copy(chunk, 0);
    binParts.push(chunk);

    oldToNewBv.set(oldBvIdx, newBufferViews.length);
    newBufferViews.push({
      ...bv,
      buffer: 0,
      byteOffset: cursor,
      byteLength: len,
    });
    cursor += paddedLen;
  }

  // Remap accessors
  const oldToNewAcc = new Map();
  const newAccessors = [];
  for (const oldAccIdx of [...keptAccessors].sort((a, b) => a - b)) {
    const acc = gltf.accessors[oldAccIdx];
    oldToNewAcc.set(oldAccIdx, newAccessors.length);
    newAccessors.push({
      ...acc,
      bufferView: acc.bufferView !== undefined ? oldToNewBv.get(acc.bufferView) : undefined,
    });
  }

  // Remap meshes and skins
  for (const mesh of gltf.meshes || []) {
    for (const prim of mesh.primitives || []) {
      if (prim.indices !== undefined) prim.indices = oldToNewAcc.get(prim.indices);
      const nextAttrs = {};
      for (const [k, v] of Object.entries(prim.attributes || {})) {
        nextAttrs[k] = oldToNewAcc.get(v);
      }
      prim.attributes = nextAttrs;
    }
  }
  for (const skin of gltf.skins || []) {
    if (skin.inverseBindMatrices !== undefined) {
      skin.inverseBindMatrices = oldToNewAcc.get(skin.inverseBindMatrices);
    }
  }

  gltf.animations = [];
  gltf.accessors = newAccessors;
  gltf.bufferViews = newBufferViews;
  const newBin = Buffer.concat(binParts);
  gltf.buffers = [{ byteLength: newBin.length }];

  // Encode GLB v2
  const jsonRaw = Buffer.from(JSON.stringify(gltf), 'utf8');
  const jsonPaddedLen = align4(jsonRaw.length);
  const jsonChunk = Buffer.alloc(jsonPaddedLen, 0x20); // space pad
  jsonRaw.copy(jsonChunk, 0);

  const totalLen = 12 + 8 + jsonChunk.length + 8 + newBin.length;
  const out = Buffer.alloc(totalLen);
  out.writeUInt32LE(0x46546c67, 0); // 'glTF'
  out.writeUInt32LE(2, 4);
  out.writeUInt32LE(totalLen, 8);
  out.writeUInt32LE(jsonChunk.length, 12);
  out.writeUInt32LE(0x4e4f534a, 16); // 'JSON'
  jsonChunk.copy(out, 20);
  const binOff = 20 + jsonChunk.length;
  out.writeUInt32LE(newBin.length, binOff);
  out.writeUInt32LE(0x004e4942, binOff + 4); // 'BIN\0'
  newBin.copy(out, binOff + 8);

  // Sanity stats
  let totalTris = 0;
  for (const m of gltf.meshes) {
    const p = m.primitives[0];
    const verts = gltf.accessors[p.attributes.POSITION].count;
    const tris = gltf.accessors[p.indices].count / 3;
    totalTris += tris;
    console.log(`Mesh ${m.name}: ${verts} verts, ${tris} tris`);
  }
  console.log(`Total triangles: ${totalTris}, skin joints: ${gltf.skins[0].joints.length}`);
  console.log(`Compacted size: ${(src.length / 1024 / 1024).toFixed(2)} MB -> ${(out.length / 1024 / 1024).toFixed(2)} MB`);

  for (const dest of [OUT_WEB, OUT_IOS]) {
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    fs.writeFileSync(dest, out);
    console.log(`Wrote ${dest}`);
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
