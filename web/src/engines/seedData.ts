import { GYMS } from '@/data/catalog';
import { generateProgramForGym } from '@/engines/programGenerator';
import type { AppState, BodyMeasurement, NutritionEntry, WorkoutSession } from '@/types/models';

function daysAgoIso(days: number, hour = 18): string {
  const d = new Date();
  d.setDate(d.getDate() - days);
  d.setHours(hour, 15, 0, 0);
  return d.toISOString();
}

function dateStrDaysAgo(days: number): string {
  return daysAgoIso(days).slice(0, 10);
}

export function createSeedState(): AppState {
  const today = dateStrDaysAgo(0);
  const berlika = GYMS.find((g) => g.id === 'berlika-meram') ?? GYMS[0];

  const berlikaProgram = generateProgramForGym(berlika, {
    goal: 'hypertrophy',
    daysPerWeek: 4,
    level: 'Orta',
    durationMinutes: 55,
    focus: 'balanced',
    includeCardio: true,
    respectClosedDays: true,
  });
  berlikaProgram.id = 'berlika-starter-4d';
  berlikaProgram.name = 'Berlika Özel — 4 Gün Üst / Alt';

  const sessions: WorkoutSession[] = [
    {
      id: 'seed-1',
      programId: 'ppl-hypertrophy',
      dayId: 'ppl-push',
      name: 'İtiş (Göğüs · Omuz · Triceps)',
      startedAt: daysAgoIso(19, 18),
      endedAt: daysAgoIso(19, 19),
      durationSeconds: 3420,
      estimatedCalories: 365,
      avgHeartRate: 132,
      warmupId: 'upper_push',
      cooldownId: 'upper_stretch',
      exercises: [
        {
          id: 's1-e1',
          exerciseId: 'barbell-bench-press',
          targetReps: '6-8',
          targetRpe: 8,
          restSeconds: 150,
          sets: [
            { id: 's1-e1-w', type: 'W', weight: 40, reps: 8, completed: true },
            { id: 's1-e1-1', type: 'N', weight: 70, reps: 8, rpe: 8, completed: true },
            { id: 's1-e1-2', type: 'N', weight: 70, reps: 7, rpe: 8.5, completed: true },
            { id: 's1-e1-3', type: 'N', weight: 70, reps: 7, rpe: 9, completed: true },
          ],
        },
        {
          id: 's1-e2',
          exerciseId: 'incline-dumbbell-press',
          targetReps: '8-10',
          targetRpe: 8.5,
          restSeconds: 120,
          sets: [
            { id: 's1-e2-1', type: 'N', weight: 24, reps: 10, rpe: 8, completed: true },
            { id: 's1-e2-2', type: 'N', weight: 24, reps: 9, rpe: 8.5, completed: true },
            { id: 's1-e2-3', type: 'N', weight: 24, reps: 8, rpe: 9, completed: true },
          ],
        },
      ],
    },
    {
      id: 'seed-4',
      programId: 'ppl-hypertrophy',
      dayId: 'ppl-push',
      name: 'İtiş (Göğüs · Omuz · Triceps)',
      startedAt: daysAgoIso(5, 18),
      endedAt: daysAgoIso(5, 19),
      durationSeconds: 3540,
      estimatedCalories: 392,
      avgHeartRate: 135,
      warmupId: 'upper_push',
      cooldownId: 'upper_stretch',
      exercises: [
        {
          id: 's4-e1',
          exerciseId: 'barbell-bench-press',
          targetReps: '6-8',
          targetRpe: 8,
          restSeconds: 150,
          sets: [
            { id: 's4-e1-w', type: 'W', weight: 40, reps: 8, completed: true },
            { id: 's4-e1-1', type: 'N', weight: 75, reps: 8, rpe: 8, completed: true },
            { id: 's4-e1-2', type: 'N', weight: 75, reps: 8, rpe: 8.5, completed: true },
            { id: 's4-e1-3', type: 'N', weight: 75, reps: 7, rpe: 9, completed: true },
          ],
        },
        {
          id: 's4-e2',
          exerciseId: 'incline-dumbbell-press',
          targetReps: '8-10',
          targetRpe: 8.5,
          restSeconds: 120,
          sets: [
            { id: 's4-e2-1', type: 'N', weight: 26, reps: 10, rpe: 8, completed: true },
            { id: 's4-e2-2', type: 'N', weight: 26, reps: 9, rpe: 8.5, completed: true },
          ],
        },
        {
          id: 's4-e3',
          exerciseId: 'pec-deck-fly',
          targetReps: '12-15',
          targetRpe: 9,
          restSeconds: 75,
          sets: [
            { id: 's4-e3-1', type: 'N', weight: 50, reps: 14, rpe: 8.5, completed: true },
            { id: 's4-e3-2', type: 'N', weight: 50, reps: 13, rpe: 9, completed: true },
          ],
        },
        {
          id: 's4-e4',
          exerciseId: 'shoulder-press-machine',
          targetReps: '8-10',
          targetRpe: 8.5,
          restSeconds: 90,
          sets: [
            { id: 's4-e4-1', type: 'N', weight: 50, reps: 10, rpe: 8.5, completed: true },
            { id: 's4-e4-2', type: 'N', weight: 50, reps: 9, rpe: 9, completed: true },
          ],
        },
        {
          id: 's4-e5',
          exerciseId: 'triceps-rope-pushdown',
          targetReps: '10-12',
          targetRpe: 9,
          restSeconds: 75,
          sets: [
            { id: 's4-e5-1', type: 'N', weight: 25, reps: 12, rpe: 8, completed: true },
            { id: 's4-e5-2', type: 'N', weight: 25, reps: 12, rpe: 8.5, completed: true },
          ],
        },
      ],
    },
    {
      id: 'seed-5',
      programId: 'ppl-hypertrophy',
      dayId: 'ppl-pull',
      name: 'Çekiş (Sırt · Arka Omuz · Biceps)',
      startedAt: daysAgoIso(3, 18),
      endedAt: daysAgoIso(3, 19),
      durationSeconds: 3360,
      estimatedCalories: 358,
      avgHeartRate: 131,
      warmupId: 'upper_pull',
      cooldownId: 'upper_stretch',
      exercises: [
        {
          id: 's5-e1',
          exerciseId: 'lat-pulldown',
          targetReps: '8-10',
          targetRpe: 8.5,
          restSeconds: 120,
          sets: [
            { id: 's5-e1-1', type: 'N', weight: 60, reps: 10, rpe: 8, completed: true },
            { id: 's5-e1-2', type: 'N', weight: 60, reps: 9, rpe: 8.5, completed: true },
            { id: 's5-e1-3', type: 'N', weight: 60, reps: 9, rpe: 9, completed: true },
          ],
        },
        {
          id: 's5-e2',
          exerciseId: 'seated-cable-row',
          targetReps: '10-12',
          targetRpe: 8.5,
          restSeconds: 105,
          sets: [
            { id: 's5-e2-1', type: 'N', weight: 55, reps: 12, rpe: 8, completed: true },
            { id: 's5-e2-2', type: 'N', weight: 55, reps: 11, rpe: 8.5, completed: true },
          ],
        },
        {
          id: 's5-e3',
          exerciseId: 'cable-face-pull',
          targetReps: '15-20',
          targetRpe: 8,
          restSeconds: 60,
          sets: [
            { id: 's5-e3-1', type: 'N', weight: 17.5, reps: 18, rpe: 8, completed: true },
            { id: 's5-e3-2', type: 'N', weight: 17.5, reps: 16, rpe: 8.5, completed: true },
          ],
        },
        {
          id: 's5-e4',
          exerciseId: 'dumbbell-hammer-curl',
          targetReps: '12-15',
          targetRpe: 9,
          restSeconds: 60,
          sets: [
            { id: 's5-e4-1', type: 'N', weight: 14, reps: 13, rpe: 8.5, completed: true },
            { id: 's5-e4-2', type: 'N', weight: 14, reps: 12, rpe: 9, completed: true },
          ],
        },
      ],
    },
    {
      id: 'seed-6',
      programId: 'ppl-hypertrophy',
      dayId: 'ppl-legs',
      name: 'Bacak & Core',
      startedAt: daysAgoIso(1, 18),
      endedAt: daysAgoIso(1, 19),
      durationSeconds: 3840,
      estimatedCalories: 476,
      avgHeartRate: 144,
      warmupId: 'lower_body',
      cooldownId: 'lower_stretch',
      exercises: [
        {
          id: 's6-e1',
          exerciseId: 'barbell-back-squat',
          targetReps: '6-8',
          targetRpe: 8,
          restSeconds: 180,
          sets: [
            { id: 's6-e1-w', type: 'W', weight: 50, reps: 8, completed: true },
            { id: 's6-e1-1', type: 'N', weight: 95, reps: 8, rpe: 8, completed: true },
            { id: 's6-e1-2', type: 'N', weight: 95, reps: 7, rpe: 8.5, completed: true },
          ],
        },
        {
          id: 's6-e2',
          exerciseId: 'back-extension-45',
          targetReps: '12-15',
          targetRpe: 8,
          restSeconds: 75,
          sets: [
            { id: 's6-e2-1', type: 'N', weight: 10, reps: 15, rpe: 8, completed: true },
            { id: 's6-e2-2', type: 'N', weight: 10, reps: 14, rpe: 8.5, completed: true },
          ],
        },
        {
          id: 's6-e3',
          exerciseId: 'seated-leg-curl',
          targetReps: '12-15',
          targetRpe: 9,
          restSeconds: 75,
          sets: [
            { id: 's6-e3-1', type: 'N', weight: 45, reps: 14, rpe: 8.5, completed: true },
            { id: 's6-e3-2', type: 'N', weight: 45, reps: 13, rpe: 9, completed: true },
          ],
        },
        {
          id: 's6-e4',
          exerciseId: 'leg-extension',
          targetReps: '12-15',
          targetRpe: 9,
          restSeconds: 90,
          sets: [
            { id: 's6-e4-1', type: 'N', weight: 55, reps: 14, rpe: 8.5, completed: true },
            { id: 's6-e4-2', type: 'N', weight: 55, reps: 13, rpe: 9, completed: true },
          ],
        },
        {
          id: 's6-e5',
          exerciseId: 'decline-weighted-crunch',
          targetReps: '12-15',
          targetRpe: 8.5,
          restSeconds: 60,
          sets: [
            { id: 's6-e5-1', type: 'N', weight: 5, reps: 15, rpe: 8, completed: true },
            { id: 's6-e5-2', type: 'N', weight: 5, reps: 14, rpe: 8.5, completed: true },
          ],
        },
      ],
    },
  ];

  const measurements: BodyMeasurement[] = [
    { id: 'm1', date: dateStrDaysAgo(21), weightKg: 81.4, bodyFatPercent: 17.8, chestCm: 102, waistCm: 86, armCm: 37.5, thighCm: 58, shoulderCm: 118 },
    { id: 'm2', date: dateStrDaysAgo(14), weightKg: 80.9, bodyFatPercent: 17.4, chestCm: 102.2, waistCm: 85.2, armCm: 37.6, thighCm: 58.2, shoulderCm: 118.4 },
    { id: 'm3', date: dateStrDaysAgo(7), weightKg: 80.3, bodyFatPercent: 16.9, chestCm: 102.5, waistCm: 84.5, armCm: 37.8, thighCm: 58.5, shoulderCm: 118.8 },
    { id: 'm4', date: dateStrDaysAgo(0), weightKg: 79.8, bodyFatPercent: 16.5, chestCm: 102.8, waistCm: 83.8, armCm: 38.0, thighCm: 58.7, shoulderCm: 119.2 },
  ];

  const nutritionEntries: NutritionEntry[] = [
    { id: 'n1', date: today, name: '3 Yumurta + Yulaf + Lor Peyniri', calories: 560, proteinG: 42, carbsG: 48, fatG: 22, time: '08:30' },
    { id: 'n2', date: today, name: 'Tavuk Göğsü (200g) + Basmati Pirinç', calories: 640, proteinG: 56, carbsG: 72, fatG: 11, time: '13:15' },
    { id: 'n3', date: today, name: 'Süzme Yoğurt (200g) + Whey Shake', calories: 295, proteinG: 44, carbsG: 16, fatG: 5, time: '16:45' },
  ];

  return {
    activeProgramId: berlikaProgram.id,
    nextDayIndex: 0,
    activeGymId: berlika.id,
    savedGyms: GYMS.map((g) => ({ ...g })),
    customPrograms: [berlikaProgram],
    customExercises: [],
    exerciseNotes: {
      'chest-press-machine': 'Koltuk 4, tutamak nötr, pim 55 kg',
      'lat-pulldown': 'Diz pedi en alt 2. kademe, geniş tutuş',
    },
    mesocycle: {
      name: 'Berlika Hipertrofi Blok 1',
      totalWeeks: 5,
      currentWeek: 2,
      isDeloadActive: false,
      startedAt: dateStrDaysAgo(10),
    },
    cardioRecoveryLogs: [
      {
        id: 'cr-1',
        date: dateStrDaysAgo(3),
        type: 'swim_25m',
        title: 'Berlika Havuz Toparlanma',
        durationMinutes: 22,
        laps: 16,
        meters: 400,
        calories: 195,
      },
      {
        id: 'cr-2',
        date: dateStrDaysAgo(1),
        type: 'sauna_hamam',
        title: 'Sauna + Serin Duş',
        durationMinutes: 12,
        calories: 35,
      },
    ],
    gymProfile: {
      preset: 'custom',
      name: berlika.name,
      availableEquipmentIds: [...berlika.availableEquipmentIds],
    },
    sessions,
    activeWorkout: null,
    measurements,
    nutritionEntries,
    waterByDate: { [today]: 1750 },
    nutritionTargets: {
      calories: 2550,
      proteinG: 170,
      carbsG: 260,
      fatG: 75,
      waterMl: 3000,
    },
    watchSEReadiness: {
      date: today,
      hrvMs: 54,
      restingHrBpm: 58,
      sleepHours: 7.5,
      baselineHrvMs: 50,
      baselineRhrBpm: 59,
    },
    bloodPressureLogs: [
      { id: 'bp-1', date: dateStrDaysAgo(10), time: '08:20', systolic: 122, diastolic: 78, pulseBpm: 60, context: 'morning', source: 'manual_cuff' },
      { id: 'bp-2', date: dateStrDaysAgo(5), time: '17:40', systolic: 119, diastolic: 76, pulseBpm: 62, context: 'pre_workout', source: 'manual_cuff' },
      { id: 'bp-3', date: today, time: '08:10', systolic: 118, diastolic: 75, pulseBpm: 58, context: 'morning', source: 'manual_cuff' },
    ],
    cardioHealth: {
      vo2Max: 44.2,
      hrr1MinBpm: 28,
      updatedAt: today,
    },
  };
}

export function createEmptyState(): AppState {
  const berlika = GYMS.find((g) => g.id === 'berlika-meram') ?? GYMS[0];
  return {
    activeProgramId: 'ppl-hypertrophy',
    nextDayIndex: 0,
    activeGymId: berlika.id,
    savedGyms: GYMS.map((g) => ({ ...g })),
    customPrograms: [],
    customExercises: [],
    exerciseNotes: {},
    mesocycle: {
      name: 'Blok 1',
      totalWeeks: 5,
      currentWeek: 1,
      isDeloadActive: false,
      startedAt: dateStrDaysAgo(0),
    },
    cardioRecoveryLogs: [],
    gymProfile: {
      preset: 'custom',
      name: berlika.name,
      availableEquipmentIds: [...berlika.availableEquipmentIds],
    },
    sessions: [],
    activeWorkout: null,
    measurements: [],
    nutritionEntries: [],
    waterByDate: {},
    nutritionTargets: {
      calories: 2500,
      proteinG: 165,
      carbsG: 260,
      fatG: 75,
      waterMl: 3000,
    },
    bloodPressureLogs: [],
  };
}
