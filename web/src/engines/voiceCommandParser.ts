export type VoiceWorkoutCommand =
  | { kind: 'logSet'; weightKg?: number; reps?: number }
  | { kind: 'completeCurrentSet' }
  | { kind: 'adjustRest'; deltaSeconds: number }
  | { kind: 'skipRest' }
  | { kind: 'swapBusyMachine' }
  | { kind: 'repeatNextCue' };

function firstNumber(text: string, regex: RegExp): number | undefined {
  const m = text.match(regex);
  if (!m?.[1]) return undefined;
  const val = Number(m[1].replace(',', '.'));
  return Number.isFinite(val) ? val : undefined;
}

export function parseTurkishWorkoutCommand(transcript: string): VoiceWorkoutCommand | null {
  const lower = transcript.toLocaleLowerCase('tr-TR').trim();
  if (!lower) return null;

  if (lower.includes('alet dolu') || lower.includes('makine dolu') || lower.includes('dolu') || lower.includes('alternatif')) {
    return { kind: 'swapBusyMachine' };
  }
  if (lower.includes('sıradaki') || lower.includes('siradaki') || lower.includes('ne yapıyoruz') || lower.includes('tekrar söyle')) {
    return { kind: 'repeatNextCue' };
  }
  if (lower.includes('dinlenmeyi geç') || lower.includes('dinlenme geç') || lower.includes('atla') || lower.includes('dinlenmeyi bitir')) {
    return { kind: 'skipRest' };
  }
  if (lower.includes('uzat') || lower.includes('ekle') || lower.includes('artır') || lower.includes('artir')) {
    const sec = firstNumber(lower, /(\d+)\s*(?:saniye|sn|s)?/);
    return { kind: 'adjustRest', deltaSeconds: Math.max(5, Math.round(sec ?? 30)) };
  }
  if (lower.includes('azalt') || lower.includes('kısalt') || lower.includes('kisalt') || lower.includes('düşür')) {
    const sec = firstNumber(lower, /(\d+)\s*(?:saniye|sn|s)?/);
    return { kind: 'adjustRest', deltaSeconds: -Math.max(5, Math.round(sec ?? 15)) };
  }

  const weight = firstNumber(lower, /(\d+(?:[.,]\d+)?)\s*(?:kilo|kg)/);
  let reps = firstNumber(lower, /(\d+)\s*(?:tekrar|rep|tane)/);
  if (reps === undefined && weight !== undefined) {
    reps = firstNumber(lower, /(?:kilo|kg)\s+(\d+)\b/);
  }
  if (weight !== undefined || reps !== undefined) {
    return { kind: 'logSet', weightKg: weight, reps: reps !== undefined ? Math.round(reps) : undefined };
  }

  const pair = lower.match(/\b(\d+(?:[.,]\d+)?)\s+(\d+)\b/);
  if (pair) {
    const w = Number(pair[1].replace(',', '.'));
    const r = Number(pair[2]);
    if (Number.isFinite(w) && Number.isFinite(r) && w >= 0 && r > 0 && r <= 100) {
      return { kind: 'logSet', weightKg: w, reps: Math.round(r) };
    }
  }

  if (lower.includes('set bitti') || lower.includes('bitti') || lower.includes('tamam') || lower.includes('kaydet') || lower.includes('onayla')) {
    return { kind: 'completeCurrentSet' };
  }

  return null;
}

export function isWebSpeechRecognitionSupported(): boolean {
  if (typeof window === 'undefined') return false;
  const w = window as unknown as { SpeechRecognition?: unknown; webkitSpeechRecognition?: unknown };
  return Boolean(w.SpeechRecognition || w.webkitSpeechRecognition);
}
