import { EQUIPMENT, EXERCISE_MAP, EXERCISES } from '@/data/catalog';
import type { Exercise, GymProfile, GymProfilePreset } from '@/types/models';

export function buildPresetProfile(preset: Exclude<GymProfilePreset, 'custom'>): GymProfile {
  if (preset === 'commercial') {
    return {
      preset: 'commercial',
      name: 'Tam Donanımlı Spor Salonu',
      availableEquipmentIds: EQUIPMENT.filter((e) => e.inCommercialGym).map((e) => e.id),
    };
  }
  if (preset === 'medium') {
    return {
      preset: 'medium',
      name: 'Orta Boy Salon / Site Salonu',
      availableEquipmentIds: EQUIPMENT.filter((e) => e.inMediumGym).map((e) => e.id),
    };
  }
  return {
    preset: 'home',
    name: 'Ev & Minimal Ekipman',
    availableEquipmentIds: EQUIPMENT.filter((e) => e.inHomeMinimal).map((e) => e.id),
  };
}

export function isExerciseAvailable(exercise: Exercise, availableIds: Set<string>): boolean {
  return availableIds.has(exercise.equipmentId);
}

export interface AlternativeSuggestion {
  exercise: Exercise;
  reason: string;
  available: boolean;
  score: number;
}

export function findAlternatives(
  exercise: Exercise,
  availableEquipmentIds: string[],
  excludeIds: string[] = [],
  limit = 6,
): AlternativeSuggestion[] {
  const availableSet = new Set(availableEquipmentIds);
  const excluded = new Set([exercise.id, ...excludeIds]);
  const seen = new Set<string>();
  const results: AlternativeSuggestion[] = [];

  // 1) Curated alternatives first
  for (const alt of exercise.alternatives) {
    if (excluded.has(alt.exerciseId) || seen.has(alt.exerciseId)) continue;
    const candidate = EXERCISE_MAP[alt.exerciseId];
    if (!candidate) continue;
    const available = isExerciseAvailable(candidate, availableSet);
    results.push({
      exercise: candidate,
      reason: alt.reason,
      available,
      score: available ? 100 : 40,
    });
    seen.add(alt.exerciseId);
  }

  // 2) Scored muscle-matching alternatives
  const primarySet = new Set(exercise.primaryMuscles);
  const secondarySet = new Set(exercise.secondaryMuscles);

  for (const candidate of EXERCISES) {
    if (excluded.has(candidate.id) || seen.has(candidate.id)) continue;
    const available = isExerciseAvailable(candidate, availableSet);
    const primaryMatches = candidate.primaryMuscles.filter((m) => primarySet.has(m)).length;
    if (primaryMatches === 0) continue;
    const secondaryMatches = candidate.secondaryMuscles.filter((m) => secondarySet.has(m)).length;
    const catBonus = candidate.category === exercise.category ? 8 : 0;
    const score = (available ? 50 : 0) + primaryMatches * 20 + secondaryMatches * 5 + catBonus;

    results.push({
      exercise: candidate,
      reason: available
        ? 'Aynı ana kas grubunu hedefleyen ekipman-uyumlu alternatif.'
        : 'Aynı ana kas grubunu hedefler (mevcut profilde ekipmanı eksik).',
      available,
      score,
    });
    seen.add(candidate.id);
  }

  return results.sort((a, b) => b.score - a.score).slice(0, limit);
}
