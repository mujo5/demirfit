export type SwimPoolLength = '20m' | '25m' | '33.3m' | '50m' | 'open_water';
export type SwimStroke = 'freestyle' | 'breaststroke' | 'backstroke' | 'butterfly' | 'mixed';
export type SwimGoal = 'recovery' | 'fatLossZone2' | 'endurance' | 'cssSpeed';
export type SwimLevel = 'beginner' | 'intermediate' | 'advanced';

export interface SwimCSSZones {
  cssPacePer100mSec: number;
  z1RecoverySec: number;
  z2AerobicSec: number;
  z3ThresholdSec: number;
  z4SprintSec: number;
  speedMetersPerSec: number;
}

export interface SwimDrill {
  id: string;
  nameTR: string;
  focusTR: string;
  cueTR: string;
  commonMistakeTR: string;
}

export interface SwimSetBlock {
  id: string;
  phaseTR: string;
  repeats: number;
  distanceMeters: number;
  restSeconds: number;
  stroke: SwimStroke;
  cueTR: string;
  targetZoneTR: string;
}

export interface SwimWorkoutPlan {
  id: string;
  titleTR: string;
  goal: SwimGoal;
  level: SwimLevel;
  poolLength: SwimPoolLength;
  totalMeters: number;
  estimatedMinutes: number;
  blocks: SwimSetBlock[];
  hybridWarningTR?: string;
}

export interface SwimMetricsDetail {
  laps: number;
  meters: number;
  movingPacePer100mSec: number | null;
  swolfScore: number | null;
  dpsMeters: number | null;
  spm: number | null;
  efficiencyTR: string;
}

export interface SwimSessionLog {
  id: string;
  date: string; // ISO
  dateKey: string; // YYYY-MM-DD
  poolLength: SwimPoolLength;
  stroke: SwimStroke;
  distanceMeters: number;
  durationSeconds: number;
  restSeconds: number;
  strokeCount?: number;
  calories: number;
  avgHeartRate?: number;
  swolfScore?: number;
  dpsMeters?: number;
  pacePer100mSec?: number;
  source: 'manual' | 'timer' | 'healthkit' | 'watch';
  notes?: string;
}

export const SWIM_POOL_OPTIONS: Array<{ id: SwimPoolLength; meters: number; labelTR: string; shortLabel: string }> = [
  { id: '20m', meters: 20, labelTR: '20m Havuz', shortLabel: '20m' },
  { id: '25m', meters: 25, labelTR: '25m Yarı Olimpik', shortLabel: '25m' },
  { id: '33.3m', meters: 33.33, labelTR: '33.3m Havuz', shortLabel: '33m' },
  { id: '50m', meters: 50, labelTR: '50m Olimpik', shortLabel: '50m' },
  { id: 'open_water', meters: 0, labelTR: 'Açık Su', shortLabel: 'Açık Su' },
];

export const SWIM_STROKE_LABELS: Record<SwimStroke, string> = {
  freestyle: 'Serbest',
  breaststroke: 'Kurbağalama',
  backstroke: 'Sırtüstü',
  butterfly: 'Kelebek',
  mixed: 'Karışık',
};

export const SWIM_GOAL_LABELS: Record<SwimGoal, string> = {
  recovery: 'Aktif Toparlanma',
  fatLossZone2: 'Yağ Yakımı · B2',
  endurance: 'Dayanıklılık',
  cssSpeed: 'Hız · CSS Eşik',
};

export const SWIM_LEVEL_LABELS: Record<SwimLevel, string> = {
  beginner: 'Başlangıç',
  intermediate: 'Orta',
  advanced: 'İleri',
};

export const SWIM_DRILLS: SwimDrill[] = [
  {
    id: 'catch-up',
    nameTR: 'Catch-Up (Yakalamalı)',
    focusTR: 'Kulaç uzunluğu & kayma (DPS)',
    cueTR: 'Çekişe başlamadan önce diğer elin öndeki eline hafifçe dokunsun.',
    commonMistakeTR: 'Öndeki eli aşağı bastırıp başı fazla yukarı kaldırmak.',
  },
  {
    id: 'fingertip-drag',
    nameTR: 'Fingertip Drag (Parmak Ucu Sürükleme)',
    focusTR: 'Yüksek dirsek & rahat omuz geri dönüşü',
    cueTR: 'Kol geri dönerken parmak uçların su yüzeyini hafifçe çizsin.',
    commonMistakeTR: 'Omzu sıkarak kolu düz ve gergin savurmak.',
  },
  {
    id: '6-kick-switch',
    nameTR: '6-Kick Switch (6 Ayak Vuruş Değişim)',
    focusTR: 'Gövde rotasyonu & denge',
    cueTR: 'Yan pozisyonda 6 küçük ayak vuruşu yap, sonra tek kulaçla diğer yana dön.',
    commonMistakeTR: 'Kalça sabit kalıp sadece başı yana çevirmek.',
  },
  {
    id: 'single-arm',
    nameTR: 'Tek Kol Serbest',
    focusTR: 'Su yakalama simetrisi',
    cueTR: 'Bir kol önde sabit uzansın, diğer kolla tam çekiş ve rotasyon yap.',
    commonMistakeTR: 'Nefes alırken karşı kola erken yüklenip dengeyi kaybetmek.',
  },
  {
    id: 'sculling',
    nameTR: 'Sculling (Ön Su Hissi)',
    focusTR: 'Avuç içi açısı & tutuş gücü',
    cueTR: 'Ön kollar su içinde 8 çizer gibi hafif içe-dışa hareketle gövdeyi önde tut.',
    commonMistakeTR: 'Bileği aşırı büküp suyu geri itmeden aşağı bastırmak.',
  },
  {
    id: 'bilateral-breath',
    nameTR: 'Bilateral Nefes (3 Kulaçta 1)',
    focusTR: 'Simetrik omuz yükü & ritim',
    cueTR: 'Her 3 kulaçta bir sırayla sağa ve sola nefes al; bakış hep suya yakın kalsın.',
    commonMistakeTR: 'Nefes için başı kaldırıp kalçanın dibe çökmesine izin vermek.',
  },
];

export function poolLengthMeters(pool: SwimPoolLength): number {
  return SWIM_POOL_OPTIONS.find((p) => p.id === pool)?.meters ?? 25;
}

export function calculateCSS(time400mSec: number, time200mSec: number): SwimCSSZones {
  const safe400 = Math.max(180, time400mSec);
  const safe200 = Math.max(80, Math.min(safe400 - 20, time200mSec));
  const delta = Math.max(20, safe400 - safe200);
  const speed = 200 / delta;
  const css = Math.max(45, Math.round(100 / speed));
  return {
    cssPacePer100mSec: css,
    z1RecoverySec: css + 18,
    z2AerobicSec: css + 8,
    z3ThresholdSec: css,
    z4SprintSec: Math.max(40, css - 8),
    speedMetersPerSec: Math.round(speed * 100) / 100,
  };
}

export function analyzeSwimSession(params: {
  distanceMeters: number;
  totalSeconds: number;
  restSeconds?: number;
  poolLength?: SwimPoolLength;
  strokeCount?: number;
}): SwimMetricsDetail {
  const meters = Math.max(0, params.distanceMeters);
  const movingSec = Math.max(1, params.totalSeconds - Math.max(0, params.restSeconds ?? 0));
  const poolLen = poolLengthMeters(params.poolLength ?? '25m');
  const laps = poolLen <= 0 ? 0 : Math.floor(meters / poolLen);
  const pace = meters > 0 ? Math.round((movingSec / meters) * 100) : null;

  let dps: number | null = null;
  let spm: number | null = null;
  let swolf: number | null = null;
  let eff = 'Kayıtlı';

  if (params.strokeCount && params.strokeCount > 0 && meters > 0) {
    dps = Math.round((meters / params.strokeCount) * 100) / 100;
    spm = Math.round(params.strokeCount / (movingSec / 60));
    const equiv25 = Math.max(1, meters / 25);
    const val = Math.round(movingSec / equiv25 + params.strokeCount / equiv25);
    swolf = val;
    if (val <= 36) eff = 'Elit Verim';
    else if (val <= 45) eff = 'Çok İyi';
    else if (val <= 56) eff = 'Orta';
    else eff = 'Geliştirilebilir';
  } else if (pace !== null) {
    if (pace <= 105) eff = 'Hızlı Tempo';
    else if (pace <= 130) eff = 'Dengeli Tempo';
    else eff = 'Toparlanma Temposu';
  }

  return {
    laps,
    meters,
    movingPacePer100mSec: pace,
    swolfScore: swolf,
    dpsMeters: dps,
    spm,
    efficiencyTR: eff,
  };
}

export function generateSwimPlan(params: {
  goal: SwimGoal;
  level: SwimLevel;
  poolLength: SwimPoolLength;
  durationMinutes: number;
  recentUpperBodyFatigue?: boolean;
}): SwimWorkoutPlan {
  const clampedMin = Math.max(20, Math.min(75, params.durationMinutes));
  const step = params.poolLength === '50m' ? 50 : 25;
  const snap = (v: number) => Math.max(step, Math.floor(v / step) * step);
  const levelMult = params.level === 'beginner' ? 0.72 : params.level === 'intermediate' ? 1.0 : 1.28;
  const targetTotal = snap(Math.round(clampedMin * 32 * levelMult));

  const warmDist = snap(Math.max(step * 2, Math.floor(targetTotal / 6)));
  const drillDist = snap(Math.max(step, 50));
  const drillReps = params.level === 'beginner' ? 2 : 4;
  const coolDist = snap(Math.max(step * 2, Math.floor(targetTotal / 8)));
  const mainBudget = Math.max(step * 4, targetTotal - warmDist - drillDist * drillReps - coolDist);

  const effectiveGoal: SwimGoal =
    params.recentUpperBodyFatigue && params.goal === 'cssSpeed' ? 'recovery' : params.goal;
  const hybridWarningTR = params.recentUpperBodyFatigue
    ? 'Son 24 saatte yoğun üst vücut antrenmanın var. Omuz/sırt koruması için sprint ve kelebek yerine Kontrollü Bölge 2 / teknik önerildi.'
    : undefined;

  let mainBlock: SwimSetBlock;
  if (effectiveGoal === 'recovery') {
    mainBlock = {
      id: 'blk-main',
      phaseTR: 'Ana Set',
      repeats: Math.max(4, Math.min(12, Math.floor(mainBudget / snap(50)))),
      distanceMeters: snap(50),
      restSeconds: 20,
      stroke: 'freestyle',
      cueTR: 'Rahat ritim, uzun kayma ve her 3 kulaçta nefes.',
      targetZoneTR: 'Bölge 1 (Toparlanma)',
    };
  } else if (effectiveGoal === 'fatLossZone2') {
    mainBlock = {
      id: 'blk-main',
      phaseTR: 'Ana Set',
      repeats: Math.max(4, Math.min(14, Math.floor(mainBudget / snap(100)))),
      distanceMeters: snap(100),
      restSeconds: 15,
      stroke: 'freestyle',
      cueTR: 'Konuşulabilir tempo, sabit kulaç sayısıyla aerobik yağ yakımı.',
      targetZoneTR: 'Bölge 2 (Aerobik)',
    };
  } else if (effectiveGoal === 'endurance') {
    const repDist = snap(params.level === 'beginner' ? 100 : 200);
    mainBlock = {
      id: 'blk-main',
      phaseTR: 'Ana Set',
      repeats: Math.max(3, Math.min(10, Math.floor(mainBudget / repDist))),
      distanceMeters: repDist,
      restSeconds: 20,
      stroke: 'freestyle',
      cueTR: 'Her tekrarın son 25m’sini sabit tempoda bitir.',
      targetZoneTR: 'Bölge 2–3',
    };
  } else {
    mainBlock = {
      id: 'blk-main',
      phaseTR: 'Ana Set',
      repeats: Math.max(4, Math.min(12, Math.floor(mainBudget / snap(100)))),
      distanceMeters: snap(100),
      restSeconds: 25,
      stroke: 'freestyle',
      cueTR: 'CSS eşik hızında negatif split (ilk yarı kontrollü, ikinci yarı güçlü).',
      targetZoneTR: 'Bölge 3 (CSS Eşik)',
    };
  }

  const drill = SWIM_DRILLS[effectiveGoal === 'recovery' ? 0 : 1];
  const blocks: SwimSetBlock[] = [
    {
      id: 'blk-warm',
      phaseTR: 'Isınma',
      repeats: 1,
      distanceMeters: warmDist,
      restSeconds: 20,
      stroke: 'mixed',
      cueTR: 'Rahat serbest ve sırtüstü ile omuzları aç.',
      targetZoneTR: 'Bölge 1',
    },
    {
      id: 'blk-drill',
      phaseTR: 'Teknik Drill',
      repeats: drillReps,
      distanceMeters: drillDist,
      restSeconds: 15,
      stroke: 'freestyle',
      cueTR: `${drill.nameTR}: ${drill.cueTR}`,
      targetZoneTR: 'Teknik',
    },
    mainBlock,
    {
      id: 'blk-cool',
      phaseTR: 'Soğuma',
      repeats: 1,
      distanceMeters: coolDist,
      restSeconds: 0,
      stroke: 'backstroke',
      cueTR: 'Çok hafif tempo, uzun nefes ve omuz gevşetme.',
      targetZoneTR: 'Bölge 1',
    },
  ];

  const totalMeters = blocks.reduce((acc, b) => acc + b.repeats * b.distanceMeters, 0);
  return {
    id: `swim-plan-${Date.now()}`,
    titleTR: `${SWIM_GOAL_LABELS[effectiveGoal]} · ${totalMeters}m`,
    goal: effectiveGoal,
    level: params.level,
    poolLength: params.poolLength,
    totalMeters,
    estimatedMinutes: Math.max(15, Math.round(totalMeters / 30)),
    blocks,
    hybridWarningTR,
  };
}

export function formatSwimPace(secPer100m: number | null | undefined): string {
  if (!secPer100m || secPer100m <= 0) return '—';
  const m = Math.floor(secPer100m / 60);
  const s = secPer100m % 60;
  return `${m}:${String(s).padStart(2, '0')} /100m`;
}
