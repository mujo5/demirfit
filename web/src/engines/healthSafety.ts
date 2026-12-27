import type { CardioHealthSnapshot, WatchSEReadinessInput } from '@/types/models';

export interface BloodPressureAssessment {
  category: string;
  severity: 'normal' | 'normal_high' | 'elevated' | 'high' | 'critical';
  avoidValsalva: boolean;
  preferZone2: boolean;
  pauseIntenseTraining: boolean;
  workoutGuidanceTR: string;
}

/**
 * Tıbbi tanı değildir; üst kol manşonlu tansiyon aleti kayıtlarını
 * güvenli antrenman nefes/yük önerisine çevirir.
 */
export function evaluateBloodPressure(
  systolic: number,
  diastolic: number,
): BloodPressureAssessment {
  if (systolic >= 180 || diastolic >= 120) {
    return {
      category: 'Çok Yüksek — Antrenmanı Ertele',
      severity: 'critical',
      avoidValsalva: true,
      preferZone2: true,
      pauseIntenseTraining: true,
      workoutGuidanceTR:
        'Bugün ağır antrenmanı ertele, dinlenip ölçümü tekrarla. Baş dönmesi, göğüs ağrısı veya nefes darlığı varsa tıbbi destek al.',
    };
  }
  if (systolic >= 140 || diastolic >= 90) {
    return {
      category: 'Yüksek (Dikkat)',
      severity: 'high',
      avoidValsalva: true,
      preferZone2: true,
      pauseIntenseTraining: false,
      workoutGuidanceTR:
        'Nefesi kilitlemeden (Valsalva yok) akıcı çalış; yüksek yoğunluk yerine Bölge 2 yürüyüş/eliptik ve RPE ≤ 7.5 tercih et. Sauna önerilmez.',
    };
  }
  if (systolic >= 130 || diastolic >= 80) {
    return {
      category: 'Yükselmiş',
      severity: 'elevated',
      avoidValsalva: true,
      preferZone2: false,
      pauseIntenseTraining: false,
      workoutGuidanceTR:
        'Ağırlık kaldırırken düzenli nefes ver (nefesi tutma), 10–15 tekrar ve RPE ≤ 8 bandını koru; bitişte 2 dk 4-4-6 nefes yap.',
    };
  }
  if (systolic >= 120 && diastolic < 80) {
    return {
      category: 'Yüksek-Normal',
      severity: 'normal_high',
      avoidValsalva: false,
      preferZone2: false,
      pauseIntenseTraining: false,
      workoutGuidanceTR:
        'Normal antrenman yapılabilir. Haftalık Bölge 2 aerobik seans ve düzenli uyku uzun vadeli dengeyi destekler.',
    };
  }
  return {
    category: 'Normal',
    severity: 'normal',
    avoidValsalva: false,
    preferZone2: false,
    pauseIntenseTraining: false,
    workoutGuidanceTR:
      'Egzersiz açısından uygun aralıkta. Planlanan program ve kontrollü nefesle devam edebilirsin.',
  };
}

export interface CardioHealthEvaluation {
  hrrLabelTR: string;
  vo2LabelTR: string;
  summaryTR: string;
}

export function evaluateCardioHealth(
  snapshot?: CardioHealthSnapshot,
): CardioHealthEvaluation {
  const hrr = snapshot?.hrr1MinBpm;
  const vo2 = snapshot?.vo2Max;

  const hrrLabelTR =
    hrr === undefined
      ? 'Veri Yok'
      : hrr >= 30
      ? 'Mükemmel'
      : hrr >= 20
      ? 'İyi'
      : hrr >= 12
      ? 'Geliştirilebilir'
      : 'Düşük Toparlanma';

  const vo2LabelTR =
    vo2 === undefined
      ? 'Veri Yok'
      : vo2 >= 48
      ? 'Üstün'
      : vo2 >= 41
      ? 'İyi'
      : vo2 >= 34
      ? 'Orta'
      : 'Geliştirilebilir';

  const parts: string[] = [];
  if (hrr !== undefined) parts.push(`1 dk nabız düşüşü: ${hrr} BPM (${hrrLabelTR}).`);
  if (vo2 !== undefined) parts.push(`VO₂max tahmini: ${vo2} ml/kg/dk (${vo2LabelTR}).`);
  if (parts.length === 0) {
    parts.push('Apple Watch SE yürüyüş/koşu sonrası VO₂max ve HRR-1dk değerini buraya ekleyebilirsin.');
  }

  return {
    hrrLabelTR,
    vo2LabelTR,
    summaryTR: parts.join(' '),
  };
}

export interface StressDeviationSignal {
  level: 'normal' | 'caution' | 'alert';
  flaggedSignals: string[];
  titleTR: string;
  adviceTR: string;
}

/**
 * Tıbbi tanı değildir; Watch SE HRV, Dinlenme Nabzı ve Uyku sapmalarına göre
 * aşırı yüklenme / olası hastalık öncesi dinlenme önerisi üretir.
 */
export function detectStressOrIllnessSignal(
  readiness?: WatchSEReadinessInput,
): StressDeviationSignal {
  if (!readiness) {
    return {
      level: 'normal',
      flaggedSignals: [],
      titleTR: 'Veri bekleniyor',
      adviceTR: 'Sabah HRV, dinlenme nabzı ve uyku verisi girildiğinde erken uyarı çalışır.',
    };
  }

  const baseHrv = Math.max(15, readiness.baselineHrvMs ?? 50);
  const baseRhr = Math.max(35, readiness.baselineRhrBpm ?? 60);
  const hrvDeltaPct = ((readiness.hrvMs - baseHrv) / baseHrv) * 100;
  const rhrDelta = readiness.restingHrBpm - baseRhr;

  const flagged: string[] = [];
  if (rhrDelta >= 5) flagged.push(`Dinlenme nabzı +${Math.round(rhrDelta)} BPM`);
  if (hrvDeltaPct <= -20) flagged.push(`HRV %${Math.round(hrvDeltaPct)}`);
  if (readiness.sleepHours < 5.5) flagged.push(`Uyku ${readiness.sleepHours} sa`);

  if (flagged.length >= 2) {
    return {
      level: 'alert',
      flaggedSignals: flagged,
      titleTR: 'Vücut Stres Altında (Dinlenme Önerilir)',
      adviceTR: `${flagged.join(', ')}. Olası aşırı yüklenme veya yorgunluk başlangıcı olabilir (tıbbi tanı değildir); ağır yük yerine dinlenme veya hafif yürüyüş yap.`,
    };
  }
  if (flagged.length === 1) {
    return {
      level: 'caution',
      flaggedSignals: flagged,
      titleTR: 'Tek Sinyal Sapması (Dikkat)',
      adviceTR: `${flagged[0]}. Bugün hacmi hafif tutup su ve uykuya öncelik ver.`,
    };
  }
  return {
    level: 'normal',
    flaggedSignals: [],
    titleTR: 'Dengeli Sağlık Trendi',
    adviceTR: 'HRV, dinlenme nabzı ve uyku bazal aralığında.',
  };
}

export function estimateWorkoutHydrationMl(
  durationMinutes: number,
  avgHrBpm = 132,
  saunaMinutes = 0,
): number {
  const safeMin = Math.max(0, durationMinutes);
  const safeSauna = Math.max(0, saunaMinutes);
  const hrFactor = avgHrBpm >= 150 ? 1.25 : avgHrBpm >= 135 ? 1.05 : 0.9;
  const raw = safeMin * 10 * hrFactor + safeSauna * 25;
  return Math.max(250, Math.round(raw / 250) * 250);
}

export interface BreathingPhase {
  labelTR: 'Nefes Al' | 'Tut' | 'Yavaşça Ver';
  remainingInPhase: number;
  phaseDuration: number;
  progressPct: number;
  cycleNumber: number;
}

/** 14 saniyelik 4-4-6 soğuma nefesi döngüsü (Watch SE Taptic Engine ile uyumlu). */
export function getBreathingPhase(elapsedSeconds: number): BreathingPhase {
  const safe = Math.max(0, Math.floor(elapsedSeconds));
  const pos = safe % 14;
  const cycleNumber = Math.floor(safe / 14) + 1;

  if (pos < 4) {
    return {
      labelTR: 'Nefes Al',
      remainingInPhase: 4 - pos,
      phaseDuration: 4,
      progressPct: ((pos + 1) / 4) * 100,
      cycleNumber,
    };
  }
  if (pos < 8) {
    const p = pos - 4;
    return {
      labelTR: 'Tut',
      remainingInPhase: 4 - p,
      phaseDuration: 4,
      progressPct: 100,
      cycleNumber,
    };
  }
  const p = pos - 8;
  return {
    labelTR: 'Yavaşça Ver',
    remainingInPhase: 6 - p,
    phaseDuration: 6,
    progressPct: Math.max(10, 100 - ((p + 1) / 6) * 90),
    cycleNumber,
  };
}
