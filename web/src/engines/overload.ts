import type { Exercise, WorkoutSession } from '@/types/models';

export interface OverloadSuggestion {
  type: 'weight_up' | 'reps_up' | 'maintain' | 'deload';
  suggestedWeight: number;
  suggestedReps: number;
  previousWeight: number;
  previousReps: number;
  previousRpe?: number;
  previous1RM: number;
  reason: string;
}

export function estimated1RM(weight: number, reps: number): number {
  if (weight <= 0 || reps <= 0) return 0;
  if (reps === 1) return Math.round(weight * 10) / 10;
  return Math.round(weight * (1 + reps / 30) * 10) / 10;
}

function parseRepRange(repRange: string): { min: number; max: number } {
  const nums = repRange.match(/\d+/g);
  if (!nums || nums.length === 0) return { min: 8, max: 12 };
  if (nums.length === 1) {
    const n = Number(nums[0]);
    return { min: n, max: n };
  }
  return { min: Number(nums[0]), max: Number(nums[1]) };
}

function roundToStep(value: number, step: number): number {
  return Math.round(value / step) * step;
}

export function getOverloadSuggestion(
  exercise: Exercise,
  sessions: WorkoutSession[],
): OverloadSuggestion | null {
  const sorted = [...sessions]
    .filter((s) => s.endedAt)
    .sort((a, b) => (b.startedAt > a.startedAt ? 1 : -1));

  for (const session of sorted) {
    const log = session.exercises.find((e) => e.exerciseId === exercise.id);
    if (!log) continue;
    const workingSets = log.sets.filter((st) => st.completed && st.type !== 'W' && st.reps > 0);
    if (workingSets.length === 0) continue;

    // Pick best set by estimated 1RM (or reps for bodyweight)
    const best = workingSets.reduce((acc, cur) => {
      const accScore = estimated1RM(acc.weight, acc.reps) || acc.reps;
      const curScore = estimated1RM(cur.weight, cur.reps) || cur.reps;
      return curScore > accScore ? cur : acc;
    });

    const { min, max } = parseRepRange(log.targetReps || exercise.defaultRepRange);
    const isCompound = exercise.category === 'compound';
    const step = best.weight >= 60 && isCompound ? 2.5 : best.weight >= 10 ? 2.5 : 1.25;
    const prev1RM = estimated1RM(best.weight, best.reps);
    const rpe = best.rpe;

    if (best.weight === 0) {
      return {
        type: 'reps_up',
        suggestedWeight: 0,
        suggestedReps: best.reps + 1,
        previousWeight: 0,
        previousReps: best.reps,
        previousRpe: rpe,
        previous1RM: 0,
        reason: `Geçen seansta ${best.reps} tekrar yaptın; bugün +1 tekrar hedefle.`,
      };
    }

    if (rpe !== undefined && rpe >= 9.5 && best.reps < min) {
      const reduced = Math.max(0, roundToStep(best.weight * 0.925, step));
      return {
        type: 'deload',
        suggestedWeight: reduced,
        suggestedReps: min,
        previousWeight: best.weight,
        previousReps: best.reps,
        previousRpe: rpe,
        previous1RM: prev1RM,
        reason: `Son set çok zorladı (RPE ${rpe}). Form ve hacim için ${reduced} kg ile ${min} tekrara odaklan.`,
      };
    }

    if (best.reps >= max && (rpe === undefined || rpe <= 8.5)) {
      const nextWeight = roundToStep(best.weight + step, 1.25);
      return {
        type: 'weight_up',
        suggestedWeight: nextWeight,
        suggestedReps: min,
        previousWeight: best.weight,
        previousReps: best.reps,
        previousRpe: rpe,
        previous1RM: prev1RM,
        reason: `Hedef üst sınırı (${max} tekrar) kontrollü geçildi. +${step} kg artış zamanı!`,
      };
    }

    if (rpe !== undefined && rpe >= 9 && best.reps >= max) {
      return {
        type: 'maintain',
        suggestedWeight: best.weight,
        suggestedReps: best.reps,
        previousWeight: best.weight,
        previousReps: best.reps,
        previousRpe: rpe,
        previous1RM: prev1RM,
        reason: `Üst tekrara RPE ${rpe} ile ulaştın; ağırlığı koruyup daha düşük eforla sabitle.`,
      };
    }

    const nextReps = Math.min(max, best.reps + 1);
    return {
      type: 'reps_up',
      suggestedWeight: best.weight,
      suggestedReps: nextReps,
      previousWeight: best.weight,
      previousReps: best.reps,
      previousRpe: rpe,
      previous1RM: prev1RM,
      reason: `Aynı ağırlıkta (${best.weight} kg) +1 tekrar ekleyerek yüklemeyi sürdür.`,
    };
  }

  return null;
}

export interface PlateBreakdown {
  targetKg: number;
  barKg: number;
  perSideKg: number;
  plates: Array<{ weight: number; count: number }>;
  remainderKg: number;
}

const STANDARD_PLATES = [25, 20, 15, 10, 5, 2.5, 1.25];

export function calculatePlates(targetKg: number, barKg = 20): PlateBreakdown {
  if (targetKg <= barKg) {
    return { targetKg, barKg, perSideKg: 0, plates: [], remainderKg: 0 };
  }
  const perSideRaw = (targetKg - barKg) / 2;
  let remaining = perSideRaw;
  const plates: Array<{ weight: number; count: number }> = [];

  for (const plate of STANDARD_PLATES) {
    const count = Math.floor((remaining + 1e-6) / plate);
    if (count > 0) {
      plates.push({ weight: plate, count });
      remaining -= count * plate;
    }
  }

  return {
    targetKg,
    barKg,
    perSideKg: Math.round(perSideRaw * 100) / 100,
    plates,
    remainderKg: Math.round(remaining * 2 * 100) / 100,
  };
}
