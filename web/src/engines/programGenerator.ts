import { EXERCISE_MAP } from '@/data/catalog';
import { isExerciseJointSafe, type JointGuard } from '@/engines/jointGuardAndBle';
import type {
  GymFacility,
  Program,
  ProgramDay,
  ProgramExercise,
  ProgramFocus,
  ProgramGeneratorConfig,
  ProgramGoal,
} from '@/types/models';

const WEEKDAYS = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

const GOAL_META: Record<
  ProgramGoal,
  { label: string; compoundReps: string; isoReps: string; rpe: number; restComp: number; restIso: number; setsDelta: number }
> = {
  hypertrophy: {
    label: 'Kas Gelişimi (Hipertrofi)',
    compoundReps: '8-10',
    isoReps: '12-15',
    rpe: 8.5,
    restComp: 120,
    restIso: 75,
    setsDelta: 0,
  },
  fat_loss: {
    label: 'Yağ Yakımı & Sıkılaşma',
    compoundReps: '10-12',
    isoReps: '12-15',
    rpe: 8,
    restComp: 75,
    restIso: 50,
    setsDelta: 0,
  },
  strength: {
    label: 'Güç & Kuvvet Artışı',
    compoundReps: '5-7',
    isoReps: '8-10',
    rpe: 8.5,
    restComp: 165,
    restIso: 90,
    setsDelta: 1,
  },
  conditioning: {
    label: 'Kondisyon & Sağlık',
    compoundReps: '10-12',
    isoReps: '15-18',
    rpe: 7.5,
    restComp: 60,
    restIso: 45,
    setsDelta: -1,
  },
};

const FOCUS_LABELS: Record<ProgramFocus, string> = {
  balanced: 'Dengeli Tüm Vücut',
  upper_push: 'Göğüs & İtiş Odaklı',
  back_shoulders: 'Sırt, Omuz & Postür',
  legs_glutes: 'Bacak & Kalça Odaklı',
  core_posture: 'Core & Bel Sağlığı',
};

interface SlotTemplate {
  candidates: string[];
  isCompound: boolean;
  baseSets: number;
  tag?: 'push' | 'pull' | 'legs' | 'core' | 'cardio';
  supersetGroup?: string;
}

function pickAvailable(
  candidates: string[],
  availableEq: Set<string>,
  used: Set<string>,
  jointGuards?: JointGuard[],
): string | null {
  if (jointGuards && jointGuards.length > 0) {
    for (const id of candidates) {
      if (used.has(id)) continue;
      const ex = EXERCISE_MAP[id];
      if (ex && availableEq.has(ex.equipmentId) && isExerciseJointSafe(ex, jointGuards)) {
        used.add(id);
        return id;
      }
    }
  }
  for (const id of candidates) {
    if (used.has(id)) continue;
    const ex = EXERCISE_MAP[id];
    if (ex && availableEq.has(ex.equipmentId)) {
      used.add(id);
      return id;
    }
  }
  return null;
}

function scheduleWeekdays(daysPerWeek: number, closedDays: string[], respectClosedDays: boolean): string[] {
  const closedSet = new Set(respectClosedDays ? closedDays : []);
  const openDays = WEEKDAYS.filter((d) => !closedSet.has(d));
  const pool = openDays.length >= daysPerWeek ? openDays : WEEKDAYS;

  if (pool.length === 6) {
    if (daysPerWeek === 2) return [pool[0], pool[3]];
    if (daysPerWeek === 3) return [pool[0], pool[2], pool[4]];
    if (daysPerWeek === 4) return [pool[0], pool[1], pool[3], pool[5]];
    if (daysPerWeek === 5) return [pool[0], pool[1], pool[2], pool[4], pool[5]];
    return pool.slice(0, 6);
  }

  // General evenly spaced fallback
  const chosen: string[] = [];
  for (let i = 0; i < daysPerWeek; i++) {
    const idx = Math.min(pool.length - 1, Math.round((i * (pool.length - 1)) / Math.max(1, daysPerWeek - 1)));
    const candidate = pool[idx];
    if (!chosen.includes(candidate)) chosen.push(candidate);
    else {
      const nextOpen = pool.find((d) => !chosen.includes(d));
      if (nextOpen) chosen.push(nextOpen);
    }
  }
  return chosen;
}

function buildDayExercises(
  slots: SlotTemplate[],
  gym: GymFacility,
  config: ProgramGeneratorConfig,
): ProgramExercise[] {
  const availableEq = new Set(gym.availableEquipmentIds);
  const used = new Set<string>();
  const meta = GOAL_META[config.goal];
  const maxMainExercises = config.durationMinutes === 40 ? 5 : config.durationMinutes === 55 ? 6 : 7;

  const picked: ProgramExercise[] = [];
  for (const slot of slots) {
    if (slot.tag !== 'cardio' && picked.length >= maxMainExercises) continue;
    const exerciseId = pickAvailable(slot.candidates, availableEq, used, config.jointGuards);
    if (!exerciseId) continue;

    if (slot.tag === 'cardio') {
      const minutes = config.goal === 'fat_loss' || config.goal === 'conditioning' ? 18 : 12;
      picked.push({
        exerciseId,
        targetSets: 1,
        targetReps: `${minutes} dk`,
        targetRpe: 7,
        restSeconds: 30,
        note: 'Bölge 2 nabız bandı (115–135 BPM) hedefle.',
      });
      continue;
    }

    let sets = slot.baseSets + meta.setsDelta;
    if (config.level === 'Başlangıç') sets = Math.max(2, sets - 1);
    if (config.level === 'İleri') sets = Math.min(5, sets + 1);
    if (
      (config.focus === 'upper_push' && slot.tag === 'push') ||
      (config.focus === 'back_shoulders' && slot.tag === 'pull') ||
      (config.focus === 'legs_glutes' && slot.tag === 'legs') ||
      (config.focus === 'core_posture' && slot.tag === 'core')
    ) {
      sets = Math.min(5, sets + 1);
    }
    sets = Math.max(2, sets);

    picked.push({
      exerciseId,
      targetSets: sets,
      targetReps: slot.isCompound ? meta.compoundReps : meta.isoReps,
      targetRpe: meta.rpe,
      restSeconds: slot.isCompound ? meta.restComp : meta.restIso,
      supersetGroup: slot.supersetGroup,
    });
  }

  return picked;
}

const SLOTS = {
  chestMain: { candidates: ['barbell-bench-press', 'chest-press-machine', 'incline-dumbbell-press', 'smith-incline-press', 'dumbbell-floor-press'], isCompound: true, baseSets: 3, tag: 'push' as const },
  upperChest: { candidates: ['incline-dumbbell-press', 'smith-incline-press', 'chest-press-machine', 'pec-deck-fly', 'dumbbell-floor-press'], isCompound: true, baseSets: 3, tag: 'push' as const },
  chestIso: { candidates: ['pec-deck-fly', 'dumbbell-floor-press', 'chest-press-machine'], isCompound: false, baseSets: 3, tag: 'push' as const },
  shoulderPress: { candidates: ['shoulder-press-machine', 'seated-dumbbell-shoulder-press', 'dumbbell-lateral-raise'], isCompound: true, baseSets: 3, tag: 'push' as const },
  lateralRaise: { candidates: ['dumbbell-lateral-raise', 'cable-face-pull', 'shoulder-press-machine'], isCompound: false, baseSets: 3, tag: 'pull' as const },
  triceps: { candidates: ['triceps-rope-pushdown', 'triceps-overhead-extension', 'dumbbell-floor-press'], isCompound: false, baseSets: 3, tag: 'push' as const },
  verticalPull: { candidates: ['lat-pulldown', 'pull-up', 'seated-cable-row', 'one-arm-dumbbell-row'], isCompound: true, baseSets: 3, tag: 'pull' as const },
  horizontalPull: { candidates: ['seated-cable-row', 'chest-supported-row-machine', 'barbell-bent-over-row', 'one-arm-dumbbell-row'], isCompound: true, baseSets: 3, tag: 'pull' as const },
  rowAlt: { candidates: ['chest-supported-row-machine', 'one-arm-dumbbell-row', 'seated-cable-row', 'barbell-bent-over-row'], isCompound: true, baseSets: 3, tag: 'pull' as const },
  rearDelt: { candidates: ['cable-face-pull', 'dumbbell-lateral-raise', 'seated-cable-row'], isCompound: false, baseSets: 3, tag: 'pull' as const },
  biceps: { candidates: ['preacher-curl-machine', 'ez-bar-curl', 'dumbbell-hammer-curl'], isCompound: false, baseSets: 3, tag: 'pull' as const },
  bicepsAlt: { candidates: ['dumbbell-hammer-curl', 'ez-bar-curl', 'preacher-curl-machine'], isCompound: false, baseSets: 2, tag: 'pull' as const },
  squatMain: { candidates: ['barbell-back-squat', 'smith-machine-squat', 'leg-press-45', 'hack-squat', 'goblet-squat'], isCompound: true, baseSets: 3, tag: 'legs' as const },
  legPress: { candidates: ['leg-press-45', 'hack-squat', 'smith-machine-squat', 'dumbbell-bulgarian-split-squat', 'goblet-squat'], isCompound: true, baseSets: 3, tag: 'legs' as const },
  hinge: { candidates: ['romanian-deadlift', 'back-extension-45', 'hip-thrust', 'seated-leg-curl'], isCompound: true, baseSets: 3, tag: 'legs' as const },
  quadIso: { candidates: ['leg-extension', 'dumbbell-bulgarian-split-squat', 'goblet-squat'], isCompound: false, baseSets: 3, tag: 'legs' as const },
  hamIso: { candidates: ['seated-leg-curl', 'back-extension-45', 'romanian-deadlift'], isCompound: false, baseSets: 3, tag: 'legs' as const },
  lowerBack: { candidates: ['back-extension-45', 'romanian-deadlift', 'hip-thrust', 'dead-bug'], isCompound: true, baseSets: 3, tag: 'core' as const },
  calves: { candidates: ['standing-calf-raise', 'leg-press-45', 'incline-treadmill-walk'], isCompound: false, baseSets: 3, tag: 'legs' as const },
  core: { candidates: ['decline-weighted-crunch', 'cable-crunch', 'hanging-leg-raise', 'plank', 'dead-bug'], isCompound: false, baseSets: 3, tag: 'core' as const },
  coreAlt: { candidates: ['plank', 'dead-bug', 'decline-weighted-crunch', 'cable-crunch'], isCompound: false, baseSets: 3, tag: 'core' as const },
  cardio: { candidates: ['incline-treadmill-walk', 'interval-bike-elliptical'], isCompound: false, baseSets: 1, tag: 'cardio' as const },
};

function makeRecoveryTip(gym: GymFacility): string | undefined {
  if (gym.recoveryAmenities.length === 0) return undefined;
  const pick = gym.recoveryAmenities.slice(0, 2).join(' veya ');
  return `Toparlanma önerisi: Antrenman sonrası 10–15 dk ${pick}.`;
}

export function generateProgramForGym(gym: GymFacility, config: ProgramGeneratorConfig): Program {
  const weekdays = scheduleWeekdays(config.daysPerWeek, gym.closedDays, config.respectClosedDays);
  const recoveryTip = makeRecoveryTip(gym);
  const cardioSlot = config.includeCardio ? [SLOTS.cardio] : [];

  let templates: Array<{ name: string; focus: string; warmupId: string; cooldownId: string; slots: SlotTemplate[] }> = [];

  if (config.daysPerWeek <= 3) {
    const dayDefs = [
      {
        name: 'Tüm Vücut A (İtiş & Bacak)',
        focus: 'Ön Bacak, Göğüs, Sırt, Omuz, Core',
        warmupId: 'full_body',
        cooldownId: 'full_stretch',
        slots: [SLOTS.squatMain, SLOTS.chestMain, SLOTS.verticalPull, SLOTS.shoulderPress, SLOTS.core, SLOTS.hamIso, ...cardioSlot],
      },
      {
        name: 'Tüm Vücut B (Arka Zincir & Çekiş)',
        focus: 'Bel/Kalça, Üst Göğüs, Kürek, Arka Omuz, Kol',
        warmupId: 'full_body',
        cooldownId: 'full_stretch',
        slots: [SLOTS.hinge, SLOTS.upperChest, SLOTS.horizontalPull, SLOTS.lateralRaise, SLOTS.biceps, SLOTS.triceps, ...cardioSlot],
      },
      {
        name: 'Tüm Vücut C (Denge & Core)',
        focus: 'Bacak, Göğüs, Sırt, Bel & Karın',
        warmupId: 'full_body',
        cooldownId: 'full_stretch',
        slots: [SLOTS.legPress, SLOTS.chestIso, SLOTS.rowAlt, SLOTS.rearDelt, SLOTS.lowerBack, SLOTS.coreAlt, ...cardioSlot],
      },
    ];
    templates = dayDefs.slice(0, config.daysPerWeek);
  } else if (config.daysPerWeek === 4) {
    templates = [
      {
        name: 'Üst Vücut A (Güç & İtiş)',
        focus: 'Göğüs, Sırt, Omuz, Triceps',
        warmupId: 'upper_push',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.chestMain, SLOTS.verticalPull, SLOTS.shoulderPress, SLOTS.horizontalPull, SLOTS.chestIso, SLOTS.triceps, ...cardioSlot],
      },
      {
        name: 'Alt Vücut A (Quad & Core)',
        focus: 'Ön Bacak, Arka Bacak, Karın',
        warmupId: 'lower_body',
        cooldownId: 'lower_stretch',
        slots: [SLOTS.squatMain, SLOTS.hamIso, SLOTS.quadIso, SLOTS.calves, SLOTS.core, SLOTS.lowerBack, ...cardioSlot],
      },
      {
        name: 'Üst Vücut B (Sırt & Omuz)',
        focus: 'Üst Göğüs, Kanat, Yan/Arka Omuz, Biceps',
        warmupId: 'upper_pull',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.upperChest, SLOTS.horizontalPull, SLOTS.rowAlt, SLOTS.lateralRaise, SLOTS.rearDelt, SLOTS.biceps, ...cardioSlot],
      },
      {
        name: 'Alt Vücut B (Arka Zincir & Bel)',
        focus: 'Kalça, Arka Bacak, Bel & Karın',
        warmupId: 'lower_body',
        cooldownId: 'lower_stretch',
        slots: [SLOTS.hinge, SLOTS.legPress, SLOTS.lowerBack, SLOTS.quadIso, SLOTS.coreAlt, SLOTS.bicepsAlt, ...cardioSlot],
      },
    ];
  } else if (config.daysPerWeek === 5) {
    templates = [
      {
        name: 'İtiş (Göğüs · Omuz · Triceps)',
        focus: 'Göğüs, Ön/Yan Omuz, Triceps',
        warmupId: 'upper_push',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.chestMain, SLOTS.upperChest, SLOTS.chestIso, SLOTS.shoulderPress, SLOTS.lateralRaise, SLOTS.triceps, ...cardioSlot],
      },
      {
        name: 'Çekiş (Sırt · Arka Omuz · Biceps)',
        focus: 'Kanat, Orta Sırt, Arka Omuz, Biceps',
        warmupId: 'upper_pull',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.verticalPull, SLOTS.horizontalPull, SLOTS.rowAlt, SLOTS.rearDelt, SLOTS.biceps, SLOTS.bicepsAlt, ...cardioSlot],
      },
      {
        name: 'Bacak & Core',
        focus: 'Ön/Arka Bacak, Kalça, Bel, Karın',
        warmupId: 'lower_body',
        cooldownId: 'lower_stretch',
        slots: [SLOTS.squatMain, SLOTS.hinge, SLOTS.quadIso, SLOTS.hamIso, SLOTS.lowerBack, SLOTS.core, ...cardioSlot],
      },
      {
        name: 'Üst Vücut Hipertrofi',
        focus: 'Üst Göğüs, Sırt, Omuz, Kol',
        warmupId: 'upper_push',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.upperChest, SLOTS.verticalPull, SLOTS.chestIso, SLOTS.horizontalPull, SLOTS.lateralRaise, SLOTS.triceps, ...cardioSlot],
      },
      {
        name: 'Alt Vücut & Kondisyon',
        focus: 'Bacak, Kalça, Core, Kardiyo',
        warmupId: 'lower_body',
        cooldownId: 'lower_stretch',
        slots: [SLOTS.legPress, SLOTS.lowerBack, SLOTS.hamIso, SLOTS.quadIso, SLOTS.coreAlt, SLOTS.calves, ...cardioSlot],
      },
    ];
  } else {
    templates = [
      {
        name: 'İtiş A (Göğüs Odaklı)',
        focus: 'Göğüs, Omuz, Triceps',
        warmupId: 'upper_push',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.chestMain, SLOTS.upperChest, SLOTS.chestIso, SLOTS.shoulderPress, SLOTS.triceps, ...cardioSlot],
      },
      {
        name: 'Çekiş A (Genişlik Odaklı)',
        focus: 'Kanat, Arka Omuz, Biceps',
        warmupId: 'upper_pull',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.verticalPull, SLOTS.horizontalPull, SLOTS.rearDelt, SLOTS.biceps, SLOTS.bicepsAlt, ...cardioSlot],
      },
      {
        name: 'Bacak A (Ön Bacak)',
        focus: 'Quadriceps, Baldır, Karın',
        warmupId: 'lower_body',
        cooldownId: 'lower_stretch',
        slots: [SLOTS.squatMain, SLOTS.quadIso, SLOTS.hamIso, SLOTS.calves, SLOTS.core, ...cardioSlot],
      },
      {
        name: 'İtiş B (Omuz & Üst Göğüs)',
        focus: 'Üst Göğüs, Yan Omuz, Triceps',
        warmupId: 'upper_push',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.upperChest, SLOTS.shoulderPress, SLOTS.chestIso, SLOTS.lateralRaise, SLOTS.triceps, ...cardioSlot],
      },
      {
        name: 'Çekiş B (Kalınlık & Postür)',
        focus: 'Üst Sırt, Bel, Biceps',
        warmupId: 'upper_pull',
        cooldownId: 'upper_stretch',
        slots: [SLOTS.horizontalPull, SLOTS.rowAlt, SLOTS.rearDelt, SLOTS.lowerBack, SLOTS.biceps, ...cardioSlot],
      },
      {
        name: 'Bacak B (Arka Zincir & Core)',
        focus: 'Hamstring, Kalça, Core',
        warmupId: 'lower_body',
        cooldownId: 'lower_stretch',
        slots: [SLOTS.hinge, SLOTS.legPress, SLOTS.lowerBack, SLOTS.hamIso, SLOTS.coreAlt, ...cardioSlot],
      },
    ];
  }

  const days: ProgramDay[] = templates.map((tpl, idx) => ({
    id: `gen-${gym.id}-d${idx + 1}-${Date.now()}`,
    name: `${weekdays[idx]} · ${tpl.name}`,
    focus: tpl.focus,
    warmupId: tpl.warmupId,
    cooldownId: tpl.cooldownId,
    estimatedMinutes: config.durationMinutes + (config.includeCardio ? 12 : 0),
    weekdayLabel: weekdays[idx],
    recoveryTip,
    exercises: buildDayExercises(tpl.slots, gym, config),
  }));

  const closedNote =
    config.respectClosedDays && gym.closedDays.length > 0
      ? ` · ${gym.closedDays.join(', ')} atlandı`
      : '';

  return {
    id: `custom-${gym.id}-${Date.now()}`,
    name: `${gym.name.split('(')[0].trim()} — ${config.daysPerWeek} Günlük Plan`,
    subtitle: `${GOAL_META[config.goal].label} · ${FOCUS_LABELS[config.focus]}${closedNote}`,
    level: config.level,
    daysPerWeek: config.daysPerWeek,
    equipmentHint: `${gym.availableEquipmentIds.length} doğrulanmış/aktif alet`,
    gymId: gym.id,
    isCustom: true,
    days,
  };
}
