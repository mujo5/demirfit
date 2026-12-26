import { GYM_MAP } from '@/data/catalog';
import type { GymFacility } from '@/types/models';

export interface GymAnalysisInput {
  name: string;
  city?: string;
  url?: string;
  descriptionText: string;
  brandHint?: string;
}

const EQUIPMENT_RULES: Array<{ equipmentId: string; keywords: string[] }> = [
  { equipmentId: 'barbell', keywords: ['halter', 'barbell', 'olimpik bar', 'olympic bar', 'bench press'] },
  { equipmentId: 'ez_bar', keywords: ['ez bar', 'z bar', 'açılı bar', 'acili bar', 'curl bar'] },
  { equipmentId: 'dumbbell', keywords: ['dambıl', 'dambil', 'dumbbell', 'dumbell', 'serbest ağırlık', 'serbest agirlik'] },
  { equipmentId: 'flat_bench', keywords: ['düz sehpa', 'duz sehpa', 'flat bench', 'bench sehpası', 'bench sehpasi', 'ağırlık sehpası', 'agirlik sehpasi'] },
  { equipmentId: 'incline_bench', keywords: ['eğimli sehpa', 'egimli sehpa', 'incline bench', 'ayarlanabilir sehpa', 'açılı sehpa'] },
  { equipmentId: 'squat_rack', keywords: ['squat rack', 'power rack', 'power cage', 'halter rafı', 'halter rafi'] },
  { equipmentId: 'smith_machine', keywords: ['smith machine', 'smith', 'raylı bar', 'rayli bar'] },
  { equipmentId: 'chest_press_machine', keywords: ['chest press', 'göğüs pres', 'gogus pres'] },
  { equipmentId: 'pec_deck_machine', keywords: ['pec deck', 'kelebek', 'chest fly', 'göğüs açış', 'gogus acis'] },
  { equipmentId: 'cable_crossover', keywords: ['cable crossover', 'kablo istasyonu', 'cable', 'kablo', 'crossover', 'makara', 'multi station'] },
  { equipmentId: 'lat_pulldown_machine', keywords: ['lat pulldown', 'pulldown', 'kanat makinesi', 'sırt çekiş', 'sirt cekis'] },
  { equipmentId: 'seated_cable_row', keywords: ['cable row', 'seated row', 'oturarak kürek', 'kürek makinesi', 'kurek makinesi'] },
  { equipmentId: 'row_machine', keywords: ['row machine', 'chest supported', 'göğüs destekli', 'gogus destekli', 't-bar'] },
  { equipmentId: 'assisted_pullup_dip', keywords: ['assisted pull', 'destekli barfiks', 'destekli dips'] },
  { equipmentId: 'leg_press_machine', keywords: ['leg press', 'bacak pres', '45 derece'] },
  { equipmentId: 'hack_squat_machine', keywords: ['hack squat'] },
  { equipmentId: 'leg_extension_machine', keywords: ['leg extension', 'ön bacak', 'on bacak'] },
  { equipmentId: 'leg_curl_machine', keywords: ['leg curl', 'arka bacak', 'lying curl', 'seated curl'] },
  { equipmentId: 'calf_raise_machine', keywords: ['calf raise', 'baldır makine', 'baldir makine'] },
  { equipmentId: 'shoulder_press_machine', keywords: ['shoulder press', 'omuz pres'] },
  { equipmentId: 'preacher_curl_machine', keywords: ['preacher curl', 'preacher', 'scott curl', 'biceps makine'] },
  { equipmentId: 'dip_station', keywords: ['dip station', 'paralel bar', "captain's chair", 'dips'] },
  { equipmentId: 'pullup_bar', keywords: ['barfiks', 'pull-up', 'pullup', 'chin up'] },
  { equipmentId: 'hyperextension_bench', keywords: ['hyperextension', 'hyper extension', 'roma sandalyesi', 'roman chair', 'bel sehpası', 'bel sehpasi', 'bel uzatma', 'back extension'] },
  { equipmentId: 'decline_ab_bench', keywords: ['decline', 'mekik sehpası', 'mekik sehpasi', 'karın sehpası', 'karin sehpasi', 'ab bench', 'sit-up bench', 'mekik'] },
  { equipmentId: 'treadmill', keywords: ['koşu bandı', 'kosu bandi', 'treadmill'] },
  { equipmentId: 'recumbent_bike', keywords: ['yatay bisiklet', 'recumbent', 'kondisyon bisikleti', 'bisiklet'] },
  { equipmentId: 'elliptical', keywords: ['eliptik', 'elliptical', 'cross trainer'] },
  { equipmentId: 'resistance_band', keywords: ['direnç bandı', 'direnc bandi', 'pilates bandı', 'resistance band'] },
  { equipmentId: 'exercise_mat', keywords: ['egzersiz matı', 'minder', 'pilates', 'esneme', 'yoga', 'core alanı'] },
];

const RECOVERY_RULES: Array<{ label: string; keywords: string[] }> = [
  { label: 'Yüzme Havuzu', keywords: ['yüzme havuzu', 'havuz', 'yüzme', 'yuzme', 'olimpik'] },
  { label: 'Türk Hamamı', keywords: ['hamam'] },
  { label: 'Sauna', keywords: ['sauna'] },
  { label: 'Buhar Odası', keywords: ['buhar odası', 'buhar odasi', 'buhar'] },
  { label: 'Jakuzi', keywords: ['jakuzi'] },
  { label: 'Reformer Pilates', keywords: ['reformer', 'aletli pilates'] },
  { label: 'Grup Ders Stüdyosu', keywords: ['zumba', 'step', 'aerobik', 'spinning'] },
];

const WEEKDAYS = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

export function detectClosedDays(text: string): string[] {
  const closed: string[] = [];
  const lower = text.toLocaleLowerCase('tr-TR');
  for (const day of WEEKDAYS) {
    const dayLower = day.toLocaleLowerCase('tr-TR');
    const idx = lower.indexOf(dayLower);
    if (idx !== -1) {
      const snippet = lower.slice(idx, idx + 45);
      if (snippet.includes('kapalı') || snippet.includes('kapali') || snippet.includes('bakım') || snippet.includes('tadilat')) {
        closed.push(day);
      }
    }
  }
  return closed;
}

function detectBrand(text: string, hint?: string): string {
  if (hint && hint.trim()) return hint.trim();
  const lower = text.toLocaleLowerCase('tr-TR');
  const known = ['Diesel Fitness', 'Technogym', 'Life Fitness', 'Matrix', 'Precor', 'Hammer Strength', 'Cybex', 'Panatta', 'Star Trac', 'Impulse', 'SportsArt'];
  for (const brand of known) {
    if (lower.includes(brand.toLocaleLowerCase('tr-TR'))) return brand;
  }
  return 'Karma / Belirtilmedi';
}

export function analyzeGymInput(input: GymAnalysisInput): GymFacility {
  const url = (input.url ?? '').trim();
  const combined = `${input.name} ${url} ${input.descriptionText} ${input.brandHint ?? ''}`;
  const lower = combined.toLocaleLowerCase('tr-TR');

  // Known preset URL check (Berlika Spor Tesisi)
  if (lower.includes('berlika-spor-tesisi') || (lower.includes('berlika') && input.descriptionText.trim().length < 25)) {
    const berlika = GYM_MAP['berlika-meram'];
    return {
      ...berlika,
      id: `gym-berlika-${Date.now()}`,
      name: input.name.trim() || berlika.name,
      sourceUrl: url || berlika.sourceUrl,
      isCustom: true,
    };
  }

  const matchedEq = new Set<string>();
  for (const rule of EQUIPMENT_RULES) {
    if (rule.keywords.some((kw) => lower.includes(kw))) {
      matchedEq.add(rule.equipmentId);
    }
  }

  const unverifiedEq = new Set<string>();
  if (['fitness', 'spor salonu', 'ağırlık', 'agirlik', 'vücut geliştirme', 'istasyon'].some((kw) => lower.includes(kw)) && matchedEq.size < 6) {
    [
      'chest_press_machine',
      'lat_pulldown_machine',
      'seated_cable_row',
      'leg_extension_machine',
      'leg_curl_machine',
      'shoulder_press_machine',
      'dumbbell',
      'flat_bench',
      'incline_bench',
      'exercise_mat',
    ].forEach((id) => {
      if (!matchedEq.has(id)) unverifiedEq.add(id);
    });
  }

  if (matchedEq.size > 0 || unverifiedEq.size > 0) {
    matchedEq.add('exercise_mat');
  }

  if (matchedEq.size === 0 && unverifiedEq.size === 0) {
    matchedEq.add('dumbbell');
    matchedEq.add('exercise_mat');
    unverifiedEq.add('pullup_bar');
    unverifiedEq.add('resistance_band');
  }

  const recoveryAmenities: string[] = [];
  for (const rec of RECOVERY_RULES) {
    if (rec.keywords.some((kw) => lower.includes(kw))) {
      recoveryAmenities.push(rec.label);
    }
  }

  const closedDays = detectClosedDays(combined);
  const brand = detectBrand(combined, input.brandHint);
  const hourMatch = combined.match(/(\d{2}:\d{2}\s*[-–]\s*\d{2}:\d{2})/);
  const hours = hourMatch
    ? `${closedDays.length > 0 ? `${closedDays.join(', ')} hariç ` : ''}${hourMatch[1]}`
    : closedDays.length > 0
    ? `${closedDays.join(', ')} kapalı`
    : 'Belirtilmedi';

  const verifiedIds = Array.from(matchedEq);
  const unverifiedIds = Array.from(unverifiedEq);
  const availableIds = Array.from(new Set([...verifiedIds, ...unverifiedIds]));

  const inferredName =
    input.name.trim() ||
    (url ? url.split('/').filter(Boolean).pop()?.replace(/-\d+$/, '').replace(/-/g, ' ') : '') ||
    'Yeni Analiz Edilen Salon';

  return {
    id: `gym-${Date.now()}`,
    name: inferredName.replace(/\b\w/g, (c) => c.toUpperCase()),
    city: input.city?.trim() || 'Özel Salon',
    address: url ? 'Kaynak bağlantısından oluşturuldu' : 'Manuel salon girişi',
    phone: '',
    sourceUrl: url,
    hours,
    closedDays,
    equipmentBrand: brand,
    analysisSummary: `Analiz sonucu ${verifiedIds.length} ekipman doğrudan tespit edildi${unverifiedIds.length ? `, ${unverifiedIds.length} ekipman sahada teyit listesine eklendi` : ''}${recoveryAmenities.length ? ` · ${recoveryAmenities.length} toparlanma imkanı` : ''}.`,
    recoveryAmenities,
    verifiedEquipmentIds: verifiedIds,
    unverifiedEquipmentIds: unverifiedIds,
    availableEquipmentIds: availableIds,
    isCustom: true,
  };
}
