import { GYM_MAP } from '@/data/catalog';
import type { GymFacility } from '@/types/models';

export interface GymAnalysisInput {
  name: string;
  city?: string;
  url?: string;
  descriptionText: string;
  brandHint?: string;
}

const EQUIPMENT_RULES: Array<{ equipmentId: string; keywords: RegExp }> = [
  { equipmentId: 'barbell', keywords: /\b(halter|barbell|olimpik bar|olympic bar|bench press)\b/i },
  { equipmentId: 'ez_bar', keywords: /\b(ez bar|z bar|açılı bar|curl bar)\b/i },
  { equipmentId: 'dumbbell', keywords: /\b(dambıl|dambil|dumbbell|dumbell|serbest ağırlık)\b/i },
  { equipmentId: 'flat_bench', keywords: /\b(düz sehpa|flat bench|bench sehpası|ağırlık sehpası|sehpa)\b/i },
  { equipmentId: 'incline_bench', keywords: /\b(eğimli sehpa|incline bench|ayarlanabilir sehpa|açılı sehpa)\b/i },
  { equipmentId: 'squat_rack', keywords: /\b(squat rack|power rack|power cage|halter rafı)\b/i },
  { equipmentId: 'smith_machine', keywords: /\b(smith|smith machine|raylı bar)\b/i },
  { equipmentId: 'chest_press_machine', keywords: /\b(chest press|göğüs pres|gogus pres|incline press machine)\b/i },
  { equipmentId: 'pec_deck_machine', keywords: /\b(pec deck|kelebek|chest fly|göğüs açış)\b/i },
  { equipmentId: 'cable_crossover', keywords: /\b(cable|kablo|crossover|makara|istasyon|multi station)\b/i },
  { equipmentId: 'lat_pulldown_machine', keywords: /\b(lat pulldown|pulldown|kanat makinesi|sırt çekiş|sirt cekis)\b/i },
  { equipmentId: 'seated_cable_row', keywords: /\b(cable row|seated row|oturarak kürek|kürek makinesi|kurek)\b/i },
  { equipmentId: 'row_machine', keywords: /\b(row machine|chest supported|göğüs destekli|t-bar|t bar)\b/i },
  { equipmentId: 'assisted_pullup_dip', keywords: /\b(assisted pull|destekli barfiks|destekli dips)\b/i },
  { equipmentId: 'leg_press_machine', keywords: /\b(leg press|bacak pres|45 derece)\b/i },
  { equipmentId: 'hack_squat_machine', keywords: /\b(hack squat)\b/i },
  { equipmentId: 'leg_extension_machine', keywords: /\b(leg extension|ön bacak|on bacak|quadriceps makine)\b/i },
  { equipmentId: 'leg_curl_machine', keywords: /\b(leg curl|arka bacak|hamstring makine|lying curl|seated curl)\b/i },
  { equipmentId: 'calf_raise_machine', keywords: /\b(calf raise|calf|baldır makine|baldir)\b/i },
  { equipmentId: 'shoulder_press_machine', keywords: /\b(shoulder press|omuz pres)\b/i },
  { equipmentId: 'preacher_curl_machine', keywords: /\b(preacher|scott curl|biceps makine)\b/i },
  { equipmentId: 'dip_station', keywords: /\b(dips|dip station|paralel bar|captains chair|captain's chair)\b/i },
  { equipmentId: 'pullup_bar', keywords: /\b(barfiks|pull-up|pullup|chin up)\b/i },
  { equipmentId: 'hyperextension_bench', keywords: /\b(hyperextension|hyper extension|roma sandalyesi|roman chair|bel sehpası|bel uzatma|back extension)\b/i },
  { equipmentId: 'decline_ab_bench', keywords: /\b(decline|mekik sehpası|mekik|karın sehpası|ab bench|sit-up bench)\b/i },
  { equipmentId: 'treadmill', keywords: /\b(koşu bandı|kosu bandi|treadmill|kardiyo)\b/i },
  { equipmentId: 'recumbent_bike', keywords: /\b(yatay bisiklet|recumbent|kondisyon bisikleti|bisiklet)\b/i },
  { equipmentId: 'elliptical', keywords: /\b(eliptik|elliptical|cross trainer)\b/i },
  { equipmentId: 'resistance_band', keywords: /\b(direnç bandı|direnc bandi|pilates bandı|resistance band)\b/i },
  { equipmentId: 'exercise_mat', keywords: /\b(mat|minder|pilates|esneme|yoga|core alanı)\b/i },
];

const RECOVERY_RULES: Array<{ label: string; keywords: RegExp }> = [
  { label: 'Yüzme Havuzu', keywords: /\b(havuz|yüzme|yuzme|olimpik)\b/i },
  { label: 'Türk Hamamı', keywords: /\b(hamam)\b/i },
  { label: 'Sauna', keywords: /\b(sauna)\b/i },
  { label: 'Buhar Odası', keywords: /\b(buhar odası|buhar)\b/i },
  { label: 'Jakuzi', keywords: /\b(jakuzi)\b/i },
  { label: 'Reformer Pilates', keywords: /\b(reformer|aletli pilates)\b/i },
  { label: 'Grup Ders Stüdyosu', keywords: /\b(zumba|step|aerobik|spinning)\b/i },
];

const WEEKDAYS = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

export function detectClosedDays(text: string): string[] {
  const closed: string[] = [];
  for (const day of WEEKDAYS) {
    const pattern = new RegExp(`${day}[^.\\n]{0,35}(kapalı|kapali|bakım|bakim|tadilat)`, 'i');
    if (pattern.test(text)) {
      closed.push(day);
    }
  }
  return closed;
}

function detectBrand(text: string, hint?: string): string {
  if (hint && hint.trim()) return hint.trim();
  const known = ['Diesel Fitness', 'Technogym', 'Life Fitness', 'Matrix', 'Precor', 'Hammer Strength', 'Cybex', 'Panatta', 'Star Trac', 'Impulse', 'SportsArt'];
  for (const brand of known) {
    if (new RegExp(brand, 'i').test(text)) return brand;
  }
  return 'Karma / Belirtilmedi';
}

export function analyzeGymInput(input: GymAnalysisInput): GymFacility {
  const url = (input.url ?? '').trim();
  const combined = `${input.name} ${url} ${input.descriptionText} ${input.brandHint ?? ''}`;

  // Known preset URL check (Berlika Spor Tesisi)
  if (/berlika-spor-tesisi/i.test(url) || (/berlika/i.test(input.name) && input.descriptionText.trim().length < 25)) {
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
    if (rule.keywords.test(combined)) {
      matchedEq.add(rule.equipmentId);
    }
  }

  // If general "fitness salonu" or "ağırlık makineleri" mentioned without explicit machine list, seed balanced defaults as unverified
  const unverifiedEq = new Set<string>();
  if (/\b(fitness|spor salonu|ağırlık|agirlik|vücut geliştirme|istasyon|makine)\b/i.test(combined) && matchedEq.size < 6) {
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

  // Always include exercise_mat if indoor gym
  if (matchedEq.size > 0 || unverifiedEq.size > 0) {
    matchedEq.add('exercise_mat');
  }

  // If user pasted a very sparse note, default to dumbbell + mat
  if (matchedEq.size === 0 && unverifiedEq.size === 0) {
    matchedEq.add('dumbbell');
    matchedEq.add('exercise_mat');
    unverifiedEq.add('pullup_bar');
    unverifiedEq.add('resistance_band');
  }

  const recoveryAmenities: string[] = [];
  for (const rec of RECOVERY_RULES) {
    if (rec.keywords.test(combined)) {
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
