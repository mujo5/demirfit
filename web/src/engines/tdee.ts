import type { NutritionTargets, UserBiometrics } from '@/types/models';

const ACTIVITY_MULTIPLIERS: Record<UserBiometrics['activity'], number> = {
  sedentary: 1.2,
  light: 1.375,
  moderate: 1.55,
  active: 1.725,
  athlete: 1.9,
};

export interface TDEEResult {
  bmr: number;
  tdee: number;
  targets: NutritionTargets;
  goalNote: string;
}

export function calculateTDEEAndTargets(bio: UserBiometrics): TDEEResult {
  const safeWeight = Math.max(30, bio.weightKg);
  const safeHeight = Math.max(120, bio.heightCm);
  const safeAge = Math.max(14, bio.age);

  // Mifflin-St Jeor equation
  const base = 10 * safeWeight + 6.25 * safeHeight - 5 * safeAge;
  const bmr = Math.round(bio.gender === 'male' ? base + 5 : base - 161);
  const tdee = Math.round(bmr * ACTIVITY_MULTIPLIERS[bio.activity]);

  let targetCalories = tdee;
  let proteinPerKg = 2.0;
  let goalNote = 'Mevcut kiloyu koruyarak kas kalitesini artırma (rekompozisyon).';

  if (bio.goal === 'cut') {
    targetCalories = Math.max(1300, tdee - 400);
    proteinPerKg = 2.2;
    goalNote = 'Haftalık ~0,4–0,5 kg yağ kaybı için kontrollü kalori açığı ve yüksek protein.';
  } else if (bio.goal === 'bulk') {
    targetCalories = tdee + 250;
    proteinPerKg = 2.0;
    goalNote = 'Minimum yağlanma ile temiz kas kazanımı (lean bulk).';
  }

  const proteinG = Math.round(safeWeight * proteinPerKg);
  const fatG = Math.round((targetCalories * 0.25) / 9);
  const remainingCal = Math.max(0, targetCalories - proteinG * 4 - fatG * 9);
  const carbsG = Math.round(remainingCal / 4);
  const waterMl = Math.round((safeWeight * 38) / 50) * 50;

  return {
    bmr,
    tdee,
    targets: {
      calories: targetCalories,
      proteinG,
      carbsG,
      fatG,
      waterMl,
    },
    goalNote,
  };
}
