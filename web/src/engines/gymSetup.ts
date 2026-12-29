import { EQUIPMENT } from '@/data/catalog';
import { calculateSEReadiness } from '@/engines/seReadiness';
import { calculatePersonalRecords, calculateSessionTonnage } from '@/engines/volume';
import type {
  GymCheckIn,
  GymFacility,
  WatchSEReadinessInput,
  WorkoutSession,
} from '@/types/models';

export type WearableMode = 'phone_only' | 'apple_watch' | 'other_wearable';

export interface GymCheckInBrief {
  gym: GymFacility;
  isNewlyImported: boolean;
  totalVisitsAtGym: number;
  monthlyVisits: number;
  weeklyStreak: number;
  recentPrCount30d: number;
  lastSessionName: string | null;
  lastSessionTonnageKg: number;
  lastSessionDate: string | null;
  readinessScore: number;
  recommendedDayName: string;
  recommendedDayId: string;
}

export type ParsedQRPayload =
  | { kind: 'gymShare'; gym: GymFacility }
  | { kind: 'machine'; equipmentId: string; gymId?: string }
  | { kind: 'externalTurnstile'; fingerprint: string; rawLabel: string };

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

export function encodeMachineShareUrl(
  equipmentId: string,
  gymId?: string,
  baseUrl?: string,
): string {
  const originBase =
    baseUrl ??
    (typeof window !== 'undefined'
      ? `${window.location.origin}${window.location.pathname}`
      : 'https://mujo5.github.io/demirfit/');
  const sep = originBase.includes('?') ? '&' : '?';
  let url = `${originBase}${sep}machine=${encodeURIComponent(equipmentId)}`;
  if (gymId) url += `&gym=${encodeURIComponent(gymId)}`;
  return url;
}

function stableFingerprint(raw: string): string {
  let hash = 0xcbf29ce484222325n;
  const bytes = new TextEncoder().encode(raw.trim());
  for (let i = 0; i < bytes.length; i++) {
    hash ^= BigInt(bytes[i]);
    hash = BigInt.asUintN(64, hash * 0x100000001b3n);
  }
  return `qr_${hash.toString(16).padStart(16, '0')}`;
}

export function parseScannedQR(raw: string): ParsedQRPayload | null {
  const trimmed = raw.trim();
  if (!trimmed) return null;

  const validEq = new Set(EQUIPMENT.map((e) => e.id));

  try {
    const u = new URL(trimmed);
    const importToken = u.searchParams.get('importGym');
    if (importToken) {
      const gym = decodeGymFromToken(importToken);
      if (gym) return { kind: 'gymShare', gym };
    }
    const machineId = u.searchParams.get('machine');
    if (machineId && validEq.has(machineId)) {
      const gymId = u.searchParams.get('gym') ?? undefined;
      return { kind: 'machine', equipmentId: machineId, gymId };
    }
    if (u.protocol.toLowerCase() === 'demirfit:' && u.hostname.toLowerCase() === 'machine') {
      const pathId = u.pathname.replace(/^\/+|\/+$/g, '');
      if (validEq.has(pathId)) {
        return { kind: 'machine', equipmentId: pathId, gymId: u.searchParams.get('gym') ?? undefined };
      }
    }
  } catch {
    // Non-URL raw QR text
  }

  if (trimmed.includes('importGym=')) {
    const after = trimmed.split('importGym=').pop() ?? '';
    const token = after.split('&')[0];
    const gym = decodeGymFromToken(token);
    if (gym) return { kind: 'gymShare', gym };
  }

  if (validEq.has(trimmed)) {
    return { kind: 'machine', equipmentId: trimmed };
  }

  const label = trimmed.length > 42 ? `${trimmed.slice(0, 42)}…` : trimmed;
  return { kind: 'externalTurnstile', fingerprint: stableFingerprint(trimmed), rawLabel: label };
}

function isoWeekKey(date: Date): string {
  const tmp = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()));
  const dayNum = tmp.getUTCDay() || 7;
  tmp.setUTCDate(tmp.getUTCDate() + 4 - dayNum);
  const yearStart = new Date(Date.UTC(tmp.getUTCFullYear(), 0, 1));
  const weekNo = Math.ceil(((tmp.getTime() - yearStart.getTime()) / 86_400_000 + 1) / 7);
  return `${tmp.getUTCFullYear()}-W${String(weekNo).padStart(2, '0')}`;
}

export function buildCheckInBrief(params: {
  gym: GymFacility;
  isNewlyImported: boolean;
  checkIns: GymCheckIn[];
  sessions: WorkoutSession[];
  readinessInput?: WatchSEReadinessInput;
  recommendedDayName: string;
  recommendedDayId: string;
  now?: Date;
}): GymCheckInBrief {
  const now = params.now ?? new Date();
  const currentMonthKey = now.toISOString().slice(0, 7);

  const totalVisitsAtGym = params.checkIns.filter((c) => c.gymId === params.gym.id).length;
  const monthlyVisits = params.checkIns.filter((c) => c.checkedInAt.slice(0, 7) === currentMonthKey).length;

  const activeWeeks = new Set<string>();
  for (const c of params.checkIns) activeWeeks.add(isoWeekKey(new Date(c.checkedInAt)));
  for (const s of params.sessions) activeWeeks.add(isoWeekKey(new Date(s.startedAt)));

  let weeklyStreak = 0;
  let probe = new Date(now.getTime());
  while (activeWeeks.has(isoWeekKey(probe))) {
    weeklyStreak += 1;
    probe = new Date(probe.getTime() - 7 * 86_400_000);
  }

  const cutoff30d = new Date(now.getTime() - 30 * 86_400_000).toISOString().slice(0, 10);
  const prs = calculatePersonalRecords(params.sessions);
  const recentPrCount30d = Object.values(prs).filter((pr) => pr.bestDate >= cutoff30d).length;

  const sortedSessions = [...params.sessions].sort(
    (a, b) => new Date(b.startedAt).getTime() - new Date(a.startedAt).getTime(),
  );
  const lastSession = sortedSessions[0] ?? null;

  const readiness = params.readinessInput
    ? calculateSEReadiness(params.readinessInput)
    : calculateSEReadiness({
        date: now.toISOString().slice(0, 10),
        hrvMs: 52,
        restingHrBpm: 60,
        sleepHours: 7.2,
      });

  return {
    gym: params.gym,
    isNewlyImported: params.isNewlyImported,
    totalVisitsAtGym: Math.max(1, totalVisitsAtGym),
    monthlyVisits: Math.max(1, monthlyVisits),
    weeklyStreak,
    recentPrCount30d,
    lastSessionName: lastSession?.name ?? null,
    lastSessionTonnageKg: lastSession ? calculateSessionTonnage(lastSession) : 0,
    lastSessionDate: lastSession?.startedAt ?? null,
    readinessScore: readiness.score,
    recommendedDayName: params.recommendedDayName,
    recommendedDayId: params.recommendedDayId,
  };
}
