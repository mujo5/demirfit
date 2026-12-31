import { describe, expect, it } from 'vitest';
import { ALL_MUSCLES, buildExerciseMap, EQUIPMENT, EXERCISE_MAP, EXERCISES, GYMS, PROGRAMS } from '@/data/catalog';
import {
  GYM_TEMPLATES,
  buildCheckInBrief,
  decodeGymFromToken,
  encodeGymToShareUrl,
  encodeMachineShareUrl,
  parseScannedQR,
} from '@/engines/gymSetup';
import {
  SWIM_DRILLS,
  analyzeSwimSession,
  calculateCSS,
  formatSwimPace,
  generateSwimPlan,
} from '@/engines/swimEngine';
import {
  exportUniversalBackup,
  getFlaggedJoints,
  getJointCautionTR,
  isExerciseJointSafe,
  parseBleHeartRateMeasurement,
  parseUniversalOrLegacyBackup,
} from '@/engines/jointGuardAndBle';
import { LiveFormRepCounter } from '@/engines/formPoseAnalyzer';
import { parseTurkishWorkoutCommand } from '@/engines/voiceCommandParser';
import {
  buildWeeklyCoachReport,
  getAdjustedOverloadSuggestion,
  getDailyNutritionPrescription,
  recommendAdaptiveNextDay,
} from '@/engines/smartCoach';
import {
  calculate28DayActivity,
  calculateMuscleBalance,
  calculateRollingWeightAverage,
  calculateTonnageSeries,
  calculateWeeklyNutritionAdherence,
} from '@/engines/analytics';
import { buildPresetProfile, findAlternatives, isExerciseAvailable } from '@/engines/equipment';
import {
  buildMusclePads3D,
  buildScenePrimitives3D,
  computeJointAngles3D,
  computeVertexMuscleMask,
  cross3,
  len3,
  norm3,
  parseTempoTimeline,
  resolve3DPattern,
  sampleExercisePose3D,
  sampleTempoAtTime,
  sampleTrajectory3D,
  singleMuscleWeightAt,
  sub3,
} from '@/engines/exercise3DEngine';
import { exportSessionsCSV, generateProgramICS } from '@/engines/exportIntegrations';
import { analyzeGymInput } from '@/engines/gymAnalyzer';
import { createSeedState } from '@/engines/seedData';
import {
  detectStressOrIllnessSignal,
  estimateWorkoutHydrationMl,
  evaluateBloodPressure,
  evaluateCardioHealth,
  getBreathingPhase,
} from '@/engines/healthSafety';
import { detectDeloadNeed, getMesocyclePrescription } from '@/engines/mesocycle';
import { calculatePlates, estimated1RM, getOverloadSuggestion } from '@/engines/overload';
import { generateProgramForGym } from '@/engines/programGenerator';
import { calculateMuscleRecovery, recommendBestNextDay } from '@/engines/recovery';
import {
  calculateSEReadiness,
  calculateSwimSwolf,
  estimateSEBatteryDrain,
  evaluateZone2Lock,
} from '@/engines/seReadiness';
import {
  decodeProgramFromToken,
  encodeProgramToShareUrl,
  getTabataState,
} from '@/engines/shareProgram';
import { loadState } from '@/engines/storage';
import { calculateTDEEAndTargets } from '@/engines/tdee';
import { calculatePersonalRecords, calculateWeeklyMuscleVolume } from '@/engines/volume';
import type { Exercise, WorkoutSession } from '@/types/models';

describe('DemirFit Engines', () => {
  it('computes Epley 1RM, barbell plates and progressive overload accurately', () => {
    expect(estimated1RM(100, 5)).toBeCloseTo(116.7, 1);

    const plates = calculatePlates(100, 20);
    expect(plates.perSideKg).toBe(40);
    expect(plates.plates).toEqual([
      { weight: 25, count: 1 },
      { weight: 15, count: 1 },
    ]);

    const bench = EXERCISE_MAP['barbell-bench-press'];
    const prev: WorkoutSession = {
      id: 't1',
      name: 'İtiş',
      startedAt: new Date(Date.now() - 2 * 86400000).toISOString(),
      endedAt: new Date(Date.now() - 2 * 86400000 + 3600000).toISOString(),
      durationSeconds: 3600,
      estimatedCalories: 350,
      exercises: [
        {
          id: 'e1',
          exerciseId: bench.id,
          targetReps: '6-8',
          restSeconds: 150,
          sets: [
            { id: 'w1', type: 'W', weight: 40, reps: 8, completed: true },
            { id: 'n1', type: 'N', weight: 80, reps: 8, rpe: 8, completed: true },
          ],
        },
      ],
    };

    const sug = getOverloadSuggestion(bench, [prev]);
    expect(sug?.type).toBe('weight_up');
    expect(sug?.suggestedWeight).toBe(82.5);
    expect(sug?.suggestedReps).toBe(6);
  });

  it('finds home-compatible alternatives when machine equipment is missing', () => {
    const home = buildPresetProfile('home');
    const lat = EXERCISE_MAP['lat-pulldown'];
    expect(isExerciseAvailable(lat, new Set(home.availableEquipmentIds))).toBe(false);
    const alts = findAlternatives(lat, home.availableEquipmentIds);
    expect(alts.length).toBeGreaterThan(0);
    expect(alts[0].available).toBe(true);
    expect(alts[0].exercise.id).toBe('pull-up');
  });

  it('analyzes gym description text, closed days, brand and recovery amenities', () => {
    const gym = analyzeGymInput({
      name: 'Örnek Belediye Tesisi',
      url: 'https://example.com/salon',
      descriptionText:
        'Salı-Pazar 08:00-22:30 açık, Pazartesi kapalı. Diesel Fitness koşu bandı, yatay bisiklet, lat pulldown, hyperextension, mekik sehpası, dambıl, sauna, hamam ve yüzme havuzu mevcut.',
    });
    expect(gym.closedDays).toContain('Pazartesi');
    expect(gym.equipmentBrand).toBe('Diesel Fitness');
    expect(gym.availableEquipmentIds).toContain('treadmill');
    expect(gym.availableEquipmentIds).toContain('hyperextension_bench');
    expect(gym.availableEquipmentIds).toContain('decline_ab_bench');
    expect(gym.recoveryAmenities).toContain('Sauna');
    expect(gym.recoveryAmenities).toContain('Yüzme Havuzu');
  });

  it('generates 100% equipment-compatible programs skipping Berlika Monday closure', () => {
    const berlika = GYMS.find((g) => g.id === 'berlika-meram')!;
    const allowed = new Set(berlika.availableEquipmentIds);

    for (const days of [2, 3, 4, 5, 6] as const) {
      const prog = generateProgramForGym(berlika, {
        goal: 'hypertrophy',
        daysPerWeek: days,
        level: 'Orta',
        durationMinutes: 55,
        focus: 'balanced',
        includeCardio: true,
        respectClosedDays: true,
      });
      expect(prog.days).toHaveLength(days);
      for (const day of prog.days) {
        expect(day.weekdayLabel).not.toBe('Pazartesi');
        for (const pe of day.exercises) {
          const ex = EXERCISE_MAP[pe.exerciseId];
          expect(allowed.has(ex.equipmentId)).toBe(true);
        }
      }
    }
  });

  it('calculates weekly muscle volume and PRs correctly', () => {
    const session: WorkoutSession = {
      id: 'v1',
      name: 'İtiş',
      startedAt: new Date(Date.now() - 3600000).toISOString(),
      endedAt: new Date().toISOString(),
      durationSeconds: 3600,
      estimatedCalories: 350,
      exercises: [
        {
          id: 'e1',
          exerciseId: 'barbell-bench-press',
          targetReps: '6-8',
          restSeconds: 150,
          sets: [
            { id: 'w1', type: 'W', weight: 40, reps: 8, completed: true },
            { id: 'n1', type: 'N', weight: 80, reps: 8, completed: true },
            { id: 'n2', type: 'N', weight: 80, reps: 8, completed: true },
          ],
        },
      ],
    };

    const vol = calculateWeeklyMuscleVolume([session]);
    expect(vol.chest.sets).toBe(2);
    expect(vol.triceps.sets).toBe(1);
    const prs = calculatePersonalRecords([session]);
    expect(prs['barbell-bench-press'].maxWeight).toBe(80);
  });

  it('calculates TDEE and exports valid ICS calendar and CSV', () => {
    const res = calculateTDEEAndTargets({
      gender: 'male',
      age: 29,
      heightCm: 178,
      weightKg: 80,
      activity: 'moderate',
      goal: 'cut',
    });
    expect(res.bmr).toBeGreaterThan(1600);
    expect(res.targets.calories).toBe(res.tdee - 400);
    expect(res.targets.proteinG).toBe(176);

    const berlika = GYMS.find((g) => g.id === 'berlika-meram')!;
    const prog = generateProgramForGym(berlika, {
      goal: 'fat_loss',
      daysPerWeek: 3,
      level: 'Orta',
      durationMinutes: 55,
      focus: 'balanced',
      includeCardio: true,
      respectClosedDays: true,
    });
    const ics = generateProgramICS(prog, berlika, 18);
    expect(ics).toContain('BEGIN:VCALENDAR');
    expect(ics).toContain('BEGIN:VEVENT');
    expect(ics).toContain('RRULE:FREQ=WEEKLY;COUNT=4');

    const csv = exportSessionsCSV([
      {
        id: 'c1',
        name: 'Berlika Üst',
        startedAt: '2026-12-26T18:00:00Z',
        endedAt: '2026-12-26T19:00:00Z',
        durationSeconds: 3600,
        estimatedCalories: 380,
        exercises: [],
      },
    ]);
    expect(csv).toContain('Tarih,Antrenman');
    expect(csv).toContain('Berlika Üst');
  });

  it('covers all 30 equipment items and all 17 primary muscle groups', () => {
    expect(EQUIPMENT).toHaveLength(30);
    expect(EXERCISES.length).toBeGreaterThanOrEqual(150);
    const usedEq = new Set(EXERCISES.map((e) => e.equipmentId));
    expect(usedEq.size).toBe(30);
    const primaryMuscles = new Set(EXERCISES.flatMap((e) => e.primaryMuscles));
    for (const m of ALL_MUSCLES) {
      expect(primaryMuscles.has(m)).toBe(true);
    }
  });

  it('computes muscle recovery readiness and recommends freshest program day', () => {
    const chestDay: WorkoutSession = {
      id: 'rec-1',
      name: 'İtiş',
      startedAt: new Date(Date.now() - 4 * 3600000).toISOString(),
      endedAt: new Date(Date.now() - 3 * 3600000).toISOString(),
      durationSeconds: 3600,
      estimatedCalories: 350,
      exercises: [
        {
          id: 'e1',
          exerciseId: 'barbell-bench-press',
          targetReps: '6-8',
          restSeconds: 150,
          sets: [
            { id: 's1', type: 'N', weight: 80, reps: 8, rpe: 9.5, completed: true },
            { id: 's2', type: 'N', weight: 80, reps: 8, rpe: 9.5, completed: true },
            { id: 's3', type: 'N', weight: 80, reps: 7, rpe: 9.5, completed: true },
            { id: 's4', type: 'N', weight: 80, reps: 7, rpe: 9.5, completed: true },
          ],
        },
      ],
    };

    const rec = calculateMuscleRecovery([chestDay]);
    expect(rec.chest.readinessPercent).toBeLessThan(rec.quads.readinessPercent);
    expect(rec.quads.readinessPercent).toBe(100);

    const berlika = GYMS.find((g) => g.id === 'berlika-meram')!;
    const prog = generateProgramForGym(berlika, {
      goal: 'hypertrophy',
      daysPerWeek: 4,
      level: 'Orta',
      durationMinutes: 55,
      focus: 'balanced',
      includeCardio: false,
      respectClosedDays: true,
    });
    const best = recommendBestNextDay(prog.days, rec);
    expect(best).not.toBeNull();
    expect(best!.avgReadiness).toBeGreaterThanOrEqual(80);
  });

  it('provides mesocycle deload prescriptions and high-RPE fatigue detection', () => {
    const deload = getMesocyclePrescription({
      name: 'Blok 1',
      totalWeeks: 5,
      currentWeek: 2,
      isDeloadActive: true,
      startedAt: '2026-12-01',
    });
    expect(deload.weightMultiplier).toBe(0.85);
    expect(deload.targetRpe).toBe(6.5);

    const heavySessions: WorkoutSession[] = [0, 1, 2].map((i) => ({
      id: `h-${i}`,
      name: 'Ağır Seans',
      startedAt: new Date(Date.now() - i * 86400000).toISOString(),
      endedAt: new Date(Date.now() - i * 86400000 + 3600000).toISOString(),
      durationSeconds: 3600,
      estimatedCalories: 400,
      exercises: [
        {
          id: `he-${i}`,
          exerciseId: 'barbell-back-squat',
          targetReps: '6-8',
          restSeconds: 180,
          sets: [
            { id: `hs-${i}-1`, type: 'N', weight: 100, reps: 6, rpe: 9.5, completed: true },
            { id: `hs-${i}-2`, type: 'N', weight: 100, reps: 6, rpe: 9.5, completed: true },
          ],
        },
      ],
    }));

    const signal = detectDeloadNeed(heavySessions);
    expect(signal.recommended).toBe(true);
    expect(signal.recentAvgRpe).toBe(9.5);
  });

  it('includes custom exercises in catalog map, weekly volume and muscle recovery', () => {
    const customEx: Exercise = {
      id: 'custom-ex-berlika-hip',
      name: 'Berlika Abductor Makinesi',
      englishName: 'Berlika Abductor Machine',
      equipmentId: 'chest_press_machine',
      secondaryEquipmentIds: [],
      category: 'isolation',
      difficulty: 'Başlangıç',
      primaryMuscles: ['glutes'],
      secondaryMuscles: ['hamstrings'],
      machineSetup: {
        seatHeight: '3',
        pinAndWeight: '40 kg',
        gripAndStance: 'Doğal',
        bodyPosition: 'Dik',
        safetyCheck: 'Yavaş bırak',
      },
      executionSteps: ['Kontrollü aç ve kapat.'],
      breathing: 'Açarken nefes ver.',
      tempo: '2-1-2-0',
      tempoNote: 'Test',
      commonMistakes: [],
      proTips: [],
      alternatives: [],
      defaultRestSeconds: 60,
      defaultSets: 3,
      defaultRepRange: '12-15',
      animationType: 'bench_press',
    };

    const map = buildExerciseMap([customEx]);
    expect(map['custom-ex-berlika-hip']?.name).toBe('Berlika Abductor Makinesi');

    const session: WorkoutSession = {
      id: 'custom-s1',
      name: 'Özel Gün',
      startedAt: new Date(Date.now() - 2 * 3600000).toISOString(),
      endedAt: new Date(Date.now() - 1 * 3600000).toISOString(),
      durationSeconds: 1800,
      estimatedCalories: 180,
      exercises: [
        {
          id: 'ce1',
          exerciseId: customEx.id,
          targetReps: '12-15',
          restSeconds: 60,
          sets: [
            { id: 'cs1', type: 'N', weight: 40, reps: 15, rpe: 8, completed: true },
            { id: 'cs2', type: 'N', weight: 40, reps: 15, rpe: 8, completed: true },
          ],
        },
      ],
    };

    const vol = calculateWeeklyMuscleVolume([session], 7, [customEx]);
    expect(vol.glutes.sets).toBe(2);
    expect(vol.hamstrings.sets).toBe(1);

    const rec = calculateMuscleRecovery([session], [customEx]);
    expect(rec.glutes.readinessPercent).toBeLessThan(100);
  });

  it('analyzes balanced and push-dominant muscle balance ratios', () => {
    const emptyVol = calculateWeeklyMuscleVolume([]);
    const balancedVol = {
      ...emptyVol,
      chest: { muscle: 'chest' as const, sets: 6, status: 'Bakım' as const },
      lats: { muscle: 'lats' as const, sets: 6, status: 'Bakım' as const },
      quads: { muscle: 'quads' as const, sets: 6, status: 'Bakım' as const },
      hamstrings: { muscle: 'hamstrings' as const, sets: 3, status: 'Eksik' as const },
      glutes: { muscle: 'glutes' as const, sets: 3, status: 'Eksik' as const },
    };
    const balanced = calculateMuscleBalance(balancedVol);
    expect(balanced.pushPullStatus).toBe('Dengeli');
    expect(balanced.legStatus).toBe('Dengeli');

    const pushHeavyVol = {
      ...emptyVol,
      chest: { muscle: 'chest' as const, sets: 12, status: 'Optimal' as const },
      triceps: { muscle: 'triceps' as const, sets: 4, status: 'Bakım' as const },
      lats: { muscle: 'lats' as const, sets: 4, status: 'Bakım' as const },
    };
    const pushHeavy = calculateMuscleBalance(pushHeavyVol);
    expect(pushHeavy.pushPullStatus).toBe('İtiş Baskın');
    expect(pushHeavy.pushPullRatio).toBeGreaterThan(1.25);
  });

  it('builds tonnage series and 28-day activity cells with combined strength+recovery days', () => {
    const now = Date.UTC(2026, 11, 26, 20, 0, 0);
    const todayStr = new Date(now).toISOString().slice(0, 10);
    const sessions: WorkoutSession[] = [
      {
        id: 'ts1',
        name: 'Kuvvet 1',
        startedAt: `${todayStr}T18:00:00.000Z`,
        endedAt: `${todayStr}T19:00:00.000Z`,
        durationSeconds: 3600,
        estimatedCalories: 350,
        exercises: [
          {
            id: 'te1',
            exerciseId: 'barbell-bench-press',
            targetReps: '6-8',
            restSeconds: 120,
            sets: [
              { id: 'tset1', type: 'N', weight: 80, reps: 10, completed: true },
              { id: 'tset2', type: 'W', weight: 40, reps: 10, completed: true },
            ],
          },
        ],
      },
    ];
    const series = calculateTonnageSeries(sessions, 8);
    expect(series).toHaveLength(1);
    expect(series[0].tonnage).toBe(800);
    expect(series[0].workingSets).toBe(1);

    const grid = calculate28DayActivity(
      sessions,
      [
        {
          id: 'cr-t1',
          date: todayStr,
          type: 'swim_25m',
          title: 'Berlika Havuz',
          durationMinutes: 20,
          laps: 10,
          meters: 250,
        },
      ],
      now,
    );
    expect(grid).toHaveLength(28);
    const last = grid[grid.length - 1];
    expect(last.kind).toBe('both');
    expect(last.swimMeters).toBe(250);
    expect(last.strengthCount).toBe(1);
  });

  it('computes 7-day rolling weight average and weekly nutrition adherence', () => {
    const rolling = calculateRollingWeightAverage(
      [
        { id: 'm1', date: '2026-12-20', weightKg: 82 },
        { id: 'm2', date: '2026-12-21', weightKg: 80 },
        { id: 'm3', date: '2026-12-22', weightKg: 78 },
      ],
      3,
    );
    expect(rolling[2].rollingAvgKg).toBe(80);

    const now = Date.UTC(2026, 11, 26, 12, 0, 0);
    const adh = calculateWeeklyNutritionAdherence(
      [
        { id: 'n1', date: '2026-12-25', name: 'Öğün', calories: 2000, proteinG: 160, carbsG: 200, fatG: 60, time: '12:00' },
        { id: 'n2', date: '2026-12-26', name: 'Öğün', calories: 2400, proteinG: 180, carbsG: 240, fatG: 70, time: '12:00' },
      ],
      { calories: 2500, proteinG: 170, carbsG: 260, fatG: 75, waterMl: 3000 },
      7,
      now,
    );
    expect(adh.loggedDays).toBe(2);
    expect(adh.avgCalories).toBe(2200);
    expect(adh.avgProteinG).toBe(170);
    expect(adh.proteinAdherencePct).toBe(100);
  });

  it('scales weights and set counts cleanly when deload prescription is active', () => {
    const prescription = getMesocyclePrescription({
      name: 'Deload Test',
      totalWeeks: 5,
      currentWeek: 5,
      isDeloadActive: false,
      startedAt: '2026-12-01',
    });
    const scaledWeight = Math.round(((80 * prescription.weightMultiplier) / 2.5)) * 2.5;
    const scaledSets = Math.max(2, Math.round(4 * prescription.setMultiplier));
    expect(scaledWeight).toBe(67.5);
    expect(scaledSets).toBe(2);
  });

  it('migrates legacy storage without exerciseNotes cleanly', () => {
    const store = new Map<string, string>();
    const prev = (globalThis as { localStorage?: unknown }).localStorage;
    (globalThis as { localStorage?: unknown }).localStorage = {
      getItem: (k: string) => store.get(k) ?? null,
      setItem: (k: string, v: string) => store.set(k, v),
      removeItem: (k: string) => store.delete(k),
    };
    try {
      store.set(
        'demirfit_v1_state',
        JSON.stringify({
          activeProgramId: 'ppl-hypertrophy',
          nextDayIndex: 0,
          sessions: [],
          measurements: [],
          nutritionEntries: [],
          waterByDate: {},
          nutritionTargets: { calories: 2500, proteinG: 160, carbsG: 250, fatG: 75, waterMl: 3000 },
        }),
      );
      const migrated = loadState();
      expect(migrated.exerciseNotes).toEqual({});
      expect(migrated.customExercises).toEqual([]);
      expect(migrated.activeGymId).toBe('berlika-meram');
    } finally {
      (globalThis as { localStorage?: unknown }).localStorage = prev;
    }
  });

  it('calculates Apple Watch SE morning readiness score for peak and fatigued states', () => {
    const peak = calculateSEReadiness(
      { date: '2026-12-27', hrvMs: 62, restingHrBpm: 56, sleepHours: 8.1, baselineHrvMs: 50, baselineRhrBpm: 60 },
      45,
    );
    expect(peak.score).toBeGreaterThanOrEqual(78);
    expect(peak.tier).toBe('Tam Yük');
    expect(peak.loadMultiplier).toBe(1.0);

    const low = calculateSEReadiness(
      { date: '2026-12-27', hrvMs: 32, restingHrBpm: 67, sleepHours: 4.8, baselineHrvMs: 50, baselineRhrBpm: 60 },
      88,
    );
    expect(low.score).toBeLessThan(55);
    expect(low.tier).toBe('Aktif Toparlanma');
    expect(low.loadMultiplier).toBe(0.82);
  });

  it('computes 25m pool swim SWOLF score and efficiency rating', () => {
    const swim = calculateSwimSwolf(400, 384, 240, 25);
    expect(swim.laps).toBe(16);
    expect(swim.pacePer100mSec).toBe(96);
    expect(swim.swolf).toBe(39);
    expect(swim.efficiencyTR).toBe('İyi');
  });

  it('evaluates Karvonen Zone 2 lock states accurately', () => {
    const below = evaluateZone2Lock(120, 29, 60);
    expect(below.inZone).toBe(false);
    expect(below.cueTR).toBe('Hızlan (↑)');

    const inside = evaluateZone2Lock(145, 29, 60);
    expect(inside.inZone).toBe(true);
    expect(inside.cueTR).toBe('Hedef Bölge 2 ✓');

    const above = evaluateZone2Lock(165, 29, 60);
    expect(above.inZone).toBe(false);
    expect(above.cueTR).toBe('Yavaşla (↓)');
  });

  it('estimates Apple Watch SE battery drain and motion-sleep savings', () => {
    const saved = estimateSEBatteryDrain(60, 'strength', true);
    const full = estimateSEBatteryDrain(60, 'strength', false);
    expect(saved.drainPercent).toBe(9);
    expect(saved.savedPercent).toBe(4);
    expect(full.drainPercent).toBe(13);
    expect(full.savedPercent).toBe(0);
  });

  it('evaluates blood pressure exercise safety guidance tiers accurately', () => {
    const normal = evaluateBloodPressure(118, 76);
    expect(normal.severity).toBe('normal');
    expect(normal.avoidValsalva).toBe(false);

    const elevated = evaluateBloodPressure(134, 82);
    expect(elevated.severity).toBe('elevated');
    expect(elevated.avoidValsalva).toBe(true);
    expect(elevated.preferZone2).toBe(false);

    const high = evaluateBloodPressure(145, 92);
    expect(high.severity).toBe('high');
    expect(high.preferZone2).toBe(true);
    expect(high.pauseIntenseTraining).toBe(false);

    const critical = evaluateBloodPressure(185, 110);
    expect(critical.severity).toBe('critical');
    expect(critical.pauseIntenseTraining).toBe(true);
  });

  it('classifies VO2max and 1-minute heart rate recovery cleanly', () => {
    const good = evaluateCardioHealth({ vo2Max: 44.2, hrr1MinBpm: 28, updatedAt: '2026-12-27' });
    expect(good.vo2LabelTR).toBe('İyi');
    expect(good.hrrLabelTR).toBe('İyi');

    const elite = evaluateCardioHealth({ vo2Max: 50, hrr1MinBpm: 34, updatedAt: '2026-12-27' });
    expect(elite.vo2LabelTR).toBe('Üstün');
    expect(elite.hrrLabelTR).toBe('Mükemmel');
  });

  it('detects multi-signal stress/fatigue deviations without medical claims', () => {
    const normal = detectStressOrIllnessSignal({
      date: '2026-12-27',
      hrvMs: 52,
      restingHrBpm: 59,
      sleepHours: 7.5,
      baselineHrvMs: 50,
      baselineRhrBpm: 60,
    });
    expect(normal.level).toBe('normal');

    const alert = detectStressOrIllnessSignal({
      date: '2026-12-27',
      hrvMs: 34,
      restingHrBpm: 67,
      sleepHours: 5.0,
      baselineHrvMs: 50,
      baselineRhrBpm: 60,
    });
    expect(alert.level).toBe('alert');
    expect(alert.flaggedSignals.length).toBeGreaterThanOrEqual(2);
  });

  it('estimates workout and sauna hydration need rounded to 250 ml', () => {
    expect(estimateWorkoutHydrationMl(60, 140, 12)).toBe(1000);
    expect(estimateWorkoutHydrationMl(10, 110, 0)).toBe(250);
  });

  it('cycles 4-4-6 cooldown breathing phases correctly', () => {
    expect(getBreathingPhase(0).labelTR).toBe('Nefes Al');
    expect(getBreathingPhase(5).labelTR).toBe('Tut');
    expect(getBreathingPhase(10).labelTR).toBe('Yavaşça Ver');
    expect(getBreathingPhase(14).cycleNumber).toBe(2);
  });

  it('round-trips Turkish program share URLs and rejects invalid tokens', () => {
    const berlika = GYMS.find((g) => g.id === 'berlika-meram')!;
    const prog = generateProgramForGym(berlika, {
      goal: 'hypertrophy',
      daysPerWeek: 3,
      level: 'Orta',
      durationMinutes: 55,
      focus: 'balanced',
      includeCardio: true,
      respectClosedDays: true,
    });
    prog.name = 'Berlika Güç & Şekillenme Planı';
    const url = encodeProgramToShareUrl(prog, 'https://mujo5.github.io/demirfit/');
    expect(url).toContain('?importProgram=');
    const token = new URL(url).searchParams.get('importProgram')!;
    const decoded = decodeProgramFromToken(token);
    expect(decoded).not.toBeNull();
    expect(decoded?.name).toBe('Berlika Güç & Şekillenme Planı');
    expect(decoded?.days).toHaveLength(3);
    expect(decodeProgramFromToken('bozuk-token!!!')).toBeNull();
  });

  it('drives 4-minute HIIT Tabata work/rest/done states cleanly', () => {
    const start = getTabataState(0);
    expect(start.round).toBe(1);
    expect(start.phase).toBe('work');
    expect(start.remainingInPhase).toBe(20);

    const rest = getTabataState(22);
    expect(rest.round).toBe(1);
    expect(rest.phase).toBe('rest');
    expect(rest.remainingInPhase).toBe(8);

    const done = getTabataState(240);
    expect(done.phase).toBe('done');
    expect(done.totalRemaining).toBe(0);
  });

  it('generates valid finite 3D poses, muscle pads and trajectories for all 52 exercises', () => {
    expect(EXERCISES.length).toBeGreaterThanOrEqual(52);
    for (const ex of EXERCISES) {
      const cfg = resolve3DPattern(ex);
      const traj = sampleTrajectory3D(cfg.pattern, 16);
      expect(traj.length).toBe(17);

      const sampledPhases = [0, 0.25, 0.5, 0.75, 1];
      let maxDisplacement = 0;
      const firstPose = sampleExercisePose3D(cfg.pattern, 0).pose;

      for (const p of sampledPhases) {
        const { pose, contraction, trackPoint } = sampleExercisePose3D(cfg.pattern, p);
        expect(Number.isFinite(contraction)).toBe(true);
        expect(Number.isFinite(trackPoint.x) && Number.isFinite(trackPoint.y) && Number.isFinite(trackPoint.z)).toBe(true);

        const joints = Object.values(pose);
        for (const j of joints) {
          expect(Number.isFinite(j.x) && Number.isFinite(j.y) && Number.isFinite(j.z)).toBe(true);
        }

        const prims = buildScenePrimitives3D(pose, cfg.prop, ex.primaryMuscles, ex.secondaryMuscles, contraction, true);
        expect(prims.length).toBeGreaterThan(20);

        const ang = computeJointAngles3D(pose);
        for (const deg of [ang.elbowDeg, ang.kneeDeg, ang.hipDeg, ang.torsoLeanDeg]) {
          expect(Number.isFinite(deg)).toBe(true);
          expect(deg).toBeGreaterThanOrEqual(0);
          expect(deg).toBeLessThanOrEqual(180);
        }

        // Track maximum displacement across joints between bottom & current phase
        const keys = Object.keys(pose) as (keyof typeof pose)[];
        for (const k of keys) {
          const d = len3(sub3(pose[k], firstPose[k]));
          if (d > maxDisplacement) maxDisplacement = d;
        }
      }

      // Every dynamic exercise must visibly move by > 3 cm
      if (!cfg.isIsometric) {
        expect(maxDisplacement, `Expected visible motion for ${ex.id}`).toBeGreaterThan(0.03);
      }

      // Every primary muscle maps to at least one 3D pad
      const pads = buildMusclePads3D(firstPose, ex.primaryMuscles);
      expect(pads.length, `Missing 3D muscle pad for ${ex.id}`).toBeGreaterThan(0);
    }
  });

  it('parses numeric, isometric and cardio tempo strings cleanly', () => {
    const t = parseTempoTimeline('3-1-1-0');
    expect(t.eccentric).toBe(3);
    expect(t.bottomPause).toBe(1);
    expect(t.concentric).toBe(1);
    expect(t.topPause).toBe(0);
    expect(t.total).toBe(5);
    expect(sampleTempoAtTime(1.5, 1, t).phaseId).toBe('eccentric');
    expect(sampleTempoAtTime(3.5, 1, t).phaseId).toBe('bottom_pause');
    expect(sampleTempoAtTime(4.5, 1, t).phaseId).toBe('concentric');

    const iso = parseTempoTimeline('İzometrik');
    expect(iso.isIsometric).toBe(true);
    expect(sampleTempoAtTime(1.0, 1, iso).phaseId).toBe('isometric');

    const cardio = parseTempoTimeline('Sürekli Tempo', false, true);
    expect(cardio.isCardio).toBe(true);
    expect(sampleTempoAtTime(0.5, 1, cardio).phaseId).toBe('cardio');
  });

  it('classifies all 17 muscles smoothly on bind-pose human vertices', () => {
    const samples: Record<string, [number, number, number]> = {
      chest: [0.10, 1.35, 0.10],
      upper_chest: [0.09, 1.44, 0.08],
      abs: [0.04, 1.16, 0.10],
      obliques: [0.14, 1.16, 0.04],
      lats: [0.15, 1.27, -0.06],
      upper_back: [0.10, 1.43, -0.09],
      lower_back: [0.06, 1.12, -0.09],
      front_delts: [0.22, 1.45, 0.06],
      side_delts: [0.24, 1.47, 0.0],
      rear_delts: [0.22, 1.45, -0.08],
      biceps: [0.38, 1.44, 0.05],
      triceps: [0.38, 1.43, -0.07],
      forearms: [0.62, 1.44, 0.0],
      glutes: [0.10, 0.97, -0.09],
      quads: [0.10, 0.74, 0.08],
      hamstrings: [0.10, 0.73, -0.08],
      calves: [0.10, 0.32, -0.06],
    };
    for (const m of ALL_MUSCLES) {
      const [x, y, z] = samples[m];
      const w = singleMuscleWeightAt(m, x, y, z);
      expect(w, `Expected non-zero weight for ${m}`).toBeGreaterThan(0.5);
      expect(w).toBeLessThanOrEqual(1);
    }
    const mask = computeVertexMuscleMask(0.10, 1.35, 0.10, ['chest'], ['front_delts']);
    expect(mask.primary).toBeGreaterThan(0.8);
    expect(mask.secondary).toBe(0);
  });

  it('enforces correct facing orientation and zero bench/floor clipping across all 52 exercises', () => {
    const supinePatterns = new Set([
      'barbell_bench_press',
      'dumbbell_bench_press',
      'dumbbell_floor_press',
      'incline_dumbbell_press',
      'smith_incline_press',
      'incline_dumbbell_curl',
      'leg_press_45',
      'hip_thrust',
      'decline_crunch',
      'dead_bug',
    ]);
    const benchTopMinPatterns = new Set([
      'barbell_bench_press',
      'dumbbell_bench_press',
      'incline_dumbbell_press',
      'smith_incline_press',
    ]);

    for (const ex of EXERCISES) {
      const cfg = resolve3DPattern(ex);
      for (const p of [0, 0.5, 1]) {
        const { pose } = sampleExercisePose3D(cfg.pattern, p);
        const up = norm3(sub3(pose.chest, pose.pelvis));
        const left = norm3(sub3(pose.shoulderL, pose.shoulderR));
        let fwd = norm3(cross3(left, up));
        if (cfg.pattern === 'plank') {
          fwd = { x: -fwd.x, y: -fwd.y, z: -fwd.z };
          expect(fwd.y, `plank must face floor at p=${p}`).toBeLessThan(-0.7);
        } else if (supinePatterns.has(cfg.pattern)) {
          expect(fwd.y, `${ex.id} must face UP at p=${p}`).toBeGreaterThan(0.25);
        } else if (cfg.pattern !== 'barbell_row' && cfg.pattern !== 'one_arm_dumbbell_row' && cfg.pattern !== 'romanian_deadlift' && cfg.pattern !== 'back_extension_45' && cfg.pattern !== 'cable_crunch') {
          expect(fwd.z, `${ex.id} must face forward +Z at p=${p}`).toBeGreaterThan(0.15);
        }

        // Strict bench top clearance: spine joints strictly ABOVE 0.48 m bench top
        if (benchTopMinPatterns.has(cfg.pattern)) {
          expect(pose.pelvis.y, `${ex.id} pelvis clipping bench`).toBeGreaterThanOrEqual(0.58);
          expect(pose.chest.y, `${ex.id} chest clipping bench`).toBeGreaterThanOrEqual(0.58);
          expect(pose.head.y, `${ex.id} head clipping bench`).toBeGreaterThanOrEqual(0.58);
        }

        // No floor clipping on torso joints
        expect(pose.pelvis.y, `${ex.id} pelvis below floor`).toBeGreaterThan(0.12);
        expect(pose.chest.y, `${ex.id} chest below floor`).toBeGreaterThan(0.12);
      }
    }
  });

  it('enforces floor clearance and human limb reach bounds across all 52 exercises and 5 phases', () => {
    const dist3 = (a: { x: number; y: number; z: number }, b: { x: number; y: number; z: number }) =>
      Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z);
    const violations: string[] = [];

    for (const ex of EXERCISES) {
      const cfg = resolve3DPattern(ex);
      for (const p of [0, 0.25, 0.5, 0.75, 1]) {
        const { pose } = sampleExercisePose3D(cfg.pattern, p);
        const minY = Math.min(pose.footL.y, pose.footR.y, pose.handL.y, pose.handR.y, pose.pelvis.y);
        if (minY < -0.04) {
          violations.push(`${ex.id}@${p}: minY=${minY.toFixed(3)} < -0.04`);
        }

        const checks = [
          ['upperArmL', dist3(pose.shoulderL, pose.elbowL), 0.18, 0.42],
          ['upperArmR', dist3(pose.shoulderR, pose.elbowR), 0.18, 0.42],
          ['forearmL', dist3(pose.elbowL, pose.handL), 0.16, 0.40],
          ['forearmR', dist3(pose.elbowR, pose.handR), 0.16, 0.40],
          ['thighL', dist3(pose.hipL, pose.kneeL), 0.30, 0.58],
          ['thighR', dist3(pose.hipR, pose.kneeR), 0.30, 0.58],
          ['shinL', dist3(pose.kneeL, pose.ankleL), 0.28, 0.56],
          ['shinR', dist3(pose.kneeR, pose.ankleR), 0.28, 0.56],
        ] as const;

        for (const [label, len, lo, hi] of checks) {
          if (len < lo || len > hi) {
            violations.push(`${ex.id}@${p}: ${label}=${len.toFixed(3)} [${lo},${hi}]`);
          }
        }
      }
    }
    expect(violations).toEqual([]);
  });

  it('recommends freshest non-recent day and softens load when readiness < 65', () => {
    const program = PROGRAMS.find((p) => p.id === 'ppl-hypertrophy')!;
    const pushDay = program.days[0];
    const nowMs = Date.now();
    const recentPush = {
      id: 'ws-recent-push',
      programId: program.id,
      dayId: pushDay.id,
      name: pushDay.name,
      startedAt: new Date(nowMs - 7 * 3_600_000).toISOString(),
      endedAt: new Date(nowMs - 6 * 3_600_000).toISOString(),
      durationSeconds: 3600,
      estimatedCalories: 400,
      warmupId: 'upper',
      cooldownId: 'upper_stretch',
      exercises: pushDay.exercises.map((pe) => ({
        id: `log-${pe.exerciseId}`,
        exerciseId: pe.exerciseId,
        targetReps: pe.targetReps,
        restSeconds: pe.restSeconds,
        sets: [0, 1, 2, 3].map((i) => ({
          id: `s-${i}`,
          type: 'N' as const,
          weight: 80,
          reps: 10,
          rpe: 8.5,
          completed: true,
        })),
      })),
    };

    const rec = recommendAdaptiveNextDay(
      program,
      [recentPush],
      { date: '2026-12-29', hrvMs: 32, restingHrBpm: 67, sleepHours: 5.0, baselineHrvMs: 50, baselineRhrBpm: 60 },
      [],
      nowMs,
    );
    expect(rec.day.id).not.toBe(pushDay.id);
    expect(rec.readinessScore).toBeLessThan(65);
    expect(rec.loadScaleMultiplier).toBe(0.88);
    expect(rec.setDelta).toBe(-1);

    const bench = EXERCISE_MAP['barbell-bench-press'];
    const adjusted = getAdjustedOverloadSuggestion(bench, [recentPush], rec.readinessScore);
    expect(adjusted).not.toBeNull();
    expect(adjusted!.suggestedWeight).toBeLessThan(82.5);
  });

  it('cycles recomposition carbs and boosts hydration on training/sauna days', () => {
    const bio = { gender: 'male' as const, age: 29, heightCm: 178, weightKg: 80, activity: 'moderate' as const, goal: 'cut' as const };
    const base = { calories: 2400, proteinG: 150, carbsG: 240, fatG: 70, waterMl: 2800 };
    const trainRx = getDailyNutritionPrescription(bio, base, true, true, 1);
    const restRx = getDailyNutritionPrescription(bio, base, false, false, 0);
    expect(trainRx.calories).toBeGreaterThan(restRx.calories);
    expect(trainRx.carbsG).toBeGreaterThan(restRx.carbsG);
    expect(trainRx.proteinG).toBe(160);
    expect(trainRx.waterMl).toBeGreaterThan(restRx.waterMl);
  });

  it('generates weekly smart coach report with weight trend and lagging muscles', () => {
    const nowMs = Date.now();
    const report = buildWeeklyCoachReport(
      [],
      [
        { id: 'm1', date: new Date(nowMs - 10 * 86_400_000).toISOString().slice(0, 10), weightKg: 80.5 },
        { id: 'm2', date: new Date(nowMs - 5 * 86_400_000).toISOString().slice(0, 10), weightKg: 80.1 },
        { id: 'm3', date: new Date(nowMs).toISOString().slice(0, 10), weightKg: 79.8 },
      ],
      [],
      nowMs,
    );
    expect(report.weeklyWeightDeltaKg).not.toBeNull();
    expect(report.laggingMusclesTR.length).toBeGreaterThan(0);
    expect(report.headlineTR.length).toBeGreaterThan(0);
  });

  it('validates all 5 universal gym templates against catalog equipment', () => {
    const validIds = new Set(EQUIPMENT.map((e) => e.id));
    expect(GYM_TEMPLATES.length).toBe(5);
    for (const tpl of GYM_TEMPLATES) {
      expect(tpl.equipmentIds.length).toBeGreaterThan(0);
      expect(tpl.equipmentIds.every((id) => validIds.has(id))).toBe(true);
    }
  });

  it('round-trips shareable gym URLs and rejects invalid tokens', () => {
    const gym = {
      id: 'g-1',
      name: 'Merkez Fitness',
      city: 'İstanbul',
      address: '',
      phone: '',
      sourceUrl: '',
      hours: '07:00 – 23:00',
      closedDays: ['Salı'],
      equipmentBrand: 'Karma',
      analysisSummary: 'Test',
      recoveryAmenities: ['Sauna / Hamam'],
      verifiedEquipmentIds: ['dumbbell', 'flat_bench', 'barbell'],
      unverifiedEquipmentIds: [],
      availableEquipmentIds: ['dumbbell', 'flat_bench', 'barbell'],
      isCustom: true,
    };
    const url = encodeGymToShareUrl(gym, 'https://mujo5.github.io/demirfit/');
    const token = url.split('importGym=')[1];
    const decoded = decodeGymFromToken(token);
    expect(decoded).not.toBeNull();
    expect(decoded!.name).toBe('Merkez Fitness');
    expect(decoded!.closedDays).toEqual(['Salı']);
    expect(decoded!.availableEquipmentIds).toEqual(['dumbbell', 'flat_bench', 'barbell']);
    expect(decodeGymFromToken('bad')).toBeNull();
  });

  it('parses gym QR, machine QR and external turnstile QR fingerprints cleanly', () => {
    const gym = {
      id: 'berlika-meram',
      name: 'Berlika Spor Merkezi',
      city: 'Konya',
      address: '',
      phone: '',
      sourceUrl: '',
      hours: '08:00 – 22:00',
      closedDays: ['Pazartesi'],
      equipmentBrand: 'Technogym',
      analysisSummary: 'Test',
      recoveryAmenities: ['Havuz'],
      verifiedEquipmentIds: ['leg_press_machine', 'dumbbell'],
      unverifiedEquipmentIds: [],
      availableEquipmentIds: ['leg_press_machine', 'dumbbell'],
      isCustom: false,
    };
    const gymUrl = encodeGymToShareUrl(gym, 'https://mujo5.github.io/demirfit/');
    const parsedGym = parseScannedQR(gymUrl);
    expect(parsedGym?.kind).toBe('gymShare');
    if (parsedGym?.kind === 'gymShare') {
      expect(parsedGym.gym.name).toBe('Berlika Spor Merkezi');
    }

    const machineUrl = encodeMachineShareUrl('leg_press_machine', 'berlika-meram', 'https://mujo5.github.io/demirfit/');
    const parsedMachine = parseScannedQR(machineUrl);
    expect(parsedMachine).toEqual({
      kind: 'machine',
      equipmentId: 'leg_press_machine',
      gymId: 'berlika-meram',
    });

    const t1 = parseScannedQR('https://gate.example.com/turnstile?card=9981');
    const t2 = parseScannedQR('https://gate.example.com/turnstile?card=9981');
    expect(t1?.kind).toBe('externalTurnstile');
    expect(t1).toEqual(t2);
    expect(parseScannedQR('   ')).toBeNull();
  });

  it('builds check-in brief with visit counts, weekly streak and last tonnage', () => {
    const now = new Date('2026-12-29T10:00:00Z');
    const lastWeek = new Date(now.getTime() - 7 * 86_400_000);
    const gym = {
      id: 'g-brief',
      name: 'Atletik Kulüp',
      city: 'Ankara',
      address: '',
      phone: '',
      sourceUrl: '',
      hours: '07:00 – 23:00',
      closedDays: [],
      equipmentBrand: 'Karma',
      analysisSummary: '',
      recoveryAmenities: [],
      verifiedEquipmentIds: ['barbell', 'flat_bench'],
      unverifiedEquipmentIds: [],
      availableEquipmentIds: ['barbell', 'flat_bench'],
      isCustom: true,
    };
    const brief = buildCheckInBrief({
      gym,
      isNewlyImported: false,
      checkIns: [
        {
          id: 'c1',
          gymId: gym.id,
          gymName: gym.name,
          checkedInAt: lastWeek.toISOString(),
          dateKey: lastWeek.toISOString().slice(0, 10),
          source: 'turnstile_qr',
        },
        {
          id: 'c2',
          gymId: gym.id,
          gymName: gym.name,
          checkedInAt: now.toISOString(),
          dateKey: now.toISOString().slice(0, 10),
          source: 'qr',
        },
      ],
      sessions: [
        {
          id: 's-last',
          name: 'İtiş A',
          startedAt: lastWeek.toISOString(),
          endedAt: lastWeek.toISOString(),
          durationSeconds: 3000,
          estimatedCalories: 350,
          exercises: [
            {
              id: 'el1',
              exerciseId: 'barbell-bench-press',
              targetReps: '8-10',
              restSeconds: 120,
              sets: [
                { id: 'st1', type: 'N', weight: 80, reps: 8, completed: true },
                { id: 'st2', type: 'N', weight: 80, reps: 8, completed: true },
              ],
            },
          ],
        },
      ],
      readinessInput: {
        date: '2026-12-29',
        hrvMs: 56,
        restingHrBpm: 58,
        sleepHours: 7.5,
      },
      recommendedDayName: 'Çekiş A',
      recommendedDayId: 'pull-a',
      now,
    });
    expect(brief.totalVisitsAtGym).toBe(2);
    expect(brief.monthlyVisits).toBe(2);
    expect(brief.weeklyStreak).toBeGreaterThanOrEqual(2);
    expect(brief.lastSessionTonnageKg).toBe(1280);
    expect(brief.lastSessionName).toBe('İtiş A');
    expect(brief.recommendedDayName).toBe('Çekiş A');
  });

  it('computes Swim CSS pace zones, moving pace, DPS, SPM and normalized SWOLF', () => {
    const css = calculateCSS(460, 215);
    expect(css.cssPacePer100mSec).toBe(123);
    expect(css.z1RecoverySec).toBe(141);
    expect(css.z2AerobicSec).toBe(131);
    expect(formatSwimPace(css.cssPacePer100mSec)).toBe('2:03 /100m');

    const metrics = analyzeSwimSession({
      distanceMeters: 1000,
      totalSeconds: 1320,
      restSeconds: 120,
      poolLength: '25m',
      strokeCount: 680,
    });
    expect(metrics.laps).toBe(40);
    expect(metrics.movingPacePer100mSec).toBe(120);
    expect(metrics.dpsMeters).toBeGreaterThan(1.4);
    expect(metrics.spm).toBeGreaterThan(30);
    expect(metrics.swolfScore).not.toBeNull();
  });

  it('generates 4-phase pool-snapped swim plans with upper-body fatigue guard', () => {
    const plan = generateSwimPlan({
      goal: 'cssSpeed',
      level: 'intermediate',
      poolLength: '50m',
      durationMinutes: 40,
      recentUpperBodyFatigue: true,
    });
    expect(plan.goal).toBe('recovery');
    expect(plan.hybridWarningTR).toBeTruthy();
    expect(plan.blocks.length).toBe(4);
    expect(plan.totalMeters % 50).toBe(0);
    expect(SWIM_DRILLS.length).toBe(6);
  });

  it('flags joint-sensitive exercises and parses BLE 0x2A37 heart rate bytes', () => {
    expect(getFlaggedJoints({ id: 'barbell-bench-press' })).toContain('shoulder');
    expect(isExerciseJointSafe({ id: 'cable-face-pull' }, ['shoulder'])).toBe(true);
    expect(getJointCautionTR({ id: 'barbell-back-squat' }, ['lower_back'])).toBeTruthy();

    expect(parseBleHeartRateMeasurement(new Uint8Array([0x00, 142]))).toBe(142);
    expect(parseBleHeartRateMeasurement(new Uint8Array([0x01, 0x9c, 0x00]))).toBe(156);
    expect(parseBleHeartRateMeasurement(new Uint8Array([]))).toBeNull();
    expect(parseBleHeartRateMeasurement(new Uint8Array([0x00, 12]))).toBeNull();
  });

  it('round-trips demirfit-universal-v1 backup JSON cleanly including iOS-shaped payload', () => {
    const base = createSeedState();
    base.jointGuards = ['shoulder'];
    const raw = exportUniversalBackup(base);
    const parsed = parseUniversalOrLegacyBackup(raw, base);
    expect(parsed).not.toBeNull();
    expect(parsed!.jointGuards).toEqual(['shoulder']);
    expect(parsed!.activeGymId).toBe(base.activeGymId);

    const iosJson = JSON.stringify({
      schemaVersion: 'demirfit-universal-v1',
      exportedAt: '2026-12-31T14:25:10.456Z',
      platform: 'ios',
      activeGymId: base.activeGymId,
      savedGyms: base.savedGyms,
      sessions: [],
      measurements: [],
      waterByDate: { '2026-12-31': 2250 },
      exerciseNotes: {},
      bloodPressureLogs: [],
      swimLogs: [],
      checkIns: [],
      jointGuards: ['knee'],
    });
    const imported = parseUniversalOrLegacyBackup(iosJson, base);
    expect(imported).not.toBeNull();
    expect(imported!.jointGuards).toEqual(['knee']);
    expect(imported!.waterByDate['2026-12-31']).toBe(2250);
    expect(parseUniversalOrLegacyBackup('invalid json', base)).toBeNull();
  });

  it('counts squat and press reps cleanly via LiveFormRepCounter', () => {
    const squat = new LiveFormRepCounter();
    squat.process({ mode: 'squat', hip: { x: 0.48, y: 0.52 }, knee: { x: 0.52, y: 0.32 }, ankle: { x: 0.50, y: 0.12 } });
    const bot = squat.process({ mode: 'squat', hip: { x: 0.30, y: 0.33 }, knee: { x: 0.52, y: 0.32 }, ankle: { x: 0.50, y: 0.12 } });
    expect(bot.isGoodDepth).toBe(true);
    const top = squat.process({ mode: 'squat', hip: { x: 0.48, y: 0.52 }, knee: { x: 0.52, y: 0.32 }, ankle: { x: 0.50, y: 0.12 } });
    expect(top.repCount).toBe(1);
  });

  it('parses hands-free Turkish workout voice commands cleanly', () => {
    expect(parseTurkishWorkoutCommand('80 kilo 8 tekrar kaydet')).toEqual({ kind: 'logSet', weightKg: 80, reps: 8 });
    expect(parseTurkishWorkoutCommand('82,5 kg 6')).toEqual({ kind: 'logSet', weightKg: 82.5, reps: 6 });
    expect(parseTurkishWorkoutCommand('set bitti')).toEqual({ kind: 'completeCurrentSet' });
    expect(parseTurkishWorkoutCommand('30 saniye uzat')).toEqual({ kind: 'adjustRest', deltaSeconds: 30 });
    expect(parseTurkishWorkoutCommand('dinlenmeyi geç')).toEqual({ kind: 'skipRest' });
    expect(parseTurkishWorkoutCommand('alet dolu alternatif ver')).toEqual({ kind: 'swapBusyMachine' });
    expect(parseTurkishWorkoutCommand('sıradaki ne')).toEqual({ kind: 'repeatNextCue' });
  });
});
