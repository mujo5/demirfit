import { ALL_MUSCLES, buildExerciseMap } from '@/data/catalog';
import type { Exercise, MuscleId, WorkoutSession } from '@/types/models';
import { estimated1RM } from '@/engines/overload';

export type VolumeStatus = 'Eksik' | 'Bakım' | 'Optimal' | 'Yüksek';

export interface MuscleVolumeInfo {
  muscle: MuscleId;
  sets: number;
  status: VolumeStatus;
}

export function getVolumeStatus(sets: number): VolumeStatus {
  if (sets < 4) return 'Eksik';
  if (sets < 8) return 'Bakım';
  if (sets <= 18) return 'Optimal';
  return 'Yüksek';
}

export function calculateWeeklyMuscleVolume(
  sessions: WorkoutSession[],
  days = 7,
  customExercises: Exercise[] = [],
): Record<MuscleId, MuscleVolumeInfo> {
  const cutoff = Date.now() - days * 24 * 60 * 60 * 1000;
  const exerciseMap = buildExerciseMap(customExercises);
  const totals: Record<MuscleId, number> = Object.fromEntries(
    ALL_MUSCLES.map((m) => [m, 0]),
  ) as Record<MuscleId, number>;

  for (const session of sessions) {
    if (!session.endedAt) continue;
    if (new Date(session.startedAt).getTime() < cutoff) continue;

    for (const exLog of session.exercises) {
      const exercise = exerciseMap[exLog.exerciseId];
      if (!exercise) continue;
      const workingSets = exLog.sets.filter((s) => s.completed && s.type !== 'W').length;
      if (workingSets === 0) continue;

      for (const m of exercise.primaryMuscles) {
        totals[m] += workingSets * 1;
      }
      for (const m of exercise.secondaryMuscles) {
        totals[m] += workingSets * 0.5;
      }
    }
  }

  const out = {} as Record<MuscleId, MuscleVolumeInfo>;
  for (const m of ALL_MUSCLES) {
    const sets = Math.round(totals[m] * 10) / 10;
    out[m] = { muscle: m, sets, status: getVolumeStatus(sets) };
  }
  return out;
}

export interface ExercisePR {
  exerciseId: string;
  maxWeight: number;
  maxWeightReps: number;
  max1RM: number;
  maxSetVolume: number;
  bestDate: string;
}

export function calculatePersonalRecords(sessions: WorkoutSession[]): Record<string, ExercisePR> {
  const map: Record<string, ExercisePR> = {};

  for (const session of sessions) {
    if (!session.endedAt) continue;
    const date = session.startedAt.slice(0, 10);

    for (const exLog of session.exercises) {
      for (const s of exLog.sets) {
        if (!s.completed || s.type === 'W' || s.reps <= 0) continue;
        const e1rm = estimated1RM(s.weight, s.reps);
        const vol = s.weight * s.reps;
        const existing = map[exLog.exerciseId];
        if (!existing) {
          map[exLog.exerciseId] = {
            exerciseId: exLog.exerciseId,
            maxWeight: s.weight,
            maxWeightReps: s.reps,
            max1RM: e1rm,
            maxSetVolume: vol,
            bestDate: date,
          };
        } else {
          if (s.weight > existing.maxWeight || (s.weight === existing.maxWeight && s.reps > existing.maxWeightReps)) {
            existing.maxWeight = s.weight;
            existing.maxWeightReps = s.reps;
          }
          if (e1rm > existing.max1RM) {
            existing.max1RM = e1rm;
            existing.bestDate = date;
          }
          if (vol > existing.maxSetVolume) {
            existing.maxSetVolume = vol;
          }
        }
      }
    }
  }

  return map;
}

export function get1RMHistory(
  sessions: WorkoutSession[],
  exerciseId: string,
): Array<{ date: string; e1rm: number; weight: number; reps: number }> {
  return [...sessions]
    .filter((s) => s.endedAt)
    .sort((a, b) => (a.startedAt > b.startedAt ? 1 : -1))
    .map((s) => {
      const log = s.exercises.find((e) => e.exerciseId === exerciseId);
      if (!log) return null;
      const working = log.sets.filter((st) => st.completed && st.type !== 'W' && st.reps > 0);
      if (working.length === 0) return null;
      const best = working.reduce((acc, cur) =>
        estimated1RM(cur.weight, cur.reps) > estimated1RM(acc.weight, acc.reps) ? cur : acc,
      );
      return {
        date: s.startedAt.slice(0, 10),
        e1rm: estimated1RM(best.weight, best.reps),
        weight: best.weight,
        reps: best.reps,
      };
    })
    .filter((x): x is NonNullable<typeof x> => x !== null);
}

export function calculateSessionTonnage(session: WorkoutSession): number {
  let total = 0;
  for (const ex of session.exercises) {
    for (const st of ex.sets) {
      if (st.completed && st.type !== 'W') {
        total += st.weight * st.reps;
      }
    }
  }
  return Math.round(total);
}

export function calculateStreakDays(sessions: WorkoutSession[]): number {
  const days = new Set(
    sessions.filter((s) => s.endedAt).map((s) => s.startedAt.slice(0, 10)),
  );
  if (days.size === 0) return 0;
  const now = new Date();
  let count = 0;
  // Count active workout days in the last 7 days as weekly count
  for (let i = 0; i < 7; i++) {
    const d = new Date(now.getTime() - i * 86400000).toISOString().slice(0, 10);
    if (days.has(d)) count++;
  }
  return count;
}
