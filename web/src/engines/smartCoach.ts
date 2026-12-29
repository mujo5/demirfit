import { buildExerciseMap, MUSCLE_LABELS } from '@/data/catalog';
import { calculateRollingWeightAverage } from '@/engines/analytics';
import { getOverloadSuggestion, type OverloadSuggestion } from '@/engines/overload';
import { calculateMuscleRecovery } from '@/engines/recovery';
import { calculateSEReadiness } from '@/engines/seReadiness';
import { calculateWeeklyMuscleVolume } from '@/engines/volume';
import type {
  BodyMeasurement,
  Exercise,
  MuscleId,
  NutritionTargets,
  Program,
  ProgramDay,
  UserBiometrics,
  WatchSEReadinessInput,
  WorkoutSession,
} from '@/types/models';

export interface AdaptiveDayRecommendation {
  day: ProgramDay;
  avgReadinessPct: number;
  undertrainedMusclesTR: string[];
  reasonTR: string;
  readinessScore: number;
  loadScaleMultiplier: number;
  setDelta: number;
  autoRegulatedNoteTR: string | null;
}

export interface DailyNutritionPrescription {
  isTrainingDay: boolean;
  modeLabelTR: string;
  calories: number;
  proteinG: number;
  carbsG: number;
  fatG: number;
  waterMl: number;
  coachNoteTR: string;
}

export interface WeeklyCoachReport {
  activeDays7d: number;
  workingSets7d: number;
  weeklyWeightDeltaKg: number | null;
  calorieAdjustmentKcal: number;
  laggingMusclesTR: string[];
  headlineTR: string;
  actionNoteTR: string;
}

const MAJOR_MUSCLES: MuscleId[] = [
  'chest',
  'lats',
  'upper_back',
  'quads',
  'hamstrings',
  'glutes',
  'side_delts',
];

export function recommendAdaptiveNextDay(
  program: Program,
  sessions: WorkoutSession[],
  readinessInput?: WatchSEReadinessInput,
  customExercises: Exercise[] = [],
  nowMs = Date.now(),
): AdaptiveDayRecommendation {
  const exerciseMap = buildExerciseMap(customExercises);
  const recovery = calculateMuscleRecovery(sessions, customExercises, nowMs);
  const volume = calculateWeeklyMuscleVolume(sessions, 7, customExercises);
  const readiness = calculateSEReadiness(
    readinessInput ?? {
      date: new Date(nowMs).toISOString().slice(0, 10),
      hrvMs: 54,
      restingHrBpm: 58,
      sleepHours: 7.5,
      baselineHrvMs: 50,
      baselineRhrBpm: 59,
    },
  );

  const recentDayIds = new Set(
    sessions
      .filter((s) => {
        if (!s.endedAt) return false;
        const endMs = new Date(s.endedAt).getTime();
        return Number.isFinite(endMs) && nowMs - endMs < 36 * 3_600_000;
      })
      .map((s) => s.dayId),
  );

  let bestDay = program.days[0];
  let bestScore = -Infinity;
  let bestAvgReadiness = 100;
  let bestUndertrained: string[] = [];
  let bestWasRecent = false;

  for (const day of program.days) {
    const primaries = new Set<MuscleId>();
    for (const pe of day.exercises) {
      const ex = exerciseMap[pe.exerciseId];
      if (!ex) continue;
      for (const m of ex.primaryMuscles) primaries.add(m);
    }
    const list = primaries.size > 0 ? [...primaries] : (['chest'] as MuscleId[]);
    const avgReadiness = Math.round(
      list.reduce((sum, m) => sum + (recovery[m]?.readinessPercent ?? 100), 0) / list.length,
    );
    const undertrainedIds = list.filter((m) => (volume[m]?.sets ?? 0) < 8);
    const deficitBonus = (undertrainedIds.length / list.length) * 14;
    const isRecent = recentDayIds.has(day.id);
    const score = avgReadiness + deficitBonus - (isRecent ? 22 : 0);

    if (score > bestScore) {
      bestScore = score;
      bestDay = day;
      bestAvgReadiness = avgReadiness;
      bestUndertrained = undertrainedIds.slice(0, 2).map((m) => MUSCLE_LABELS[m]);
      bestWasRecent = isRecent;
    }
  }

  const lowReadiness = readiness.score < 65;
  const loadScaleMultiplier = lowReadiness ? 0.88 : 1.0;
  const setDelta = lowReadiness ? -1 : 0;
  const autoRegulatedNoteTR = lowReadiness
    ? `Sabah hazırlık düşük (${readiness.score}/100): Ağırlıklar %88'e, setler -1'e yumuşatıldı.`
    : null;

  let reasonTR: string;
  if (bestUndertrained.length > 0) {
    reasonTR = `%${bestAvgReadiness} toparlandı; bu hafta eksik kalan ${bestUndertrained.join(' ve ')} hacmini dengeler.`;
  } else if (bestWasRecent) {
    reasonTR = `Tüm günler yakın zamanda çalışıldı; en taze seçenek %${bestAvgReadiness} hazır.`;
  } else {
    reasonTR = `Kasların %${bestAvgReadiness} dinlendi; bugün en verimli seans bu.`;
  }

  return {
    day: bestDay,
    avgReadinessPct: bestAvgReadiness,
    undertrainedMusclesTR: bestUndertrained,
    reasonTR,
    readinessScore: readiness.score,
    loadScaleMultiplier,
    setDelta,
    autoRegulatedNoteTR,
  };
}

export function getAdjustedOverloadSuggestion(
  exercise: Exercise,
  sessions: WorkoutSession[],
  readinessScore: number,
  bypassAutoReg = false,
): OverloadSuggestion | null {
  const base = getOverloadSuggestion(exercise, sessions);
  if (!base) return null;
  if (bypassAutoReg || readinessScore >= 65 || base.suggestedWeight <= 0) {
    return base;
  }
  const scaled = Math.max(0, Math.round((base.suggestedWeight * 0.88) / 2.5) * 2.5);
  return {
    ...base,
    type: 'deload',
    suggestedWeight: scaled,
    reason: `${base.reason} Düşük hazırlık (${readinessScore}/100) için ${scaled} kg önerildi.`,
  };
}

export function getDailyNutritionPrescription(
  biometrics: UserBiometrics,
  baseTargets: NutritionTargets,
  isStrengthDay: boolean,
  hadCardioOrSwim: boolean,
  saunaCount: number,
): DailyNutritionPrescription {
  const proteinG = Math.max(baseTargets.proteinG, Math.round(biometrics.weightKg * 2.0));
  let calories: number;
  let carbsG: number;
  let modeLabelTR: string;
  let baseNote: string;

  if (isStrengthDay) {
    calories = baseTargets.calories + 150;
    carbsG = Math.round(baseTargets.carbsG * 1.15);
    modeLabelTR = 'Antrenman Günü (+%15 Karb)';
    baseNote = 'Kuvvet seansı için glikojen ve protein yüksek tutuldu.';
  } else {
    calories = Math.max(1600, baseTargets.calories - 150);
    carbsG = Math.max(80, Math.round(baseTargets.carbsG * 0.8));
    modeLabelTR = 'Dinlenme Günü (-300 kcal)';
    baseNote = 'Yağ yakımını desteklemek için karbonhidrat kontrollü azaltıldı.';
  }

  const fatG = Math.max(45, Math.round((calories - proteinG * 4 - carbsG * 4) / 9));
  const rawWater =
    baseTargets.waterMl +
    (isStrengthDay ? 600 : 0) +
    (hadCardioOrSwim ? 350 : 0) +
    Math.max(0, saunaCount) * 400;
  const waterMl = Math.round(rawWater / 250) * 250;
  const extra = waterMl - baseTargets.waterMl;

  return {
    isTrainingDay: isStrengthDay,
    modeLabelTR,
    calories,
    proteinG,
    carbsG,
    fatG,
    waterMl,
    coachNoteTR: baseNote + (extra > 0 ? ` Su hedefi aktiviteye göre +${extra} ml artırıldı.` : ''),
  };
}

export function buildWeeklyCoachReport(
  sessions: WorkoutSession[],
  measurements: BodyMeasurement[],
  customExercises: Exercise[] = [],
  nowMs = Date.now(),
): WeeklyCoachReport {
  const weekAgo = nowMs - 7 * 86_400_000;
  const twoWeeksAgo = nowMs - 14 * 86_400_000;

  const recent = sessions.filter((s) => {
    if (!s.endedAt) return false;
    const endMs = new Date(s.endedAt).getTime();
    return endMs >= weekAgo && endMs <= nowMs;
  });

  const activeDays7d = new Set(recent.map((s) => s.startedAt.slice(0, 10))).size;
  const workingSets7d = recent.reduce(
    (sum, s) =>
      sum + s.exercises.reduce((es, e) => es + e.sets.filter((st) => st.completed && st.type !== 'W').length, 0),
    0,
  );

  const volume = calculateWeeklyMuscleVolume(sessions, 7, customExercises);
  const laggingMusclesTR = MAJOR_MUSCLES
    .filter((m) => (volume[m]?.sets ?? 0) < 6)
    .sort((a, b) => (volume[a]?.sets ?? 0) - (volume[b]?.sets ?? 0))
    .slice(0, 3)
    .map((m) => MUSCLE_LABELS[m]);

  const rolling = calculateRollingWeightAverage(measurements, 7).filter((pt) => {
    const ms = new Date(pt.date).getTime();
    return ms >= twoWeeksAgo && ms <= nowMs;
  });

  let weeklyWeightDeltaKg: number | null = null;
  if (rolling.length >= 2) {
    const firstMs = new Date(rolling[0].date).getTime();
    const lastMs = new Date(rolling[rolling.length - 1].date).getTime();
    if (lastMs - firstMs >= 4 * 86_400_000) {
      const spanDays = Math.max(4, (lastMs - firstMs) / 86_400_000);
      const raw = (rolling[rolling.length - 1].rollingAvgKg - rolling[0].rollingAvgKg) * (7 / spanDays);
      weeklyWeightDeltaKg = Math.round(raw * 100) / 100;
    }
  }

  let calorieAdjustmentKcal = 0;
  let headlineTR: string;
  const actions: string[] = [];

  if (weeklyWeightDeltaKg !== null) {
    if (weeklyWeightDeltaKg > 0.15) {
      calorieAdjustmentKcal = -150;
      headlineTR = `Haftalık Kilo Artışı (+${weeklyWeightDeltaKg.toFixed(2)} kg)`;
      actions.push('Rekompozisyon için günlük kaloriyi -150 kcal azalt, proteini sabit tut.');
    } else if (weeklyWeightDeltaKg < -0.7) {
      calorieAdjustmentKcal = 100;
      headlineTR = `Hızlı Kilo Düşüşü (${weeklyWeightDeltaKg.toFixed(2)} kg)`;
      actions.push('Kas kaybını önlemek için günlük kaloriyi +100 kcal artır.');
    } else {
      const sign = weeklyWeightDeltaKg >= 0 ? '+' : '';
      headlineTR = `İdeal Rekompozisyon Hızı (${sign}${weeklyWeightDeltaKg.toFixed(2)} kg/hf)`;
      actions.push('Kalori hedefin yerinde; ağırlıklarda çift progresyona devam et.');
    }
  } else if (activeDays7d >= 3) {
    headlineTR = `Haftalık Düzen Güçlü (${activeDays7d} Gün)`;
    actions.push('Daha net kalori ayarı için haftada en az 2 kez tartı ölçümü ekle.');
  } else {
    headlineTR = `Haftalık Hacim Geliştirilebilir (${activeDays7d} Gün)`;
    actions.push('Bu hafta en az 3 kuvvet seansı ve 2 tartı ölçümü hedefle.');
  }

  if (laggingMusclesTR.length > 0) {
    actions.push(`Eksik hacim: ${laggingMusclesTR.join(', ')}. Sıradaki seansta öncelik ver.`);
  }

  return {
    activeDays7d,
    workingSets7d,
    weeklyWeightDeltaKg,
    calorieAdjustmentKcal,
    laggingMusclesTR,
    headlineTR,
    actionNoteTR: actions.join(' '),
  };
}
