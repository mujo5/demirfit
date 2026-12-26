import type { MesocycleState, WorkoutSession } from '@/types/models';

export interface MesocyclePrescription {
  phaseLabel: string;
  targetRpe: number;
  setMultiplier: number;
  weightMultiplier: number;
  coachNoteTR: string;
}

export function getMesocyclePrescription(meso: MesocycleState): MesocyclePrescription {
  if (meso.isDeloadActive || meso.currentWeek >= meso.totalWeeks) {
    return {
      phaseLabel: 'Deload (Aktif Toparlanma)',
      targetRpe: 6.5,
      setMultiplier: 0.55,
      weightMultiplier: 0.85,
      coachNoteTR: 'Bu hafta ağırlıkları %85 seviyesinde tut, set sayısını yarıya indir ve eklemleri tazele.',
    };
  }
  if (meso.currentWeek === 1) {
    return {
      phaseLabel: 'Giriş & Teknik Haftası',
      targetRpe: 7.5,
      setMultiplier: 0.9,
      weightMultiplier: 1.0,
      coachNoteTR: 'Kaslarda 2–3 tekrar cepte bırak (RPE 7.5); tempo ve makine kurulumunu kusursuzlaştır.',
    };
  }
  if (meso.currentWeek === meso.totalWeeks - 1) {
    return {
      phaseLabel: 'Zirve Yükleme (Overreaching)',
      targetRpe: 9.0,
      setMultiplier: 1.15,
      weightMultiplier: 1.0,
      coachNoteTR: 'Blok sonu zirve haftası! Kontrollü olarak RPE 9 bandına çık; sonraki hafta deload yapılacak.',
    };
  }
  return {
    phaseLabel: 'Birikim (Progresif Yükleme)',
    targetRpe: 8.5,
    setMultiplier: 1.0,
    weightMultiplier: 1.0,
    coachNoteTR: 'Her seansta +1 tekrar veya +2,5 kg eklemeye odaklan.',
  };
}

export interface DeloadRecommendation {
  recommended: boolean;
  reasonTR: string;
  recentAvgRpe: number;
}

export function detectDeloadNeed(sessions: WorkoutSession[]): DeloadRecommendation {
  const recent = [...sessions]
    .filter((s) => s.endedAt)
    .sort((a, b) => (b.startedAt > a.startedAt ? 1 : -1))
    .slice(0, 4);

  if (recent.length < 3) {
    return { recommended: false, reasonTR: 'Henüz yeterli seans verisi yok.', recentAvgRpe: 0 };
  }

  const rpes: number[] = [];
  for (const s of recent) {
    for (const ex of s.exercises) {
      for (const st of ex.sets) {
        if (st.completed && st.type !== 'W' && st.rpe !== undefined) {
          rpes.push(st.rpe);
        }
      }
    }
  }

  if (rpes.length < 6) {
    return { recommended: false, reasonTR: 'RPE verisi birikiyor.', recentAvgRpe: 0 };
  }

  const avg = Math.round((rpes.reduce((a, b) => a + b, 0) / rpes.length) * 10) / 10;
  if (avg >= 9.1) {
    return {
      recommended: true,
      recentAvgRpe: avg,
      reasonTR: `Son seanslarda ortalama RPE ${avg} — sinir sistemi ve eklemleri tazelemek için 1 hafta Deload öneriliyor.`,
    };
  }

  return {
    recommended: false,
    recentAvgRpe: avg,
    reasonTR: `Toparlanma dengeli (ort. RPE ${avg}). Progresif yüklemeye devam edebilirsin.`,
  };
}
