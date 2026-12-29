import type { Exercise, MuscleId } from '@/types/models';

export interface Vec3 {
  x: number;
  y: number;
  z: number;
}

export interface Camera3D {
  yaw: number;      // radians around +Y axis (0 = front/+Z, PI/2 = side/+X)
  pitch: number;    // radians above horizon
  distance: number; // meters from target
  target: Vec3;
}

export type TempoPhaseId =
  | 'eccentric'
  | 'bottom_pause'
  | 'concentric'
  | 'top_pause'
  | 'isometric'
  | 'cardio';

export interface TempoTimeline {
  eccentric: number;
  bottomPause: number;
  concentric: number;
  topPause: number;
  total: number;
  isIsometric: boolean;
  isCardio: boolean;
  displayTempo: string;
}

export interface TempoSample {
  /** Normalized repetition progress: 0 = bottom/start, 1 = top/peak contraction */
  phase: number;
  phaseId: TempoPhaseId;
  labelTR: string;
  cueTR: string;
  accentHex: string;
  cycleProgress: number; // 0..1 within full tempo cycle
}

export interface Pose3D {
  pelvis: Vec3;
  waist: Vec3;
  chest: Vec3;
  neck: Vec3;
  head: Vec3;
  shoulderL: Vec3;
  shoulderR: Vec3;
  elbowL: Vec3;
  elbowR: Vec3;
  wristL: Vec3;
  wristR: Vec3;
  handL: Vec3;
  handR: Vec3;
  hipL: Vec3;
  hipR: Vec3;
  kneeL: Vec3;
  kneeR: Vec3;
  ankleL: Vec3;
  ankleR: Vec3;
  footL: Vec3;
  footR: Vec3;
}

export type Exercise3DPattern =
  | 'barbell_bench_press'
  | 'dumbbell_bench_press'
  | 'dumbbell_floor_press'
  | 'incline_dumbbell_press'
  | 'smith_incline_press'
  | 'chest_press_machine'
  | 'pec_deck_fly'
  | 'cable_chest_fly'
  | 'parallel_bar_dips'
  | 'lat_pulldown'
  | 'pull_up'
  | 'assisted_pullup'
  | 'seated_cable_row'
  | 'chest_supported_row'
  | 'barbell_row'
  | 'one_arm_dumbbell_row'
  | 'cable_pallof_press'
  | 'cable_face_pull'
  | 'reverse_pec_deck'
  | 'band_pull_apart'
  | 'shoulder_press_machine'
  | 'seated_dumbbell_shoulder_press'
  | 'barbell_overhead_press'
  | 'dumbbell_lateral_raise'
  | 'cable_lateral_raise'
  | 'ez_bar_curl'
  | 'preacher_curl'
  | 'hammer_curl'
  | 'incline_dumbbell_curl'
  | 'triceps_pushdown'
  | 'triceps_overhead_extension'
  | 'barbell_back_squat'
  | 'hack_squat'
  | 'goblet_squat'
  | 'bulgarian_split_squat'
  | 'smith_squat'
  | 'leg_press_45'
  | 'recumbent_bike'
  | 'leg_extension'
  | 'seated_leg_curl'
  | 'romanian_deadlift'
  | 'back_extension_45'
  | 'hip_thrust'
  | 'standing_calf_raise'
  | 'incline_treadmill_walk'
  | 'elliptical_cardio'
  | 'farmer_carry'
  | 'cable_crunch'
  | 'decline_crunch'
  | 'hanging_leg_raise'
  | 'dead_bug'
  | 'plank';

export type EquipmentPropType =
  | 'flat_bench_barbell'
  | 'flat_bench_dumbbells'
  | 'floor_mat_dumbbells'
  | 'incline_bench_dumbbells'
  | 'smith_incline_bench'
  | 'chest_press_machine'
  | 'pec_deck_machine'
  | 'cable_crossover_fly'
  | 'dip_station'
  | 'lat_pulldown_rig'
  | 'pullup_rig'
  | 'assisted_pullup_rig'
  | 'seated_cable_row'
  | 'chest_supported_row_machine'
  | 'barbell_floor'
  | 'bench_one_dumbbell'
  | 'cable_side_tower'
  | 'cable_high_rope'
  | 'reverse_pec_deck_machine'
  | 'resistance_band'
  | 'shoulder_press_machine'
  | 'upright_bench_dumbbells'
  | 'squat_rack_barbell'
  | 'dumbbells_standing'
  | 'cable_low_single'
  | 'ez_bar_standing'
  | 'preacher_curl_machine'
  | 'incline_curl_bench'
  | 'cable_triceps_high'
  | 'hack_squat_machine'
  | 'goblet_dumbbell'
  | 'bulgarian_bench'
  | 'smith_squat_rack'
  | 'leg_press_45_machine'
  | 'recumbent_bike'
  | 'leg_extension_machine'
  | 'leg_curl_machine'
  | 'hyperextension_45'
  | 'hip_thrust_bench'
  | 'calf_raise_machine'
  | 'treadmill'
  | 'elliptical'
  | 'farmer_dumbbells'
  | 'cable_crunch_station'
  | 'decline_ab_bench'
  | 'floor_mat';

export interface Resolved3DConfig {
  pattern: Exercise3DPattern;
  prop: EquipmentPropType;
  defaultCamera: Camera3D;
  isIsometric: boolean;
  isCardio: boolean;
}

export interface CylinderSegment3D {
  kind: 'segment';
  a: Vec3;
  b: Vec3;
  radius: number;
  color: string;
  highlightColor?: string;
  emissive?: number;
  isWire?: boolean;
  isEquipment?: boolean;
  group: 'body' | 'equipment' | 'cable' | 'muscle' | 'grid';
}

export interface SpherePrimitive3D {
  kind: 'sphere';
  center: Vec3;
  radius: number;
  color: string;
  emissive?: number;
  group: 'body' | 'equipment' | 'muscle';
}

export interface BoxPlate3D {
  kind: 'box';
  center: Vec3;
  size: Vec3; // width (x), height (y), depth (z)
  color: string;
  strokeColor?: string;
  rotX?: number; // radians around local X axis
  group: 'equipment' | 'muscle';
}

export type Primitive3D = CylinderSegment3D | SpherePrimitive3D | BoxPlate3D;

export interface Muscle3DPad {
  muscle: MuscleId;
  center: Vec3;
  radius: number;
  end?: Vec3; // if present, rendered as volumetric capsule pad
}

export interface ProjectedPoint {
  x: number;
  y: number;
  depth: number; // positive camera Z
  scale: number; // px per meter
  visible: boolean;
}

// ---------- Vector Helpers ----------

export const v3 = (x: number, y: number, z: number): Vec3 => ({ x, y, z });
export const add3 = (a: Vec3, b: Vec3): Vec3 => ({ x: a.x + b.x, y: a.y + b.y, z: a.z + b.z });
export const sub3 = (a: Vec3, b: Vec3): Vec3 => ({ x: a.x - b.x, y: a.y - b.y, z: a.z - b.z });
export const scale3 = (a: Vec3, s: number): Vec3 => ({ x: a.x * s, y: a.y * s, z: a.z * s });
export const lerp = (a: number, b: number, t: number): number => a + (b - a) * t;
export const lerp3 = (a: Vec3, b: Vec3, t: number): Vec3 => ({
  x: lerp(a.x, b.x, t),
  y: lerp(a.y, b.y, t),
  z: lerp(a.z, b.z, t),
});
export const clamp01 = (v: number): number => Math.max(0, Math.min(1, v));
export const easeInOut = (t: number): number => {
  const c = clamp01(t);
  return 0.5 - 0.5 * Math.cos(c * Math.PI);
};
export const len3 = (a: Vec3): number => Math.hypot(a.x, a.y, a.z);
export const norm3 = (a: Vec3): Vec3 => {
  const l = len3(a);
  return l > 1e-6 ? { x: a.x / l, y: a.y / l, z: a.z / l } : { x: 0, y: 1, z: 0 };
};
export const cross3 = (a: Vec3, b: Vec3): Vec3 => ({
  x: a.y * b.z - a.z * b.y,
  y: a.z * b.x - a.x * b.z,
  z: a.x * b.y - a.y * b.x,
});
export const dot3 = (a: Vec3, b: Vec3): number => a.x * b.x + a.y * b.y + a.z * b.z;
export const rotXAround = (pt: Vec3, origin: Vec3, angleRad: number): Vec3 => {
  const dy = pt.y - origin.y;
  const dz = pt.z - origin.z;
  const c = Math.cos(angleRad);
  const s = Math.sin(angleRad);
  return {
    x: pt.x,
    y: origin.y + dy * c - dz * s,
    z: origin.z + dy * s + dz * c,
  };
};

// ---------- 2-Bone Analytic IK ----------

function solveTwoBoneIK(root: Vec3, target: Vec3, len1: number, len2: number, poleHint: Vec3): Vec3 {
  const toTarget = sub3(target, root);
  const maxReach = len1 + len2 - 0.004;
  const minReach = Math.abs(len1 - len2) + 0.004;
  const rawDist = len3(toTarget);
  const dist = Math.max(minReach, Math.min(maxReach, rawDist));
  const dir = norm3(toTarget);

  const cosAngle = Math.max(-1, Math.min(1, (len1 * len1 + dist * dist - len2 * len2) / (2 * len1 * dist)));
  const along = len1 * cosAngle;
  const perpLen = Math.sqrt(Math.max(0, len1 * len1 - along * along));

  // Project pole vector onto plane perpendicular to dir
  const rawPole = sub3(poleHint, root);
  const proj = scale3(dir, dot3(rawPole, dir));
  const perp = sub3(rawPole, proj);
  const perpDir = len3(perp) > 1e-4 ? norm3(perp) : norm3(cross3(dir, v3(0, 1, 0)));

  return add3(add3(root, scale3(dir, along)), scale3(perpDir, perpLen));
}

// ---------- Tempo Parsing ----------

export function parseTempoTimeline(tempo: string, isIsometric = false, isCardio = false): TempoTimeline {
  const clean = (tempo || '').trim();
  const lower = clean.toLocaleLowerCase('tr-TR');
  if (isIsometric || lower.includes('izometrik') || lower.includes('sn')) {
    return {
      eccentric: 0,
      bottomPause: 0,
      concentric: 0,
      topPause: 4.0,
      total: 4.0,
      isIsometric: true,
      isCardio: false,
      displayTempo: clean || 'İzometrik',
    };
  }
  if (isCardio || lower.includes('sürekli') || lower.includes('interval')) {
    return {
      eccentric: 0.9,
      bottomPause: 0,
      concentric: 0.9,
      topPause: 0,
      total: 1.8,
      isIsometric: false,
      isCardio: true,
      displayTempo: clean || 'Sürekli Tempo',
    };
  }

  const m = clean.match(/(\d+(?:\.\d+)?)\s*-\s*(\d+(?:\.\d+)?)\s*-\s*(\d+(?:\.\d+)?)\s*-\s*(\d+(?:\.\d+)?)/);
  if (m) {
    const ecc = Math.max(0.5, Number(m[1]));
    const bot = Math.max(0, Number(m[2]));
    const con = Math.max(0.5, Number(m[3]));
    const top = Math.max(0, Number(m[4]));
    const total = Math.max(1.5, ecc + bot + con + top);
    return {
      eccentric: ecc,
      bottomPause: bot,
      concentric: con,
      topPause: top,
      total,
      isIsometric: false,
      isCardio: false,
      displayTempo: clean,
    };
  }

  return {
    eccentric: 2.5,
    bottomPause: 0.5,
    concentric: 1.2,
    topPause: 0.4,
    total: 4.6,
    isIsometric: false,
    isCardio: false,
    displayTempo: clean || '3-0-1-1',
  };
}

export function sampleTempoAtTime(elapsedSec: number, speed: number, timeline: TempoTimeline): TempoSample {
  if (timeline.isIsometric) {
    const cycle = ((elapsedSec * speed) % timeline.total + timeline.total) % timeline.total;
    const pulse = 0.5 + 0.5 * Math.sin((cycle / timeline.total) * Math.PI * 2);
    return {
      phase: 0.65 + pulse * 0.25,
      phaseId: 'isometric',
      labelTR: 'İzometrik · Sabit Gerilim',
      cueTR: 'Core sıkılı, düzenli nefes al',
      accentHex: '#38bdf8',
      cycleProgress: cycle / timeline.total,
    };
  }
  if (timeline.isCardio) {
    const cycle = ((elapsedSec * speed) % timeline.total + timeline.total) % timeline.total;
    const u = cycle / timeline.total;
    return {
      phase: (Math.sin(u * Math.PI * 2 - Math.PI / 2) + 1) / 2,
      phaseId: 'cardio',
      labelTR: 'Ritmik Tempo · Sürekli Akış',
      cueTR: 'Omuzlar gevşek, burundan ritmik nefes',
      accentHex: '#2dd4bf',
      cycleProgress: u,
    };
  }

  const t = ((elapsedSec * speed) % timeline.total + timeline.total) % timeline.total;
  const { eccentric, bottomPause, concentric, topPause, total } = timeline;
  const eEnd = eccentric;
  const bEnd = eEnd + bottomPause;
  const cEnd = bEnd + concentric;

  if (t < eEnd) {
    const u = easeInOut(t / eccentric);
    return {
      phase: 1 - u,
      phaseId: 'eccentric',
      labelTR: 'Eksantrik · Kontrollü İndir',
      cueTR: 'Nefes al · Ağırlığı yavaşça kontrol et',
      accentHex: '#38bdf8',
      cycleProgress: t / total,
    };
  }
  if (t < bEnd) {
    return {
      phase: 0,
      phaseId: 'bottom_pause',
      labelTR: 'Alt Gerilim · Kısa Bekle',
      cueTR: 'Yaylanmadan gerilimi koru',
      accentHex: '#fbbf24',
      cycleProgress: t / total,
    };
  }
  if (t < cEnd) {
    const u = easeInOut((t - bEnd) / concentric);
    return {
      phase: u,
      phaseId: 'concentric',
      labelTR: 'Konsantrik · Güçlü İt / Çek',
      cueTR: 'Nefes ver · Hedef kası aktif et',
      accentHex: '#34d399',
      cycleProgress: t / total,
    };
  }
  return {
    phase: 1,
    phaseId: 'top_pause',
    labelTR: topPause > 0 ? 'Tepe Kasılma · Sıkıştır' : 'Konsantrik · Tepe',
    cueTR: '1 sn kontrollü sıkıştır, bırakma',
    accentHex: '#fb7185',
    cycleProgress: t / total,
  };
}

// ---------- 52-Exercise Resolver ----------

const CAM_SIDE: Camera3D = { yaw: 1.18, pitch: 0.24, distance: 3.3, target: v3(0, 0.9, 0) };
const CAM_BENCH: Camera3D = { yaw: 0.78, pitch: 0.34, distance: 3.1, target: v3(0, 0.72, 0.0) };
const CAM_FRONT_34: Camera3D = { yaw: 0.56, pitch: 0.24, distance: 3.25, target: v3(0, 0.98, 0) };
const CAM_TOP_34: Camera3D = { yaw: 0.45, pitch: 0.72, distance: 3.2, target: v3(0, 0.92, 0) };
const CAM_LOW_BENCH: Camera3D = { yaw: 1.02, pitch: 0.26, distance: 3.15, target: v3(0, 0.55, 0) };
const CAM_PULL: Camera3D = { yaw: 0.72, pitch: 0.22, distance: 3.6, target: v3(0, 1.08, 0) };

export const CAMERA_PRESETS: Record<'34' | 'side' | 'front' | 'top', { label: string; yaw: number; pitch: number }> = {
  '34': { label: '3/4', yaw: 0.62, pitch: 0.26 },
  side: { label: 'Yan', yaw: Math.PI / 2, pitch: 0.14 },
  front: { label: 'Ön', yaw: 0.0, pitch: 0.16 },
  top: { label: 'Üst', yaw: 0.35, pitch: 0.92 },
};

const BY_ID: Record<string, Resolved3DConfig> = {
  'barbell-bench-press': { pattern: 'barbell_bench_press', prop: 'flat_bench_barbell', defaultCamera: CAM_BENCH, isIsometric: false, isCardio: false },
  'flat-bench-dumbbell-press': { pattern: 'dumbbell_bench_press', prop: 'flat_bench_dumbbells', defaultCamera: CAM_BENCH, isIsometric: false, isCardio: false },
  'dumbbell-floor-press': { pattern: 'dumbbell_floor_press', prop: 'floor_mat_dumbbells', defaultCamera: CAM_LOW_BENCH, isIsometric: false, isCardio: false },
  'incline-dumbbell-press': { pattern: 'incline_dumbbell_press', prop: 'incline_bench_dumbbells', defaultCamera: CAM_BENCH, isIsometric: false, isCardio: false },
  'smith-incline-press': { pattern: 'smith_incline_press', prop: 'smith_incline_bench', defaultCamera: CAM_BENCH, isIsometric: false, isCardio: false },
  'chest-press-machine': { pattern: 'chest_press_machine', prop: 'chest_press_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'pec-deck-fly': { pattern: 'pec_deck_fly', prop: 'pec_deck_machine', defaultCamera: CAM_TOP_34, isIsometric: false, isCardio: false },
  'cable-chest-fly': { pattern: 'cable_chest_fly', prop: 'cable_crossover_fly', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'parallel-bar-dips': { pattern: 'parallel_bar_dips', prop: 'dip_station', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },

  'lat-pulldown': { pattern: 'lat_pulldown', prop: 'lat_pulldown_rig', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'pull-up': { pattern: 'pull_up', prop: 'pullup_rig', defaultCamera: CAM_PULL, isIsometric: false, isCardio: false },
  'assisted-pullup-machine': { pattern: 'assisted_pullup', prop: 'assisted_pullup_rig', defaultCamera: CAM_PULL, isIsometric: false, isCardio: false },
  'seated-cable-row': { pattern: 'seated_cable_row', prop: 'seated_cable_row', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'chest-supported-row-machine': { pattern: 'chest_supported_row', prop: 'chest_supported_row_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'barbell-bent-over-row': { pattern: 'barbell_row', prop: 'barbell_floor', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'one-arm-dumbbell-row': { pattern: 'one_arm_dumbbell_row', prop: 'bench_one_dumbbell', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'cable-pallof-press': { pattern: 'cable_pallof_press', prop: 'cable_side_tower', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'cable-face-pull': { pattern: 'cable_face_pull', prop: 'cable_high_rope', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'reverse-pec-deck': { pattern: 'reverse_pec_deck', prop: 'reverse_pec_deck_machine', defaultCamera: CAM_TOP_34, isIsometric: false, isCardio: false },
  'band-pull-apart': { pattern: 'band_pull_apart', prop: 'resistance_band', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },

  'shoulder-press-machine': { pattern: 'shoulder_press_machine', prop: 'shoulder_press_machine', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'seated-dumbbell-shoulder-press': { pattern: 'seated_dumbbell_shoulder_press', prop: 'upright_bench_dumbbells', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'barbell-overhead-press': { pattern: 'barbell_overhead_press', prop: 'squat_rack_barbell', defaultCamera: CAM_PULL, isIsometric: false, isCardio: false },
  'dumbbell-lateral-raise': { pattern: 'dumbbell_lateral_raise', prop: 'dumbbells_standing', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'cable-lateral-raise': { pattern: 'cable_lateral_raise', prop: 'cable_low_single', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },

  'ez-bar-curl': { pattern: 'ez_bar_curl', prop: 'ez_bar_standing', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'preacher-curl-machine': { pattern: 'preacher_curl', prop: 'preacher_curl_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'dumbbell-hammer-curl': { pattern: 'hammer_curl', prop: 'dumbbells_standing', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'incline-dumbbell-curl': { pattern: 'incline_dumbbell_curl', prop: 'incline_curl_bench', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'triceps-rope-pushdown': { pattern: 'triceps_pushdown', prop: 'cable_triceps_high', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'triceps-overhead-extension': { pattern: 'triceps_overhead_extension', prop: 'cable_triceps_high', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },

  'barbell-back-squat': { pattern: 'barbell_back_squat', prop: 'squat_rack_barbell', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'hack-squat': { pattern: 'hack_squat', prop: 'hack_squat_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'goblet-squat': { pattern: 'goblet_squat', prop: 'goblet_dumbbell', defaultCamera: CAM_FRONT_34, isIsometric: false, isCardio: false },
  'dumbbell-bulgarian-split-squat': { pattern: 'bulgarian_split_squat', prop: 'bulgarian_bench', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'smith-machine-squat': { pattern: 'smith_squat', prop: 'smith_squat_rack', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'leg-press-45': { pattern: 'leg_press_45', prop: 'leg_press_45_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'interval-bike-elliptical': { pattern: 'recumbent_bike', prop: 'recumbent_bike', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: true },
  'leg-extension': { pattern: 'leg_extension', prop: 'leg_extension_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'seated-leg-curl': { pattern: 'seated_leg_curl', prop: 'leg_curl_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'romanian-deadlift': { pattern: 'romanian_deadlift', prop: 'barbell_floor', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'back-extension-45': { pattern: 'back_extension_45', prop: 'hyperextension_45', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'hip-thrust': { pattern: 'hip_thrust', prop: 'hip_thrust_bench', defaultCamera: CAM_LOW_BENCH, isIsometric: false, isCardio: false },
  'standing-calf-raise': { pattern: 'standing_calf_raise', prop: 'calf_raise_machine', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'incline-treadmill-walk': { pattern: 'incline_treadmill_walk', prop: 'treadmill', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: true },
  'elliptical-zone2-cardio': { pattern: 'elliptical_cardio', prop: 'elliptical', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: true },
  'dumbbell-wrist-farmer-carry': { pattern: 'farmer_carry', prop: 'farmer_dumbbells', defaultCamera: CAM_FRONT_34, isIsometric: true, isCardio: false },

  'cable-crunch': { pattern: 'cable_crunch', prop: 'cable_crunch_station', defaultCamera: CAM_SIDE, isIsometric: false, isCardio: false },
  'decline-weighted-crunch': { pattern: 'decline_crunch', prop: 'decline_ab_bench', defaultCamera: CAM_LOW_BENCH, isIsometric: false, isCardio: false },
  'hanging-leg-raise': { pattern: 'hanging_leg_raise', prop: 'pullup_rig', defaultCamera: CAM_PULL, isIsometric: false, isCardio: false },
  'dead-bug': { pattern: 'dead_bug', prop: 'floor_mat', defaultCamera: CAM_LOW_BENCH, isIsometric: false, isCardio: false },
  'plank': { pattern: 'plank', prop: 'floor_mat', defaultCamera: CAM_LOW_BENCH, isIsometric: true, isCardio: false },
};

const BY_ANIMATION_FALLBACK: Record<string, Resolved3DConfig> = {
  bench_press: BY_ID['barbell-bench-press'],
  incline_press: BY_ID['incline-dumbbell-press'],
  chest_press_machine: BY_ID['chest-press-machine'],
  pec_deck: BY_ID['pec-deck-fly'],
  dips: BY_ID['parallel-bar-dips'],
  lat_pulldown: BY_ID['lat-pulldown'],
  pullup: BY_ID['pull-up'],
  cable_row: BY_ID['seated-cable-row'],
  row_machine: BY_ID['chest-supported-row-machine'],
  barbell_row: BY_ID['barbell-bent-over-row'],
  squat: BY_ID['barbell-back-squat'],
  leg_press: BY_ID['leg-press-45'],
  leg_extension: BY_ID['leg-extension'],
  leg_curl: BY_ID['seated-leg-curl'],
  rdl: BY_ID['romanian-deadlift'],
  hip_thrust: BY_ID['hip-thrust'],
  calf_raise: BY_ID['standing-calf-raise'],
  shoulder_press: BY_ID['seated-dumbbell-shoulder-press'],
  lateral_raise: BY_ID['dumbbell-lateral-raise'],
  face_pull: BY_ID['cable-face-pull'],
  bicep_curl: BY_ID['ez-bar-curl'],
  triceps_pushdown: BY_ID['triceps-rope-pushdown'],
  cable_crunch: BY_ID['cable-crunch'],
  leg_raise: BY_ID['hanging-leg-raise'],
  plank: BY_ID['plank'],
};

export function resolve3DPattern(
  exercise: Pick<Exercise, 'id' | 'equipmentId' | 'animationType'>
): Resolved3DConfig {
  return (
    BY_ID[exercise.id] ||
    BY_ANIMATION_FALLBACK[exercise.animationType] ||
    BY_ID['barbell-back-squat']
  );
}

// ---------- Pose Builder Helper ----------

function buildStandingBase(): Pose3D {
  return {
    pelvis: v3(0, 0.94, 0),
    waist: v3(0, 1.12, 0),
    chest: v3(0, 1.36, 0),
    neck: v3(0, 1.52, 0),
    head: v3(0, 1.66, 0.01),
    shoulderL: v3(0.20, 1.41, 0),
    shoulderR: v3(-0.20, 1.41, 0),
    elbowL: v3(0.24, 1.11, 0.02),
    elbowR: v3(-0.24, 1.11, 0.02),
    wristL: v3(0.24, 0.84, 0.06),
    wristR: v3(-0.24, 0.84, 0.06),
    handL: v3(0.24, 0.78, 0.07),
    handR: v3(-0.24, 0.78, 0.07),
    hipL: v3(0.11, 0.92, 0),
    hipR: v3(-0.11, 0.92, 0),
    kneeL: v3(0.12, 0.50, 0.02),
    kneeR: v3(-0.12, 0.50, 0.02),
    ankleL: v3(0.12, 0.08, 0),
    ankleR: v3(-0.12, 0.08, 0),
    footL: v3(0.12, 0.04, 0.14),
    footR: v3(-0.12, 0.04, 0.14),
  };
}

function makePoseWithIK(
  torso: Pick<Pose3D, 'pelvis' | 'waist' | 'chest' | 'neck' | 'head' | 'shoulderL' | 'shoulderR' | 'hipL' | 'hipR'>,
  handL: Vec3,
  handR: Vec3,
  elbowPoleL: Vec3,
  elbowPoleR: Vec3,
  ankleL: Vec3,
  ankleR: Vec3,
  kneePoleL: Vec3,
  kneePoleR: Vec3,
  footOffsetL = v3(0, -0.04, 0.14),
  footOffsetR = v3(0, -0.04, 0.14),
): Pose3D {
  const elbowL = solveTwoBoneIK(torso.shoulderL, handL, 0.29, 0.27, elbowPoleL);
  const elbowR = solveTwoBoneIK(torso.shoulderR, handR, 0.29, 0.27, elbowPoleR);
  const wristL = lerp3(elbowL, handL, 0.85);
  const wristR = lerp3(elbowR, handR, 0.85);
  const kneeL = solveTwoBoneIK(torso.hipL, ankleL, 0.43, 0.42, kneePoleL);
  const kneeR = solveTwoBoneIK(torso.hipR, ankleR, 0.43, 0.42, kneePoleR);
  return {
    ...torso,
    elbowL,
    elbowR,
    wristL,
    wristR,
    handL,
    handR,
    kneeL,
    kneeR,
    ankleL,
    ankleR,
    footL: add3(ankleL, footOffsetL),
    footR: add3(ankleR, footOffsetR),
  };
}

const BACK_CLEARANCE = 0.135;
const SEAT_CLEARANCE = 0.125;

function seatedTorso(seatTopY = 0.48, backZ = -0.04, leanRad = 0): Pick<Pose3D, 'pelvis' | 'waist' | 'chest' | 'neck' | 'head' | 'shoulderL' | 'shoulderR' | 'hipL' | 'hipR'> {
  const pelvisY = seatTopY + SEAT_CLEARANCE;
  const pelvis = v3(0, pelvisY, backZ);
  const waist = rotXAround(v3(0, pelvisY + 0.18, backZ), pelvis, leanRad);
  const chest = rotXAround(v3(0, pelvisY + 0.42, backZ), pelvis, leanRad);
  const neck = rotXAround(v3(0, pelvisY + 0.56, backZ), pelvis, leanRad);
  const head = rotXAround(v3(0, pelvisY + 0.70, backZ + 0.01), pelvis, leanRad);
  return {
    pelvis,
    waist,
    chest,
    neck,
    head,
    shoulderL: add3(chest, v3(0.19, 0.03, 0)),
    shoulderR: add3(chest, v3(-0.19, 0.03, 0)),
    hipL: v3(0.10, pelvisY, backZ + 0.03),
    hipR: v3(-0.10, pelvisY, backZ + 0.03),
  };
}

function lyingBenchTorso(benchTopY = 0.48, inclineDeg = 0, pivotZ = 0.08): Pick<Pose3D, 'pelvis' | 'waist' | 'chest' | 'neck' | 'head' | 'shoulderL' | 'shoulderR' | 'hipL' | 'hipR'> {
  // Exact contact geometry: spine runs along backrest at +BACK_CLEARANCE along outward normal
  const rad = (inclineDeg * Math.PI) / 180;
  const spineDir = v3(0, Math.sin(rad), -Math.cos(rad));
  const normal = v3(0, Math.cos(rad), Math.sin(rad));
  const pivot = v3(0, benchTopY, pivotZ);

  const at = (along: number, off = BACK_CLEARANCE) => add3(add3(pivot, scale3(normal, off)), scale3(spineDir, along));
  const pelvis = at(0.06);
  const waist = at(0.24);
  const chest = at(0.46);
  const neck = at(0.60);
  const head = at(0.73, BACK_CLEARANCE + 0.01);
  return {
    pelvis,
    waist,
    chest,
    neck,
    head,
    shoulderL: add3(chest, v3(0.19, 0, 0)),
    shoulderR: add3(chest, v3(-0.19, 0, 0)),
    hipL: add3(pelvis, v3(0.10, 0, 0)),
    hipR: add3(pelvis, v3(-0.10, 0, 0)),
  };
}

function standingHingeTorso(pelvisY: number, pelvisZ: number, forwardLeanRad: number): Pick<Pose3D, 'pelvis' | 'waist' | 'chest' | 'neck' | 'head' | 'shoulderL' | 'shoulderR' | 'hipL' | 'hipR'> {
  const pelvis = v3(0, pelvisY, pelvisZ);
  const waist = rotXAround(v3(0, pelvisY + 0.18, pelvisZ), pelvis, forwardLeanRad);
  const chest = rotXAround(v3(0, pelvisY + 0.42, pelvisZ), pelvis, forwardLeanRad);
  const neck = rotXAround(v3(0, pelvisY + 0.57, pelvisZ), pelvis, forwardLeanRad);
  const head = rotXAround(v3(0, pelvisY + 0.70, pelvisZ + 0.01), pelvis, forwardLeanRad);
  return {
    pelvis,
    waist,
    chest,
    neck,
    head,
    shoulderL: add3(chest, v3(0.20, 0.03, 0)),
    shoulderR: add3(chest, v3(-0.20, 0.03, 0)),
    hipL: v3(0.11, pelvisY - 0.02, pelvisZ),
    hipR: v3(-0.11, pelvisY - 0.02, pelvisZ),
  };
}

// ---------- Pose Sampler for All 52 Patterns ----------

export function sampleExercisePose3D(
  pattern: Exercise3DPattern,
  rawP: number
): { pose: Pose3D; contraction: number; trackPoint: Vec3 } {
  const p = clamp01(rawP);

  switch (pattern) {
    case 'barbell_bench_press':
    case 'dumbbell_bench_press':
    case 'dumbbell_floor_press': {
      const isFloor = pattern === 'dumbbell_floor_press';
      const isDB = pattern !== 'barbell_bench_press';
      const benchTopY = isFloor ? 0.025 : 0.48;
      const t = lyingBenchTorso(benchTopY, 0, isFloor ? 0.10 : 0.12);
      const lift = p * 0.36;
      const spread = isDB ? lerp(0.32, 0.19, p) : 0.34;
      const handL = v3(spread, t.chest.y + 0.18 + lift, t.chest.z + 0.02);
      const handR = v3(-spread, t.chest.y + 0.18 + lift, t.chest.z + 0.02);
      const ankleL = isFloor ? v3(0.18, 0.08, 0.68) : v3(0.20, 0.08, 0.56);
      const ankleR = isFloor ? v3(-0.18, 0.08, 0.68) : v3(-0.20, 0.08, 0.56);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.45, Math.max(benchTopY + 0.06, t.chest.y - 0.03), t.chest.z + 0.14),
        v3(-0.45, Math.max(benchTopY + 0.06, t.chest.y - 0.03), t.chest.z + 0.14),
        ankleL,
        ankleR,
        v3(0.22, isFloor ? 0.46 : 0.56, 0.46),
        v3(-0.22, isFloor ? 0.46 : 0.56, 0.46),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'incline_dumbbell_press':
    case 'smith_incline_press': {
      const isSmith = pattern === 'smith_incline_press';
      const t = lyingBenchTorso(0.48, 32, 0.08);
      const lift = p * 0.36;
      const spread = isSmith ? 0.32 : lerp(0.30, 0.16, p);
      const handL = v3(spread, t.shoulderL.y + 0.16 + lift, t.shoulderL.z + 0.12 - p * 0.03);
      const handR = v3(-spread, t.shoulderR.y + 0.16 + lift, t.shoulderR.z + 0.12 - p * 0.03);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.46, t.shoulderL.y - 0.08, t.shoulderL.z + 0.16),
        v3(-0.46, t.shoulderR.y - 0.08, t.shoulderR.z + 0.16),
        v3(0.20, 0.08, 0.56),
        v3(-0.20, 0.08, 0.56),
        v3(0.22, 0.54, 0.46),
        v3(-0.22, 0.54, 0.46),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'chest_press_machine': {
      const t = seatedTorso(0.50, -0.06, -0.08);
      const push = p * 0.38;
      const handL = v3(lerp(0.30, 0.22, p), t.shoulderL.y - 0.04, t.shoulderL.z + 0.18 + push);
      const handR = v3(lerp(-0.30, -0.22, p), t.shoulderR.y - 0.04, t.shoulderR.z + 0.18 + push);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.52, t.shoulderL.y - 0.10, t.shoulderL.z + 0.02),
        v3(-0.52, t.shoulderR.y - 0.10, t.shoulderR.z + 0.02),
        v3(0.16, 0.08, 0.42),
        v3(-0.16, 0.08, 0.42),
        v3(0.17, 0.52, 0.42),
        v3(-0.17, 0.52, 0.42),
      );
      return { pose, contraction: p, trackPoint: handL };
    }

    case 'pec_deck_fly':
    case 'cable_chest_fly': {
      const isCable = pattern === 'cable_chest_fly';
      const t = isCable ? standingHingeTorso(0.92, 0, 0.12) : seatedTorso(0.50, -0.06, 0);
      const angle = lerp(1.22, 0.18, p);
      const reach = 0.52;
      const handL = v3(Math.sin(angle) * reach, t.chest.y - 0.02, t.chest.z + Math.cos(angle) * reach);
      const handR = v3(-Math.sin(angle) * reach, t.chest.y - 0.02, t.chest.z + Math.cos(angle) * reach);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.50, t.chest.y - 0.04, t.chest.z + 0.12),
        v3(-0.50, t.chest.y - 0.04, t.chest.z + 0.12),
        isCable ? v3(0.16, 0.08, 0.24) : v3(0.16, 0.08, 0.42),
        isCable ? v3(-0.16, 0.08, -0.18) : v3(-0.16, 0.08, 0.42),
        v3(0.17, 0.50, 0.35),
        v3(-0.17, 0.50, isCable ? -0.10 : 0.35),
      );
      return { pose, contraction: p, trackPoint: handL };
    }

    case 'parallel_bar_dips': {
      const drop = (1 - p) * 0.24;
      const t = standingHingeTorso(0.96 - drop, 0, 0.22);
      const handL = v3(0.28, 1.18, 0.02);
      const handR = v3(-0.28, 1.18, 0.02);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.36, 1.38 - drop * 0.4, -0.26),
        v3(-0.36, 1.38 - drop * 0.4, -0.26),
        v3(0.10, 0.42 - drop, -0.26),
        v3(-0.10, 0.42 - drop, -0.26),
        v3(0.11, 0.54 - drop, 0.14),
        v3(-0.11, 0.54 - drop, 0.14),
      );
      return { pose, contraction: p, trackPoint: t.chest };
    }

    case 'lat_pulldown': {
      const t = seatedTorso(0.50, 0, -0.12);
      const barY = lerp(1.66, 1.05, p);
      const handL = v3(lerp(0.42, 0.32, p), barY, 0.06);
      const handR = v3(lerp(-0.42, -0.32, p), barY, 0.06);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.44, lerp(1.36, 0.94, p), -0.05),
        v3(-0.44, lerp(1.36, 0.94, p), -0.05),
        v3(0.16, 0.08, 0.40),
        v3(-0.16, 0.08, 0.40),
        v3(0.16, 0.56, 0.40),
        v3(-0.16, 0.56, 0.40),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'pull_up':
    case 'assisted_pullup': {
      const bodyLift = p * 0.40;
      const t = standingHingeTorso(0.96 + bodyLift, 0, -0.08);
      const handL = v3(0.34, 2.02, 0.0);
      const handR = v3(-0.34, 2.02, 0.0);
      const isAssisted = pattern === 'assisted_pullup';
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.44, 1.66 + bodyLift * 0.5, 0.08),
        v3(-0.44, 1.66 + bodyLift * 0.5, 0.08),
        isAssisted ? v3(0.11, 0.50 + bodyLift, -0.30) : v3(0.10, 0.28 + bodyLift, -0.18),
        isAssisted ? v3(-0.11, 0.50 + bodyLift, -0.30) : v3(-0.10, 0.28 + bodyLift, -0.18),
        v3(0.11, 0.52 + bodyLift, 0.08),
        v3(-0.11, 0.52 + bodyLift, 0.08),
      );
      return { pose, contraction: p, trackPoint: t.chest };
    }

    case 'seated_cable_row':
    case 'chest_supported_row': {
      const isSupported = pattern === 'chest_supported_row';
      const lean = isSupported ? 0.16 : lerp(0.18, -0.05, p);
      const t = seatedTorso(0.50, -0.10, lean);
      const handZ = lerp(0.56, 0.14, p);
      const handL = v3(isSupported ? 0.24 : 0.10, t.waist.y + 0.14, handZ);
      const handR = v3(isSupported ? -0.24 : -0.10, t.waist.y + 0.14, handZ);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.32, t.waist.y + 0.12, -0.22),
        v3(-0.32, t.waist.y + 0.12, -0.22),
        v3(0.14, 0.20, 0.62),
        v3(-0.14, 0.20, 0.62),
        v3(0.15, 0.48, 0.34),
        v3(-0.15, 0.48, 0.34),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'barbell_row': {
      const t = standingHingeTorso(0.86, -0.06, 0.85);
      const pull = p * 0.36;
      const handL = v3(0.28, 0.56 + pull, 0.36 - p * 0.14);
      const handR = v3(-0.28, 0.56 + pull, 0.36 - p * 0.14);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.34, 1.18, -0.04),
        v3(-0.34, 1.18, -0.04),
        v3(0.16, 0.08, 0.04),
        v3(-0.16, 0.08, 0.04),
        v3(0.17, 0.46, 0.18),
        v3(-0.17, 0.46, 0.18),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'one_arm_dumbbell_row': {
      const t = standingHingeTorso(0.86, -0.02, 1.12);
      const pull = p * 0.36;
      const handL = v3(0.16, 0.52, 0.42); // braced on bench
      const handR = v3(-0.24, 0.48 + pull, 0.28 - p * 0.12); // rowing arm
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.22, 0.82, 0.40),
        v3(-0.34, 1.12, -0.02),
        v3(0.14, 0.08, 0.10),
        v3(-0.18, 0.08, -0.18),
        v3(0.14, 0.48, 0.22),
        v3(-0.18, 0.44, -0.06),
      );
      return { pose, contraction: p, trackPoint: handR };
    }

    case 'cable_pallof_press': {
      const t = standingHingeTorso(0.90, 0, 0.06);
      const push = p * 0.38;
      const handL = v3(0.05, t.chest.y - 0.12, 0.16 + push);
      const handR = v3(-0.05, t.chest.y - 0.12, 0.16 + push);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.28, t.chest.y - 0.18, 0.10),
        v3(-0.28, t.chest.y - 0.18, 0.10),
        v3(0.18, 0.08, 0.0),
        v3(-0.18, 0.08, 0.0),
        v3(0.20, 0.48, 0.14),
        v3(-0.20, 0.48, 0.14),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'cable_face_pull': {
      const t = standingHingeTorso(0.92, 0, -0.06);
      const pull = p * 0.40;
      const handL = v3(lerp(0.10, 0.26, p), 1.50, 0.52 - pull);
      const handR = v3(lerp(-0.10, -0.26, p), 1.50, 0.52 - pull);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.46, 1.44, 0.08 - p * 0.18),
        v3(-0.46, 1.44, 0.08 - p * 0.18),
        v3(0.16, 0.08, 0.22),
        v3(-0.16, 0.08, -0.18),
        v3(0.18, 0.50, 0.24),
        v3(-0.18, 0.50, -0.08),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'reverse_pec_deck':
    case 'band_pull_apart': {
      const isBand = pattern === 'band_pull_apart';
      const t = isBand ? standingHingeTorso(0.94, 0, 0) : seatedTorso(0.50, 0.04, 0.08);
      const angle = lerp(0.12, 1.38, p);
      const reach = 0.52;
      const handL = v3(Math.sin(angle) * reach, t.chest.y + 0.02, t.chest.z + Math.cos(angle) * reach);
      const handR = v3(-Math.sin(angle) * reach, t.chest.y + 0.02, t.chest.z + Math.cos(angle) * reach);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.42, t.chest.y + 0.0, t.chest.z + 0.14),
        v3(-0.42, t.chest.y + 0.0, t.chest.z + 0.14),
        v3(0.16, 0.08, isBand ? 0.0 : 0.36),
        v3(-0.16, 0.08, isBand ? 0.0 : 0.36),
        v3(0.18, 0.50, isBand ? 0.06 : 0.34),
        v3(-0.18, 0.50, isBand ? 0.06 : 0.34),
      );
      return { pose, contraction: p, trackPoint: handL };
    }

    case 'shoulder_press_machine':
    case 'seated_dumbbell_shoulder_press':
    case 'barbell_overhead_press': {
      const isStanding = pattern === 'barbell_overhead_press';
      const t = isStanding ? standingHingeTorso(0.94, 0, -0.03) : seatedTorso(0.50, -0.06, -0.05);
      const lift = p * 0.44;
      const handY = t.shoulderL.y + 0.08 + lift;
      const spread = pattern === 'seated_dumbbell_shoulder_press' ? lerp(0.32, 0.22, p) : 0.30;
      const handL = v3(spread, handY, t.shoulderL.z + 0.06 - p * 0.04);
      const handR = v3(-spread, handY, t.shoulderR.z + 0.06 - p * 0.04);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.42, t.shoulderL.y - 0.12 + lift * 0.35, t.shoulderL.z + 0.08),
        v3(-0.42, t.shoulderR.y - 0.12 + lift * 0.35, t.shoulderR.z + 0.08),
        isStanding ? v3(0.16, 0.08, 0.0) : v3(0.16, 0.08, 0.42),
        isStanding ? v3(-0.16, 0.08, 0.0) : v3(-0.16, 0.08, 0.42),
        v3(0.18, 0.50, isStanding ? 0.06 : 0.42),
        v3(-0.18, 0.50, isStanding ? 0.06 : 0.42),
      );
      return { pose, contraction: p, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'dumbbell_lateral_raise': {
      const t = standingHingeTorso(0.94, 0, 0.04);
      const ang = lerp(0.16, 1.50, p);
      const armLen = 0.52;
      const handL = v3(0.20 + Math.sin(ang) * armLen, t.shoulderL.y - Math.cos(ang) * armLen, t.shoulderL.z + 0.06);
      const handR = v3(-0.20 - Math.sin(ang) * armLen, t.shoulderR.y - Math.cos(ang) * armLen, t.shoulderR.z + 0.06);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.48, t.shoulderL.y - 0.18 + p * 0.16, -0.04),
        v3(-0.48, t.shoulderR.y - 0.18 + p * 0.16, -0.04),
        v3(0.14, 0.08, 0.0),
        v3(-0.14, 0.08, 0.0),
        v3(0.15, 0.50, 0.04),
        v3(-0.15, 0.50, 0.04),
      );
      return { pose, contraction: p, trackPoint: handL };
    }

    case 'cable_lateral_raise': {
      const t = standingHingeTorso(0.94, 0, 0.04);
      const ang = lerp(0.10, 1.48, p);
      const armLen = 0.52;
      const handL = v3(0.20 + Math.sin(ang) * armLen, t.shoulderL.y - Math.cos(ang) * armLen, t.shoulderL.z + 0.06);
      const handR = v3(-0.26, 0.90, 0.06); // resting hand
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.48, t.shoulderL.y - 0.18 + p * 0.16, -0.02),
        v3(-0.34, 1.12, 0.0),
        v3(0.15, 0.08, 0.0),
        v3(-0.15, 0.08, 0.0),
        v3(0.16, 0.50, 0.04),
        v3(-0.16, 0.50, 0.04),
      );
      return { pose, contraction: p, trackPoint: handL };
    }

    case 'ez_bar_curl':
    case 'hammer_curl': {
      const t = standingHingeTorso(0.94, 0, 0);
      const ang = lerp(-1.35, 1.12, p); // forearm angle from horizontal
      const radius = 0.27;
      const elbowL = v3(0.22, 1.12, 0.04);
      const elbowR = v3(-0.22, 1.12, 0.04);
      const handL = v3(0.22, elbowL.y + Math.sin(ang) * radius, elbowL.z + Math.cos(ang) * radius);
      const handR = v3(-0.22, elbowR.y + Math.sin(ang) * radius, elbowR.z + Math.cos(ang) * radius);
      return {
        pose: {
          ...t,
          elbowL,
          elbowR,
          wristL: lerp3(elbowL, handL, 0.86),
          wristR: lerp3(elbowR, handR, 0.86),
          handL,
          handR,
          kneeL: v3(0.12, 0.50, 0.02),
          kneeR: v3(-0.12, 0.50, 0.02),
          ankleL: v3(0.12, 0.08, 0),
          ankleR: v3(-0.12, 0.08, 0),
          footL: v3(0.12, 0.04, 0.14),
          footR: v3(-0.12, 0.04, 0.14),
        },
        contraction: p,
        trackPoint: lerp3(handL, handR, 0.5),
      };
    }

    case 'preacher_curl': {
      const t = seatedTorso(0.50, -0.06, 0.28);
      const elbowL = v3(0.20, 0.86, 0.30);
      const elbowR = v3(-0.20, 0.86, 0.30);
      const ang = lerp(-0.55, 1.32, p);
      const handL = v3(0.20, elbowL.y + Math.sin(ang) * 0.27, elbowL.z + Math.cos(ang) * 0.27);
      const handR = v3(-0.20, elbowR.y + Math.sin(ang) * 0.27, elbowR.z + Math.cos(ang) * 0.27);
      return {
        pose: {
          ...t,
          elbowL,
          elbowR,
          wristL: lerp3(elbowL, handL, 0.86),
          wristR: lerp3(elbowR, handR, 0.86),
          handL,
          handR,
          kneeL: v3(0.14, 0.50, 0.34),
          kneeR: v3(-0.14, 0.50, 0.34),
          ankleL: v3(0.14, 0.08, 0.34),
          ankleR: v3(-0.14, 0.08, 0.34),
          footL: v3(0.14, 0.04, 0.48),
          footR: v3(-0.14, 0.04, 0.48),
        },
        contraction: p,
        trackPoint: lerp3(handL, handR, 0.5),
      };
    }

    case 'incline_dumbbell_curl': {
      const t = lyingBenchTorso(0.48, 52, 0.08);
      const elbowL = v3(0.25, t.shoulderL.y - 0.25, t.shoulderL.z + 0.08);
      const elbowR = v3(-0.25, t.shoulderR.y - 0.25, t.shoulderR.z + 0.08);
      const ang = lerp(-1.35, 1.15, p);
      const handL = v3(0.25, elbowL.y + Math.sin(ang) * 0.27, elbowL.z + Math.cos(ang) * 0.27);
      const handR = v3(-0.25, elbowR.y + Math.sin(ang) * 0.27, elbowR.z + Math.cos(ang) * 0.27);
      return {
        pose: {
          ...t,
          elbowL,
          elbowR,
          wristL: lerp3(elbowL, handL, 0.86),
          wristR: lerp3(elbowR, handR, 0.86),
          handL,
          handR,
          kneeL: v3(0.18, 0.48, 0.44),
          kneeR: v3(-0.18, 0.48, 0.44),
          ankleL: v3(0.18, 0.08, 0.52),
          ankleR: v3(-0.18, 0.08, 0.52),
          footL: v3(0.18, 0.04, 0.66),
          footR: v3(-0.18, 0.04, 0.66),
        },
        contraction: p,
        trackPoint: handL,
      };
    }

    case 'triceps_pushdown': {
      const t = standingHingeTorso(0.94, 0, 0.14);
      const elbowL = v3(0.22, 1.14, 0.10);
      const elbowR = v3(-0.22, 1.14, 0.10);
      const ang = lerp(0.86, -1.24, p);
      const handL = v3(lerp(0.12, 0.22, p), elbowL.y + Math.sin(ang) * 0.27, elbowL.z + Math.cos(ang) * 0.27);
      const handR = v3(lerp(-0.12, -0.22, p), elbowR.y + Math.sin(ang) * 0.27, elbowR.z + Math.cos(ang) * 0.27);
      return {
        pose: {
          ...t,
          elbowL,
          elbowR,
          wristL: lerp3(elbowL, handL, 0.86),
          wristR: lerp3(elbowR, handR, 0.86),
          handL,
          handR,
          kneeL: v3(0.14, 0.50, 0.06),
          kneeR: v3(-0.14, 0.50, 0.06),
          ankleL: v3(0.14, 0.08, 0),
          ankleR: v3(-0.14, 0.08, 0),
          footL: v3(0.14, 0.04, 0.14),
          footR: v3(-0.14, 0.04, 0.14),
        },
        contraction: p,
        trackPoint: lerp3(handL, handR, 0.5),
      };
    }

    case 'triceps_overhead_extension': {
      const t = standingHingeTorso(0.94, 0, 0.22);
      const elbowL = v3(0.14, 1.62, 0.18);
      const elbowR = v3(-0.14, 1.62, 0.18);
      const ang = lerp(-2.2, 0.15, p);
      const handL = v3(0.10, elbowL.y + Math.sin(ang) * 0.26, elbowL.z + Math.cos(ang) * 0.26);
      const handR = v3(-0.10, elbowR.y + Math.sin(ang) * 0.26, elbowR.z + Math.cos(ang) * 0.26);
      return {
        pose: {
          ...t,
          elbowL,
          elbowR,
          wristL: lerp3(elbowL, handL, 0.86),
          wristR: lerp3(elbowR, handR, 0.86),
          handL,
          handR,
          kneeL: v3(0.14, 0.50, 0.18),
          kneeR: v3(-0.14, 0.50, -0.10),
          ankleL: v3(0.14, 0.08, 0.22),
          ankleR: v3(-0.14, 0.08, -0.22),
          footL: v3(0.14, 0.04, 0.36),
          footR: v3(-0.14, 0.04, -0.08),
        },
        contraction: p,
        trackPoint: lerp3(handL, handR, 0.5),
      };
    }

    case 'barbell_back_squat':
    case 'smith_squat':
    case 'goblet_squat': {
      const isGoblet = pattern === 'goblet_squat';
      const isSmith = pattern === 'smith_squat';
      const depth = 1 - p;
      const pelvisY = lerp(0.94, 0.48, depth);
      const pelvisZ = lerp(0, isSmith ? -0.16 : -0.24, depth);
      const lean = lerp(0.06, isGoblet ? 0.36 : isSmith ? 0.30 : 0.56, depth);
      const t = standingHingeTorso(pelvisY, pelvisZ, lean);
      const handL = isGoblet
        ? add3(t.chest, v3(0.09, -0.06, 0.22))
        : add3(t.shoulderL, v3(0.12, 0.08, -0.06));
      const handR = isGoblet
        ? add3(t.chest, v3(-0.09, -0.06, 0.22))
        : add3(t.shoulderR, v3(-0.12, 0.08, -0.06));
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        isGoblet ? v3(0.24, t.chest.y - 0.20, t.chest.z + 0.14) : v3(0.38, t.shoulderL.y - 0.24, t.shoulderL.z - 0.08),
        isGoblet ? v3(-0.24, t.chest.y - 0.20, t.chest.z + 0.14) : v3(-0.38, t.shoulderR.y - 0.24, t.shoulderR.z - 0.08),
        v3(0.19, 0.08, 0.0),
        v3(-0.19, 0.08, 0.0),
        v3(0.25, 0.52, 0.28),
        v3(-0.25, 0.52, 0.28),
      );
      return { pose, contraction: depth, trackPoint: isGoblet ? lerp3(handL, handR, 0.5) : add3(t.shoulderL, v3(-0.20, 0.05, -0.06)) };
    }

    case 'hack_squat': {
      const depth = 1 - p;
      const slide = depth * 0.44;
      const t = standingHingeTorso(0.96 - slide * 0.80, -0.18 - slide * 0.48, -0.34);
      const handL = add3(t.shoulderL, v3(0.10, 0.02, 0.16));
      const handR = add3(t.shoulderR, v3(-0.10, 0.02, 0.16));
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.34, t.shoulderL.y - 0.20, t.shoulderL.z + 0.10),
        v3(-0.34, t.shoulderR.y - 0.20, t.shoulderR.z + 0.10),
        v3(0.17, 0.18, 0.24),
        v3(-0.17, 0.18, 0.24),
        v3(0.20, 0.58, 0.32),
        v3(-0.20, 0.58, 0.32),
      );
      return { pose, contraction: depth, trackPoint: t.pelvis };
    }

    case 'bulgarian_split_squat': {
      const depth = 1 - p;
      const pelvisY = lerp(0.92, 0.56, depth);
      const t = standingHingeTorso(pelvisY, 0.04, 0.20 * depth);
      const handL = v3(0.26, pelvisY - 0.16, 0.06);
      const handR = v3(-0.26, pelvisY - 0.16, 0.06);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.26, pelvisY + 0.18, 0.04),
        v3(-0.26, pelvisY + 0.18, 0.04),
        v3(0.13, 0.08, 0.36),   // front planted foot
        v3(-0.13, 0.44, -0.46), // rear foot on bench
        v3(0.14, 0.48, 0.40),
        v3(-0.14, 0.22, -0.14),
      );
      return { pose, contraction: depth, trackPoint: t.pelvis };
    }

    case 'leg_press_45': {
      const push = p * 0.24;
      const t = lyingBenchTorso(0.44, 34, 0.04);
      const footL = v3(0.16, 0.84 + push * 0.65, 0.56 + push * 0.65);
      const footR = v3(-0.16, 0.84 + push * 0.65, 0.56 + push * 0.65);
      const handL = v3(0.28, 0.56, 0.14);
      const handR = v3(-0.28, 0.56, 0.14);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.32, 0.64, -0.06),
        v3(-0.32, 0.64, -0.06),
        footL,
        footR,
        v3(0.18, 1.08, 0.16),
        v3(-0.18, 1.08, 0.16),
        v3(0, 0.12, 0.06),
        v3(0, 0.12, 0.06),
      );
      return { pose, contraction: p, trackPoint: lerp3(footL, footR, 0.5) };
    }

    case 'recumbent_bike': {
      const a = p * Math.PI * 2;
      const crankCenter = v3(0, 0.44, 0.50);
      const r = 0.16;
      const t = seatedTorso(0.46, -0.16, -0.26);
      const footL = add3(crankCenter, v3(0.15, Math.sin(a) * r, Math.cos(a) * r));
      const footR = add3(crankCenter, v3(-0.15, Math.sin(a + Math.PI) * r, Math.cos(a + Math.PI) * r));
      const pose = makePoseWithIK(
        t,
        v3(0.28, 0.52, -0.02),
        v3(-0.28, 0.52, -0.02),
        v3(0.30, 0.72, -0.16),
        v3(-0.30, 0.72, -0.16),
        footL,
        footR,
        v3(0.16, 0.76, 0.28),
        v3(-0.16, 0.76, 0.28),
      );
      return { pose, contraction: (Math.sin(a) + 1) / 2, trackPoint: footL };
    }

    case 'leg_extension': {
      const t = seatedTorso(0.52, -0.08, -0.08);
      const ang = lerp(-1.52, -0.06, p);
      const kneeL = v3(0.12, 0.52, 0.30);
      const kneeR = v3(-0.12, 0.52, 0.30);
      const ankleL = v3(0.12, kneeL.y + Math.sin(ang) * 0.42, kneeL.z + Math.cos(ang) * 0.42);
      const ankleR = v3(-0.12, kneeR.y + Math.sin(ang) * 0.42, kneeR.z + Math.cos(ang) * 0.42);
      const handL = v3(0.26, 0.54, 0.14);
      const handR = v3(-0.26, 0.54, 0.14);
      const elbowL = solveTwoBoneIK(t.shoulderL, handL, 0.29, 0.27, v3(0.34, 0.74, -0.02));
      const elbowR = solveTwoBoneIK(t.shoulderR, handR, 0.29, 0.27, v3(-0.34, 0.74, -0.02));
      return {
        pose: {
          ...t,
          elbowL,
          elbowR,
          wristL: lerp3(elbowL, handL, 0.85),
          wristR: lerp3(elbowR, handR, 0.85),
          handL,
          handR,
          kneeL,
          kneeR,
          ankleL,
          ankleR,
          footL: add3(ankleL, v3(0, 0.08, 0.08)),
          footR: add3(ankleR, v3(0, 0.08, 0.08)),
        },
        contraction: p,
        trackPoint: lerp3(ankleL, ankleR, 0.5),
      };
    }

    case 'seated_leg_curl': {
      const t = seatedTorso(0.52, -0.08, -0.04);
      const ang = lerp(-0.14, -1.68, p);
      const kneeL = v3(0.12, 0.52, 0.30);
      const kneeR = v3(-0.12, 0.52, 0.30);
      const ankleL = v3(0.12, kneeL.y + Math.sin(ang) * 0.42, kneeL.z + Math.cos(ang) * 0.42);
      const ankleR = v3(-0.12, kneeR.y + Math.sin(ang) * 0.42, kneeR.z + Math.cos(ang) * 0.42);
      const handL = v3(0.24, 0.62, 0.20);
      const handR = v3(-0.24, 0.62, 0.20);
      const elbowL = solveTwoBoneIK(t.shoulderL, handL, 0.29, 0.27, v3(0.32, 0.78, 0.02));
      const elbowR = solveTwoBoneIK(t.shoulderR, handR, 0.29, 0.27, v3(-0.32, 0.78, 0.02));
      return {
        pose: {
          ...t,
          elbowL,
          elbowR,
          wristL: lerp3(elbowL, handL, 0.85),
          wristR: lerp3(elbowR, handR, 0.85),
          handL,
          handR,
          kneeL,
          kneeR,
          ankleL,
          ankleR,
          footL: add3(ankleL, v3(0, -0.02, 0.12)),
          footR: add3(ankleR, v3(0, -0.02, 0.12)),
        },
        contraction: p,
        trackPoint: lerp3(ankleL, ankleR, 0.5),
      };
    }

    case 'romanian_deadlift': {
      const hinge = 1 - p;
      const t = standingHingeTorso(lerp(0.92, 0.84, hinge), lerp(0, -0.22, hinge), lerp(0.06, 1.24, hinge));
      const barY = lerp(0.76, 0.42, hinge);
      const barZ = lerp(0.14, 0.22, hinge);
      const handL = v3(0.26, barY, barZ);
      const handR = v3(-0.26, barY, barZ);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.26, t.shoulderL.y - 0.16, t.shoulderL.z),
        v3(-0.26, t.shoulderR.y - 0.16, t.shoulderR.z),
        v3(0.14, 0.08, 0.0),
        v3(-0.14, 0.08, 0.0),
        v3(0.14, 0.48, 0.12),
        v3(-0.14, 0.48, 0.12),
      );
      return { pose, contraction: hinge, trackPoint: lerp3(handL, handR, 0.5) };
    }

    case 'back_extension_45': {
      const lean = lerp(1.52, 0.72, p);
      const t = standingHingeTorso(0.76, 0.0, lean);
      const handL = add3(t.chest, v3(0.12, 0.06, 0.14));
      const handR = add3(t.chest, v3(-0.12, 0.06, 0.14));
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.28, t.chest.y - 0.10, t.chest.z + 0.04),
        v3(-0.28, t.chest.y - 0.10, t.chest.z + 0.04),
        v3(0.14, 0.24, -0.52),
        v3(-0.14, 0.24, -0.52),
        v3(0.14, 0.50, -0.26),
        v3(-0.14, 0.50, -0.26),
      );
      return { pose, contraction: p, trackPoint: t.chest };
    }

    case 'hip_thrust': {
      const hipY = lerp(0.24, 0.58, p);
      const pelvis = v3(0, hipY, 0.18);
      const chest = v3(0, 0.58, -0.22);
      const waist = lerp3(pelvis, chest, 0.44);
      const neck = v3(0, 0.62, -0.38);
      const head = v3(0, 0.72, -0.48);
      const t = {
        pelvis,
        waist,
        chest,
        neck,
        head,
        shoulderL: add3(chest, v3(0.19, 0.0, 0)),
        shoulderR: add3(chest, v3(-0.19, 0.0, 0)),
        hipL: add3(pelvis, v3(0.10, 0, 0)),
        hipR: add3(pelvis, v3(-0.10, 0, 0)),
      };
      const handL = v3(0.24, hipY + 0.10, 0.16);
      const handR = v3(-0.24, hipY + 0.10, 0.16);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.32, 0.50, -0.10),
        v3(-0.32, 0.50, -0.10),
        v3(0.18, 0.08, 0.58),
        v3(-0.18, 0.08, 0.58),
        v3(0.20, 0.54, 0.56),
        v3(-0.20, 0.54, 0.56),
      );
      return { pose, contraction: p, trackPoint: add3(pelvis, v3(0, 0.12, 0)) };
    }

    case 'standing_calf_raise': {
      const lift = p * 0.12;
      const t = standingHingeTorso(0.96 + lift, 0, 0);
      const handL = add3(t.shoulderL, v3(0.08, -0.02, 0.16));
      const handR = add3(t.shoulderR, v3(-0.08, -0.02, 0.16));
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.32, t.shoulderL.y - 0.18, 0.02),
        v3(-0.32, t.shoulderR.y - 0.18, 0.02),
        v3(0.13, 0.10 + lift, 0.0),
        v3(-0.13, 0.10 + lift, 0.0),
        v3(0.13, 0.52 + lift, 0.03),
        v3(-0.13, 0.52 + lift, 0.03),
        v3(0, -0.06 - lift * 0.6, 0.12),
        v3(0, -0.06 - lift * 0.6, 0.12),
      );
      return { pose, contraction: p, trackPoint: t.pelvis };
    }

    case 'incline_treadmill_walk': {
      const a = p * Math.PI * 2;
      const t = standingHingeTorso(1.06, 0, 0.10);
      const stride = 0.28;
      const ankleL = v3(0.13, 0.22 + Math.max(0, Math.sin(a)) * 0.12, Math.cos(a) * stride);
      const ankleR = v3(-0.13, 0.22 + Math.max(0, Math.sin(a + Math.PI)) * 0.12, Math.cos(a + Math.PI) * stride);
      const handL = v3(0.24, 1.18, 0.16 - Math.cos(a) * 0.18);
      const handR = v3(-0.24, 1.18, 0.16 - Math.cos(a + Math.PI) * 0.18);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.26, 1.24, -0.10),
        v3(-0.26, 1.24, -0.10),
        ankleL,
        ankleR,
        v3(0.14, 0.62, 0.22),
        v3(-0.14, 0.62, 0.22),
      );
      return { pose, contraction: (Math.sin(a) + 1) / 2, trackPoint: ankleL };
    }

    case 'elliptical_cardio': {
      const a = p * Math.PI * 2;
      const t = standingHingeTorso(1.08, 0, 0.06);
      const ankleL = v3(0.15, 0.28 + Math.sin(a) * 0.11, Math.cos(a) * 0.24);
      const ankleR = v3(-0.15, 0.28 + Math.sin(a + Math.PI) * 0.11, Math.cos(a + Math.PI) * 0.24);
      const handL = v3(0.24, 1.38, 0.30 - Math.cos(a) * 0.20);
      const handR = v3(-0.24, 1.38, 0.30 - Math.cos(a + Math.PI) * 0.20);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.30, 1.26, 0.02),
        v3(-0.30, 1.26, 0.02),
        ankleL,
        ankleR,
        v3(0.15, 0.66, 0.22),
        v3(-0.15, 0.66, 0.22),
      );
      return { pose, contraction: (Math.sin(a) + 1) / 2, trackPoint: handL };
    }

    case 'farmer_carry': {
      const b = buildStandingBase();
      const sway = (p - 0.5) * 0.04;
      b.pelvis.y += Math.abs(sway) * 0.4;
      b.handL = v3(0.28, 0.78, 0.02 + sway);
      b.handR = v3(-0.28, 0.78, 0.02 - sway);
      b.wristL = v3(0.28, 0.84, 0.02 + sway);
      b.wristR = v3(-0.28, 0.84, 0.02 - sway);
      return { pose: b, contraction: 0.78, trackPoint: b.handL };
    }

    case 'cable_crunch': {
      const pelvis = v3(0, 0.46, -0.06);
      const lean = lerp(0.16, 1.28, p);
      const t = standingHingeTorso(0.46, -0.06, lean);
      const handL = add3(t.head, v3(0.14, 0.02, 0.12));
      const handR = add3(t.head, v3(-0.14, 0.02, 0.12));
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.24, t.chest.y + 0.06, t.chest.z + 0.20),
        v3(-0.24, t.chest.y + 0.06, t.chest.z + 0.20),
        v3(0.14, 0.08, -0.44),
        v3(-0.14, 0.08, -0.44),
        v3(0.14, 0.08, -0.02),
        v3(-0.14, 0.08, -0.02),
      );
      return { pose: { ...pose, pelvis }, contraction: p, trackPoint: t.head };
    }

    case 'decline_crunch': {
      const deg = lerp(12, 48, p);
      const t = lyingBenchTorso(0.44, deg, 0.16);
      const handL = add3(t.chest, v3(0.10, 0.08, 0.14));
      const handR = add3(t.chest, v3(-0.10, 0.08, 0.14));
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.28, t.chest.y + 0.04, t.chest.z + 0.06),
        v3(-0.28, t.chest.y + 0.04, t.chest.z + 0.06),
        v3(0.16, 0.44, 0.62),
        v3(-0.16, 0.44, 0.62),
        v3(0.16, 0.72, 0.44),
        v3(-0.16, 0.72, 0.44),
      );
      return { pose, contraction: p, trackPoint: t.head };
    }

    case 'hanging_leg_raise': {
      const t = standingHingeTorso(1.14, 0, -0.04);
      const handL = v3(0.30, 2.02, 0.0);
      const handR = v3(-0.30, 2.02, 0.0);
      const raise = p * 1.45;
      const ankleL = v3(0.11, 1.12 - Math.cos(raise) * 0.78, Math.sin(raise) * 0.78);
      const ankleR = v3(-0.11, 1.12 - Math.cos(raise) * 0.78, Math.sin(raise) * 0.78);
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.32, 1.72, 0.04),
        v3(-0.32, 1.72, 0.04),
        ankleL,
        ankleR,
        v3(0.11, 0.88 + p * 0.24, 0.16 + p * 0.30),
        v3(-0.11, 0.88 + p * 0.24, 0.16 + p * 0.30),
      );
      return { pose, contraction: p, trackPoint: lerp3(ankleL, ankleR, 0.5) };
    }

    case 'dead_bug': {
      const t = lyingBenchTorso(0.025, 0, 0.10);
      const handL = v3(0.18, lerp(0.68, 0.24, p), lerp(-0.30, -0.78, p));
      const handR = v3(-0.18, 0.68, -0.30);
      const ankleL = v3(0.14, 0.54, 0.18);
      const ankleR = v3(-0.14, lerp(0.54, 0.16, p), lerp(0.18, 0.86, p));
      const pose = makePoseWithIK(
        t,
        handL,
        handR,
        v3(0.24, 0.36, -0.44),
        v3(-0.24, 0.36, -0.30),
        ankleL,
        ankleR,
        v3(0.14, 0.54, 0.06),
        v3(-0.14, lerp(0.54, 0.24, p), lerp(0.06, 0.48, p)),
      );
      return { pose, contraction: p, trackPoint: ankleR };
    }

    case 'plank': {
      const breathe = (p - 0.5) * 0.015;
      const pelvis = v3(0, 0.42 + breathe, 0.06);
      const waist = v3(0, 0.44 + breathe, -0.14);
      const chest = v3(0, 0.46 + breathe, -0.36);
      const neck = v3(0, 0.48 + breathe, -0.50);
      const head = v3(0, 0.50 + breathe, -0.62);
      return {
        pose: {
          pelvis,
          waist,
          chest,
          neck,
          head,
          shoulderL: add3(chest, v3(0.19, 0.0, 0)),
          shoulderR: add3(chest, v3(-0.19, 0.0, 0)),
          elbowL: v3(0.19, 0.08, -0.36),
          elbowR: v3(-0.19, 0.08, -0.36),
          wristL: v3(0.14, 0.08, -0.60),
          wristR: v3(-0.14, 0.08, -0.60),
          handL: v3(0.12, 0.07, -0.66),
          handR: v3(-0.12, 0.07, -0.66),
          hipL: add3(pelvis, v3(0.10, -0.02, 0)),
          hipR: add3(pelvis, v3(-0.10, -0.02, 0)),
          kneeL: v3(0.11, 0.24, 0.44),
          kneeR: v3(-0.11, 0.24, 0.44),
          ankleL: v3(0.11, 0.08, 0.80),
          ankleR: v3(-0.11, 0.08, 0.80),
          footL: v3(0.11, 0.06, 0.84),
          footR: v3(-0.11, 0.06, 0.84),
        },
        contraction: 0.72 + breathe * 6,
        trackPoint: waist,
      };
    }
  }
}

export function sampleTrajectory3D(pattern: Exercise3DPattern, steps = 28): Vec3[] {
  const pts: Vec3[] = [];
  for (let i = 0; i <= steps; i++) {
    pts.push(sampleExercisePose3D(pattern, i / steps).trackPoint);
  }
  return pts;
}

// ---------- Anatomical Muscle Pads ----------

export function buildMusclePads3D(pose: Pose3D, muscles: MuscleId[]): Muscle3DPad[] {
  const pads: Muscle3DPad[] = [];
  const torsoFwd = norm3(cross3(sub3(pose.shoulderL, pose.shoulderR), sub3(pose.chest, pose.pelvis)));
  const torsoUp = norm3(sub3(pose.chest, pose.pelvis));
  const torsoLeft = norm3(sub3(pose.shoulderL, pose.shoulderR));

  for (const m of muscles) {
    switch (m) {
      case 'chest':
      case 'upper_chest': {
        const upBias = m === 'upper_chest' ? 0.05 : -0.02;
        const c = add3(add3(pose.chest, scale3(torsoFwd, 0.085)), scale3(torsoUp, upBias));
        pads.push({ muscle: m, center: add3(c, scale3(torsoLeft, 0.08)), radius: 0.072 });
        pads.push({ muscle: m, center: add3(c, scale3(torsoLeft, -0.08)), radius: 0.072 });
        break;
      }
      case 'lats': {
        pads.push({
          muscle: m,
          center: add3(add3(pose.waist, scale3(torsoLeft, 0.13)), scale3(torsoFwd, -0.06)),
          end: add3(add3(pose.chest, scale3(torsoLeft, 0.16)), scale3(torsoFwd, -0.05)),
          radius: 0.055,
        });
        pads.push({
          muscle: m,
          center: add3(add3(pose.waist, scale3(torsoLeft, -0.13)), scale3(torsoFwd, -0.06)),
          end: add3(add3(pose.chest, scale3(torsoLeft, -0.16)), scale3(torsoFwd, -0.05)),
          radius: 0.055,
        });
        break;
      }
      case 'upper_back': {
        const b = add3(pose.chest, scale3(torsoFwd, -0.09));
        pads.push({ muscle: m, center: add3(b, scale3(torsoLeft, 0.09)), radius: 0.068 });
        pads.push({ muscle: m, center: add3(b, scale3(torsoLeft, -0.09)), radius: 0.068 });
        break;
      }
      case 'lower_back': {
        const lb = add3(lerp3(pose.pelvis, pose.waist, 0.65), scale3(torsoFwd, -0.09));
        pads.push({ muscle: m, center: add3(lb, scale3(torsoLeft, 0.05)), radius: 0.056 });
        pads.push({ muscle: m, center: add3(lb, scale3(torsoLeft, -0.05)), radius: 0.056 });
        break;
      }
      case 'front_delts':
      case 'side_delts':
      case 'rear_delts': {
        const offset =
          m === 'front_delts'
            ? scale3(torsoFwd, 0.045)
            : m === 'rear_delts'
            ? scale3(torsoFwd, -0.045)
            : v3(0, 0.02, 0);
        pads.push({ muscle: m, center: add3(pose.shoulderL, add3(offset, scale3(torsoLeft, 0.025))), radius: 0.068 });
        pads.push({ muscle: m, center: add3(pose.shoulderR, add3(offset, scale3(torsoLeft, -0.025))), radius: 0.068 });
        break;
      }
      case 'biceps': {
        pads.push({ muscle: m, center: lerp3(pose.shoulderL, pose.elbowL, 0.34), end: lerp3(pose.shoulderL, pose.elbowL, 0.72), radius: 0.052 });
        pads.push({ muscle: m, center: lerp3(pose.shoulderR, pose.elbowR, 0.34), end: lerp3(pose.shoulderR, pose.elbowR, 0.72), radius: 0.052 });
        break;
      }
      case 'triceps': {
        pads.push({ muscle: m, center: add3(lerp3(pose.shoulderL, pose.elbowL, 0.36), scale3(torsoFwd, -0.025)), end: add3(lerp3(pose.shoulderL, pose.elbowL, 0.76), scale3(torsoFwd, -0.025)), radius: 0.052 });
        pads.push({ muscle: m, center: add3(lerp3(pose.shoulderR, pose.elbowR, 0.36), scale3(torsoFwd, -0.025)), end: add3(lerp3(pose.shoulderR, pose.elbowR, 0.76), scale3(torsoFwd, -0.025)), radius: 0.052 });
        break;
      }
      case 'forearms': {
        pads.push({ muscle: m, center: lerp3(pose.elbowL, pose.wristL, 0.25), end: lerp3(pose.elbowL, pose.wristL, 0.80), radius: 0.042 });
        pads.push({ muscle: m, center: lerp3(pose.elbowR, pose.wristR, 0.25), end: lerp3(pose.elbowR, pose.wristR, 0.80), radius: 0.042 });
        break;
      }
      case 'quads': {
        pads.push({ muscle: m, center: add3(lerp3(pose.hipL, pose.kneeL, 0.28), v3(0, 0.01, 0.032)), end: add3(lerp3(pose.hipL, pose.kneeL, 0.76), v3(0, 0.01, 0.032)), radius: 0.072 });
        pads.push({ muscle: m, center: add3(lerp3(pose.hipR, pose.kneeR, 0.28), v3(0, 0.01, 0.032)), end: add3(lerp3(pose.hipR, pose.kneeR, 0.76), v3(0, 0.01, 0.032)), radius: 0.072 });
        break;
      }
      case 'hamstrings': {
        pads.push({ muscle: m, center: add3(lerp3(pose.hipL, pose.kneeL, 0.28), v3(0, 0, -0.042)), end: add3(lerp3(pose.hipL, pose.kneeL, 0.76), v3(0, 0, -0.042)), radius: 0.064 });
        pads.push({ muscle: m, center: add3(lerp3(pose.hipR, pose.kneeR, 0.28), v3(0, 0, -0.042)), end: add3(lerp3(pose.hipR, pose.kneeR, 0.76), v3(0, 0, -0.042)), radius: 0.064 });
        break;
      }
      case 'glutes': {
        pads.push({ muscle: m, center: add3(pose.hipL, scale3(torsoFwd, -0.075)), radius: 0.088 });
        pads.push({ muscle: m, center: add3(pose.hipR, scale3(torsoFwd, -0.075)), radius: 0.088 });
        break;
      }
      case 'calves': {
        pads.push({ muscle: m, center: add3(lerp3(pose.kneeL, pose.ankleL, 0.24), v3(0, 0, -0.035)), end: add3(lerp3(pose.kneeL, pose.ankleL, 0.62), v3(0, 0, -0.035)), radius: 0.052 });
        pads.push({ muscle: m, center: add3(lerp3(pose.kneeR, pose.ankleR, 0.24), v3(0, 0, -0.035)), end: add3(lerp3(pose.kneeR, pose.ankleR, 0.62), v3(0, 0, -0.035)), radius: 0.052 });
        break;
      }
      case 'abs': {
        const abLow = add3(lerp3(pose.pelvis, pose.waist, 0.55), scale3(torsoFwd, 0.088));
        const abHigh = add3(lerp3(pose.waist, pose.chest, 0.45), scale3(torsoFwd, 0.088));
        pads.push({ muscle: m, center: abLow, end: abHigh, radius: 0.068 });
        break;
      }
      case 'obliques': {
        pads.push({ muscle: m, center: add3(pose.waist, scale3(torsoLeft, 0.115)), radius: 0.058 });
        pads.push({ muscle: m, center: add3(pose.waist, scale3(torsoLeft, -0.115)), radius: 0.058 });
        break;
      }
    }
  }
  return pads;
}

// ---------- Equipment & Scene Geometry ----------

function addBarbell(out: Primitive3D[], leftHand: Vec3, rightHand: Vec3, plateRadius = 0.18, color = '#334155', accent = '#34d399') {
  const axis = norm3(sub3(leftHand, rightHand));
  const barL = add3(leftHand, scale3(axis, 0.46));
  const barR = add3(rightHand, scale3(axis, -0.46));
  out.push({ kind: 'segment', a: barR, b: barL, radius: 0.019, color: '#cbd5e1', group: 'equipment' });
  const plateOffset = 0.30;
  for (const side of [add3(leftHand, scale3(axis, plateOffset)), add3(rightHand, scale3(axis, -plateOffset))]) {
    out.push({ kind: 'sphere', center: side, radius: plateRadius, color, group: 'equipment' });
    out.push({ kind: 'sphere', center: add3(side, scale3(axis, side === leftHand ? 0.03 : 0.0)), radius: plateRadius * 0.42, color: accent, emissive: 0.35, group: 'equipment' });
  }
}

function addDumbbell(out: Primitive3D[], hand: Vec3, axis = v3(0, 0, 1)) {
  const a = norm3(axis);
  const p1 = add3(hand, scale3(a, 0.10));
  const p2 = add3(hand, scale3(a, -0.10));
  out.push({ kind: 'segment', a: p1, b: p2, radius: 0.016, color: '#cbd5e1', group: 'equipment' });
  out.push({ kind: 'sphere', center: p1, radius: 0.058, color: '#1e293b', group: 'equipment' });
  out.push({ kind: 'sphere', center: p2, radius: 0.058, color: '#1e293b', group: 'equipment' });
}

function addBench(out: Primitive3D[], centerZ = -0.10, length = 1.05, y = 0.46, inclineDeg = 0) {
  const rad = (inclineDeg * Math.PI) / 180;
  out.push({ kind: 'box', center: v3(0, y, centerZ), size: v3(0.32, 0.08, length), color: '#1e293b', strokeColor: '#475569', rotX: -rad, group: 'equipment' });
  out.push({ kind: 'segment', a: v3(0, 0, centerZ - 0.34), b: v3(0, y - 0.02, centerZ - 0.34), radius: 0.032, color: '#334155', group: 'equipment' });
  out.push({ kind: 'segment', a: v3(0, 0, centerZ + 0.34), b: v3(0, y - 0.02, centerZ + 0.34), radius: 0.032, color: '#334155', group: 'equipment' });
}

function addCableTower(out: Primitive3D[], posX: number, posZ: number, pulleyY: number, handPoints: Vec3[]) {
  out.push({ kind: 'segment', a: v3(posX, 0, posZ), b: v3(posX, 2.08, posZ), radius: 0.042, color: '#334155', group: 'equipment' });
  out.push({ kind: 'box', center: v3(posX, 0.85, posZ - 0.14), size: v3(0.24, 0.65, 0.14), color: '#1f2937', strokeColor: '#34d399', group: 'equipment' });
  const pulley = v3(posX, pulleyY, posZ);
  out.push({ kind: 'sphere', center: pulley, radius: 0.045, color: '#34d399', emissive: 0.3, group: 'equipment' });
  for (const hp of handPoints) {
    out.push({ kind: 'segment', a: pulley, b: hp, radius: 0.008, color: '#34d399', emissive: 0.5, group: 'cable' });
  }
}

export function buildScenePrimitives3D(
  pose: Pose3D,
  prop: EquipmentPropType,
  primaryMuscles: MuscleId[],
  secondaryMuscles: MuscleId[],
  contraction: number,
  showMuscles = true
): Primitive3D[] {
  const out: Primitive3D[] = [];

  // 1) Equipment props
  switch (prop) {
    case 'flat_bench_barbell':
      addBench(out, -0.10, 1.05, 0.45, 0);
      addBarbell(out, pose.handL, pose.handR, 0.17);
      break;
    case 'flat_bench_dumbbells':
      addBench(out, -0.10, 1.05, 0.45, 0);
      addDumbbell(out, pose.handL);
      addDumbbell(out, pose.handR);
      break;
    case 'floor_mat_dumbbells':
      out.push({ kind: 'box', center: v3(0, 0.015, 0.0), size: v3(0.75, 0.025, 1.65), color: '#1e293b', strokeColor: '#34d399', group: 'equipment' });
      addDumbbell(out, pose.handL);
      addDumbbell(out, pose.handR);
      break;
    case 'incline_bench_dumbbells':
      addBench(out, -0.14, 0.92, 0.62, 34);
      addDumbbell(out, pose.handL);
      addDumbbell(out, pose.handR);
      break;
    case 'smith_incline_bench':
      addBench(out, -0.14, 0.92, 0.62, 34);
      out.push({ kind: 'segment', a: v3(0.62, 0, -0.28), b: v3(0.62, 2.05, -0.28), radius: 0.026, color: '#475569', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.62, 0, -0.28), b: v3(-0.62, 2.05, -0.28), radius: 0.026, color: '#475569', group: 'equipment' });
      addBarbell(out, pose.handL, pose.handR, 0.16);
      break;
    case 'chest_press_machine':
      out.push({ kind: 'box', center: v3(0, 0.46, -0.04), size: v3(0.38, 0.08, 0.40), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'box', center: v3(0, 0.78, -0.22), size: v3(0.34, 0.60, 0.08), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0.30, 1.38, -0.22), b: pose.handL, radius: 0.024, color: '#64748b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.30, 1.38, -0.22), b: pose.handR, radius: 0.024, color: '#64748b', group: 'equipment' });
      break;
    case 'pec_deck_machine':
    case 'reverse_pec_deck_machine':
      out.push({ kind: 'box', center: v3(0, 0.46, -0.04), size: v3(0.38, 0.08, 0.40), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0, 0, -0.24), b: v3(0, 1.55, -0.24), radius: 0.045, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0, 1.48, -0.24), b: pose.handL, radius: 0.018, color: '#64748b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0, 1.48, -0.24), b: pose.handR, radius: 0.018, color: '#64748b', group: 'equipment' });
      break;
    case 'cable_crossover_fly':
      addCableTower(out, 0.92, -0.22, 1.24, [pose.handL]);
      addCableTower(out, -0.92, -0.22, 1.24, [pose.handR]);
      break;
    case 'dip_station':
      out.push({ kind: 'segment', a: v3(0.28, 0, 0.02), b: v3(0.28, 1.18, 0.02), radius: 0.032, color: '#475569', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.28, 0, 0.02), b: v3(-0.28, 1.18, 0.02), radius: 0.032, color: '#475569', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0.28, 1.18, -0.24), b: v3(0.28, 1.18, 0.24), radius: 0.022, color: '#94a3b8', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.28, 1.18, -0.24), b: v3(-0.28, 1.18, 0.24), radius: 0.022, color: '#94a3b8', group: 'equipment' });
      break;
    case 'lat_pulldown_rig':
      out.push({ kind: 'box', center: v3(0, 0.46, 0.0), size: v3(0.36, 0.08, 0.36), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0, 0, 0.42), b: v3(0, 2.08, 0.42), radius: 0.04, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0, 2.08, 0.42), b: v3(0, 2.08, 0.04), radius: 0.032, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0, 2.08, 0.06), b: lerp3(pose.handL, pose.handR, 0.5), radius: 0.01, color: '#34d399', emissive: 0.4, group: 'cable' });
      out.push({ kind: 'segment', a: add3(pose.handL, v3(0.14, 0, 0)), b: add3(pose.handR, v3(-0.14, 0, 0)), radius: 0.018, color: '#cbd5e1', group: 'equipment' });
      break;
    case 'pullup_rig':
    case 'assisted_pullup_rig':
      out.push({ kind: 'segment', a: v3(-0.65, 0, 0), b: v3(-0.65, 2.04, 0), radius: 0.035, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0.65, 0, 0), b: v3(0.65, 2.04, 0), radius: 0.035, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.65, 2.02, 0), b: v3(0.65, 2.02, 0), radius: 0.022, color: '#cbd5e1', group: 'equipment' });
      if (prop === 'assisted_pullup_rig') {
        out.push({ kind: 'box', center: v3(0, pose.kneeL.y - 0.04, 0.04), size: v3(0.42, 0.06, 0.24), color: '#1e293b', strokeColor: '#34d399', group: 'equipment' });
      }
      break;
    case 'seated_cable_row':
      out.push({ kind: 'box', center: v3(0, 0.46, -0.10), size: v3(0.36, 0.08, 0.50), color: '#1e293b', group: 'equipment' });
      addCableTower(out, 0, 0.88, 0.72, [lerp3(pose.handL, pose.handR, 0.5)]);
      break;
    case 'chest_supported_row_machine':
      out.push({ kind: 'box', center: v3(0, 0.46, -0.10), size: v3(0.36, 0.08, 0.40), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'box', center: v3(0, 0.76, 0.20), size: v3(0.28, 0.44, 0.08), color: '#1e293b', strokeColor: '#34d399', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0.24, 0.68, 0.62), b: pose.handL, radius: 0.022, color: '#64748b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.24, 0.68, 0.62), b: pose.handR, radius: 0.022, color: '#64748b', group: 'equipment' });
      break;
    case 'barbell_floor':
      addBarbell(out, pose.handL, pose.handR, 0.19);
      break;
    case 'bench_one_dumbbell':
      addBench(out, 0.36, 0.78, 0.46, 0);
      addDumbbell(out, pose.handR);
      break;
    case 'cable_side_tower':
      addCableTower(out, 0.86, 0.18, 1.18, [lerp3(pose.handL, pose.handR, 0.5)]);
      break;
    case 'cable_high_rope':
    case 'cable_triceps_high':
      addCableTower(out, 0, 0.84, 1.72, [pose.handL, pose.handR]);
      break;
    case 'cable_low_single':
      addCableTower(out, -0.58, 0.04, 0.32, [pose.handL]);
      break;
    case 'cable_crunch_station':
      addCableTower(out, 0, 0.76, 1.78, [pose.handL, pose.handR]);
      break;
    case 'resistance_band':
      out.push({ kind: 'segment', a: pose.handL, b: pose.handR, radius: 0.012, color: '#fb923c', emissive: 0.5, group: 'cable' });
      break;
    case 'shoulder_press_machine':
    case 'upright_bench_dumbbells':
      addBench(out, -0.18, 0.46, 0.50, 0);
      out.push({ kind: 'box', center: v3(0, 0.84, -0.22), size: v3(0.32, 0.58, 0.08), color: '#1e293b', group: 'equipment' });
      if (prop === 'upright_bench_dumbbells') {
        addDumbbell(out, pose.handL);
        addDumbbell(out, pose.handR);
      } else {
        out.push({ kind: 'segment', a: pose.handL, b: pose.handR, radius: 0.018, color: '#94a3b8', group: 'equipment' });
      }
      break;
    case 'squat_rack_barbell':
    case 'smith_squat_rack':
      out.push({ kind: 'segment', a: v3(0.62, 0, -0.14), b: v3(0.62, 2.04, -0.14), radius: 0.032, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.62, 0, -0.14), b: v3(-0.62, 2.04, -0.14), radius: 0.032, color: '#334155', group: 'equipment' });
      addBarbell(out, pose.handL, pose.handR, 0.20);
      break;
    case 'dumbbells_standing':
    case 'farmer_dumbbells':
      addDumbbell(out, pose.handL);
      addDumbbell(out, pose.handR);
      break;
    case 'ez_bar_standing':
      addBarbell(out, pose.handL, pose.handR, 0.11);
      break;
    case 'preacher_curl_machine':
      out.push({ kind: 'box', center: v3(0, 0.46, -0.06), size: v3(0.34, 0.08, 0.34), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'box', center: v3(0, 0.80, 0.26), size: v3(0.46, 0.30, 0.07), color: '#1e293b', strokeColor: '#34d399', rotX: -0.68, group: 'equipment' });
      out.push({ kind: 'segment', a: add3(pose.handL, v3(0.08, 0, 0)), b: add3(pose.handR, v3(-0.08, 0, 0)), radius: 0.016, color: '#cbd5e1', group: 'equipment' });
      break;
    case 'incline_curl_bench':
      addBench(out, -0.16, 0.90, 0.68, 52);
      addDumbbell(out, pose.handL);
      addDumbbell(out, pose.handR);
      break;
    case 'goblet_dumbbell':
      addDumbbell(out, lerp3(pose.handL, pose.handR, 0.5), v3(0, 1, 0));
      break;
    case 'bulgarian_bench':
      addBench(out, -0.52, 0.42, 0.42, 0);
      addDumbbell(out, pose.handL);
      addDumbbell(out, pose.handR);
      break;
    case 'hack_squat_machine':
      out.push({ kind: 'segment', a: v3(0.36, 0, -0.56), b: v3(0.36, 1.85, 0.12), radius: 0.036, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.36, 0, -0.56), b: v3(-0.36, 1.85, 0.12), radius: 0.036, color: '#334155', group: 'equipment' });
      out.push({ kind: 'box', center: v3(0, 0.08, 0.24), size: v3(0.58, 0.06, 0.46), color: '#1e293b', rotX: 0.28, group: 'equipment' });
      break;
    case 'leg_press_45_machine': {
      const sledPos = lerp3(pose.ankleL, pose.ankleR, 0.5);
      out.push({ kind: 'segment', a: v3(0.38, 0.44, 0.18), b: v3(0.38, 1.88, 1.32), radius: 0.035, color: '#334155', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.38, 0.44, 0.18), b: v3(-0.38, 1.88, 1.32), radius: 0.035, color: '#334155', group: 'equipment' });
      out.push({ kind: 'box', center: add3(sledPos, v3(0, 0.10, 0.10)), size: v3(0.62, 0.44, 0.08), color: '#1e293b', strokeColor: '#34d399', rotX: -0.78, group: 'equipment' });
      break;
    }
    case 'recumbent_bike':
      out.push({ kind: 'box', center: v3(0, 0.42, -0.18), size: v3(0.40, 0.08, 0.42), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0, 0.05, -0.22), b: v3(0, 0.05, 0.72), radius: 0.04, color: '#334155', group: 'equipment' });
      out.push({ kind: 'sphere', center: v3(0, 0.40, 0.58), radius: 0.19, color: '#1e293b', group: 'equipment' });
      break;
    case 'leg_extension_machine':
    case 'leg_curl_machine':
      out.push({ kind: 'box', center: v3(0, 0.48, -0.02), size: v3(0.42, 0.08, 0.48), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'box', center: v3(0, 0.80, -0.26), size: v3(0.36, 0.54, 0.08), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'segment', a: pose.kneeL, b: pose.ankleL, radius: 0.018, color: '#64748b', group: 'equipment' });
      out.push({ kind: 'segment', a: add3(pose.ankleL, v3(0.08, 0, 0)), b: add3(pose.ankleR, v3(-0.08, 0, 0)), radius: 0.042, color: '#34d399', group: 'equipment' });
      break;
    case 'hyperextension_45':
      out.push({ kind: 'segment', a: v3(0, 0, -0.52), b: v3(0, 0.68, 0.02), radius: 0.04, color: '#334155', group: 'equipment' });
      out.push({ kind: 'box', center: v3(0, 0.68, -0.02), size: v3(0.42, 0.10, 0.24), color: '#1e293b', strokeColor: '#34d399', rotX: 0.72, group: 'equipment' });
      break;
    case 'hip_thrust_bench':
      addBench(out, -0.34, 0.42, 0.44, 0);
      addBarbell(out, pose.handL, pose.handR, 0.18);
      break;
    case 'calf_raise_machine':
      out.push({ kind: 'box', center: v3(0, 0.05, 0.08), size: v3(0.56, 0.10, 0.26), color: '#1e293b', strokeColor: '#34d399', group: 'equipment' });
      out.push({ kind: 'box', center: v3(0, pose.shoulderL.y + 0.04, 0.02), size: v3(0.54, 0.08, 0.22), color: '#fb923c', group: 'equipment' });
      break;
    case 'treadmill':
      out.push({ kind: 'box', center: v3(0, 0.14, 0.0), size: v3(0.70, 0.10, 1.32), color: '#1e293b', strokeColor: '#34d399', rotX: -0.14, group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0.34, 0.12, 0.56), b: v3(0.34, 1.24, 0.50), radius: 0.028, color: '#475569', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.34, 0.12, 0.56), b: v3(-0.34, 1.24, 0.50), radius: 0.028, color: '#475569', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0.34, 1.22, 0.50), b: v3(-0.34, 1.22, 0.50), radius: 0.032, color: '#334155', group: 'equipment' });
      break;
    case 'elliptical':
      out.push({ kind: 'box', center: v3(0, 0.08, 0.02), size: v3(0.68, 0.08, 1.20), color: '#1e293b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(0.24, 0.22, 0.42), b: pose.handL, radius: 0.022, color: '#64748b', group: 'equipment' });
      out.push({ kind: 'segment', a: v3(-0.24, 0.22, 0.42), b: pose.handR, radius: 0.022, color: '#64748b', group: 'equipment' });
      break;
    case 'decline_ab_bench':
      addBench(out, 0.06, 1.05, 0.40, 22);
      break;
    case 'floor_mat':
      out.push({ kind: 'box', center: v3(0, 0.015, 0.0), size: v3(0.75, 0.025, 1.75), color: '#1e293b', strokeColor: '#34d399', group: 'equipment' });
      break;
  }

  // 2) Anatomical skeleton segments
  const bodyColor = '#64748b';
  const limbColor = '#94a3b8';
  const coreSeg = (a: Vec3, b: Vec3, radius: number, color = bodyColor) =>
    out.push({ kind: 'segment', a, b, radius, color, group: 'body' });

  // Torso volumetric core
  coreSeg(pose.pelvis, pose.waist, 0.115, '#475569');
  coreSeg(pose.waist, pose.chest, 0.125, '#52627a');
  coreSeg(pose.chest, pose.neck, 0.072, bodyColor);
  coreSeg(pose.shoulderL, pose.shoulderR, 0.082, '#52627a');
  coreSeg(pose.hipL, pose.hipR, 0.078, '#475569');
  // Head
  out.push({ kind: 'sphere', center: pose.head, radius: 0.105, color: '#cbd5e1', group: 'body' });
  // Arms
  coreSeg(pose.shoulderL, pose.elbowL, 0.052, limbColor);
  coreSeg(pose.elbowL, pose.wristL, 0.042, limbColor);
  coreSeg(pose.wristL, pose.handL, 0.032, '#cbd5e1');
  coreSeg(pose.shoulderR, pose.elbowR, 0.052, limbColor);
  coreSeg(pose.elbowR, pose.wristR, 0.042, limbColor);
  coreSeg(pose.wristR, pose.handR, 0.032, '#cbd5e1');
  // Legs
  coreSeg(pose.hipL, pose.kneeL, 0.074, bodyColor);
  coreSeg(pose.kneeL, pose.ankleL, 0.054, limbColor);
  coreSeg(pose.ankleL, pose.footL, 0.038, '#cbd5e1');
  coreSeg(pose.hipR, pose.kneeR, 0.074, bodyColor);
  coreSeg(pose.kneeR, pose.ankleR, 0.054, limbColor);
  coreSeg(pose.ankleR, pose.footR, 0.038, '#cbd5e1');

  // Key joint spheres
  for (const j of [pose.shoulderL, pose.shoulderR, pose.elbowL, pose.elbowR, pose.kneeL, pose.kneeR, pose.hipL, pose.hipR]) {
    out.push({ kind: 'sphere', center: j, radius: 0.048, color: '#cbd5e1', group: 'body' });
  }

  // 3) Glowing muscle overlays
  if (showMuscles) {
    const primColor = contraction > 0.65 ? '#fb7185' : '#34d399';
    const primEmissive = 0.45 + contraction * 0.55;
    for (const pad of buildMusclePads3D(pose, primaryMuscles)) {
      if (pad.end) {
        out.push({ kind: 'segment', a: pad.center, b: pad.end, radius: pad.radius, color: primColor, emissive: primEmissive, group: 'muscle' });
      } else {
        out.push({ kind: 'sphere', center: pad.center, radius: pad.radius, color: primColor, emissive: primEmissive, group: 'muscle' });
      }
    }
    for (const pad of buildMusclePads3D(pose, secondaryMuscles)) {
      if (pad.end) {
        out.push({ kind: 'segment', a: pad.center, b: pad.end, radius: pad.radius * 0.9, color: '#fb923c', emissive: 0.35 + contraction * 0.25, group: 'muscle' });
      } else {
        out.push({ kind: 'sphere', center: pad.center, radius: pad.radius * 0.9, color: '#fb923c', emissive: 0.35 + contraction * 0.25, group: 'muscle' });
      }
    }
  }

  return out;
}

// ---------- Camera Projection ----------

export function projectPoint3D(
  pt: Vec3,
  camera: Camera3D,
  width: number,
  height: number
): ProjectedPoint {
  const cosP = Math.cos(camera.pitch);
  const sinP = Math.sin(camera.pitch);
  const sinY = Math.sin(camera.yaw);
  const cosY = Math.cos(camera.yaw);

  const camPos: Vec3 = {
    x: camera.target.x + camera.distance * cosP * sinY,
    y: camera.target.y + camera.distance * sinP,
    z: camera.target.z + camera.distance * cosP * cosY,
  };

  const forward = norm3(sub3(camera.target, camPos));
  const worldUp = Math.abs(forward.y) > 0.98 ? v3(0, 0, -1) : v3(0, 1, 0);
  const right = norm3(cross3(forward, worldUp));
  const up = cross3(right, forward);

  const rel = sub3(pt, camPos);
  const xCam = dot3(rel, right);
  const yCam = dot3(rel, up);
  const zCam = dot3(rel, forward);

  const focal = Math.min(width, height) * 1.18;
  const safeZ = Math.max(0.15, zCam);
  const scale = focal / safeZ;
  return {
    x: width / 2 + xCam * scale,
    y: height / 2 - yCam * scale,
    depth: safeZ,
    scale,
    visible: zCam > 0.15,
  };
}

// ---------- Biomechanical Joint Angles & Layer Modes ----------

export type LayerMode3D = 'athletic' | 'anatomy' | 'biomechanics';

export interface JointAngles3D {
  elbowDeg: number;
  kneeDeg: number;
  hipDeg: number;
  torsoLeanDeg: number;
}

function jointAngleDeg(a: Vec3, vertex: Vec3, b: Vec3): number {
  const v1 = norm3(sub3(a, vertex));
  const v2 = norm3(sub3(b, vertex));
  const c = Math.max(-1, Math.min(1, dot3(v1, v2)));
  return (Math.acos(c) * 180) / Math.PI;
}

export function computeJointAngles3D(pose: Pose3D): JointAngles3D {
  const elbowL = jointAngleDeg(pose.shoulderL, pose.elbowL, pose.wristL);
  const elbowR = jointAngleDeg(pose.shoulderR, pose.elbowR, pose.wristR);
  const kneeL = jointAngleDeg(pose.hipL, pose.kneeL, pose.ankleL);
  const kneeR = jointAngleDeg(pose.hipR, pose.kneeR, pose.ankleR);
  const hipL = jointAngleDeg(pose.chest, pose.hipL, pose.kneeL);
  const hipR = jointAngleDeg(pose.chest, pose.hipR, pose.kneeR);
  const torsoDir = norm3(sub3(pose.chest, pose.pelvis));
  const torsoLean = (Math.acos(Math.max(-1, Math.min(1, dot3(torsoDir, v3(0, 1, 0))))) * 180) / Math.PI;

  return {
    elbowDeg: Math.round((elbowL + elbowR) / 2),
    kneeDeg: Math.round((kneeL + kneeR) / 2),
    hipDeg: Math.round((hipL + hipR) / 2),
    torsoLeanDeg: Math.round(torsoLean),
  };
}

// ---------- Bind-Pose Anatomical Vertex Muscle Classifier (17 Muscles) ----------

function smoothBox(val: number, min: number, max: number, feather: number): number {
  if (val <= min - feather || val >= max + feather) return 0;
  let w = 1;
  if (val < min) w = Math.min(w, (val - (min - feather)) / feather);
  if (val > max) w = Math.min(w, (max + feather - val) / feather);
  return w * w * (3 - 2 * w);
}

export function singleMuscleWeightAt(muscle: MuscleId, x: number, y: number, z: number): number {
  const ax = Math.abs(x);
  switch (muscle) {
    case 'chest':
      return smoothBox(y, 1.26, 1.44, 0.045) * smoothBox(ax, 0.01, 0.20, 0.04) * smoothBox(z, 0.03, 0.22, 0.035);
    case 'upper_chest':
      return smoothBox(y, 1.38, 1.50, 0.04) * smoothBox(ax, 0.01, 0.19, 0.04) * smoothBox(z, 0.02, 0.22, 0.035);
    case 'abs':
      return smoothBox(y, 1.03, 1.29, 0.045) * smoothBox(ax, 0, 0.11, 0.035) * smoothBox(z, 0.05, 0.22, 0.035);
    case 'obliques':
      return smoothBox(y, 1.04, 1.28, 0.045) * smoothBox(ax, 0.09, 0.20, 0.035) * smoothBox(z, -0.04, 0.14, 0.035);
    case 'lats':
      return smoothBox(y, 1.14, 1.40, 0.05) * smoothBox(ax, 0.09, 0.22, 0.04) * smoothBox(z, -0.18, 0.01, 0.035);
    case 'upper_back':
      return smoothBox(y, 1.32, 1.55, 0.045) * smoothBox(ax, 0, 0.21, 0.04) * smoothBox(z, -0.20, -0.02, 0.035);
    case 'lower_back':
      return smoothBox(y, 1.02, 1.22, 0.045) * smoothBox(ax, 0, 0.14, 0.035) * smoothBox(z, -0.18, -0.03, 0.035);
    case 'front_delts':
      return smoothBox(ax, 0.16, 0.30, 0.04) * smoothBox(y, 1.36, 1.54, 0.04) * smoothBox(z, 0.01, 0.18, 0.035);
    case 'side_delts':
      return smoothBox(ax, 0.18, 0.31, 0.04) * smoothBox(y, 1.38, 1.55, 0.04) * smoothBox(z, -0.06, 0.06, 0.035);
    case 'rear_delts':
      return smoothBox(ax, 0.16, 0.30, 0.04) * smoothBox(y, 1.36, 1.54, 0.04) * smoothBox(z, -0.16, -0.02, 0.035);
    case 'biceps':
      return smoothBox(ax, 0.27, 0.50, 0.045) * smoothBox(y, 1.35, 1.54, 0.04) * smoothBox(z, -0.01, 0.14, 0.035);
    case 'triceps':
      return smoothBox(ax, 0.27, 0.50, 0.045) * smoothBox(y, 1.34, 1.52, 0.04) * smoothBox(z, -0.16, -0.01, 0.035);
    case 'forearms':
      return smoothBox(ax, 0.49, 0.76, 0.045) * smoothBox(y, 1.34, 1.54, 0.045);
    case 'glutes':
      return smoothBox(y, 0.88, 1.06, 0.045) * smoothBox(ax, 0, 0.22, 0.04) * smoothBox(z, -0.20, -0.02, 0.035);
    case 'quads':
      return smoothBox(y, 0.54, 0.94, 0.05) * smoothBox(ax, 0.01, 0.22, 0.04) * smoothBox(z, -0.01, 0.20, 0.04);
    case 'hamstrings':
      return smoothBox(y, 0.54, 0.92, 0.05) * smoothBox(ax, 0.01, 0.22, 0.04) * smoothBox(z, -0.20, -0.01, 0.04);
    case 'calves':
      return smoothBox(y, 0.16, 0.49, 0.045) * smoothBox(ax, 0.01, 0.22, 0.04) * smoothBox(z, -0.18, 0.01, 0.035);
  }
}

export function computeVertexMuscleMask(
  x: number,
  y: number,
  z: number,
  primaryMuscles: MuscleId[],
  secondaryMuscles: MuscleId[],
): { primary: number; secondary: number } {
  let primary = 0;
  for (const m of primaryMuscles) {
    const w = singleMuscleWeightAt(m, x, y, z);
    if (w > primary) primary = w;
  }
  let secondary = 0;
  for (const m of secondaryMuscles) {
    const w = singleMuscleWeightAt(m, x, y, z);
    if (w > secondary) secondary = w;
  }
  return { primary, secondary };
}
