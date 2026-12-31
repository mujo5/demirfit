import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(import.meta.dirname, '..');
const SHARED_PATH = path.join(ROOT, 'shared/data/exercises.json');
const IOS_PATH = path.join(ROOT, 'apple/DemirFitCore/Sources/DemirFitCore/Resources/exercises.json');
const EQ_PATH = path.join(ROOT, 'shared/data/equipment.json');
const SOURCE_URL = 'https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json';
const TARGET_ADD = 120;

const VALID_MUSCLES = new Set([
  'abs', 'biceps', 'calves', 'chest', 'forearms', 'front_delts',
  'glutes', 'hamstrings', 'lats', 'lower_back', 'obliques', 'quads',
  'rear_delts', 'side_delts', 'triceps', 'upper_back', 'upper_chest',
]);

const VALID_EQ = new Set(JSON.parse(fs.readFileSync(EQ_PATH, 'utf8')).map((e) => e.id));

const MUSCLE_MAP = {
  abdominals: 'abs',
  abductors: 'glutes',
  adductors: 'quads',
  biceps: 'biceps',
  calves: 'calves',
  chest: 'chest',
  forearms: 'forearms',
  glutes: 'glutes',
  hamstrings: 'hamstrings',
  lats: 'lats',
  'lower back': 'lower_back',
  'middle back': 'upper_back',
  neck: 'upper_back',
  quadriceps: 'quads',
  shoulders: 'front_delts',
  traps: 'upper_back',
  triceps: 'triceps',
};

const TR_WORDS = [
  ['Incline', 'Eğimli'],
  ['Decline', 'Ters Eğimli'],
  ['Dumbbell', 'Dambıl'],
  ['Barbell', 'Halter'],
  ['Cable', 'Kablo'],
  ['Machine', 'Makine'],
  ['Seated', 'Oturarak'],
  ['Standing', 'Ayakta'],
  ['Lying', 'Yatarak'],
  ['Single-Arm', 'Tek Kol'],
  ['One-Arm', 'Tek Kol'],
  ['Single Arm', 'Tek Kol'],
  ['One Arm', 'Tek Kol'],
  ['Single-Leg', 'Tek Bacak'],
  ['One-Leg', 'Tek Bacak'],
  ['Close-Grip', 'Dar Tutuş'],
  ['Wide-Grip', 'Geniş Tutuş'],
  ['Reverse', 'Ters'],
  ['Bench Press', 'Göğüs Pres'],
  ['Shoulder Press', 'Omuz Pres'],
  ['Overhead Press', 'Baş Üstü Pres'],
  ['Lateral Raise', 'Yana Açış'],
  ['Front Raise', 'Öne Açış'],
  ['Rear Delt', 'Arka Omuz'],
  ['Chest Fly', 'Göğüs Açış'],
  ['Flyes', 'Açış'],
  ['Fly', 'Açış'],
  ['Pulldown', 'Çekiş'],
  ['Pull-Up', 'Barfiks'],
  ['Chin-Up', 'Dar Barfiks'],
  ['Row', 'Kürek'],
  ['Squat', 'Çömelme'],
  ['Lunge', 'Hamle'],
  ['Deadlift', 'Yerden Kaldış'],
  ['Leg Press', 'Bacak Pres'],
  ['Leg Extension', 'Ön Bacak Açış'],
  ['Leg Curl', 'Arka Bacak Büküş'],
  ['Calf Raise', 'Baldır Kaldırış'],
  ['Hip Thrust', 'Kalça İtiş'],
  ['Glute Bridge', 'Kalça Köprüsü'],
  ['Curl', 'Büküş'],
  ['Pushdown', 'Aşağı İtiş'],
  ['Extension', 'Açış'],
  ['Crunch', 'Mekik'],
  ['Leg Raise', 'Bacak Kaldırış'],
  ['Plank', 'Plank'],
  ['Shrug', 'Omuz Silkme'],
  ['Dip', 'Dip'],
  ['Push-Up', 'Şınav'],
  ['Pushup', 'Şınav'],
  ['Pullover', 'Pullover'],
  ['Kickback', 'Geriye İtiş'],
  ['Face Pull', 'Yüze Çekiş'],
];

function translateName(en) {
  let tr = en;
  for (const [k, v] of TR_WORDS) {
    tr = tr.replace(new RegExp(`\\b${k}\\b`, 'gi'), v);
  }
  return tr === en ? `${en}` : `${tr} (${en})`;
}

function mapEquipment(rawEq, enName) {
  const n = enName.toLowerCase();
  if (rawEq === 'cable') {
    if (n.includes('pulldown')) return 'lat_pulldown_machine';
    if (n.includes('row')) return 'seated_cable_row';
    return 'cable_crossover';
  }
  if (rawEq === 'machine') {
    if (n.includes('leg press')) return 'leg_press_machine';
    if (n.includes('hack squat')) return 'hack_squat_machine';
    if (n.includes('leg extension')) return 'leg_extension_machine';
    if (n.includes('leg curl')) return 'leg_curl_machine';
    if (n.includes('calf')) return 'calf_raise_machine';
    if (n.includes('shoulder') || n.includes('overhead')) return 'shoulder_press_machine';
    if (n.includes('preacher')) return 'preacher_curl_machine';
    if (n.includes('pec deck') || n.includes('fly')) return 'pec_deck_machine';
    if (n.includes('row')) return 'row_machine';
    if (n.includes('pulldown')) return 'lat_pulldown_machine';
    if (n.includes('smith')) return 'smith_machine';
    return 'chest_press_machine';
  }
  if (rawEq === 'barbell') {
    if (n.includes('smith')) return 'smith_machine';
    return 'barbell';
  }
  if (rawEq === 'e-z curl bar') return 'ez_bar';
  if (rawEq === 'dumbbell') return 'dumbbell';
  if (rawEq === 'bands') return 'resistance_band';
  if (rawEq === 'body only') {
    if (n.includes('pull-up') || n.includes('pullup') || n.includes('chin-up') || n.includes('hanging')) return 'pullup_bar';
    if (n.includes('dip')) return 'dip_station';
    return 'exercise_mat';
  }
  return null;
}

function resolveAnim(ex, eqId) {
  const n = ex.name.toLowerCase();
  const pm = ex.primaryMuscles[0] || '';
  if (n.includes('incline') && (n.includes('press') || n.includes('fly'))) return 'incline_press';
  if (n.includes('pec deck') || n.includes('butterfly')) return 'pec_deck';
  if (n.includes('bench') || n.includes('chest press') || n.includes('push-up') || n.includes('pushup') || n.includes('fly')) {
    return eqId === 'chest_press_machine' ? 'chest_press_machine' : 'bench_press';
  }
  if (n.includes('dip')) return 'dips';
  if (n.includes('pulldown')) return 'lat_pulldown';
  if (n.includes('pull-up') || n.includes('chin-up')) return 'pullup';
  if (n.includes('face pull')) return 'face_pull';
  if (n.includes('row')) {
    if (eqId === 'barbell' || eqId === 'dumbbell') return 'barbell_row';
    if (eqId === 'row_machine') return 'row_machine';
    return 'cable_row';
  }
  if (n.includes('leg press')) return 'leg_press';
  if (n.includes('leg extension')) return 'leg_extension';
  if (n.includes('leg curl')) return 'leg_curl';
  if (n.includes('hip thrust') || n.includes('glute bridge')) return 'hip_thrust';
  if (n.includes('calf')) return 'calf_raise';
  if (n.includes('deadlift') || n.includes('good morning') || n.includes('hyperextension') || n.includes('back extension')) return 'rdl';
  if (n.includes('squat') || n.includes('lunge') || n.includes('step-up')) return 'squat';
  if (n.includes('lateral raise') || n.includes('front raise') || n.includes('rear delt')) return 'lateral_raise';
  if (n.includes('shoulder press') || n.includes('overhead press') || n.includes('arnold') || n.includes('military')) return 'shoulder_press';
  if (n.includes('tricep') || n.includes('pushdown') || n.includes('skull') || n.includes('kickback')) return 'triceps_pushdown';
  if (n.includes('curl')) return 'bicep_curl';
  if (n.includes('plank')) return 'plank';
  if (n.includes('leg raise') || n.includes('knee raise') || n.includes('flutter')) return 'leg_raise';
  if (n.includes('crunch') || n.includes('sit-up') || n.includes('ab ')) return 'cable_crunch';
  if (pm === 'chest') return 'bench_press';
  if (pm === 'lats' || pm === 'middle back' || pm === 'traps') return 'cable_row';
  if (pm === 'quadriceps') return 'squat';
  if (pm === 'hamstrings' || pm === 'lower back') return 'rdl';
  if (pm === 'glutes') return 'hip_thrust';
  if (pm === 'calves') return 'calf_raise';
  if (pm === 'shoulders') return 'shoulder_press';
  if (pm === 'biceps' || pm === 'forearms') return 'bicep_curl';
  if (pm === 'triceps') return 'triceps_pushdown';
  return 'cable_crunch';
}

function mapDifficulty(level) {
  if (level === 'beginner') return 'Başlangıç';
  if (level === 'expert') return 'İleri';
  return 'Orta';
}

function slugify(s) {
  return s.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 48);
}

function defaultSetup(eqId, muscleLabel) {
  return {
    seatHeight: 'Eklem hizasını makine veya sehpa eksenine ortala.',
    pinAndWeight: 'İlk setten önce hafif ısınma ağırlığı seçip kontrolü doğrula.',
    gripAndStance: 'Omuz genişliğine yakın, bilekler nötr ve dengeli duruş al.',
    bodyPosition: `Omurga doğal, göğüs dik; hedef kas (${muscleLabel}) gerginliği korunsun.`,
    safetyCheck: 'Ağrılı eklem açısına girmeden kontrollü hareket açıklığında çalış.',
  };
}

async function main() {
  const existing = JSON.parse(fs.readFileSync(SHARED_PATH, 'utf8'));
  const existingIds = new Set(existing.map((e) => e.id));
  const existingNames = new Set(existing.map((e) => (e.englishName || e.name).toLowerCase()));

  // Always preserve original 52 exercises intact at front
  const base = existing.filter((e) => !e._source);
  const res = await fetch(SOURCE_URL);
  if (!res.ok) throw new Error(`HTTP ${res.status} fetching free-exercise-db`);
  const upstream = await res.json();

  const added = [];
  const usedIds = new Set(base.map((e) => e.id));
  const usedNames = new Set(base.map((e) => (e.englishName || e.name).toLowerCase()));

  const preferredEq = new Set(['barbell', 'dumbbell', 'cable', 'machine', 'e-z curl bar', 'body only', 'bands']);

  // Prioritize strength compound/isolation exercises with clean equipment
  const candidates = upstream.filter((u) =>
    u &&
    u.category === 'strength' &&
    preferredEq.has(u.equipment) &&
    Array.isArray(u.primaryMuscles) &&
    u.primaryMuscles.length > 0 &&
    u.name &&
    u.name.length <= 42
  );

  // Spread evenly across primary muscles so the added 120 are balanced
  const byMuscle = new Map();
  for (const c of candidates) {
    const k = c.primaryMuscles[0];
    if (!byMuscle.has(k)) byMuscle.set(k, []);
    byMuscle.get(k).push(c);
  }
  const queues = [...byMuscle.values()];
  let qi = 0;

  while (added.length < TARGET_ADD && queues.some((q) => q.length > 0)) {
    const q = queues[qi % queues.length];
    qi += 1;
    if (!q.length) continue;
    const raw = q.shift();

    const lowerEn = raw.name.toLowerCase();
    if (usedNames.has(lowerEn)) continue;
    const id = slugify(raw.name);
    if (!id || usedIds.has(id)) continue;

    const eqId = mapEquipment(raw.equipment, raw.name);
    if (!eqId || !VALID_EQ.has(eqId)) continue;

    const mappedPrimary = [...new Set(raw.primaryMuscles.map((m) => MUSCLE_MAP[m]).filter((m) => m && VALID_MUSCLES.has(m)))];
    if (!mappedPrimary.length) continue;
    const mappedSecondary = [...new Set((raw.secondaryMuscles || []).map((m) => MUSCLE_MAP[m]).filter((m) => m && VALID_MUSCLES.has(m) && !mappedPrimary.includes(m)))].slice(0, 3);

    const anim = resolveAnim(raw, eqId);
    const isCompound = raw.mechanic === 'compound';
    const isCore = mappedPrimary[0] === 'abs' || mappedPrimary[0] === 'obliques';
    const category = isCore ? 'core' : (raw.equipment === 'body only' && !isCompound ? 'bodyweight' : (isCompound ? 'compound' : 'isolation'));

    const trName = translateName(raw.name);
    const entry = {
      id,
      name: trName,
      englishName: raw.name,
      equipmentId: eqId,
      secondaryEquipmentIds: [],
      category,
      difficulty: mapDifficulty(raw.level),
      primaryMuscles: mappedPrimary,
      secondaryMuscles: mappedSecondary,
      machineSetup: defaultSetup(eqId, mappedPrimary[0]),
      executionSteps: [
        'Başlangıç pozisyonunu al, karnını hafifçe sık ve omuzlarını sabitle.',
        'Ağırlığı kontrollü şekilde hedef kasın tam gerginlik noktasına indir.',
        'Zıplatmadan 1 sn kontrol sağladıktan sonra hedef kası sıkarak başlangıca dön.',
      ],
      breathing: 'Zorlanan itiş/çekiş fazında nefes ver, kontrollü inişte nefes al.',
      tempo: isCompound ? '3-0-1-0' : '2-1-1-0',
      tempoNote: isCompound ? '3 sn kontrollü iniş, 1 sn güçlü kalkış.' : '2 sn iniş, 1 sn zirve kasılma.',
      commonMistakes: [
        { mistake: 'İvme kullanıp hızlı kaldırmak', fix: 'Ağırlığı biraz düşür ve hareketi kas kontrolüyle yap.' },
        { mistake: 'Hareket açıklığını yarım bırakmak', fix: 'Ağrısız tam hareket açıklığını koru.' },
      ],
      proTips: ['Her sette önceki ağırlık veya tekrardan küçük artış hedefle.'],
      alternatives: [],
      defaultRestSeconds: isCompound ? 120 : 75,
      defaultSets: 3,
      defaultRepRange: isCompound ? '8-10' : '10-12',
      animationType: anim,
    };

    usedIds.add(id);
    usedNames.add(lowerEn);
    added.push(entry);
  }

  const finalList = [...base, ...added];
  const jsonText = JSON.stringify(finalList, null, 2) + '\n';
  fs.writeFileSync(SHARED_PATH, jsonText, 'utf8');
  fs.writeFileSync(IOS_PATH, jsonText, 'utf8');
  console.log(`Catalog expanded: base=${base.length} added=${added.length} total=${finalList.length} bytes=${Buffer.byteLength(jsonText, 'utf8')}`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
