import { describe, expect, it } from 'vitest';
import { ALL_MUSCLES, EQUIPMENT, EXERCISE_MAP, EXERCISES, GYMS } from '@/data/catalog';
import { buildPresetProfile, findAlternatives, isExerciseAvailable } from '@/engines/equipment';
import { exportSessionsCSV, generateProgramICS } from '@/engines/exportIntegrations';
import { analyzeGymInput } from '@/engines/gymAnalyzer';
import { detectDeloadNeed, getMesocyclePrescription } from '@/engines/mesocycle';
import { calculatePlates, estimated1RM, getOverloadSuggestion } from '@/engines/overload';
import { generateProgramForGym } from '@/engines/programGenerator';
import { calculateMuscleRecovery, recommendBestNextDay } from '@/engines/recovery';
import { calculateTDEEAndTargets } from '@/engines/tdee';
import { calculatePersonalRecords, calculateWeeklyMuscleVolume } from '@/engines/volume';
import type { WorkoutSession } from '@/types/models';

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
    expect(EXERCISES).toHaveLength(52);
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
});
