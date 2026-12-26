import { EXERCISE_MAP } from '@/data/catalog';
import { buildAppleHealthShortcutPayload } from '@/engines/storage';
import { calculateSessionTonnage } from '@/engines/volume';
import type { GymFacility, Program, WorkoutSession } from '@/types/models';

const WEEKDAY_TO_JS_DAY: Record<string, number> = {
  Pazar: 0,
  Pazartesi: 1,
  Salı: 2,
  Çarşamba: 3,
  Perşembe: 4,
  Cuma: 5,
  Cumartesi: 6,
};

function pad(n: number): string {
  return String(n).padStart(2, '0');
}

function toICSDate(d: Date): string {
  return (
    `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}` +
    `T${pad(d.getHours())}${pad(d.getMinutes())}00`
  );
}

function escapeICS(text: string): string {
  return text.replace(/\\/g, '\\\\').replace(/;/g, '\\;').replace(/,/g, '\\,').replace(/\n/g, '\\n');
}

export function generateProgramICS(
  program: Program,
  gym: GymFacility,
  startHour = 18,
): string {
  const lines: string[] = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//DemirFit//Salon Takvimi//TR',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    `X-WR-CALNAME:${escapeICS(`DemirFit — ${gym.name}`)}`,
  ];

  const today = new Date();
  const stamp = toICSDate(today);

  program.days.forEach((day, idx) => {
    const targetJsDay =
      day.weekdayLabel && WEEKDAY_TO_JS_DAY[day.weekdayLabel] !== undefined
        ? WEEKDAY_TO_JS_DAY[day.weekdayLabel]
        : (idx + 1) % 7;

    const start = new Date(today);
    const diff = (targetJsDay - start.getDay() + 7) % 7 || 7;
    start.setDate(start.getDate() + diff);
    start.setHours(startHour, 0, 0, 0);

    const end = new Date(start.getTime() + Math.max(30, day.estimatedMinutes) * 60 * 1000);
    const exSummary = day.exercises
      .map((pe) => {
        const name = EXERCISE_MAP[pe.exerciseId]?.name.split('(')[0].trim() ?? pe.exerciseId;
        return `- ${name} (${pe.targetSets}x${pe.targetReps})`;
      })
      .join('\n');

    const desc = `${day.focus}\n\n${exSummary}${day.recoveryTip ? `\n\n${day.recoveryTip}` : ''}`;

    lines.push(
      'BEGIN:VEVENT',
      `UID:demirfit-${program.id}-d${idx}@demirfit.local`,
      `DTSTAMP:${stamp}`,
      `DTSTART:${toICSDate(start)}`,
      `DTEND:${toICSDate(end)}`,
      'RRULE:FREQ=WEEKLY;COUNT=4',
      `SUMMARY:${escapeICS(`DemirFit: ${day.name}`)}`,
      `LOCATION:${escapeICS(gym.address ? `${gym.name} - ${gym.address}` : gym.name)}`,
      `DESCRIPTION:${escapeICS(desc)}`,
      'BEGIN:VALARM',
      'TRIGGER:-PT30M',
      'ACTION:DISPLAY',
      `DESCRIPTION:${escapeICS(`30 dk sonra antrenman: ${day.name}`)}`,
      'END:VALARM',
      'END:VEVENT',
    );
  });

  lines.push('END:VCALENDAR');
  return lines.join('\r\n');
}

export function downloadTextFile(filename: string, content: string, mimeType: string): void {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.click();
  URL.revokeObjectURL(url);
}

export function buildAppleShortcutRunUrl(session: WorkoutSession): string {
  const payload = JSON.stringify(buildAppleHealthShortcutPayload(session));
  return `shortcuts://run-shortcut?name=${encodeURIComponent('DemirFit Kaydet')}&input=text&text=${encodeURIComponent(payload)}`;
}

export function exportSessionsCSV(sessions: WorkoutSession[]): string {
  const header = [
    'Tarih',
    'Antrenman',
    'Süre (dk)',
    'Tonaj (kg)',
    'Tahmini Kalori',
    'Ort. Nabız',
    'Hareket Sayısı',
    'Tamamlanan Set',
  ];

  const rows = [...sessions]
    .filter((s) => s.endedAt)
    .sort((a, b) => (b.startedAt > a.startedAt ? 1 : -1))
    .map((s) => {
      const sets = s.exercises.reduce(
        (acc, ex) => acc + ex.sets.filter((st) => st.completed && st.type !== 'W').length,
        0,
      );
      return [
        s.startedAt.slice(0, 10),
        `"${s.name.replace(/"/g, '""')}"`,
        String(Math.round(s.durationSeconds / 60)),
        String(calculateSessionTonnage(s)),
        String(s.estimatedCalories),
        String(s.avgHeartRate ?? ''),
        String(s.exercises.length),
        String(sets),
      ].join(',');
    });

  return [header.join(','), ...rows].join('\n');
}
