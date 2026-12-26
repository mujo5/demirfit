import { MUSCLE_LABELS } from '@/data/catalog';
import { calculateSessionTonnage, type MuscleVolumeInfo } from '@/engines/volume';
import type {
  BodyMeasurement,
  CardioRecoveryLog,
  MuscleId,
  NutritionEntry,
  NutritionTargets,
  WorkoutSession,
} from '@/types/models';

export interface MuscleBalanceReport {
  pushSets: number;
  pullSets: number;
  pushPullRatio: number;
  pushPullStatus: 'Dengeli' | 'İtiş Baskın' | 'Çekiş Baskın' | 'Veri Az';
  quadSets: number;
  hamGluteSets: number;
  quadPosteriorRatio: number;
  legStatus: 'Dengeli' | 'Ön Bacak Baskın' | 'Arka Zincir Baskın' | 'Veri Az';
  weakestMuscles: MuscleId[];
  coachSummaryTR: string;
}

const KEY_BALANCE_MUSCLES: MuscleId[] = [
  'chest',
  'lats',
  'upper_back',
  'side_delts',
  'rear_delts',
  'quads',
  'hamstrings',
  'glutes',
  'biceps',
  'triceps',
  'calves',
  'abs',
];

function round1(val: number): number {
  return Math.round(val * 10) / 10;
}

export function calculateMuscleBalance(
  volumeMap: Record<MuscleId, MuscleVolumeInfo>,
): MuscleBalanceReport {
  const getSets = (m: MuscleId) => volumeMap[m]?.sets ?? 0;

  const pushSets = round1(
    getSets('chest') + getSets('upper_chest') + getSets('front_delts') + getSets('triceps'),
  );
  const pullSets = round1(
    getSets('lats') + getSets('upper_back') + getSets('rear_delts') + getSets('biceps'),
  );
  const pushPullRatio = pullSets === 0 ? (pushSets > 0 ? 9.9 : 1.0) : round1(pushSets / pullSets);

  let pushPullStatus: MuscleBalanceReport['pushPullStatus'] = 'Veri Az';
  if (pushSets + pullSets >= 4) {
    if (pushPullRatio > 1.25) pushPullStatus = 'İtiş Baskın';
    else if (pushPullRatio < 0.8) pushPullStatus = 'Çekiş Baskın';
    else pushPullStatus = 'Dengeli';
  }

  const quadSets = round1(getSets('quads'));
  const hamGluteSets = round1(getSets('hamstrings') + getSets('glutes'));
  const quadPosteriorRatio =
    hamGluteSets === 0 ? (quadSets > 0 ? 9.9 : 1.0) : round1(quadSets / hamGluteSets);

  let legStatus: MuscleBalanceReport['legStatus'] = 'Veri Az';
  if (quadSets + hamGluteSets >= 3) {
    if (quadPosteriorRatio > 1.3) legStatus = 'Ön Bacak Baskın';
    else if (quadPosteriorRatio < 0.7) legStatus = 'Arka Zincir Baskın';
    else legStatus = 'Dengeli';
  }

  const weakestMuscles = [...KEY_BALANCE_MUSCLES]
    .sort((a, b) => getSets(a) - getSets(b))
    .slice(0, 3);

  const notes: string[] = [];
  if (pushPullStatus === 'İtiş Baskın') {
    notes.push('İtiş hacmi çekişten yüksek — sırt ve arka omuz seti eklemek omuz sağlığını korur.');
  } else if (pushPullStatus === 'Çekiş Baskın') {
    notes.push('Çekiş hacmi yüksek — göğüs/omuz itiş dengesini gözden geçir.');
  } else if (pushPullStatus === 'Dengeli') {
    notes.push('İtiş / çekiş dengesi ideal aralıkta.');
  }

  if (legStatus === 'Ön Bacak Baskın') {
    notes.push('Arka bacak ve kalça hacmini biraz artırman önerilir.');
  } else if (legStatus === 'Arka Zincir Baskın') {
    notes.push('Ön bacak (quads) için ekstra set eklenebilir.');
  } else if (legStatus === 'Dengeli') {
    notes.push('Alt vücut ön / arka zincir oranı dengeli.');
  }

  if (notes.length === 0) {
    notes.push('Daha net denge analizi için haftada en az 2 antrenman kaydet.');
  } else if (weakestMuscles.length > 0) {
    notes.push(`Öncelik verilebilecekler: ${weakestMuscles.map((m) => MUSCLE_LABELS[m]).join(', ')}.`);
  }

  return {
    pushSets,
    pullSets,
    pushPullRatio,
    pushPullStatus,
    quadSets,
    hamGluteSets,
    quadPosteriorRatio,
    legStatus,
    weakestMuscles,
    coachSummaryTR: notes.join(' '),
  };
}

export interface SessionTonnagePoint {
  id: string;
  date: string;
  name: string;
  tonnage: number;
  workingSets: number;
}

export function calculateTonnageSeries(
  sessions: WorkoutSession[],
  limit = 8,
): SessionTonnagePoint[] {
  return [...sessions]
    .filter((s) => s.endedAt)
    .sort((a, b) => (a.startedAt > b.startedAt ? 1 : -1))
    .slice(-limit)
    .map((s) => {
      const workingSets = s.exercises.reduce(
        (sum, ex) => sum + ex.sets.filter((st) => st.completed && st.type !== 'W').length,
        0,
      );
      return {
        id: s.id,
        date: s.startedAt.slice(0, 10),
        name: s.name,
        tonnage: calculateSessionTonnage(s),
        workingSets,
      };
    });
}

export interface ActivityDayCell {
  date: string;
  weekdayShort: string;
  strengthCount: number;
  swimMeters: number;
  saunaCount: number;
  kind: 'strength' | 'recovery' | 'both' | 'rest';
}

const WEEKDAY_SHORT_TR = ['Pz', 'Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct'];

export function calculate28DayActivity(
  sessions: WorkoutSession[],
  cardioLogs: CardioRecoveryLog[],
  nowMs: number = Date.now(),
): ActivityDayCell[] {
  const strengthByDate: Record<string, number> = {};
  for (const s of sessions) {
    if (!s.endedAt) continue;
    const d = s.startedAt.slice(0, 10);
    strengthByDate[d] = (strengthByDate[d] ?? 0) + 1;
  }

  const swimByDate: Record<string, number> = {};
  const saunaByDate: Record<string, number> = {};
  for (const log of cardioLogs) {
    if (log.type === 'swim_25m') {
      swimByDate[log.date] = (swimByDate[log.date] ?? 0) + (log.meters ?? 0);
    } else if (log.type === 'sauna_hamam') {
      saunaByDate[log.date] = (saunaByDate[log.date] ?? 0) + 1;
    } else {
      saunaByDate[log.date] = (saunaByDate[log.date] ?? 0) + 1;
    }
  }

  const out: ActivityDayCell[] = [];
  for (let i = 27; i >= 0; i--) {
    const dt = new Date(nowMs - i * 86_400_000);
    const date = dt.toISOString().slice(0, 10);
    const strengthCount = strengthByDate[date] ?? 0;
    const swimMeters = swimByDate[date] ?? 0;
    const saunaCount = saunaByDate[date] ?? 0;
    const hasStrength = strengthCount > 0;
    const hasRecovery = swimMeters > 0 || saunaCount > 0;
    const kind: ActivityDayCell['kind'] =
      hasStrength && hasRecovery ? 'both' : hasStrength ? 'strength' : hasRecovery ? 'recovery' : 'rest';
    out.push({
      date,
      weekdayShort: WEEKDAY_SHORT_TR[dt.getUTCDay()],
      strengthCount,
      swimMeters,
      saunaCount,
      kind,
    });
  }
  return out;
}

export interface RollingWeightPoint {
  id: string;
  date: string;
  weightKg: number;
  rollingAvgKg: number;
}

export function calculateRollingWeightAverage(
  measurements: BodyMeasurement[],
  windowSize = 7,
): RollingWeightPoint[] {
  const sorted = [...measurements].sort((a, b) => (a.date > b.date ? 1 : -1));
  return sorted.map((m, idx) => {
    const start = Math.max(0, idx - windowSize + 1);
    const slice = sorted.slice(start, idx + 1);
    const avg = slice.reduce((sum, item) => sum + item.weightKg, 0) / slice.length;
    return {
      id: m.id,
      date: m.date,
      weightKg: m.weightKg,
      rollingAvgKg: Math.round(avg * 100) / 100,
    };
  });
}

export interface WeeklyNutritionAdherence {
  loggedDays: number;
  avgCalories: number;
  avgProteinG: number;
  proteinAdherencePct: number;
}

export function calculateWeeklyNutritionAdherence(
  entries: NutritionEntry[],
  targets: NutritionTargets,
  days = 7,
  nowMs: number = Date.now(),
): WeeklyNutritionAdherence {
  const cutoffDate = new Date(nowMs - (days - 1) * 86_400_000).toISOString().slice(0, 10);
  const byDate: Record<string, { cal: number; pro: number }> = {};

  for (const e of entries) {
    if (e.date < cutoffDate) continue;
    if (!byDate[e.date]) byDate[e.date] = { cal: 0, pro: 0 };
    byDate[e.date].cal += e.calories;
    byDate[e.date].pro += e.proteinG;
  }

  const vals = Object.values(byDate);
  if (vals.length === 0) {
    return { loggedDays: 0, avgCalories: 0, avgProteinG: 0, proteinAdherencePct: 0 };
  }

  const avgCalories = Math.round(vals.reduce((s, d) => s + d.cal, 0) / vals.length);
  const avgProteinG = Math.round(vals.reduce((s, d) => s + d.pro, 0) / vals.length);
  const proteinAdherencePct =
    targets.proteinG > 0 ? Math.min(100, Math.round((avgProteinG / targets.proteinG) * 100)) : 0;

  return {
    loggedDays: vals.length,
    avgCalories,
    avgProteinG,
    proteinAdherencePct,
  };
}
