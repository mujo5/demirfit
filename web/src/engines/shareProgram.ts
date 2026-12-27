import type { Program } from '@/types/models';

function bytesToBase64Url(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlToBytes(b64url: string): Uint8Array {
  const b64 = b64url.replace(/-/g, '+').replace(/_/g, '/');
  const padded = b64 + '='.repeat((4 - (b64.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

export function encodeProgramToShareUrl(program: Program, baseUrl?: string): string {
  const compact: Program = {
    ...program,
    isCustom: true,
  };
  const json = JSON.stringify(compact);
  const bytes = new TextEncoder().encode(json);
  const token = bytesToBase64Url(bytes);
  const originBase =
    baseUrl ??
    (typeof window !== 'undefined'
      ? `${window.location.origin}${window.location.pathname}`
      : 'https://mujo5.github.io/demirfit/');
  return `${originBase}?importProgram=${encodeURIComponent(token)}`;
}

export function decodeProgramFromToken(token: string): Program | null {
  try {
    if (!token || token.trim().length < 10) return null;
    const bytes = base64UrlToBytes(decodeURIComponent(token.trim()));
    const json = new TextDecoder().decode(bytes);
    const parsed = JSON.parse(json) as Partial<Program>;
    if (!parsed || typeof parsed.name !== 'string' || !Array.isArray(parsed.days) || parsed.days.length === 0) {
      return null;
    }
    const validDays = parsed.days.every(
      (d) => d && typeof d.name === 'string' && Array.isArray(d.exercises),
    );
    if (!validDays) return null;

    return {
      id: `shared-${Date.now()}`,
      name: parsed.name,
      subtitle: parsed.subtitle ?? 'Paylaşılan özel program',
      level: parsed.level ?? 'Orta',
      daysPerWeek: parsed.days.length,
      equipmentHint: parsed.equipmentHint ?? 'Paylaşılan plan',
      gymId: parsed.gymId,
      isCustom: true,
      days: parsed.days.map((d, idx) => ({
        ...d,
        id: d.id || `shared-day-${idx}`,
      })),
    };
  } catch {
    return null;
  }
}

export interface TabataState {
  round: number; // 1..8
  phase: 'work' | 'rest' | 'done';
  labelTR: string;
  remainingInPhase: number;
  totalRemaining: number;
}

/** 4 dakikalık (240 sn) 8 turluk 20s Efor / 10s Dinlenme HIIT Tabata motoru. */
export function getTabataState(elapsedSeconds: number): TabataState {
  const safe = Math.max(0, Math.floor(elapsedSeconds));
  if (safe >= 240) {
    return {
      round: 8,
      phase: 'done',
      labelTR: 'Tamamlandı!',
      remainingInPhase: 0,
      totalRemaining: 0,
    };
  }
  const round = Math.floor(safe / 30) + 1;
  const pos = safe % 30;
  const totalRemaining = 240 - safe;
  if (pos < 20) {
    return {
      round,
      phase: 'work',
      labelTR: 'Efor (Maksimum)',
      remainingInPhase: 20 - pos,
      totalRemaining,
    };
  }
  return {
    round,
    phase: 'rest',
    labelTR: 'Dinlen',
    remainingInPhase: 30 - pos,
    totalRemaining,
  };
}
