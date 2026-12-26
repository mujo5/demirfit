import { EXERCISE_MAP } from '@/data/catalog';
import { calculateSessionTonnage } from '@/engines/volume';
import type { Exercise, WorkoutSession } from '@/types/models';

export function downloadWorkoutShareCardPNG(
  session: WorkoutSession,
  gymName: string,
  newPrNames: string[] = [],
  customExercises: Exercise[] = [],
): void {
  const customMap = Object.fromEntries(customExercises.map((e) => [e.id, e]));
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1350;
  const ctx = canvas.getContext('2d');
  if (!ctx) return;

  // Background gradient
  const grad = ctx.createLinearGradient(0, 0, 1080, 1350);
  grad.addColorStop(0, '#090a0f');
  grad.addColorStop(0.5, '#0f1620');
  grad.addColorStop(1, '#091914');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 1080, 1350);

  // Accent glow
  const glow = ctx.createRadialGradient(880, 220, 40, 880, 220, 460);
  glow.addColorStop(0, 'rgba(52,211,153,0.22)');
  glow.addColorStop(1, 'rgba(52,211,153,0)');
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, 1080, 1350);

  // Outer card frame
  ctx.strokeStyle = 'rgba(52,211,153,0.35)';
  ctx.lineWidth = 4;
  ctx.strokeRect(48, 48, 984, 1254);

  // Brand header
  ctx.fillStyle = '#34d399';
  ctx.font = 'bold 42px -apple-system, BlinkMacSystemFont, sans-serif';
  ctx.fillText('DEMİRFİT', 96, 132);

  ctx.fillStyle = '#94a3b8';
  ctx.font = '500 26px -apple-system, BlinkMacSystemFont, sans-serif';
  ctx.fillText(gymName.toUpperCase(), 96, 174);

  // Date
  const dateLabel = new Date(session.startedAt).toLocaleDateString('tr-TR', {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
  });
  ctx.textAlign = 'right';
  ctx.fillStyle = '#cbd5e1';
  ctx.font = '600 26px -apple-system, BlinkMacSystemFont, sans-serif';
  ctx.fillText(dateLabel, 984, 132);
  ctx.textAlign = 'left';

  // Workout Title
  ctx.fillStyle = '#ffffff';
  ctx.font = 'bold 62px -apple-system, BlinkMacSystemFont, sans-serif';
  ctx.fillText(session.name.slice(0, 26), 96, 285);

  // KPI Boxes
  const tonnage = calculateSessionTonnage(session);
  const mins = Math.max(1, Math.round(session.durationSeconds / 60));
  const sets = session.exercises.reduce(
    (s, ex) => s + ex.sets.filter((st) => st.completed && st.type !== 'W').length,
    0,
  );
  const kpis = [
    { label: 'SÜRE', val: `${mins} dk`, color: '#f8fafc' },
    { label: 'TONAJ', val: `${tonnage.toLocaleString('tr-TR')} kg`, color: '#34d399' },
    { label: 'KALORİ', val: `${session.estimatedCalories}`, color: '#fb923c' },
    { label: 'SET', val: `${sets}`, color: '#38bdf8' },
  ];

  kpis.forEach((k, i) => {
    const x = 96 + i * 228;
    ctx.fillStyle = 'rgba(255,255,255,0.05)';
    ctx.fillRect(x, 340, 206, 145);
    ctx.strokeStyle = 'rgba(255,255,255,0.1)';
    ctx.lineWidth = 2;
    ctx.strokeRect(x, 340, 206, 145);

    ctx.fillStyle = '#94a3b8';
    ctx.font = '600 20px -apple-system, sans-serif';
    ctx.fillText(k.label, x + 22, 386);

    ctx.fillStyle = k.color;
    ctx.font = 'bold 42px -apple-system, sans-serif';
    ctx.fillText(k.val, x + 22, 448);
  });

  // Exercises list
  ctx.fillStyle = '#34d399';
  ctx.font = 'bold 26px -apple-system, sans-serif';
  ctx.fillText('TAMAMLANAN HAREKETLER', 96, 560);

  let y = 620;
  session.exercises.slice(0, 7).forEach((exLog) => {
    const ex = EXERCISE_MAP[exLog.exerciseId] ?? customMap[exLog.exerciseId];
    const name = ex ? ex.name.split('(')[0].trim() : exLog.exerciseId;
    const done = exLog.sets.filter((s) => s.completed && s.type !== 'W');
    if (done.length === 0) return;
    const top = done.reduce((acc, s) => (s.weight * s.reps > acc.weight * acc.reps ? s : acc), done[0]);

    ctx.fillStyle = 'rgba(255,255,255,0.04)';
    ctx.fillRect(96, y - 36, 888, 62);

    ctx.fillStyle = '#f1f5f9';
    ctx.font = '600 28px -apple-system, sans-serif';
    ctx.fillText(name.slice(0, 32), 120, y + 4);

    ctx.textAlign = 'right';
    ctx.fillStyle = '#34d399';
    ctx.font = 'bold 26px monospace';
    ctx.fillText(`${done.length} set · En iyi ${top.weight}×${top.reps}`, 960, y + 4);
    ctx.textAlign = 'left';

    y += 78;
  });

  // PR Banner
  if (newPrNames.length > 0) {
    ctx.fillStyle = 'rgba(251,191,36,0.16)';
    ctx.fillRect(96, 1170, 888, 66);
    ctx.strokeStyle = 'rgba(251,191,36,0.5)';
    ctx.strokeRect(96, 1170, 888, 66);
    ctx.fillStyle = '#fcd34d';
    ctx.font = 'bold 26px -apple-system, sans-serif';
    ctx.fillText(`🏆 YENİ REKOR (PR): ${newPrNames.join(', ').slice(0, 42)}`, 122, 1212);
  }

  // Footer
  ctx.fillStyle = '#64748b';
  ctx.font = '500 22px -apple-system, sans-serif';
  ctx.fillText('mujo5.github.io/demirfit', 96, 1272);

  canvas.toBlob((blob) => {
    if (!blob) return;
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `demirfit-${session.startedAt.slice(0, 10)}.png`;
    a.click();
    URL.revokeObjectURL(url);
  }, 'image/png');
}
