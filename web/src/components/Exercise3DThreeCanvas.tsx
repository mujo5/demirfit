import React, { useEffect, useMemo, useRef } from 'react';
import {
  ACESFilmicToneMapping,
  BoxGeometry,
  BufferAttribute,
  CatmullRomCurve3,
  Color,
  CylinderGeometry,
  DirectionalLight,
  FogExp2,
  GridHelper,
  Group,
  HemisphereLight,
  Matrix4,
  Mesh,
  MeshBasicMaterial,
  MeshStandardMaterial,
  PCFSoftShadowMap,
  PMREMGenerator,
  PerspectiveCamera,
  PlaneGeometry,
  PointLight,
  Quaternion,
  Scene,
  SphereGeometry,
  TorusGeometry,
  TubeGeometry,
  Vector3,
  WebGLRenderer,
  type Bone,
  type BufferGeometry,
  type Material,
  type SkinnedMesh,
} from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import type { Exercise } from '@/types/models';
import {
  computeJointAngles3D,
  computeVertexMuscleMask,
  parseTempoTimeline,
  resolve3DPattern,
  sampleExercisePose3D,
  sampleTempoAtTime,
  sampleTrajectory3D,
  v3,
  type EquipmentPropType,
  type JointAngles3D,
  type LayerMode3D,
  type Pose3D,
  type TempoSample,
  type Vec3,
} from '@/engines/exercise3DEngine';

interface Exercise3DThreeCanvasProps {
  exercise: Exercise;
  layerMode: LayerMode3D;
  playing: boolean;
  speed: number;
  autoRotate: boolean;
  showMuscles: boolean;
  manualPhase: number | null;
  cameraPreset: { yaw: number; pitch: number; trigger: number } | null;
  onTelemetry: (sample: TempoSample, angles: JointAngles3D, phasePct: number) => void;
  onWebGLFailed?: () => void;
}

const ATHLETE_SCALE = 0.0092;
const UP = new Vector3(0, 1, 0);
const tmpA = new Vector3();
const tmpB = new Vector3();
const tmpDir = new Vector3();
const tmpQuat = new Quaternion();
const tmpQuat2 = new Quaternion();
const tmpParentQuat = new Quaternion();
const tmpMat4 = new Matrix4();
const tmpCurrW = new Vector3();
const tmpChildW = new Vector3();
const tmpTargetW = new Vector3();
const tmpCurDir = new Vector3();
const tmpTgtDir = new Vector3();

// Module-level cached GLB buffer so switching exercises is instant
let cachedGlbPromise: Promise<ArrayBuffer> | null = null;
function loadAthleteGlbBuffer(): Promise<ArrayBuffer> {
  if (!cachedGlbPromise) {
    const base = import.meta.env.BASE_URL || '/';
    const url = `${base.endsWith('/') ? base : `${base}/`}models/athlete_rigged.glb`;
    cachedGlbPromise = fetch(url).then((res) => {
      if (!res.ok) throw new Error(`HTTP ${res.status} loading ${url}`);
      return res.arrayBuffer();
    });
  }
  return cachedGlbPromise;
}

function alignCylinderBetween(mesh: Mesh, a: Vec3, b: Vec3, radius = 1) {
  tmpA.set(a.x, a.y, a.z);
  tmpB.set(b.x, b.y, b.z);
  tmpDir.subVectors(tmpB, tmpA);
  const dist = tmpDir.length();
  if (dist < 0.002) {
    mesh.visible = false;
    return;
  }
  mesh.visible = true;
  mesh.position.copy(tmpA).addScaledVector(tmpDir, 0.5);
  mesh.scale.set(radius, dist, radius);
  tmpDir.divideScalar(dist);
  if (tmpDir.y < -0.999) {
    tmpQuat.setFromAxisAngle(new Vector3(1, 0, 0), Math.PI);
  } else if (tmpDir.y > 0.999) {
    tmpQuat.identity();
  } else {
    tmpQuat.setFromUnitVectors(UP, tmpDir);
  }
  mesh.quaternion.copy(tmpQuat);
}

function addCast(mesh: Mesh): Mesh {
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  return mesh;
}

function addBox(
  parent: Group,
  disposables: { g: BufferGeometry[]; m: Material[] },
  w: number,
  h: number,
  d: number,
  mat: Material,
  x: number,
  y: number,
  z: number,
  rotX = 0,
): Mesh {
  const g = new BoxGeometry(w, h, d);
  disposables.g.push(g);
  const mesh = addCast(new Mesh(g, mat));
  mesh.position.set(x, y, z);
  mesh.rotation.x = rotX;
  parent.add(mesh);
  return mesh;
}

function addPost(
  parent: Group,
  disposables: { g: BufferGeometry[]; m: Material[] },
  a: Vec3,
  b: Vec3,
  r: number,
  mat: Material,
): Mesh {
  const g = new CylinderGeometry(r, r, 1, 16);
  disposables.g.push(g);
  const mesh = addCast(new Mesh(g, mat));
  alignCylinderBetween(mesh, a, b, 1);
  parent.add(mesh);
  return mesh;
}

function buildStaticEquipment(
  prop: EquipmentPropType,
  group: Group,
  disposables: { g: BufferGeometry[]; m: Material[] },
  mats: { frame: Material; pad: Material; chrome: Material; plate: Material; accent: Material },
): { weightStacks: Mesh[]; stackBaseY: number[] } {
  const weightStacks: Mesh[] = [];
  const stackBaseY: number[] = [];

  const hingedBench = (pivotZ: number, benchTopY: number, deg: number, backLen = 0.86) => {
    // Horizontal seat pad (top at benchTopY)
    addBox(group, disposables, 0.34, 0.08, 0.36, mats.pad, 0, benchTopY - 0.04, pivotZ + 0.18, 0);
    // Hinged backrest pad starting at pivot (0, benchTopY, pivotZ), flush beneath athlete's back
    const rad = (deg * Math.PI) / 180;
    const spineY = Math.sin(rad);
    const spineZ = -Math.cos(rad);
    const normY = Math.cos(rad);
    const normZ = Math.sin(rad);
    const cx = 0;
    const cy = benchTopY + spineY * (backLen / 2) - normY * 0.04;
    const cz = pivotZ + spineZ * (backLen / 2) - normZ * 0.04;
    addBox(group, disposables, 0.34, 0.08, backLen, mats.pad, cx, cy, cz, rad);
    // Legs
    addPost(group, disposables, v3(0, 0, pivotZ + 0.24), v3(0, benchTopY - 0.06, pivotZ + 0.24), 0.034, mats.frame);
    addPost(group, disposables, v3(0, 0, pivotZ - 0.36), v3(0, cy - 0.02, pivotZ - 0.36), 0.034, mats.frame);
    addBox(group, disposables, 0.44, 0.024, 0.14, mats.frame, 0, 0.012, pivotZ + 0.24);
    addBox(group, disposables, 0.44, 0.024, 0.14, mats.frame, 0, 0.012, pivotZ - 0.36);
  };

  const bench = (z: number, len: number, topY: number, deg = 0) => {
    if (deg > 0) {
      hingedBench(0.08, topY, deg);
      return;
    }
    // Flat bench pad: top surface sits strictly at topY
    addBox(group, disposables, 0.34, 0.08, len, mats.pad, 0, topY - 0.04, z, 0);
    addPost(group, disposables, v3(0, 0, z - len * 0.34), v3(0, topY - 0.06, z - len * 0.34), 0.034, mats.frame);
    addPost(group, disposables, v3(0, 0, z + len * 0.34), v3(0, topY - 0.06, z + len * 0.34), 0.034, mats.frame);
    addBox(group, disposables, 0.44, 0.024, 0.14, mats.frame, 0, 0.012, z - len * 0.34);
    addBox(group, disposables, 0.44, 0.024, 0.14, mats.frame, 0, 0.012, z + len * 0.34);
  };

  const cableTower = (x: number, z: number, pulleyY: number) => {
    addPost(group, disposables, v3(x, 0, z), v3(x, 2.12, z), 0.044, mats.frame);
    addBox(group, disposables, 0.38, 0.03, 0.38, mats.frame, x, 0.015, z - 0.10);
    addPost(group, disposables, v3(x - 0.11, 0.04, z - 0.16), v3(x - 0.11, 1.92, z - 0.16), 0.012, mats.chrome);
    addPost(group, disposables, v3(x + 0.11, 0.04, z - 0.16), v3(x + 0.11, 1.92, z - 0.16), 0.012, mats.chrome);
    const stack = addBox(group, disposables, 0.24, 0.56, 0.13, mats.plate, x, 0.62, z - 0.16);
    weightStacks.push(stack);
    stackBaseY.push(0.62);
    const wheelGeo = new TorusGeometry(0.055, 0.015, 10, 20);
    disposables.g.push(wheelGeo);
    const wheel = new Mesh(wheelGeo, mats.accent);
    wheel.position.set(x, pulleyY, z);
    wheel.rotation.y = Math.PI / 2;
    group.add(wheel);
  };

  switch (prop) {
    case 'flat_bench_barbell':
    case 'flat_bench_dumbbells':
      bench(-0.18, 1.12, 0.48, 0);
      if (prop === 'flat_bench_barbell') {
        addPost(group, disposables, v3(0.48, 0, -0.58), v3(0.48, 1.06, -0.58), 0.028, mats.frame);
        addPost(group, disposables, v3(-0.48, 0, -0.58), v3(-0.48, 1.06, -0.58), 0.028, mats.frame);
      }
      break;
    case 'floor_mat_dumbbells':
    case 'floor_mat':
      addBox(group, disposables, 0.80, 0.025, 1.82, mats.pad, 0, 0.0125, 0);
      break;
    case 'incline_bench_dumbbells':
      hingedBench(0.08, 0.48, 32);
      break;
    case 'smith_incline_bench':
      hingedBench(0.08, 0.48, 32);
      addPost(group, disposables, v3(0.64, 0, -0.28), v3(0.64, 2.08, -0.28), 0.026, mats.chrome);
      addPost(group, disposables, v3(-0.64, 0, -0.28), v3(-0.64, 2.08, -0.28), 0.026, mats.chrome);
      addBox(group, disposables, 1.38, 0.05, 0.08, mats.frame, 0, 2.08, -0.28);
      break;
    case 'chest_press_machine':
      addBox(group, disposables, 0.40, 0.08, 0.42, mats.pad, 0, 0.46, -0.04);
      addBox(group, disposables, 0.36, 0.62, 0.08, mats.pad, 0, 0.78, -0.22);
      addPost(group, disposables, v3(0, 0, -0.28), v3(0, 1.56, -0.28), 0.045, mats.frame);
      break;
    case 'pec_deck_machine':
    case 'reverse_pec_deck_machine':
      addBox(group, disposables, 0.40, 0.08, 0.42, mats.pad, 0, 0.46, -0.04);
      addPost(group, disposables, v3(0, 0, -0.24), v3(0, 1.60, -0.24), 0.046, mats.frame);
      break;
    case 'cable_crossover_fly':
      cableTower(0.92, -0.22, 1.24);
      cableTower(-0.92, -0.22, 1.24);
      addPost(group, disposables, v3(-0.92, 2.12, -0.22), v3(0.92, 2.12, -0.22), 0.032, mats.frame);
      break;
    case 'dip_station':
      for (const x of [0.28, -0.28]) {
        addPost(group, disposables, v3(x, 0, 0.02), v3(x, 1.18, 0.02), 0.032, mats.frame);
        addPost(group, disposables, v3(x, 1.18, -0.26), v3(x, 1.18, 0.26), 0.024, mats.chrome);
        addBox(group, disposables, 0.14, 0.025, 0.56, mats.frame, x, 0.013, 0.02);
      }
      break;
    case 'lat_pulldown_rig':
      addBox(group, disposables, 0.38, 0.08, 0.38, mats.pad, 0, 0.46, 0);
      addPost(group, disposables, v3(0, 0, 0.44), v3(0, 2.10, 0.44), 0.042, mats.frame);
      addPost(group, disposables, v3(0, 2.10, 0.44), v3(0, 2.10, 0.04), 0.032, mats.frame);
      cableTower(0, 0.52, 2.08);
      break;
    case 'pullup_rig':
    case 'assisted_pullup_rig':
      addPost(group, disposables, v3(-0.66, 0, 0), v3(-0.66, 2.06, 0), 0.036, mats.frame);
      addPost(group, disposables, v3(0.66, 0, 0), v3(0.66, 2.06, 0), 0.036, mats.frame);
      addPost(group, disposables, v3(-0.66, 2.02, 0), v3(0.66, 2.02, 0), 0.022, mats.chrome);
      addBox(group, disposables, 0.22, 0.028, 0.58, mats.frame, -0.66, 0.014, 0);
      addBox(group, disposables, 0.22, 0.028, 0.58, mats.frame, 0.66, 0.014, 0);
      break;
    case 'seated_cable_row':
      addBox(group, disposables, 0.38, 0.08, 0.52, mats.pad, 0, 0.46, -0.10);
      cableTower(0, 0.90, 0.72);
      break;
    case 'chest_supported_row_machine':
      addBox(group, disposables, 0.38, 0.08, 0.42, mats.pad, 0, 0.46, -0.10);
      addBox(group, disposables, 0.30, 0.46, 0.08, mats.pad, 0, 0.76, 0.20);
      break;
    case 'bench_one_dumbbell':
      bench(0.36, 0.80, 0.46, 0);
      break;
    case 'cable_side_tower':
      cableTower(0.86, 0.18, 1.18);
      break;
    case 'cable_high_rope':
    case 'cable_triceps_high':
      cableTower(0, 0.86, 1.72);
      break;
    case 'cable_low_single':
      cableTower(-0.58, 0.04, 0.32);
      break;
    case 'cable_crunch_station':
      cableTower(0, 0.78, 1.78);
      break;
    case 'shoulder_press_machine':
    case 'upright_bench_dumbbells':
      bench(-0.18, 0.48, 0.50, 0);
      addBox(group, disposables, 0.34, 0.60, 0.08, mats.pad, 0, 0.84, -0.22);
      break;
    case 'squat_rack_barbell':
    case 'smith_squat_rack':
      addPost(group, disposables, v3(0.64, 0, -0.14), v3(0.64, 2.08, -0.14), 0.032, prop === 'smith_squat_rack' ? mats.chrome : mats.frame);
      addPost(group, disposables, v3(-0.64, 0, -0.14), v3(-0.64, 2.08, -0.14), 0.032, prop === 'smith_squat_rack' ? mats.chrome : mats.frame);
      addBox(group, disposables, 1.38, 0.05, 0.08, mats.frame, 0, 2.08, -0.14);
      break;
    case 'preacher_curl_machine':
      addBox(group, disposables, 0.36, 0.08, 0.36, mats.pad, 0, 0.46, -0.06);
      addBox(group, disposables, 0.48, 0.32, 0.07, mats.pad, 0, 0.80, 0.26, -0.68);
      break;
    case 'incline_curl_bench':
      hingedBench(0.08, 0.48, 52);
      break;
    case 'bulgarian_bench':
      bench(-0.52, 0.44, 0.42, 0);
      break;
    case 'hack_squat_machine':
      addPost(group, disposables, v3(0.36, 0, -0.56), v3(0.36, 1.88, 0.12), 0.036, mats.chrome);
      addPost(group, disposables, v3(-0.36, 0, -0.56), v3(-0.36, 1.88, 0.12), 0.036, mats.chrome);
      addBox(group, disposables, 0.60, 0.06, 0.48, mats.pad, 0, 0.08, 0.24, 0.28);
      break;
    case 'leg_press_45_machine':
      addPost(group, disposables, v3(0.38, 0.44, 0.18), v3(0.38, 1.92, 1.34), 0.035, mats.chrome);
      addPost(group, disposables, v3(-0.38, 0.44, 0.18), v3(-0.38, 1.92, 1.34), 0.035, mats.chrome);
      hingedBench(0.04, 0.44, 34, 0.78);
      break;
    case 'recumbent_bike': {
      addBox(group, disposables, 0.42, 0.08, 0.44, mats.pad, 0, 0.42, -0.18);
      addPost(group, disposables, v3(0, 0.05, -0.24), v3(0, 0.05, 0.72), 0.04, mats.frame);
      const wheelGeo = new CylinderGeometry(0.19, 0.19, 0.12, 24);
      disposables.g.push(wheelGeo);
      const wheel = addCast(new Mesh(wheelGeo, mats.plate));
      wheel.position.set(0, 0.40, 0.58);
      wheel.rotation.z = Math.PI / 2;
      group.add(wheel);
      break;
    }
    case 'leg_extension_machine':
    case 'leg_curl_machine':
      addBox(group, disposables, 0.44, 0.08, 0.50, mats.pad, 0, 0.48, -0.02);
      addBox(group, disposables, 0.38, 0.56, 0.08, mats.pad, 0, 0.80, -0.26);
      break;
    case 'hyperextension_45':
      addPost(group, disposables, v3(0, 0, -0.52), v3(0, 0.68, 0.02), 0.04, mats.frame);
      addBox(group, disposables, 0.44, 0.10, 0.24, mats.pad, 0, 0.68, -0.02, 0.72);
      break;
    case 'hip_thrust_bench':
      bench(-0.34, 0.44, 0.44, 0);
      break;
    case 'calf_raise_machine':
      addBox(group, disposables, 0.58, 0.10, 0.28, mats.pad, 0, 0.05, 0.08);
      break;
    case 'treadmill':
      addBox(group, disposables, 0.72, 0.10, 1.36, mats.pad, 0, 0.14, 0, -0.14);
      addPost(group, disposables, v3(0.35, 0.12, 0.58), v3(0.35, 1.24, 0.50), 0.028, mats.frame);
      addPost(group, disposables, v3(-0.35, 0.12, 0.58), v3(-0.35, 1.24, 0.50), 0.028, mats.frame);
      addPost(group, disposables, v3(0.35, 1.22, 0.50), v3(-0.35, 1.22, 0.50), 0.034, mats.chrome);
      break;
    case 'elliptical':
      addBox(group, disposables, 0.70, 0.08, 1.24, mats.pad, 0, 0.08, 0.02);
      break;
    case 'decline_ab_bench':
      bench(0.06, 1.08, 0.40, 22);
      break;
    default:
      break;
  }

  return { weightStacks, stackBaseY };
}

function aimBoneToward(bone: Bone, child: Bone, targetWorld: Vec3) {
  bone.updateMatrixWorld(true);
  bone.getWorldPosition(tmpCurrW);
  child.getWorldPosition(tmpChildW);
  tmpCurDir.subVectors(tmpChildW, tmpCurrW);
  tmpTgtDir.subVectors(targetWorld, tmpCurrW);
  if (tmpCurDir.lengthSq() < 1e-6 || tmpTgtDir.lengthSq() < 1e-6) return;
  tmpCurDir.normalize();
  tmpTgtDir.normalize();

  const d = tmpCurDir.dot(tmpTgtDir);
  if (d > 0.9999) return;
  if (d < -0.9999) {
    tmpQuat.setFromAxisAngle(new Vector3(1, 0, 0), Math.PI);
  } else {
    tmpQuat.setFromUnitVectors(tmpCurDir, tmpTgtDir);
  }

  bone.getWorldQuaternion(tmpQuat2);
  tmpQuat.multiply(tmpQuat2); // desired world quaternion

  if (bone.parent) {
    bone.parent.getWorldQuaternion(tmpParentQuat);
    tmpParentQuat.invert();
    bone.quaternion.copy(tmpParentQuat.multiply(tmpQuat));
  } else {
    bone.quaternion.copy(tmpQuat);
  }
  bone.updateMatrixWorld(true);
}

function applyPoseToSkeleton(
  armature: Group,
  bones: Map<string, Bone>,
  restQuats: Map<string, Quaternion>,
  pose: Pose3D,
  isProne: boolean,
) {
  // 1) Reset core bones to rest pose & curl grip fingers
  bones.forEach((bone, name) => {
    const rest = restQuats.get(name);
    if (rest) bone.quaternion.copy(rest);
    if (/Hand(Index|Middle|Ring|Pinky)[123]/.test(name)) {
      bone.rotation.z += name.includes('Left') ? -0.42 : 0.42;
    } else if (/HandThumb[12]/.test(name)) {
      bone.rotation.y += name.includes('Left') ? -0.22 : 0.22;
    }
  });

  const hips = bones.get('mixamorig:Hips');
  if (!hips) return;

  // 2) Position Hips in armature local space (cm)
  hips.position.set(
    pose.pelvis.x / ATHLETE_SCALE,
    pose.pelvis.y / ATHLETE_SCALE,
    pose.pelvis.z / ATHLETE_SCALE,
  );

  // 3) Compute right-handed torso orthonormal basis [left, up, fwd]
  // cross(left, up) => standing: +Z forward, supine bench: +Y upward above bench!
  const upVec = new Vector3(
    pose.chest.x - pose.pelvis.x,
    pose.chest.y - pose.pelvis.y,
    pose.chest.z - pose.pelvis.z,
  ).normalize();
  const leftRaw = new Vector3(
    pose.shoulderL.x - pose.shoulderR.x,
    pose.shoulderL.y - pose.shoulderR.y,
    pose.shoulderL.z - pose.shoulderR.z,
  );
  const leftVec = leftRaw.lengthSq() > 1e-6 ? leftRaw.normalize() : new Vector3(1, 0, 0);
  let fwdVec = new Vector3().crossVectors(leftVec, upVec);
  if (fwdVec.lengthSq() < 1e-6) fwdVec.set(0, 0, 1);
  fwdVec.normalize();
  if (isProne && fwdVec.y > 0) {
    fwdVec.negate();
  }
  const orthLeft = new Vector3().crossVectors(upVec, fwdVec).normalize();

  tmpMat4.makeBasis(orthLeft, upVec, fwdVec);
  hips.quaternion.setFromRotationMatrix(tmpMat4);
  armature.updateMatrixWorld(true);

  // 4) Top-down limb swing-aim retargeting
  const aim = (bName: string, cName: string, target: Vec3) => {
    const b = bones.get(bName);
    const c = bones.get(cName);
    if (!b || !c) return;
    tmpTargetW.set(target.x, target.y, target.z);
    aimBoneToward(b, c, tmpTargetW);
  };

  aim('mixamorig:Neck', 'mixamorig:Head', pose.head);
  aim('mixamorig:LeftArm', 'mixamorig:LeftForeArm', pose.elbowL);
  aim('mixamorig:LeftForeArm', 'mixamorig:LeftHand', pose.handL);
  aim('mixamorig:RightArm', 'mixamorig:RightForeArm', pose.elbowR);
  aim('mixamorig:RightForeArm', 'mixamorig:RightHand', pose.handR);
  aim('mixamorig:LeftUpLeg', 'mixamorig:LeftLeg', pose.kneeL);
  aim('mixamorig:LeftLeg', 'mixamorig:LeftFoot', pose.ankleL);
  aim('mixamorig:LeftFoot', 'mixamorig:LeftToeBase', pose.footL);
  aim('mixamorig:RightUpLeg', 'mixamorig:RightLeg', pose.kneeR);
  aim('mixamorig:RightLeg', 'mixamorig:RightFoot', pose.ankleR);
  aim('mixamorig:RightFoot', 'mixamorig:RightToeBase', pose.footR);
}

export const Exercise3DThreeCanvas: React.FC<Exercise3DThreeCanvasProps> = ({
  exercise,
  layerMode,
  playing,
  speed,
  autoRotate,
  showMuscles,
  manualPhase,
  cameraPreset,
  onTelemetry,
  onWebGLFailed,
}) => {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const cfg = useMemo(() => resolve3DPattern(exercise), [exercise.id, exercise.equipmentId, exercise.animationType]);
  const timeline = useMemo(
    () => parseTempoTimeline(exercise.tempo, cfg.isIsometric, cfg.isCardio),
    [exercise.tempo, cfg.isIsometric, cfg.isCardio],
  );
  const trajectory = useMemo(() => sampleTrajectory3D(cfg.pattern, 32), [cfg.pattern]);

  const propsRef = useRef({ layerMode, playing, speed, autoRotate, showMuscles, manualPhase, onTelemetry });
  propsRef.current = { layerMode, playing, speed, autoRotate, showMuscles, manualPhase, onTelemetry };

  const cameraGoalRef = useRef({
    yaw: cfg.defaultCamera.yaw,
    pitch: cfg.defaultCamera.pitch,
    distance: cfg.defaultCamera.distance,
  });

  useEffect(() => {
    if (!cameraPreset) return;
    cameraGoalRef.current.yaw = cameraPreset.yaw;
    cameraGoalRef.current.pitch = cameraPreset.pitch;
  }, [cameraPreset?.trigger, cameraPreset?.yaw, cameraPreset?.pitch]);

  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    let renderer: WebGLRenderer;
    try {
      renderer = new WebGLRenderer({ antialias: true, powerPreference: 'high-performance', alpha: false });
    } catch {
      onWebGLFailed?.();
      return;
    }

    let disposed = false;
    const disposables: { g: BufferGeometry[]; m: Material[] } = { g: [], m: [] };
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = PCFSoftShadowMap;
    renderer.toneMapping = ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.22;
    container.innerHTML = '';
    container.appendChild(renderer.domElement);

    const scene = new Scene();
    scene.background = new Color('#111216');
    scene.fog = new FogExp2('#111216', 0.08);

    // Photorealistic Studio IBL Environment
    const pmrem = new PMREMGenerator(renderer);
    const roomEnv = new RoomEnvironment();
    const envRT = pmrem.fromScene(roomEnv, 0.04);
    scene.environment = envRT.texture;
    roomEnv.dispose();
    pmrem.dispose();

    const camera = new PerspectiveCamera(42, 1, 0.1, 35);
    const camState = {
      yaw: cfg.defaultCamera.yaw,
      pitch: cfg.defaultCamera.pitch,
      distance: cfg.defaultCamera.distance,
      target: new Vector3(cfg.defaultCamera.target.x, cfg.defaultCamera.target.y, cfg.defaultCamera.target.z),
    };
    cameraGoalRef.current = {
      yaw: cfg.defaultCamera.yaw,
      pitch: cfg.defaultCamera.pitch,
      distance: cfg.defaultCamera.distance,
    };

    // Studio 4-Light Rig
    scene.add(new HemisphereLight('#d0e1ff', '#0b1020', 0.65));

    const key = new DirectionalLight('#fff6eb', 2.4);
    key.position.set(2.4, 4.4, 2.8);
    key.castShadow = true;
    key.shadow.mapSize.width = 1024;
    key.shadow.mapSize.height = 1024;
    key.shadow.camera.near = 0.5;
    key.shadow.camera.far = 12;
    key.shadow.camera.left = -2.2;
    key.shadow.camera.right = 2.2;
    key.shadow.camera.top = 2.2;
    key.shadow.camera.bottom = -2.2;
    key.shadow.bias = -0.0007;
    scene.add(key);

    const fill = new DirectionalLight('#8ab8ff', 0.85);
    fill.position.set(-2.6, 1.8, 1.4);
    scene.add(fill);

    const rim = new PointLight('#d4dce8', 3.4, 9);
    rim.position.set(-1.6, 2.2, -2.0);
    scene.add(rim);

    // Clean Studio Floor (matte neutral — no neon halo)
    const floorGeo = new PlaneGeometry(16, 16);
    const floorMat = new MeshStandardMaterial({ color: '#14151a', roughness: 0.88, metalness: 0.05 });
    disposables.g.push(floorGeo);
    disposables.m.push(floorMat);
    const floor = new Mesh(floorGeo, floorMat);
    floor.rotation.x = -Math.PI / 2;
    floor.receiveShadow = true;
    scene.add(floor);

    const grid = new GridHelper(4.0, 10, '#2c2f3a', '#1f212a');
    grid.position.y = 0.002;
    const gridMats = Array.isArray(grid.material) ? grid.material : [grid.material];
    gridMats.forEach((gm) => {
      gm.transparent = true;
      gm.opacity = 0.35;
      disposables.m.push(gm);
    });
    disposables.g.push(grid.geometry);
    scene.add(grid);

    // Equipment PBR Materials
    const frameMat = new MeshStandardMaterial({ color: '#2a3345', roughness: 0.38, metalness: 0.78 });
    const padMat = new MeshStandardMaterial({ color: '#111827', roughness: 0.76, metalness: 0.08 });
    const chromeMat = new MeshStandardMaterial({ color: '#e2e8f0', roughness: 0.14, metalness: 0.96 });
    const plateMat = new MeshStandardMaterial({ color: '#1b2230', roughness: 0.44, metalness: 0.6 });
    const accentMat = new MeshStandardMaterial({ color: '#2ed996', roughness: 0.3, metalness: 0.32, emissive: '#10b981', emissiveIntensity: 0.42 });
    const cableMat = new MeshStandardMaterial({ color: '#34d399', roughness: 0.28, metalness: 0.55, emissive: '#10b981', emissiveIntensity: 0.55 });
    const bioRingMat = new MeshBasicMaterial({ color: '#38bdf8', transparent: true, opacity: 0.85 });
    const bioBoneMat = new MeshBasicMaterial({ color: '#38bdf8', transparent: true, opacity: 0.9 });
    disposables.m.push(frameMat, padMat, chromeMat, plateMat, accentMat, cableMat, bioRingMat, bioBoneMat);

    // Trajectory Tube
    const curvePts = trajectory.map((p) => new Vector3(p.x, p.y, p.z));
    if (curvePts.length >= 2) {
      const curve = new CatmullRomCurve3(curvePts);
      const tubeGeo = new TubeGeometry(curve, 36, 0.0085, 8, false);
      const tubeMat = new MeshBasicMaterial({ color: '#2ed996', transparent: true, opacity: 0.68 });
      disposables.g.push(tubeGeo);
      disposables.m.push(tubeMat);
      scene.add(new Mesh(tubeGeo, tubeMat));

      const dotGeo = new SphereGeometry(0.022, 12, 12);
      const startMat = new MeshBasicMaterial({ color: '#38bdf8' });
      const endMat = new MeshBasicMaterial({ color: '#fb7185' });
      disposables.g.push(dotGeo);
      disposables.m.push(startMat, endMat);
      const sDot = new Mesh(dotGeo, startMat);
      sDot.position.copy(curvePts[0]);
      const eDot = new Mesh(dotGeo, endMat);
      eDot.position.copy(curvePts[curvePts.length - 1]);
      scene.add(sDot, eDot);
    }

    // Static Equipment
    const equipGroup = new Group();
    scene.add(equipGroup);
    const { weightStacks, stackBaseY } = buildStaticEquipment(cfg.prop, equipGroup, disposables, {
      frame: frameMat,
      pad: padMat,
      chrome: chromeMat,
      plate: plateMat,
      accent: accentMat,
    });

    // Dynamic Equipment Pool
    const cylGeo = new CylinderGeometry(1, 1, 1, 16);
    const sledGeo = new BoxGeometry(0.64, 0.44, 0.08);
    const padDynGeo = new BoxGeometry(0.52, 0.08, 0.26);
    const bioRingGeo = new TorusGeometry(0.088, 0.008, 8, 28);
    disposables.g.push(cylGeo, sledGeo, padDynGeo, bioRingGeo);

    const dynGroup = new Group();
    scene.add(dynGroup);
    const dynBarAxis = addCast(new Mesh(cylGeo, chromeMat));
    const makeBumperPlate = () => {
      const g = new Group();
      const bodyG = new CylinderGeometry(0.19, 0.19, 0.052, 24);
      const rimG = new TorusGeometry(0.19, 0.011, 8, 24);
      const hubG = new CylinderGeometry(0.06, 0.06, 0.06, 16);
      disposables.g.push(bodyG, rimG, hubG);
      const b = addCast(new Mesh(bodyG, plateMat));
      b.rotation.z = Math.PI / 2;
      const r = new Mesh(rimG, accentMat);
      r.rotation.y = Math.PI / 2;
      const h = new Mesh(hubG, chromeMat);
      h.rotation.z = Math.PI / 2;
      g.add(b, r, h);
      return g;
    };
    const dynPlateL = makeBumperPlate();
    const dynPlateR = makeBumperPlate();
    const makeDumbbell = () => {
      const g = new Group();
      const barG = new CylinderGeometry(0.016, 0.016, 0.24, 12);
      const wG = new CylinderGeometry(0.058, 0.058, 0.058, 6);
      disposables.g.push(barG, wG);
      const bar = addCast(new Mesh(barG, chromeMat));
      bar.rotation.x = Math.PI / 2;
      const w1 = addCast(new Mesh(wG, plateMat));
      w1.position.z = 0.095;
      w1.rotation.x = Math.PI / 2;
      const w2 = addCast(new Mesh(wG, plateMat));
      w2.position.z = -0.095;
      w2.rotation.x = Math.PI / 2;
      g.add(bar, w1, w2);
      return g;
    };
    const dynDBL = makeDumbbell();
    const dynDBR = makeDumbbell();
    const dynCableA = new Mesh(cylGeo, cableMat);
    const dynCableB = new Mesh(cylGeo, cableMat);
    const dynLeverA = addCast(new Mesh(cylGeo, frameMat));
    const dynLeverB = addCast(new Mesh(cylGeo, frameMat));
    const dynRoller = addCast(new Mesh(cylGeo, accentMat));
    const dynSled = addCast(new Mesh(sledGeo, padMat));
    dynSled.rotation.x = -0.78;
    const dynPad = addCast(new Mesh(padDynGeo, accentMat));
    dynGroup.add(dynBarAxis, dynPlateL, dynPlateR, dynDBL, dynDBR, dynCableA, dynCableB, dynLeverA, dynLeverB, dynRoller, dynSled, dynPad);

    // Biomechanics Overlay Group
    const bioGroup = new Group();
    const bioElbowL = new Mesh(bioRingGeo, bioRingMat);
    const bioElbowR = new Mesh(bioRingGeo, bioRingMat);
    const bioKneeL = new Mesh(bioRingGeo, bioRingMat);
    const bioKneeR = new Mesh(bioRingGeo, bioRingMat);
    const bioSegL = new Mesh(cylGeo, bioBoneMat);
    const bioSegR = new Mesh(cylGeo, bioBoneMat);
    const bioSegLL = new Mesh(cylGeo, bioBoneMat);
    const bioSegLR = new Mesh(cylGeo, bioBoneMat);
    bioGroup.add(bioElbowL, bioElbowR, bioKneeL, bioKneeR, bioSegL, bioSegR, bioSegLL, bioSegLR);
    scene.add(bioGroup);

    // Rigged SkinnedMesh Athlete State
    let armature: Group | null = null;
    const bones = new Map<string, Bone>();
    const restQuats = new Map<string, Quaternion>();
    let surfaceMesh: SkinnedMesh | null = null;
    let surfaceMat: MeshStandardMaterial | null = null;
    let jointsMat: MeshStandardMaterial | null = null;
    let pMaskArr: Float32Array | null = null;
    let sMaskArr: Float32Array | null = null;
    let colorAttr: BufferAttribute | null = null;
    let lastColorKey = '';

    const loader = new GLTFLoader();
    loadAthleteGlbBuffer()
      .then((buf) => {
        if (disposed) return;
        loader.parse(
          buf.slice(0),
          '',
          (gltf) => {
            if (disposed) return;
            armature = gltf.scene.children[0] as Group;
            armature.scale.setScalar(ATHLETE_SCALE);

            surfaceMat = new MeshStandardMaterial({
              vertexColors: true,
              metalness: 0.25,
              roughness: 0.36,
              envMapIntensity: 1.18,
            });
            jointsMat = new MeshStandardMaterial({
              color: '#1e293b',
              metalness: 0.72,
              roughness: 0.28,
              emissive: '#064e3b',
              emissiveIntensity: 0.38,
            });
            disposables.m.push(surfaceMat, jointsMat);

            armature.traverse((obj) => {
              if ((obj as Bone).isBone) {
                const b = obj as Bone;
                bones.set(b.name, b);
                restQuats.set(b.name, b.quaternion.clone());
              }
              if ((obj as SkinnedMesh).isSkinnedMesh) {
                const sm = obj as SkinnedMesh;
                sm.castShadow = true;
                sm.receiveShadow = true;
                sm.frustumCulled = false;
                if (sm.name === 'Beta_Surface') {
                  surfaceMesh = sm;
                  sm.material = surfaceMat!;
                  const geo = sm.geometry;
                  const pos = geo.getAttribute('position');
                  const vCount = pos.count;
                  pMaskArr = new Float32Array(vCount);
                  sMaskArr = new Float32Array(vCount);
                  const colors = new Float32Array(vCount * 3);
                  for (let i = 0; i < vCount; i++) {
                    const m = computeVertexMuscleMask(
                      pos.getX(i),
                      pos.getY(i),
                      pos.getZ(i),
                      exercise.primaryMuscles,
                      exercise.secondaryMuscles,
                    );
                    pMaskArr[i] = m.primary;
                    sMaskArr[i] = m.secondary;
                    colors[i * 3] = 0.58;
                    colors[i * 3 + 1] = 0.64;
                    colors[i * 3 + 2] = 0.72;
                  }
                  colorAttr = new BufferAttribute(colors, 3);
                  geo.setAttribute('color', colorAttr);
                } else {
                  sm.material = jointsMat!;
                }
              }
            });

            scene.add(armature);
          },
          () => onWebGLFailed?.(),
        );
      })
      .catch(() => {
        if (!disposed) onWebGLFailed?.();
      });

    // Resize Observer
    const resize = () => {
      const rect = container.getBoundingClientRect();
      const w = Math.max(180, Math.floor(rect.width));
      const h = Math.max(160, Math.floor(rect.height));
      renderer.setSize(w, h, false);
      renderer.domElement.style.width = '100%';
      renderer.domElement.style.height = '100%';
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
    };
    resize();
    const ro = new ResizeObserver(resize);
    ro.observe(container);

    // Camera Controls
    let dragging = false;
    let lastX = 0;
    let lastY = 0;
    const onDown = (e: PointerEvent) => {
      dragging = true;
      lastX = e.clientX;
      lastY = e.clientY;
      renderer.domElement.setPointerCapture(e.pointerId);
    };
    const onMove = (e: PointerEvent) => {
      if (!dragging) return;
      cameraGoalRef.current.yaw -= (e.clientX - lastX) * 0.012;
      cameraGoalRef.current.pitch = Math.max(-0.18, Math.min(1.18, cameraGoalRef.current.pitch + (e.clientY - lastY) * 0.008));
      lastX = e.clientX;
      lastY = e.clientY;
    };
    const onUp = () => { dragging = false; };
    const onWheel = (e: WheelEvent) => {
      e.preventDefault();
      cameraGoalRef.current.distance = Math.max(1.85, Math.min(5.2, cameraGoalRef.current.distance + e.deltaY * 0.002));
    };

    renderer.domElement.style.cursor = 'grab';
    renderer.domElement.style.touchAction = 'none';
    renderer.domElement.addEventListener('pointerdown', onDown);
    renderer.domElement.addEventListener('pointermove', onMove);
    renderer.domElement.addEventListener('pointerup', onUp);
    renderer.domElement.addEventListener('pointercancel', onUp);
    renderer.domElement.addEventListener('wheel', onWheel, { passive: false });

    const isProne = cfg.pattern === 'plank';
    const wHandL = new Vector3();
    const wHandR = new Vector3();
    const wAnkleL = new Vector3();
    const wAnkleR = new Vector3();
    const wKneeL = new Vector3();
    const wKneeR = new Vector3();
    const wElbowL = new Vector3();
    const wElbowR = new Vector3();

    let raf = 0;
    let lastNow = performance.now();
    let elapsed = 0;
    let lastTelemetry = 0;

    const loop = (now: number) => {
      const dt = Math.min(0.05, Math.max(0, (now - lastNow) / 1000));
      lastNow = now;
      const pr = propsRef.current;

      if (pr.autoRotate && !dragging) cameraGoalRef.current.yaw += dt * 0.52;
      const damp = Math.min(1, dt * 10);
      camState.yaw += (cameraGoalRef.current.yaw - camState.yaw) * damp;
      camState.pitch += (cameraGoalRef.current.pitch - camState.pitch) * damp;
      camState.distance += (cameraGoalRef.current.distance - camState.distance) * damp;
      camera.position.set(
        camState.target.x + camState.distance * Math.cos(camState.pitch) * Math.sin(camState.yaw),
        camState.target.y + camState.distance * Math.sin(camState.pitch),
        camState.target.z + camState.distance * Math.cos(camState.pitch) * Math.cos(camState.yaw),
      );
      camera.lookAt(camState.target);

      const sample: TempoSample =
        pr.manualPhase !== null
          ? {
              phase: pr.manualPhase,
              phaseId: pr.manualPhase > 0.85 ? 'top_pause' : pr.manualPhase < 0.15 ? 'bottom_pause' : 'concentric',
              labelTR: `Manuel Kare · %${Math.round(pr.manualPhase * 100)}`,
              cueTR: '360° döndürerek eklem açılarını incele',
              accentHex: '#38bdf8',
              cycleProgress: pr.manualPhase,
            }
          : (() => {
              if (pr.playing) elapsed += dt * pr.speed;
              return sampleTempoAtTime(elapsed, 1, timeline);
            })();

      const { pose, contraction } = sampleExercisePose3D(cfg.pattern, sample.phase);

      // Default equipment anchor points fall back to Pose3D until GLB loads
      let hL: Vec3 = pose.handL;
      let hR: Vec3 = pose.handR;
      let aL: Vec3 = pose.ankleL;
      let aR: Vec3 = pose.ankleR;
      let kL: Vec3 = pose.kneeL;
      let kR: Vec3 = pose.kneeR;

      const isAnatomy = pr.layerMode === 'anatomy';
      const isBio = pr.layerMode === 'biomechanics';

      if (armature && surfaceMesh && surfaceMat && jointsMat) {
        applyPoseToSkeleton(armature, bones, restQuats, pose, isProne);

        // Read exact world bone coordinates for zero-gap equipment anchoring
        const bHL = bones.get('mixamorig:LeftHand');
        const bHR = bones.get('mixamorig:RightHand');
        const bAL = bones.get('mixamorig:LeftFoot');
        const bAR = bones.get('mixamorig:RightFoot');
        const bKL = bones.get('mixamorig:LeftLeg');
        const bKR = bones.get('mixamorig:RightLeg');
        const bEL = bones.get('mixamorig:LeftForeArm');
        const bER = bones.get('mixamorig:RightForeArm');
        if (bHL && bHR) {
          bHL.getWorldPosition(wHandL); bHR.getWorldPosition(wHandR);
          hL = { x: wHandL.x, y: wHandL.y, z: wHandL.z };
          hR = { x: wHandR.x, y: wHandR.y, z: wHandR.z };
        }
        if (bAL && bAR) {
          bAL.getWorldPosition(wAnkleL); bAR.getWorldPosition(wAnkleR);
          aL = { x: wAnkleL.x, y: wAnkleL.y, z: wAnkleL.z };
          aR = { x: wAnkleR.x, y: wAnkleR.y, z: wAnkleR.z };
        }
        if (bKL && bKR) {
          bKL.getWorldPosition(wKneeL); bKR.getWorldPosition(wKneeR);
          kL = { x: wKneeL.x, y: wKneeL.y, z: wKneeL.z };
          kR = { x: wKneeR.x, y: wKneeR.y, z: wKneeR.z };
        }
        if (bEL && bER) {
          bEL.getWorldPosition(wElbowL); bER.getWorldPosition(wElbowR);
        }

        // Layer material modes
        surfaceMat.transparent = isBio;
        surfaceMat.opacity = isBio ? 0.28 : 1.0;
        surfaceMat.depthWrite = !isBio;
        jointsMat.transparent = isBio;
        jointsMat.opacity = isBio ? 0.35 : 1.0;

        // Quantized vertex color heat-map updates (zero thrash)
        const cQuant = Math.round(contraction * 20);
        const keyStr = `${pr.layerMode}-${pr.showMuscles ? 1 : 0}-${cQuant}`;
        if (keyStr !== lastColorKey && pMaskArr && sMaskArr && colorAttr) {
          lastColorKey = keyStr;
          const baseR = isAnatomy ? 0.12 : 0.56;
          const baseG = isAnatomy ? 0.15 : 0.62;
          const baseB = isAnatomy ? 0.21 : 0.72;
          const pR = 0.06 + contraction * 0.94;
          const pG = 0.76 - contraction * 0.56;
          const pB = 0.52 - contraction * 0.19;
          const showM = pr.showMuscles || isAnatomy;
          const arr = colorAttr.array as Float32Array;
          for (let i = 0; i < pMaskArr.length; i++) {
            const pm = showM ? pMaskArr[i] : 0;
            const sm = showM ? sMaskArr[i] : 0;
            let r = baseR;
            let g = baseG;
            let b = baseB;
            if (sm > 0.02) {
              const t = sm * (isAnatomy ? 0.92 : 0.72);
              r = r * (1 - t) + 0.96 * t;
              g = g * (1 - t) + 0.62 * t;
              b = b * (1 - t) + 0.04 * t;
            }
            if (pm > 0.02) {
              const t = pm * (isAnatomy ? 0.98 : 0.88);
              r = r * (1 - t) + pR * t;
              g = g * (1 - t) + pG * t;
              b = b * (1 - t) + pB * t;
            }
            arr[i * 3] = r;
            arr[i * 3 + 1] = g;
            arr[i * 3 + 2] = b;
          }
          colorAttr.needsUpdate = true;
        }
      }

      // Biomechanics overlay
      bioGroup.visible = isBio;
      if (isBio) {
        bioElbowL.position.copy(wElbowL.lengthSq() > 0 ? wElbowL : new Vector3(pose.elbowL.x, pose.elbowL.y, pose.elbowL.z));
        bioElbowR.position.copy(wElbowR.lengthSq() > 0 ? wElbowR : new Vector3(pose.elbowR.x, pose.elbowR.y, pose.elbowR.z));
        bioKneeL.position.set(kL.x, kL.y, kL.z);
        bioKneeR.position.set(kR.x, kR.y, kR.z);
        alignCylinderBetween(bioSegL, pose.shoulderL, pose.elbowL, 0.014);
        alignCylinderBetween(bioSegR, pose.shoulderR, pose.elbowR, 0.014);
        alignCylinderBetween(bioSegLL, kL, aL, 0.016);
        alignCylinderBetween(bioSegLR, kR, aR, 0.016);
      }

      // Animated cable weight stacks
      for (let i = 0; i < weightStacks.length; i++) {
        weightStacks[i].position.y = stackBaseY[i] + sample.phase * 0.32;
      }

      // Dynamic equipment anchored to LIVE skeleton bones
      dynBarAxis.visible = false; dynPlateL.visible = false; dynPlateR.visible = false;
      dynDBL.visible = false; dynDBR.visible = false;
      dynCableA.visible = false; dynCableB.visible = false;
      dynLeverA.visible = false; dynLeverB.visible = false;
      dynRoller.visible = false; dynSled.visible = false; dynPad.visible = false;

      switch (cfg.prop) {
        case 'flat_bench_barbell':
        case 'smith_incline_bench':
        case 'barbell_floor':
        case 'squat_rack_barbell':
        case 'smith_squat_rack':
        case 'hip_thrust_bench':
        case 'ez_bar_standing': {
          const dx = hL.x - hR.x, dy = hL.y - hR.y, dz = hL.z - hR.z;
          const len = Math.max(0.01, Math.hypot(dx, dy, dz));
          const ax = dx / len, ay = dy / len, az = dz / len;
          const mx = (hL.x + hR.x) / 2, my = (hL.y + hR.y) / 2, mz = (hL.z + hR.z) / 2;
          alignCylinderBetween(dynBarAxis, v3(mx - ax * 0.78, my - ay * 0.78, mz - az * 0.78), v3(mx + ax * 0.78, my + ay * 0.78, mz + az * 0.78), 0.019);
          const sc = cfg.prop === 'ez_bar_standing' ? 0.58 : 1.0;
          dynPlateL.visible = true; dynPlateR.visible = true;
          dynPlateL.position.set(mx + ax * 0.56, my + ay * 0.56, mz + az * 0.56);
          dynPlateR.position.set(mx - ax * 0.56, my - ay * 0.56, mz - az * 0.56);
          dynPlateL.scale.setScalar(sc); dynPlateR.scale.setScalar(sc);
          break;
        }
        case 'flat_bench_dumbbells':
        case 'floor_mat_dumbbells':
        case 'incline_bench_dumbbells':
        case 'upright_bench_dumbbells':
        case 'dumbbells_standing':
        case 'incline_curl_bench':
        case 'bulgarian_bench':
        case 'farmer_dumbbells':
          dynDBL.visible = true; dynDBR.visible = true;
          dynDBL.position.set(hL.x, hL.y, hL.z);
          dynDBR.position.set(hR.x, hR.y, hR.z);
          break;
        case 'goblet_dumbbell':
          dynDBL.visible = true;
          dynDBL.position.set((hL.x + hR.x) / 2, (hL.y + hR.y) / 2, (hL.z + hR.z) / 2);
          break;
        case 'bench_one_dumbbell':
          dynDBR.visible = true;
          dynDBR.position.set(hR.x, hR.y, hR.z);
          break;
        case 'cable_crossover_fly':
          alignCylinderBetween(dynCableA, v3(0.92, 1.24, -0.22), hL, 0.009);
          alignCylinderBetween(dynCableB, v3(-0.92, 1.24, -0.22), hR, 0.009);
          break;
        case 'lat_pulldown_rig':
          alignCylinderBetween(dynCableA, v3(0, 2.08, 0.52), v3((hL.x + hR.x) / 2, (hL.y + hR.y) / 2, (hL.z + hR.z) / 2), 0.009);
          alignCylinderBetween(dynLeverA, v3(hL.x + 0.14, hL.y, hL.z), v3(hR.x - 0.14, hR.y, hR.z), 0.018);
          break;
        case 'seated_cable_row':
          alignCylinderBetween(dynCableA, v3(0, 0.72, 0.90), v3((hL.x + hR.x) / 2, (hL.y + hR.y) / 2, (hL.z + hR.z) / 2), 0.009);
          break;
        case 'cable_side_tower':
          alignCylinderBetween(dynCableA, v3(0.86, 1.18, 0.18), v3((hL.x + hR.x) / 2, (hL.y + hR.y) / 2, (hL.z + hR.z) / 2), 0.009);
          break;
        case 'cable_high_rope':
        case 'cable_triceps_high':
          alignCylinderBetween(dynCableA, v3(0, 1.72, 0.86), hL, 0.008);
          alignCylinderBetween(dynCableB, v3(0, 1.72, 0.86), hR, 0.008);
          break;
        case 'cable_crunch_station':
          alignCylinderBetween(dynCableA, v3(0, 1.78, 0.78), hL, 0.008);
          alignCylinderBetween(dynCableB, v3(0, 1.78, 0.78), hR, 0.008);
          break;
        case 'cable_low_single':
          alignCylinderBetween(dynCableA, v3(-0.58, 0.32, 0.04), hL, 0.009);
          break;
        case 'resistance_band':
          alignCylinderBetween(dynCableA, hL, hR, 0.012);
          break;
        case 'chest_press_machine':
          alignCylinderBetween(dynLeverA, v3(0.30, 1.38, -0.22), hL, 0.022);
          alignCylinderBetween(dynLeverB, v3(-0.30, 1.38, -0.22), hR, 0.022);
          break;
        case 'pec_deck_machine':
        case 'reverse_pec_deck_machine':
          alignCylinderBetween(dynLeverA, v3(0, 1.48, -0.24), hL, 0.018);
          alignCylinderBetween(dynLeverB, v3(0, 1.48, -0.24), hR, 0.018);
          break;
        case 'chest_supported_row_machine':
          alignCylinderBetween(dynLeverA, v3(0.24, 0.68, 0.62), hL, 0.022);
          alignCylinderBetween(dynLeverB, v3(-0.24, 0.68, 0.62), hR, 0.022);
          break;
        case 'preacher_curl_machine':
        case 'shoulder_press_machine':
          alignCylinderBetween(dynLeverA, v3(hL.x + 0.08, hL.y, hL.z), v3(hR.x - 0.08, hR.y, hR.z), 0.018);
          break;
        case 'assisted_pullup_rig':
          dynPad.visible = true;
          dynPad.position.set(0, kL.y - 0.04, 0.04);
          break;
        case 'leg_press_45_machine':
          dynSled.visible = true;
          dynSled.position.set((aL.x + aR.x) / 2, (aL.y + aR.y) / 2 + 0.10, (aL.z + aR.z) / 2 + 0.10);
          break;
        case 'leg_extension_machine':
        case 'leg_curl_machine':
          alignCylinderBetween(dynLeverA, kL, aL, 0.018);
          alignCylinderBetween(dynRoller, v3(aL.x + 0.08, aL.y, aL.z), v3(aR.x - 0.08, aR.y, aR.z), 0.042);
          break;
        case 'calf_raise_machine':
          dynPad.visible = true;
          dynPad.position.set(0, pose.shoulderL.y + 0.04, 0.02);
          break;
        case 'elliptical':
          alignCylinderBetween(dynLeverA, v3(0.24, 0.22, 0.42), hL, 0.022);
          alignCylinderBetween(dynLeverB, v3(-0.24, 0.22, 0.42), hR, 0.022);
          break;
      }

      renderer.render(scene, camera);

      if (now - lastTelemetry > 95) {
        lastTelemetry = now;
        pr.onTelemetry(sample, computeJointAngles3D(pose), Math.round(sample.phase * 100));
      }

      raf = requestAnimationFrame(loop);
    };

    raf = requestAnimationFrame(loop);

    return () => {
      disposed = true;
      cancelAnimationFrame(raf);
      ro.disconnect();
      renderer.domElement.removeEventListener('pointerdown', onDown);
      renderer.domElement.removeEventListener('pointermove', onMove);
      renderer.domElement.removeEventListener('pointerup', onUp);
      renderer.domElement.removeEventListener('pointercancel', onUp);
      renderer.domElement.removeEventListener('wheel', onWheel);
      envRT.dispose();
      disposables.g.forEach((g) => g.dispose());
      disposables.m.forEach((m) => m.dispose());
      renderer.dispose();
    };
  }, [exercise.id, cfg, timeline, trajectory]);

  return <div ref={containerRef} className="h-full w-full" />;
};
