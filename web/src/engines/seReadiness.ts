import type { WatchSEReadinessInput } from '@/types/models';

export interface SEReadinessReport {
  score: number; // 0..100
  tier: 'Tam Yük' | 'Kontrollü' | 'Aktif Toparlanma';
  loadMultiplier: number;
  coachNoteTR: string;
  hrvDeltaPct: number;
  rhrDeltaBpm: number;
}

export function calculateSEReadiness(
  input: WatchSEReadinessInput,
  previousStrainScore = 0,
): SEReadinessReport {
  const baseHrv = Math.max(15, input.baselineHrvMs ?? 50);
  const baseRhr = Math.max(35, input.baselineRhrBpm ?? 60);

  const hrvDeltaPct = Math.round(((input.hrvMs - baseHrv) / baseHrv) * 100);
  const rhrDeltaBpm = Math.round((input.restingHrBpm - baseRhr) * 10) / 10;

  // Component scores centered cleanly around 0..100
  const hrvScore = Math.max(0, Math.min(100, 72 + hrvDeltaPct * 1.1));
  const rhrScore = Math.max(0, Math.min(100, 76 - rhrDeltaBpm * 4.5));
  const sleepScore =
    input.sleepHours >= 7.5
      ? Math.min(100, 88 + (input.sleepHours - 7.5) * 10)
      : Math.max(15, (input.sleepHours / 7.5) * 88);
  const strainPenalty = Math.max(0, Math.min(18, (previousStrainScore - 50) * 0.35));

  const raw = hrvScore * 0.4 + rhrScore * 0.25 + sleepScore * 0.35 - strainPenalty;
  const score = Math.max(0, Math.min(100, Math.round(raw)));

  if (score >= 78) {
    return {
      score,
      tier: 'Tam Yük',
      loadMultiplier: 1.0,
      coachNoteTR: 'HRV, dinlenme nabzı ve uyku çok iyi. Bugün progresif yükleme veya PR denemesi için ideal gün.',
      hrvDeltaPct,
      rhrDeltaBpm,
    };
  }
  if (score >= 55) {
    return {
      score,
      tier: 'Kontrollü',
      loadMultiplier: 0.92,
      coachNoteTR: 'Hazırlık orta düzeyde. Planlanan hareketleri koru ancak RPE 8 bandını aşmadan teknik odaklı çalış.',
      hrvDeltaPct,
      rhrDeltaBpm,
    };
  }
  return {
    score,
    tier: 'Aktif Toparlanma',
    loadMultiplier: 0.82,
    coachNoteTR: 'Toparlanma sinyalleri düşük (HRV/uyku/nabız). Ağırlıkları %82 tutabilir veya Berlika Bölge 2 / havuz yapabilirsin.',
    hrvDeltaPct,
    rhrDeltaBpm,
  };
}

export interface SwimSwolfResult {
  laps: number;
  pacePer100mSec: number | null;
  swolf: number | null;
  efficiencyTR: string;
}

export function calculateSwimSwolf(
  meters: number,
  elapsedSeconds: number,
  strokeCount: number,
  poolLengthM = 25,
): SwimSwolfResult {
  const safePool = Math.max(10, poolLengthM);
  const laps = Math.max(0, Math.floor(meters / safePool));
  const pacePer100mSec =
    meters >= safePool && elapsedSeconds > 0
      ? Math.round(elapsedSeconds / (meters / 100))
      : null;

  if (laps <= 0 || elapsedSeconds <= 0 || strokeCount <= 0) {
    return {
      laps,
      pacePer100mSec,
      swolf: null,
      efficiencyTR: 'SWOLF için kulaç verisi bekleniyor',
    };
  }

  const avgLapSeconds = elapsedSeconds / laps;
  const avgStrokesPerLap = strokeCount / laps;
  const swolf = Math.round(avgLapSeconds + avgStrokesPerLap);

  const efficiencyTR =
    swolf <= 38 ? 'Elit / Verimli' : swolf <= 48 ? 'İyi' : 'Teknik Geliştirilebilir';

  return {
    laps,
    pacePer100mSec,
    swolf,
    efficiencyTR,
  };
}

export interface Zone2LockResult {
  lowerBpm: number;
  upperBpm: number;
  inZone: boolean;
  cueTR: string;
  hapticHint: 'directionUp' | 'none' | 'retry';
}

export function evaluateZone2Lock(
  currentHr: number,
  age = 29,
  restingHr = 60,
): Zone2LockResult {
  const maxHr = Math.max(140, 220 - Math.max(14, age));
  const hrr = Math.max(1, maxHr - restingHr);
  const lowerBpm = Math.round(restingHr + hrr * 0.6);
  const upperBpm = Math.round(restingHr + hrr * 0.7);

  if (currentHr < lowerBpm) {
    return {
      lowerBpm,
      upperBpm,
      inZone: false,
      cueTR: 'Hızlan (↑)',
      hapticHint: 'directionUp',
    };
  }
  if (currentHr > upperBpm) {
    return {
      lowerBpm,
      upperBpm,
      inZone: false,
      cueTR: 'Yavaşla (↓)',
      hapticHint: 'retry',
    };
  }
  return {
    lowerBpm,
    upperBpm,
    inZone: true,
    cueTR: 'Hedef Bölge 2 ✓',
    hapticHint: 'none',
  };
}

export interface SEBatteryEstimate {
  drainPercent: number;
  savedPercent: number;
}

export function estimateSEBatteryDrain(
  durationMinutes: number,
  mode: 'strength' | 'swim' | 'zone2' | 'sauna',
  motionSleepEnabled: boolean,
): SEBatteryEstimate {
  const mins = Math.max(0, durationMinutes);
  const basePerHour =
    mode === 'swim' ? 14 : mode === 'zone2' ? 12 : mode === 'sauna' ? 10 : 13;
  const fullDrain = (mins / 60) * basePerHour;
  const savings = mode === 'strength' && motionSleepEnabled ? (mins / 60) * 4 : 0;
  const drainPercent = Math.max(0, Math.round(fullDrain - savings));
  const savedPercent = Math.max(0, Math.round(savings));
  return { drainPercent, savedPercent };
}
