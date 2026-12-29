import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, '..');

const sharedDir = path.join(rootDir, 'shared/data');
const iosResDir = path.join(rootDir, 'apple/DemirFitCore/Sources/DemirFitCore/Resources');
const webCatalogPath = path.join(rootDir, 'web/src/data/catalog.ts');
const iosModelsPath = path.join(rootDir, 'apple/DemirFitCore/Sources/DemirFitCore/Models/CatalogModels.swift');
const manifestOutPath = path.join(rootDir, 'shared/catalog_manifest.json');

function extractBlock(source, markerStart, markerEnd) {
  const s = source.indexOf(markerStart);
  if (s < 0) return '';
  const e = markerEnd ? source.indexOf(markerEnd, s) : source.length;
  return source.slice(s, e < 0 ? source.length : e);
}

function extractRegexIds(block, regex) {
  const out = new Set();
  for (const m of block.matchAll(regex)) {
    if (m[1]) out.add(m[1]);
  }
  return [...out].sort();
}

function compare(label, webIds, iosIds) {
  const webSet = new Set(webIds);
  const iosSet = new Set(iosIds);
  const onlyWeb = webIds.filter((id) => !iosSet.has(id));
  const onlyIos = iosIds.filter((id) => !webSet.has(id));
  const ok = onlyWeb.length === 0 && onlyIos.length === 0;
  console.log(
    `${ok ? 'PASS' : 'FAIL'} ${label}: web=${webIds.length} ios=${iosIds.length}` +
      (onlyWeb.length ? ` | onlyWeb=[${onlyWeb.join(', ')}]` : '') +
      (onlyIos.length ? ` | onlyIos=[${onlyIos.join(', ')}]` : ''),
  );
  return { ok, webIds, iosIds, onlyWeb, onlyIos };
}

// 1. Compare muscle maps
const webSrc = fs.readFileSync(webCatalogPath, 'utf8');
const iosModelsSrc = fs.readFileSync(iosModelsPath, 'utf8');

const webMuscles = extractRegexIds(
  extractBlock(webSrc, 'export const MUSCLE_LABELS', '};'),
  /^\s+([a-z_]+):\s*'/gm,
);
const iosMuscles = extractRegexIds(
  extractBlock(iosModelsSrc, 'labelsTR: [String: String] = [', '\n    ]'),
  /"([a-z_]+)":\s*"/g,
);
const mRes = compare('muscles', webMuscles, iosMuscles);

// 2. Compare shared/data/*.json vs DemirFitCore Resources/*.json
const loadJson = (dir, name) => JSON.parse(fs.readFileSync(path.join(dir, `${name}.json`), 'utf8'));

const webEquipment = loadJson(sharedDir, 'equipment').map((x) => x.id).sort();
const iosEquipment = loadJson(iosResDir, 'equipment').map((x) => x.id).sort();
const eqRes = compare('equipment', webEquipment, iosEquipment);

const webExercises = loadJson(sharedDir, 'exercises').map((x) => x.id).sort();
const iosExercises = loadJson(iosResDir, 'exercises').map((x) => x.id).sort();
const exRes = compare('exercises', webExercises, iosExercises);

const webGyms = loadJson(sharedDir, 'gyms').map((x) => x.id).sort();
const iosGyms = loadJson(iosResDir, 'gyms').map((x) => x.id).sort();
const gymRes = compare('gyms', webGyms, iosGyms);

const webPrograms = loadJson(sharedDir, 'programs').map((x) => x.id).sort();
const iosPrograms = loadJson(iosResDir, 'programs').map((x) => x.id).sort();
const progRes = compare('programs', webPrograms, iosPrograms);

const parityOk = mRes.ok && eqRes.ok && exRes.ok && gymRes.ok && progRes.ok;

// Byte-level diff notice for shared vs iOS JSON copies
const jsonDriftFiles = [];
for (const name of ['equipment', 'exercises', 'gyms', 'programs', 'warmups_cooldowns']) {
  const a = fs.readFileSync(path.join(sharedDir, `${name}.json`), 'utf8');
  const b = fs.readFileSync(path.join(iosResDir, `${name}.json`), 'utf8');
  if (a !== b) jsonDriftFiles.push(`${name}.json`);
}
if (jsonDriftFiles.length) {
  console.log(`INFO: content byte difference in [${jsonDriftFiles.join(', ')}]`);
} else {
  console.log('PASS json_bytes: all 5 shared/data/*.json match DemirFitCore Resources/*.json byte-for-byte');
}

const manifest = {
  generatedAt: new Date().toISOString(),
  parityOk,
  jsonByteMatch: jsonDriftFiles.length === 0,
  counts: {
    muscles: webMuscles.length,
    equipment: webEquipment.length,
    exercises: webExercises.length,
    gyms: webGyms.length,
    programs: webPrograms.length,
  },
  muscles: webMuscles,
  equipment: webEquipment,
  exercises: webExercises,
  gyms: webGyms,
  programs: webPrograms,
  drift: {
    muscles: { onlyWeb: mRes.onlyWeb, onlyIos: mRes.onlyIos },
    equipment: { onlyWeb: eqRes.onlyWeb, onlyIos: eqRes.onlyIos },
    exercises: { onlyWeb: exRes.onlyWeb, onlyIos: exRes.onlyIos },
    gyms: { onlyWeb: gymRes.onlyWeb, onlyIos: gymRes.onlyIos },
    programs: { onlyWeb: progRes.onlyWeb, onlyIos: progRes.onlyIos },
    jsonByteDiffFiles: jsonDriftFiles,
  },
};

fs.mkdirSync(path.dirname(manifestOutPath), { recursive: true });
fs.writeFileSync(manifestOutPath, JSON.stringify(manifest, null, 2) + '\n', 'utf8');

if (!parityOk) {
  console.error('Catalog parity FAILED between Web and iOS!');
  process.exit(1);
}
console.log(`Manifest written to ${path.relative(rootDir, manifestOutPath)}`);
