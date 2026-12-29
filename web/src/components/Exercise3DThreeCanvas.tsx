import React, { useEffect, useMemo, useRef } from 'react';
import {
  ACESFilmicToneMapping,
  BoxGeometry,
  CatmullRomCurve3,
  Color,
  CylinderGeometry,
  DirectionalLight,
  FogExp2,
  GridHelper,
  Group,
  HemisphereLight,
  LatheGeometry,
  Mesh,
  MeshBasicMaterial,
  MeshStandardMaterial,
  PCFSoftShadowMap,
  PerspectiveCamera,
  PlaneGeometry,
  PointLight,
  Quaternion,
  RingGeometry,
  Scene,
  SphereGeometry,
  TorusGeometry,
  TubeGeometry,
  Vector2,
  Vector3,
  WebGLRenderer,
  type BufferGeometry,
  type Material,
} from 'three';
import type { Exercise } from '@/types/models';
import {
  buildMusclePads3D,
  computeJointAngles3D,
  parseTempoTimeline,
  resolve3DPattern,
  sampleExercisePose3D,
  sampleTempoAtTime,
  sampleTrajectory3D,
  v3,
  type EquipmentPropType,
  type JointAngles3D,
  type LayerMode3D,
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

const UP = new Vector3(0, 1, 0);
const tmpA = new Vector3();
const tmpB = new Vector3();
const tmpDir = new Vector3();
const tmpQuat = new Quaternion();

function makeLatheProfile(pairs: [number, number][], segments = 20): LatheGeometry {
  const pts = pairs.map(([r, y]) => new Vector2(Math.max(0.002, r), y));
  const geo = new LatheGeometry(pts, segments);
  geo.computeVertexNormals();
  return geo;
}

function alignMeshBetween(mesh: Mesh, a: Vec3, b: Vec3, sx = 1, sz = 1, pad = 0) {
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
  mesh.scale.set(sx, dist + pad, sz);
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

function alignCylinderBetween(mesh: Mesh, a: Vec3, b: Vec3, radius = 1) {
  alignMeshBetween(mesh, a, b, radius, radius, 0);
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

  const bench = (z: number, len: number, y: number, deg = 0) => {
    const rad = (-deg * Math.PI) / 180;
    // Cushioned rounded pad
    addBox(group, disposables, 0.34, 0.08, len, mats.pad, 0, y, z, rad);
    addBox(group, disposables, 0.36, 0.015, len + 0.02, mats.accent, 0, y - 0.04, z, rad);
    addPost(group, disposables, v3(0, 0, z - len * 0.34), v3(0, y - 0.03, z - len * 0.34), 0.034, mats.frame);
    addPost(group, disposables, v3(0, 0, z + len * 0.34), v3(0, y - 0.03, z + len * 0.34), 0.034, mats.frame);
    addBox(group, disposables, 0.44, 0.025, 0.14, mats.frame, 0, 0.013, z - len * 0.34);
    addBox(group, disposables, 0.44, 0.025, 0.14, mats.frame, 0, 0.013, z + len * 0.34);
  };

  const cableTower = (x: number, z: number, pulleyY: number) => {
    addPost(group, disposables, v3(x, 0, z), v3(x, 2.12, z), 0.044, mats.frame);
    addBox(group, disposables, 0.38, 0.03, 0.38, mats.frame, x, 0.015, z - 0.10);
    // Static weight cage frame
    addPost(group, disposables, v3(x - 0.11, 0.04, z - 0.16), v3(x - 0.11, 1.92, z - 0.16), 0.012, mats.chrome);
    addPost(group, disposables, v3(x + 0.11, 0.04, z - 0.16), v3(x + 0.11, 1.92, z - 0.16), 0.012, mats.chrome);
    // Animated weight stack bricks
    const stack = addBox(group, disposables, 0.24, 0.56, 0.13, mats.plate, x, 0.62, z - 0.16);
    weightStacks.push(stack);
    stackBaseY.push(0.62);
    // Pulley wheel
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
      bench(-0.10, 1.08, 0.45, 0);
      if (prop === 'flat_bench_barbell') {
        addPost(group, disposables, v3(0.46, 0, -0.52), v3(0.46, 1.02, -0.52), 0.028, mats.frame);
        addPost(group, disposables, v3(-0.46, 0, -0.52), v3(-0.46, 1.02, -0.52), 0.028, mats.frame);
      }
      break;
    case 'floor_mat_dumbbells':
    case 'floor_mat':
      addBox(group, disposables, 0.80, 0.022, 1.76, mats.pad, 0, 0.011, 0);
      addBox(group, disposables, 0.82, 0.008, 1.78, mats.accent, 0, 0.004, 0);
      break;
    case 'incline_bench_dumbbells':
      bench(-0.14, 0.94, 0.62, 34);
      break;
    case 'smith_incline_bench':
      bench(-0.14, 0.94, 0.62, 34);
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
      bench(-0.16, 0.92, 0.68, 52);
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
      addBox(group, disposables, 0.42, 0.08, 0.50, mats.pad, 0, 0.42, -0.08, -0.45);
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

    const disposables: { g: BufferGeometry[]; m: Material[] } = { g: [], m: [] };
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = PCFSoftShadowMap;
    renderer.toneMapping = ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.18;
    container.innerHTML = '';
    container.appendChild(renderer.domElement);

    const scene = new Scene();
    scene.background = new Color('#070a12');
    scene.fog = new FogExp2('#070a12', 0.14);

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
    const hemi = new HemisphereLight('#c7d9ff', '#0b1020', 0.72);
    scene.add(hemi);

    const key = new DirectionalLight('#fff4e8', 2.4);
    key.position.set(2.4, 4.2, 2.8);
    key.castShadow = true;
    key.shadow.mapSize.width = 1024;
    key.shadow.mapSize.height = 1024;
    key.shadow.camera.near = 0.5;
    key.shadow.camera.far = 12;
    const d = 2.2;
    key.shadow.camera.left = -d;
    key.shadow.camera.right = d;
    key.shadow.camera.top = d;
    key.shadow.camera.bottom = -d;
    key.shadow.bias = -0.0008;
    scene.add(key);

    const fill = new DirectionalLight('#8ab8ff', 0.9);
    fill.position.set(-2.6, 1.8, 1.4);
    scene.add(fill);

    const rim = new PointLight('#2ed996', 5.2, 9);
    rim.position.set(-1.6, 2.2, -2.0);
    scene.add(rim);

    // Studio Floor + Glowing Halo Ring
    const floorGeo = new PlaneGeometry(16, 16);
    const floorMat = new MeshStandardMaterial({ color: '#0b101b', roughness: 0.86, metalness: 0.12 });
    disposables.g.push(floorGeo);
    disposables.m.push(floorMat);
    const floor = new Mesh(floorGeo, floorMat);
    floor.rotation.x = -Math.PI / 2;
    floor.receiveShadow = true;
    scene.add(floor);

    const grid = new GridHelper(4.0, 10, '#2ed996', '#1e293b');
    grid.position.y = 0.002;
    const gridMats = Array.isArray(grid.material) ? grid.material : [grid.material];
    gridMats.forEach((gm) => {
      gm.transparent = true;
      gm.opacity = 0.25;
      disposables.m.push(gm);
    });
    disposables.g.push(grid.geometry);
    scene.add(grid);

    const ringGeo = new RingGeometry(1.18, 1.22, 64);
    const ringMat = new MeshBasicMaterial({ color: '#2ed996', transparent: true, opacity: 0.35 });
    disposables.g.push(ringGeo);
    disposables.m.push(ringMat);
    const halo = new Mesh(ringGeo, ringMat);
    halo.rotation.x = -Math.PI / 2;
    halo.position.y = 0.004;
    scene.add(halo);

    // PBR Materials
    const skinMat = new MeshStandardMaterial({ color: '#9aa7bc', roughness: 0.38, metalness: 0.22 });
    const shortsMat = new MeshStandardMaterial({ color: '#111827', roughness: 0.72, metalness: 0.08 });
    const shoeMat = new MeshStandardMaterial({ color: '#1e293b', roughness: 0.62, metalness: 0.15 });
    const visorMat = new MeshStandardMaterial({ color: '#0f172a', roughness: 0.15, metalness: 0.9, emissive: '#10b981', emissiveIntensity: 0.45 });
    const jointMat = new MeshStandardMaterial({ color: '#cbd5e1', roughness: 0.34, metalness: 0.35 });
    const frameMat = new MeshStandardMaterial({ color: '#2a3345', roughness: 0.42, metalness: 0.72 });
    const padMat = new MeshStandardMaterial({ color: '#121826', roughness: 0.78, metalness: 0.08 });
    const chromeMat = new MeshStandardMaterial({ color: '#dce4ef', roughness: 0.18, metalness: 0.92 });
    const plateMat = new MeshStandardMaterial({ color: '#1b2230', roughness: 0.45, metalness: 0.55 });
    const accentMat = new MeshStandardMaterial({ color: '#2ed996', roughness: 0.32, metalness: 0.28, emissive: '#10b981', emissiveIntensity: 0.42 });
    const cableMat = new MeshStandardMaterial({ color: '#34d399', roughness: 0.3, metalness: 0.5, emissive: '#10b981', emissiveIntensity: 0.55 });
    const primaryMuscleMat = new MeshStandardMaterial({ color: '#10b981', roughness: 0.35, metalness: 0.1, emissive: '#10b981', emissiveIntensity: 0.65 });
    const secondaryMuscleMat = new MeshStandardMaterial({ color: '#f59e0b', roughness: 0.42, metalness: 0.1, emissive: '#d97706', emissiveIntensity: 0.45 });
    const bioRingMat = new MeshBasicMaterial({ color: '#38bdf8', transparent: true, opacity: 0.8 });

    disposables.m.push(
      skinMat, shortsMat, shoeMat, visorMat, jointMat,
      frameMat, padMat, chromeMat, plateMat, accentMat, cableMat,
      primaryMuscleMat, secondaryMuscleMat, bioRingMat,
    );

    // Sculpted Anatomical Lathe Geometries (unit length along Y: -0.5..+0.5)
    const upperArmGeo = makeLatheProfile([[0.036, -0.5], [0.044, -0.32], [0.056, -0.05], [0.052, 0.22], [0.058, 0.42], [0.046, 0.5]]);
    const forearmGeo = makeLatheProfile([[0.029, -0.5], [0.035, -0.22], [0.046, 0.24], [0.041, 0.46], [0.036, 0.5]]);
    const thighGeo = makeLatheProfile([[0.054, -0.5], [0.066, -0.28], [0.084, 0.08], [0.089, 0.32], [0.082, 0.48], [0.065, 0.5]]);
    const calfGeo = makeLatheProfile([[0.034, -0.5], [0.038, -0.26], [0.059, 0.16], [0.054, 0.38], [0.047, 0.5]]);
    const ribcageGeo = makeLatheProfile([[0.105, -0.5], [0.118, -0.22], [0.148, 0.18], [0.162, 0.38], [0.125, 0.49], [0.072, 0.5]]);
    const waistGeo = makeLatheProfile([[0.108, -0.5], [0.102, -0.15], [0.106, 0.20], [0.115, 0.5]]);
    const neckGeo = new CylinderGeometry(0.052, 0.062, 1, 18);
    const shoulderSpanGeo = makeLatheProfile([[0.048, -0.5], [0.072, -0.30], [0.078, 0.0], [0.072, 0.30], [0.048, 0.5]]);
    const hipSpanGeo = makeLatheProfile([[0.074, -0.5], [0.095, -0.22], [0.098, 0.0], [0.095, 0.22], [0.074, 0.5]]);
    const headGeo = new SphereGeometry(0.105, 24, 24);
    const fistGeo = new SphereGeometry(0.040, 14, 14);
    const shoeGeo = new BoxGeometry(0.09, 0.075, 0.21);
    const visorGeo = new BoxGeometry(0.15, 0.026, 0.04);
    const jointGeo = new SphereGeometry(0.048, 16, 16);
    const bioRingGeo = new TorusGeometry(0.088, 0.008, 8, 28);
    const cylGeo = new CylinderGeometry(1, 1, 1, 16);
    const muscleSphereGeo = new SphereGeometry(1, 18, 16);
    const muscleCapGeo = makeLatheProfile([[0.45, -0.5], [0.95, -0.25], [1.0, 0.0], [0.95, 0.25], [0.45, 0.5]], 16);

    disposables.g.push(
      upperArmGeo, forearmGeo, thighGeo, calfGeo, ribcageGeo, waistGeo, neckGeo,
      shoulderSpanGeo, hipSpanGeo, headGeo, fistGeo, shoeGeo, visorGeo, jointGeo,
      bioRingGeo, cylGeo, muscleSphereGeo, muscleCapGeo,
    );

    const bodyGroup = new Group();
    scene.add(bodyGroup);

    const pelvisWaist = addCast(new Mesh(waistGeo, shortsMat));
    const waistChest = addCast(new Mesh(ribcageGeo, skinMat));
    const chestNeck = addCast(new Mesh(neckGeo, skinMat));
    const shoulders = addCast(new Mesh(shoulderSpanGeo, skinMat));
    const hips = addCast(new Mesh(hipSpanGeo, shortsMat));
    const upperArmL = addCast(new Mesh(upperArmGeo, skinMat));
    const forearmL = addCast(new Mesh(forearmGeo, skinMat));
    const upperArmR = addCast(new Mesh(upperArmGeo, skinMat));
    const forearmR = addCast(new Mesh(forearmGeo, skinMat));
    const thighL = addCast(new Mesh(thighGeo, shortsMat));
    const shinL = addCast(new Mesh(calfGeo, skinMat));
    const thighR = addCast(new Mesh(thighGeo, shortsMat));
    const shinR = addCast(new Mesh(calfGeo, skinMat));
    const handL = addCast(new Mesh(fistGeo, skinMat));
    const handR = addCast(new Mesh(fistGeo, skinMat));
    const footL = addCast(new Mesh(shoeGeo, shoeMat));
    const footR = addCast(new Mesh(shoeGeo, shoeMat));
    const head = addCast(new Mesh(headGeo, skinMat));
    head.scale.set(0.92, 1.12, 0.98);
    const visor = new Mesh(visorGeo, visorMat);
    visor.position.set(0, 0.015, 0.095);
    head.add(visor);

    const bodyMeshes = [
      pelvisWaist, waistChest, chestNeck, shoulders, hips,
      upperArmL, forearmL, upperArmR, forearmR,
      thighL, shinL, thighR, shinR, handL, handR, footL, footR, head,
    ];
    bodyMeshes.forEach((m) => bodyGroup.add(m));

    const joints: Record<string, Mesh> = {};
    for (const k of ['shoulderL', 'shoulderR', 'elbowL', 'elbowR', 'kneeL', 'kneeR', 'hipL', 'hipR']) {
      const jm = addCast(new Mesh(jointGeo, jointMat));
      if (k.startsWith('elbow')) jm.scale.setScalar(0.84);
      if (k.startsWith('shoulder')) jm.scale.setScalar(1.08);
      joints[k] = jm;
      bodyGroup.add(jm);
    }

    // Biomechanics angle indicator rings
    const bioRingsGroup = new Group();
    const bioElbowL = new Mesh(bioRingGeo, bioRingMat);
    const bioElbowR = new Mesh(bioRingGeo, bioRingMat);
    const bioKneeL = new Mesh(bioRingGeo, bioRingMat);
    const bioKneeR = new Mesh(bioRingGeo, bioRingMat);
    bioRingsGroup.add(bioElbowL, bioElbowR, bioKneeL, bioKneeR);
    scene.add(bioRingsGroup);

    // Trajectory Tube
    const curvePts = trajectory.map((p) => new Vector3(p.x, p.y, p.z));
    if (curvePts.length >= 2) {
      const curve = new CatmullRomCurve3(curvePts);
      const tubeGeo = new TubeGeometry(curve, 36, 0.0085, 8, false);
      const tubeMat = new MeshBasicMaterial({ color: '#2ed996', transparent: true, opacity: 0.72 });
      disposables.g.push(tubeGeo);
      disposables.m.push(tubeMat);
      const tube = new Mesh(tubeGeo, tubeMat);
      scene.add(tube);

      const startGeo = new SphereGeometry(0.022, 12, 12);
      const startMat = new MeshBasicMaterial({ color: '#38bdf8' });
      const endMat = new MeshBasicMaterial({ color: '#fb7185' });
      disposables.g.push(startGeo);
      disposables.m.push(startMat, endMat);
      const startDot = new Mesh(startGeo, startMat);
      startDot.position.copy(curvePts[0]);
      const endDot = new Mesh(startGeo, endMat);
      endDot.position.copy(curvePts[curvePts.length - 1]);
      scene.add(startDot, endDot);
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
    const sledGeo = new BoxGeometry(0.64, 0.44, 0.08);
    const padDynGeo = new BoxGeometry(0.52, 0.08, 0.26);
    disposables.g.push(sledGeo, padDynGeo);
    const dynSled = addCast(new Mesh(sledGeo, padMat));
    dynSled.rotation.x = -0.78;
    const dynPad = addCast(new Mesh(padDynGeo, accentMat));
    dynGroup.add(dynBarAxis, dynPlateL, dynPlateR, dynDBL, dynDBR, dynCableA, dynCableB, dynLeverA, dynLeverB, dynRoller, dynSled, dynPad);

    // Muscle Belly Pool
    const muscleGroup = new Group();
    scene.add(muscleGroup);
    const basePose = sampleExercisePose3D(cfg.pattern, 0.5).pose;
    const primPads = buildMusclePads3D(basePose, exercise.primaryMuscles);
    const secPads = buildMusclePads3D(basePose, exercise.secondaryMuscles);
    const muscleMeshes: { mesh: Mesh; isPrimary: boolean; isCap: boolean; radius: number }[] = [];
    for (const p of primPads) {
      const mesh = new Mesh(p.end ? muscleCapGeo : muscleSphereGeo, primaryMuscleMat);
      muscleGroup.add(mesh);
      muscleMeshes.push({ mesh, isPrimary: true, isCap: !!p.end, radius: p.radius });
    }
    for (const p of secPads) {
      const mesh = new Mesh(p.end ? muscleCapGeo : muscleSphereGeo, secondaryMuscleMat);
      muscleGroup.add(mesh);
      muscleMeshes.push({ mesh, isPrimary: false, isCap: !!p.end, radius: p.radius * 0.9 });
    }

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

    // Pointer & Wheel Camera Controls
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
      const dx = e.clientX - lastX;
      const dy = e.clientY - lastY;
      lastX = e.clientX;
      lastY = e.clientY;
      cameraGoalRef.current.yaw -= dx * 0.012;
      cameraGoalRef.current.pitch = Math.max(-0.18, Math.min(1.18, cameraGoalRef.current.pitch + dy * 0.008));
    };
    const onUp = () => { dragging = false; };
    const onWheel = (e: WheelEvent) => {
      e.preventDefault();
      cameraGoalRef.current.distance = Math.max(1.9, Math.min(5.2, cameraGoalRef.current.distance + e.deltaY * 0.002));
    };

    renderer.domElement.style.cursor = 'grab';
    renderer.domElement.style.touchAction = 'none';
    renderer.domElement.addEventListener('pointerdown', onDown);
    renderer.domElement.addEventListener('pointermove', onMove);
    renderer.domElement.addEventListener('pointerup', onUp);
    renderer.domElement.addEventListener('pointercancel', onUp);
    renderer.domElement.addEventListener('wheel', onWheel, { passive: false });

    // Render Loop
    let raf = 0;
    let lastNow = performance.now();
    let elapsed = 0;
    let lastTelemetry = 0;
    const primColorLow = new Color('#10b981');
    const primColorHigh = new Color('#ff3b5c');

    const loop = (now: number) => {
      const dt = Math.min(0.05, Math.max(0, (now - lastNow) / 1000));
      lastNow = now;
      const pr = propsRef.current;

      if (pr.autoRotate && !dragging) {
        cameraGoalRef.current.yaw += dt * 0.52;
      }

      // Smooth damped camera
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

      let sample: TempoSample;
      if (pr.manualPhase !== null) {
        sample = {
          phase: pr.manualPhase,
          phaseId: pr.manualPhase > 0.85 ? 'top_pause' : pr.manualPhase < 0.15 ? 'bottom_pause' : 'concentric',
          labelTR: `Manuel Kare · %${Math.round(pr.manualPhase * 100)}`,
          cueTR: '360° döndürerek eklem açılarını incele',
          accentHex: '#38bdf8',
          cycleProgress: pr.manualPhase,
        };
      } else {
        if (pr.playing) elapsed += dt * pr.speed;
        sample = sampleTempoAtTime(elapsed, 1, timeline);
      }

      const { pose, contraction } = sampleExercisePose3D(cfg.pattern, sample.phase);

      // Apply layer modes
      const isAnatomy = pr.layerMode === 'anatomy';
      const isBio = pr.layerMode === 'biomechanics';
      skinMat.transparent = isAnatomy;
      skinMat.opacity = isAnatomy ? 0.24 : 1.0;
      skinMat.depthWrite = !isAnatomy;
      shortsMat.transparent = isAnatomy;
      shortsMat.opacity = isAnatomy ? 0.28 : 1.0;
      shortsMat.depthWrite = !isAnatomy;
      bioRingsGroup.visible = isBio;

      const limbScale = isBio ? 0.48 : 1.0;

      // Update sculpted body
      alignMeshBetween(pelvisWaist, pose.pelvis, pose.waist, isBio ? 0.55 : 1.02, isBio ? 0.55 : 0.84, 0.04);
      alignMeshBetween(waistChest, pose.waist, pose.chest, isBio ? 0.58 : 1.08, isBio ? 0.58 : 0.86, 0.06);
      alignMeshBetween(chestNeck, pose.chest, pose.neck, limbScale, limbScale, 0.04);
      alignMeshBetween(shoulders, pose.shoulderL, pose.shoulderR, isBio ? 0.5 : 0.92, isBio ? 0.5 : 0.95, 0.04);
      alignMeshBetween(hips, pose.hipL, pose.hipR, isBio ? 0.5 : 1.05, isBio ? 0.5 : 0.98, 0.04);
      alignMeshBetween(upperArmL, pose.shoulderL, pose.elbowL, limbScale, limbScale, 0.02);
      alignMeshBetween(forearmL, pose.elbowL, pose.wristL, limbScale, limbScale, 0.02);
      alignMeshBetween(upperArmR, pose.shoulderR, pose.elbowR, limbScale, limbScale, 0.02);
      alignMeshBetween(forearmR, pose.elbowR, pose.wristR, limbScale, limbScale, 0.02);
      alignMeshBetween(thighL, pose.hipL, pose.kneeL, limbScale, limbScale, 0.02);
      alignMeshBetween(shinL, pose.kneeL, pose.ankleL, limbScale, limbScale, 0.02);
      alignMeshBetween(thighR, pose.hipR, pose.kneeR, limbScale, limbScale, 0.02);
      alignMeshBetween(shinR, pose.kneeR, pose.ankleR, limbScale, limbScale, 0.02);

      handL.position.set(pose.handL.x, pose.handL.y, pose.handL.z);
      handR.position.set(pose.handR.x, pose.handR.y, pose.handR.z);
      head.position.set(pose.head.x, pose.head.y, pose.head.z);

      footL.position.set((pose.ankleL.x + pose.footL.x) / 2, pose.footL.y, (pose.ankleL.z + pose.footL.z) / 2);
      footR.position.set((pose.ankleR.x + pose.footR.x) / 2, pose.footR.y, (pose.ankleR.z + pose.footR.z) / 2);

      joints.shoulderL.position.set(pose.shoulderL.x, pose.shoulderL.y, pose.shoulderL.z);
      joints.shoulderR.position.set(pose.shoulderR.x, pose.shoulderR.y, pose.shoulderR.z);
      joints.elbowL.position.set(pose.elbowL.x, pose.elbowL.y, pose.elbowL.z);
      joints.elbowR.position.set(pose.elbowR.x, pose.elbowR.y, pose.elbowR.z);
      joints.kneeL.position.set(pose.kneeL.x, pose.kneeL.y, pose.kneeL.z);
      joints.kneeR.position.set(pose.kneeR.x, pose.kneeR.y, pose.kneeR.z);
      joints.hipL.position.set(pose.hipL.x, pose.hipL.y, pose.hipL.z);
      joints.hipR.position.set(pose.hipR.x, pose.hipR.y, pose.hipR.z);

      if (isBio) {
        bioElbowL.position.copy(joints.elbowL.position);
        bioElbowR.position.copy(joints.elbowR.position);
        bioKneeL.position.copy(joints.kneeL.position);
        bioKneeR.position.copy(joints.kneeR.position);
      }

      // Dynamic muscle swelling & glowing color shift
      muscleGroup.visible = pr.showMuscles || isAnatomy;
      if (muscleGroup.visible) {
        primaryMuscleMat.color.lerpColors(primColorLow, primColorHigh, contraction);
        primaryMuscleMat.emissive.copy(primaryMuscleMat.color);
        primaryMuscleMat.emissiveIntensity = isAnatomy ? 0.85 + contraction * 0.6 : 0.45 + contraction * 0.7;
        const swell = 1 + contraction * 0.09;
        const allPads = [
          ...buildMusclePads3D(pose, exercise.primaryMuscles),
          ...buildMusclePads3D(pose, exercise.secondaryMuscles),
        ];
        for (let i = 0; i < Math.min(allPads.length, muscleMeshes.length); i++) {
          const pad = allPads[i];
          const mm = muscleMeshes[i];
          const r = mm.radius * (mm.isPrimary ? swell : 1.0);
          if (mm.isCap && pad.end) {
            alignMeshBetween(mm.mesh, pad.center, pad.end, r, r, 0.02);
          } else {
            mm.mesh.visible = true;
            mm.mesh.position.set(pad.center.x, pad.center.y, pad.center.z);
            mm.mesh.scale.set(r, r * 1.15, r * 0.88);
          }
        }
      }

      // Animated cable weight stacks
      for (let i = 0; i < weightStacks.length; i++) {
        weightStacks[i].position.y = stackBaseY[i] + sample.phase * 0.32;
      }

      // Dynamic props
      dynBarAxis.visible = false;
      dynPlateL.visible = false;
      dynPlateR.visible = false;
      dynDBL.visible = false;
      dynDBR.visible = false;
      dynCableA.visible = false;
      dynCableB.visible = false;
      dynLeverA.visible = false;
      dynLeverB.visible = false;
      dynRoller.visible = false;
      dynSled.visible = false;
      dynPad.visible = false;

      switch (cfg.prop) {
        case 'flat_bench_barbell':
        case 'smith_incline_bench':
        case 'barbell_floor':
        case 'squat_rack_barbell':
        case 'smith_squat_rack':
        case 'hip_thrust_bench':
        case 'ez_bar_standing': {
          const dx = pose.handL.x - pose.handR.x;
          const dy = pose.handL.y - pose.handR.y;
          const dz = pose.handL.z - pose.handR.z;
          const len = Math.max(0.01, Math.hypot(dx, dy, dz));
          const ax = dx / len, ay = dy / len, az = dz / len;
          const mx = (pose.handL.x + pose.handR.x) / 2;
          const my = (pose.handL.y + pose.handR.y) / 2;
          const mz = (pose.handL.z + pose.handR.z) / 2;
          alignCylinderBetween(
            dynBarAxis,
            v3(mx - ax * 0.78, my - ay * 0.78, mz - az * 0.78),
            v3(mx + ax * 0.78, my + ay * 0.78, mz + az * 0.78),
            0.019,
          );
          const sc = cfg.prop === 'ez_bar_standing' ? 0.58 : 1.0;
          dynPlateL.visible = true;
          dynPlateR.visible = true;
          dynPlateL.position.set(mx + ax * 0.56, my + ay * 0.56, mz + az * 0.56);
          dynPlateR.position.set(mx - ax * 0.56, my - ay * 0.56, mz - az * 0.56);
          dynPlateL.scale.setScalar(sc);
          dynPlateR.scale.setScalar(sc);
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
          dynDBL.visible = true;
          dynDBR.visible = true;
          dynDBL.position.set(pose.handL.x, pose.handL.y, pose.handL.z);
          dynDBR.position.set(pose.handR.x, pose.handR.y, pose.handR.z);
          break;
        case 'goblet_dumbbell':
          dynDBL.visible = true;
          dynDBL.position.set((pose.handL.x + pose.handR.x) / 2, (pose.handL.y + pose.handR.y) / 2, (pose.handL.z + pose.handR.z) / 2);
          break;
        case 'bench_one_dumbbell':
          dynDBR.visible = true;
          dynDBR.position.set(pose.handR.x, pose.handR.y, pose.handR.z);
          break;
        case 'cable_crossover_fly':
          alignCylinderBetween(dynCableA, v3(0.92, 1.24, -0.22), pose.handL, 0.009);
          alignCylinderBetween(dynCableB, v3(-0.92, 1.24, -0.22), pose.handR, 0.009);
          break;
        case 'lat_pulldown_rig':
          alignCylinderBetween(dynCableA, v3(0, 2.08, 0.06), v3((pose.handL.x + pose.handR.x) / 2, (pose.handL.y + pose.handR.y) / 2, (pose.handL.z + pose.handR.z) / 2), 0.009);
          alignCylinderBetween(dynLeverA, v3(pose.handL.x + 0.14, pose.handL.y, pose.handL.z), v3(pose.handR.x - 0.14, pose.handR.y, pose.handR.z), 0.018);
          break;
        case 'seated_cable_row':
          alignCylinderBetween(dynCableA, v3(0, 0.72, 0.90), v3((pose.handL.x + pose.handR.x) / 2, (pose.handL.y + pose.handR.y) / 2, (pose.handL.z + pose.handR.z) / 2), 0.009);
          break;
        case 'cable_side_tower':
          alignCylinderBetween(dynCableA, v3(0.86, 1.18, 0.18), v3((pose.handL.x + pose.handR.x) / 2, (pose.handL.y + pose.handR.y) / 2, (pose.handL.z + pose.handR.z) / 2), 0.009);
          break;
        case 'cable_high_rope':
        case 'cable_triceps_high':
          alignCylinderBetween(dynCableA, v3(0, 1.72, 0.86), pose.handL, 0.008);
          alignCylinderBetween(dynCableB, v3(0, 1.72, 0.86), pose.handR, 0.008);
          break;
        case 'cable_crunch_station':
          alignCylinderBetween(dynCableA, v3(0, 1.78, 0.78), pose.handL, 0.008);
          alignCylinderBetween(dynCableB, v3(0, 1.78, 0.78), pose.handR, 0.008);
          break;
        case 'cable_low_single':
          alignCylinderBetween(dynCableA, v3(-0.58, 0.32, 0.04), pose.handL, 0.009);
          break;
        case 'resistance_band':
          alignCylinderBetween(dynCableA, pose.handL, pose.handR, 0.012);
          break;
        case 'chest_press_machine':
          alignCylinderBetween(dynLeverA, v3(0.30, 1.38, -0.22), pose.handL, 0.022);
          alignCylinderBetween(dynLeverB, v3(-0.30, 1.38, -0.22), pose.handR, 0.022);
          break;
        case 'pec_deck_machine':
        case 'reverse_pec_deck_machine':
          alignCylinderBetween(dynLeverA, v3(0, 1.48, -0.24), pose.handL, 0.018);
          alignCylinderBetween(dynLeverB, v3(0, 1.48, -0.24), pose.handR, 0.018);
          break;
        case 'chest_supported_row_machine':
          alignCylinderBetween(dynLeverA, v3(0.24, 0.68, 0.62), pose.handL, 0.022);
          alignCylinderBetween(dynLeverB, v3(-0.24, 0.68, 0.62), pose.handR, 0.022);
          break;
        case 'preacher_curl_machine':
        case 'shoulder_press_machine':
          alignCylinderBetween(dynLeverA, v3(pose.handL.x + 0.08, pose.handL.y, pose.handL.z), v3(pose.handR.x - 0.08, pose.handR.y, pose.handR.z), 0.018);
          break;
        case 'assisted_pullup_rig':
          dynPad.visible = true;
          dynPad.position.set(0, pose.kneeL.y - 0.04, 0.04);
          break;
        case 'leg_press_45_machine':
          dynSled.visible = true;
          dynSled.position.set((pose.ankleL.x + pose.ankleR.x) / 2, (pose.ankleL.y + pose.ankleR.y) / 2 + 0.10, (pose.ankleL.z + pose.ankleR.z) / 2 + 0.10);
          break;
        case 'leg_extension_machine':
        case 'leg_curl_machine':
          alignCylinderBetween(dynLeverA, pose.kneeL, pose.ankleL, 0.018);
          alignCylinderBetween(dynRoller, v3(pose.ankleL.x + 0.08, pose.ankleL.y, pose.ankleL.z), v3(pose.ankleR.x - 0.08, pose.ankleR.y, pose.ankleR.z), 0.042);
          break;
        case 'calf_raise_machine':
          dynPad.visible = true;
          dynPad.position.set(0, pose.shoulderL.y + 0.04, 0.02);
          break;
        case 'elliptical':
          alignCylinderBetween(dynLeverA, v3(0.24, 0.22, 0.42), pose.handL, 0.022);
          alignCylinderBetween(dynLeverB, v3(-0.24, 0.22, 0.42), pose.handR, 0.022);
          break;
      }

      renderer.render(scene, camera);

      if (now - lastTelemetry > 95) {
        lastTelemetry = now;
        const angles = computeJointAngles3D(pose);
        pr.onTelemetry(sample, angles, Math.round(sample.phase * 100));
      }

      raf = requestAnimationFrame(loop);
    };

    raf = requestAnimationFrame(loop);

    return () => {
      cancelAnimationFrame(raf);
      ro.disconnect();
      renderer.domElement.removeEventListener('pointerdown', onDown);
      renderer.domElement.removeEventListener('pointermove', onMove);
      renderer.domElement.removeEventListener('pointerup', onUp);
      renderer.domElement.removeEventListener('pointercancel', onUp);
      renderer.domElement.removeEventListener('wheel', onWheel);
      disposables.g.forEach((g) => g.dispose());
      disposables.m.forEach((m) => m.dispose());
      renderer.dispose();
    };
  }, [exercise.id, cfg, timeline, trajectory]);

  return <div ref={containerRef} className="h-full w-full" />;
};
