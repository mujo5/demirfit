import { EQUIPMENT } from '@/data/catalog';
import type { GymFacility } from '@/types/models';

export type WearableMode = 'phone_only' | 'apple_watch' | 'other_wearable';

export interface GymTemplateDef {
  id: 'commercial_full' | 'municipal_mid' | 'boutique_studio' | 'home_gym' | 'travel_hotel';
  titleTR: string;
  subtitleTR: string;
  defaultHours: string;
  equipmentIds: string[];
}

export const GYM_TEMPLATES: GymTemplateDef[] = [
  {
    id: 'commercial_full',
    titleTR: 'Ticari Salon',
    subtitleTR: 'Geniş makine, kablo, serbest ağırlık ve kardiyo parkuru',
    defaultHours: '07:00 – 23:00',
    equipmentIds: EQUIPMENT.map((e) => e.id),
  },
  {
    id: 'municipal_mid',
    titleTR: 'Belediye / Site',
    subtitleTR: 'Temel makineler, kablo, dambıl ve kardiyo alanı',
    defaultHours: '08:00 – 22:00',
    equipmentIds: [
      'barbell', 'ez_bar', 'dumbbell', 'flat_bench', 'incline_bench', 'squat_rack',
      'chest_press_machine', 'pec_deck_machine', 'cable_crossover', 'lat_pulldown_machine',
      'seated_cable_row', 'leg_press_machine', 'leg_extension_machine', 'leg_curl_machine',
      'shoulder_press_machine', 'smith_machine', 'pullup_bar', 'dip_station',
      'exercise_mat', 'treadmill', 'recumbent_bike', 'elliptical',
    ],
  },
  {
    id: 'boutique_studio',
    titleTR: 'Serbest Ağırlık',
    subtitleTR: 'Barbell, rack, dambıl, barfiks ve fonksiyonel ekipman',
    defaultHours: '08:00 – 22:00',
    equipmentIds: [
      'barbell', 'ez_bar', 'dumbbell', 'flat_bench', 'incline_bench', 'squat_rack',
      'cable_crossover', 'lat_pulldown_machine', 'seated_cable_row',
      'pullup_bar', 'dip_station', 'resistance_band', 'exercise_mat',
      'hyperextension_bench', 'decline_ab_bench', 'treadmill',
    ],
  },
  {
    id: 'home_gym',
    titleTR: 'Ev Salonu',
    subtitleTR: 'Dambıl, ayarlanabilir sehpa, mat ve direnç bandı',
    defaultHours: '7/24',
    equipmentIds: [
      'dumbbell', 'flat_bench', 'incline_bench', 'pullup_bar',
      'resistance_band', 'exercise_mat', 'ez_bar',
    ],
  },
  {
    id: 'travel_hotel',
    titleTR: 'Otel / Seyahat',
    subtitleTR: 'Minimal dambıl, mat, koşu bandı veya vücut ağırlığı',
    defaultHours: '06:00 – 22:00',
    equipmentIds: ['dumbbell', 'flat_bench', 'exercise_mat', 'resistance_band', 'treadmill'],
  },
];

function bytesToBase64Url(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i]);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlToBytes(b64url: string): Uint8Array {
  const b64 = b64url.replace(/-/g, '+').replace(/_/g, '/');
  const padded = b64 + '='.repeat((4 - (b64.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

export function encodeGymToShareUrl(gym: GymFacility, baseUrl?: string): string {
  const payload = {
    name: gym.name,
    city: gym.city,
    hours: gym.hours,
    closedDays: gym.closedDays,
    availableEquipmentIds: gym.availableEquipmentIds,
    recoveryAmenities: gym.recoveryAmenities,
  };
  const bytes = new TextEncoder().encode(JSON.stringify(payload));
  const token = bytesToBase64Url(bytes);
  const originBase =
    baseUrl ??
    (typeof window !== 'undefined'
      ? `${window.location.origin}${window.location.pathname}`
      : 'https://mujo5.github.io/demirfit/');
  const sep = originBase.includes('?') ? '&' : '?';
  return `${originBase}${sep}importGym=${encodeURIComponent(token)}`;
}

export function decodeGymFromToken(token: string): GymFacility | null {
  try {
    if (!token || token.trim().length < 12) return null;
    const bytes = base64UrlToBytes(decodeURIComponent(token.trim()));
    const parsed = JSON.parse(new TextDecoder().decode(bytes)) as {
      name?: string;
      city?: string;
      hours?: string;
      closedDays?: string[];
      availableEquipmentIds?: string[];
      recoveryAmenities?: string[];
    };
    if (!parsed?.name || !Array.isArray(parsed.availableEquipmentIds)) return null;
    const validEq = new Set(EQUIPMENT.map((e) => e.id));
    const filtered = parsed.availableEquipmentIds.filter((id) => validEq.has(id));
    if (filtered.length === 0) return null;

    return {
      id: `shared-gym-${Date.now()}`,
      name: parsed.name.trim(),
      city: parsed.city?.trim() ?? '',
      address: '',
      phone: '',
      sourceUrl: '',
      hours: parsed.hours?.trim() || '08:00 – 22:00',
      closedDays: Array.isArray(parsed.closedDays) ? parsed.closedDays : [],
      equipmentBrand: 'Paylaşılan Kurulum',
      analysisSummary: `Bağlantıdan içe aktarıldı (${filtered.length} alet).`,
      recoveryAmenities: Array.isArray(parsed.recoveryAmenities) ? parsed.recoveryAmenities : [],
      verifiedEquipmentIds: filtered,
      unverifiedEquipmentIds: [],
      availableEquipmentIds: filtered,
      isCustom: true,
    };
  } catch {
    return null;
  }
}
