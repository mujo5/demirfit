import { GYMS } from '@/data/catalog';
import { createSeedState } from '@/engines/seedData';
import { calculateSessionTonnage } from '@/engines/volume';
import type { AppState, WorkoutSession } from '@/types/models';

const STORAGE_KEY = 'demirfit_v1_state';

function migrateState(parsed: AppState): AppState {
  const savedGyms =
    Array.isArray(parsed.savedGyms) && parsed.savedGyms.length > 0
      ? parsed.savedGyms
      : GYMS.map((g) => ({ ...g }));

  // Ensure berlika-meram exists
  const hasBerlika = savedGyms.some((g) => g.id === 'berlika-meram');
  const mergedGyms = hasBerlika ? savedGyms : [GYMS[0], ...savedGyms];

  const activeGymId =
    parsed.activeGymId && mergedGyms.some((g) => g.id === parsed.activeGymId)
      ? parsed.activeGymId
      : 'berlika-meram';

  const activeGym = mergedGyms.find((g) => g.id === activeGymId) ?? mergedGyms[0];

  return {
    ...parsed,
    activeGymId: activeGym.id,
    savedGyms: mergedGyms,
    customPrograms: Array.isArray(parsed.customPrograms) ? parsed.customPrograms : [],
    customExercises: Array.isArray(parsed.customExercises) ? parsed.customExercises : [],
    exerciseNotes:
      parsed.exerciseNotes && typeof parsed.exerciseNotes === 'object' ? parsed.exerciseNotes : {},
    mesocycle: parsed.mesocycle ?? {
      name: 'Berlika Hipertrofi Blok 1',
      totalWeeks: 5,
      currentWeek: 1,
      isDeloadActive: false,
      startedAt: new Date().toISOString().slice(0, 10),
    },
    cardioRecoveryLogs: Array.isArray(parsed.cardioRecoveryLogs) ? parsed.cardioRecoveryLogs : [],
    watchSEReadiness: parsed.watchSEReadiness,
    bloodPressureLogs: Array.isArray(parsed.bloodPressureLogs) ? parsed.bloodPressureLogs : [],
    cardioHealth: parsed.cardioHealth,
    checkIns: Array.isArray(parsed.checkIns) ? parsed.checkIns : [],
    gymQrBindings:
      parsed.gymQrBindings && typeof parsed.gymQrBindings === 'object' ? parsed.gymQrBindings : {},
    hasCompletedSetup: parsed.hasCompletedSetup ?? false,
    swimLogs: Array.isArray(parsed.swimLogs) ? parsed.swimLogs : [],
    swimPreferences: parsed.swimPreferences ?? {
      poolLength: '25m',
      css400Sec: 460,
      css200Sec: 215,
    },
    jointGuards: Array.isArray(parsed.jointGuards) ? parsed.jointGuards : [],
    gymProfile: parsed.gymProfile?.availableEquipmentIds?.length
      ? parsed.gymProfile
      : {
          preset: 'custom',
          name: activeGym.name,
          availableEquipmentIds: [...activeGym.availableEquipmentIds],
        },
  };
}

export function loadState(): AppState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) {
      const seed = createSeedState();
      saveState(seed);
      return seed;
    }
    const parsed = JSON.parse(raw) as AppState;
    if (!parsed || !Array.isArray(parsed.sessions)) {
      return createSeedState();
    }
    return migrateState(parsed);
  } catch {
    return createSeedState();
  }
}

export function saveState(state: AppState): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    // Ignore quota errors
  }
}

export function buildAppleHealthShortcutPayload(session: WorkoutSession) {
  const completedSets = session.exercises.reduce(
    (acc, ex) => acc + ex.sets.filter((s) => s.completed && s.type !== 'W').length,
    0,
  );
  return {
    app: 'DemirFit',
    activityType: 'TraditionalStrengthTraining',
    title: session.name,
    startDate: session.startedAt,
    endDate: session.endedAt ?? new Date().toISOString(),
    durationMinutes: Math.max(1, Math.round(session.durationSeconds / 60)),
    activeEnergyBurnedKcal: session.estimatedCalories,
    averageHeartRateBpm: session.avgHeartRate ?? 134,
    totalVolumeKg: calculateSessionTonnage(session),
    completedWorkingSets: completedSets,
    notes: `DemirFit ile kaydedildi · ${session.exercises.length} hareket · ${completedSets} çalışma seti`,
  };
}
