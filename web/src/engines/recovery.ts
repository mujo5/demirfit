import { ALL_MUSCLES, EXERCISE_MAP } from '@/data/catalog';
import type { Exercise, MuscleId, ProgramDay, WorkoutSession } from '@/types/models';

export interface MuscleRecoveryInfo {
  muscle: MuscleId;
  readinessPercent: number; // 0..100
  hoursSinceTrained: number | null;
  status: 'Hazır' | 'Toparlanıyor' | 'Yorgun';
  lastSets: number;
}

const LARGE_MUSCLES = new Set<MuscleId>([
  'quads',
  'hamstrings',
  'glutes',
  'lats',
  'chest',
  'upper_chest',
  'lower_back',
  'upper_back',
]);

export function calculateMuscleRecovery(
  sessions: WorkoutSession[],
  customExercises: Exercise[] = [],
  nowMs: number = Date.now(),
): Record<MuscleId, MuscleRecoveryInfo> {
  const customMap = Object.fromEntries(customExercises.map((e) => [e.id, e]));
  const lookup = (id: string) => EXERCISE_MAP[id] ?? customMap[id];

  const completed = sessions
    .filter((s) => s.endedAt)
    .sort((a, b) => new Date(b.endedAt ?? b.startedAt).getTime() - new Date(a.endedAt ?? a.startedAt).getTime());

  const fatigue: Record<MuscleId, number> = Object.fromEntries(ALL_MUSCLES.map((m) => [m, 0])) as Record<MuscleId, number>;
  const lastTrainedAt: Partial<Record<MuscleId, number>> = {};
  const lastSetsMap: Record<MuscleId, number> = Object.fromEntries(ALL_MUSCLES.map((m) => [m, 0])) as Record<MuscleId, number>;

  for (const session of completed) {
    const endMs = new Date(session.endedAt ?? session.startedAt).getTime();
    const hoursAgo = Math.max(0, (nowMs - endMs) / 3_600_000);
    if (hoursAgo > 120) continue; // fully recovered after 5 days

    for (const exLog of session.exercises) {
      const ex = lookup(exLog.exerciseId);
      if (!ex) continue;
      const working = exLog.sets.filter((s) => s.completed && s.type !== 'W');
      if (working.length === 0) continue;

      const avgRpe =
        working.reduce((sum, s) => sum + (s.rpe ?? 8), 0) / working.length;
      const rpeFactor = avgRpe >= 9 ? 1.25 : avgRpe >= 8 ? 1.0 : 0.8;

      const apply = (m: MuscleId, weight: number) => {
        const baseHours = LARGE_MUSCLES.has(m) ? 60 : 36;
        const recoveryWindow = baseHours * (0.75 + Math.min(0.7, working.length * 0.08)) * rpeFactor;
        const remainingRatio = Math.max(0, 1 - hoursAgo / recoveryWindow);
        fatigue[m] += remainingRatio * weight * (working.length * 14);
        if (lastTrainedAt[m] === undefined || endMs > lastTrainedAt[m]!) {
          lastTrainedAt[m] = endMs;
        }
        if (hoursAgo <= 96) {
          lastSetsMap[m] += Math.round(working.length * weight * 10) / 10;
        }
      };

      ex.primaryMuscles.forEach((m) => apply(m, 1.0));
      ex.secondaryMuscles.forEach((m) => apply(m, 0.5));
    }
  }

  const out = {} as Record<MuscleId, MuscleRecoveryInfo>;
  for (const m of ALL_MUSCLES) {
    const readiness = Math.max(5, Math.min(100, Math.round(100 - fatigue[m])));
    const hoursSince =
      lastTrainedAt[m] !== undefined
        ? Math.round((nowMs - lastTrainedAt[m]!) / 3_600_000)
        : null;
    const status: MuscleRecoveryInfo['status'] =
      readiness >= 80 ? 'Hazır' : readiness >= 50 ? 'Toparlanıyor' : 'Yorgun';
    out[m] = {
      muscle: m,
      readinessPercent: readiness,
      hoursSinceTrained: hoursSince,
      status,
      lastSets: Math.round(lastSetsMap[m] * 10) / 10,
    };
  }
  return out;
}

export interface RecommendedDayResult {
  day: ProgramDay;
  avgReadiness: number;
  index: number;
}

export function recommendBestNextDay(
  days: ProgramDay[],
  recoveryMap: Record<MuscleId, MuscleRecoveryInfo>,
  customExercises: Exercise[] = [],
): RecommendedDayResult | null {
  if (days.length === 0) return null;
  const customMap = Object.fromEntries(customExercises.map((e) => [e.id, e]));
  const lookup = (id: string) => EXERCISE_MAP[id] ?? customMap[id];

  let best: RecommendedDayResult | null = null;
  days.forEach((day, index) => {
    const primarySet = new Set<MuscleId>();
    day.exercises.forEach((pe) => {
      const ex = lookup(pe.exerciseId);
      if (ex && ex.category !== 'bodyweight') {
        ex.primaryMuscles.forEach((m) => primarySet.add(m));
      }
    });
    const list = Array.from(primarySet);
    const avg =
      list.length === 0
        ? 100
        : Math.round(list.reduce((sum, m) => sum + (recoveryMap[m]?.readinessPercent ?? 100), 0) / list.length);
    if (!best || avg > best.avgReadiness) {
      best = { day, avgReadiness: avg, index };
    }
  });
  return best;
}
