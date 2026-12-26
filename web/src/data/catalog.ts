import equipmentRaw from '@data/equipment.json';
import exercisesRaw from '@data/exercises.json';
import gymsRaw from '@data/gyms.json';
import programsRaw from '@data/programs.json';
import wcRaw from '@data/warmups_cooldowns.json';
import type {
  CooldownRoutine,
  EquipmentCategory,
  EquipmentItem,
  Exercise,
  GymFacility,
  MuscleId,
  Program,
  WarmupRoutine,
} from '@/types/models';

export const EQUIPMENT: EquipmentItem[] = equipmentRaw as EquipmentItem[];
export const EXERCISES: Exercise[] = exercisesRaw as Exercise[];
export const GYMS: GymFacility[] = gymsRaw as GymFacility[];
export const PROGRAMS: Program[] = programsRaw as Program[];
export const WARMUPS: WarmupRoutine[] = wcRaw.warmups as WarmupRoutine[];
export const COOLDOWNS: CooldownRoutine[] = wcRaw.cooldowns as CooldownRoutine[];

export const EQUIPMENT_MAP: Record<string, EquipmentItem> = Object.fromEntries(
  EQUIPMENT.map((e) => [e.id, e]),
);

export const EXERCISE_MAP: Record<string, Exercise> = Object.fromEntries(
  EXERCISES.map((e) => [e.id, e]),
);

export function getAllExercises(customExercises: Exercise[] = []): Exercise[] {
  return [...customExercises, ...EXERCISES];
}

export function buildExerciseMap(customExercises: Exercise[] = []): Record<string, Exercise> {
  return Object.fromEntries(getAllExercises(customExercises).map((e) => [e.id, e]));
}

export const GYM_MAP: Record<string, GymFacility> = Object.fromEntries(
  GYMS.map((g) => [g.id, g]),
);

export const WARMUP_MAP: Record<string, WarmupRoutine> = Object.fromEntries(
  WARMUPS.map((w) => [w.id, w]),
);

export const COOLDOWN_MAP: Record<string, CooldownRoutine> = Object.fromEntries(
  COOLDOWNS.map((c) => [c.id, c]),
);

export const MUSCLE_LABELS: Record<MuscleId, string> = {
  chest: 'Göğüs',
  upper_chest: 'Üst Göğüs',
  lats: 'Kanat (Lat)',
  upper_back: 'Üst Sırt',
  front_delts: 'Ön Omuz',
  side_delts: 'Yan Omuz',
  rear_delts: 'Arka Omuz',
  biceps: 'Biceps',
  triceps: 'Triceps',
  forearms: 'Ön Kol',
  quads: 'Ön Bacak',
  hamstrings: 'Arka Bacak',
  glutes: 'Kalça',
  calves: 'Baldır',
  abs: 'Karın',
  obliques: 'Yan Karın',
  lower_back: 'Alt Sırt',
};

export const ALL_MUSCLES: MuscleId[] = Object.keys(MUSCLE_LABELS) as MuscleId[];

export const EQUIPMENT_CATEGORY_LABELS: Record<EquipmentCategory, string> = {
  machine: 'Makine',
  cable: 'Kablo',
  free_weight: 'Serbest Ağırlık',
  bench_rack: 'Sehpa & Rack',
  bodyweight: 'Vücut Ağırlığı',
};

export const SET_TYPE_META = {
  N: { label: 'Normal', color: 'bg-slate-700/80 text-slate-200 border-slate-600' },
  W: { label: 'Isınma', color: 'bg-amber-500/20 text-amber-300 border-amber-500/40' },
  D: { label: 'Drop Set', color: 'bg-rose-500/20 text-rose-300 border-rose-500/40' },
  SS: { label: 'Süperset', color: 'bg-violet-500/20 text-violet-300 border-violet-500/40' },
  F: { label: 'Tükeniş', color: 'bg-orange-500/20 text-orange-300 border-orange-500/40' },
} as const;
