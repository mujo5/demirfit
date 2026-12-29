import React, { useEffect, useMemo, useState } from 'react';
import {
  CheckCircle2,
  Copy,
  ShieldAlert,
  Timer,
  Trash2,
  TrendingUp,
  Waves,
  X,
} from 'lucide-react';
import {
  SWIM_DRILLS,
  SWIM_GOAL_LABELS,
  SWIM_LEVEL_LABELS,
  SWIM_POOL_OPTIONS,
  SWIM_STROKE_LABELS,
  analyzeSwimSession,
  calculateCSS,
  formatSwimPace,
  generateSwimPlan,
  poolLengthMeters,
  type SwimGoal,
  type SwimLevel,
  type SwimPoolLength,
  type SwimSessionLog,
  type SwimStroke,
} from '@/engines/swimEngine';
import type { AppState } from '@/types/models';

interface SwimHubModalProps {
  open: boolean;
  state: AppState;
  onClose: () => void;
  onAddSwimLog: (log: SwimSessionLog) => void;
  onDeleteSwimLog: (id: string) => void;
  onUpdatePrefs: (prefs: { poolLength: SwimPoolLength; css400Sec: number; css200Sec: number }) => void;
}

export const SwimHubModal: React.FC<SwimHubModalProps> = ({
  open,
  state,
  onClose,
  onAddSwimLog,
  onDeleteSwimLog,
  onUpdatePrefs,
}) => {
  const [tab, setTab] = useState<'plan' | 'live' | 'css' | 'analytics'>('plan');
  const [goal, setGoal] = useState<SwimGoal>('fatLossZone2');
  const [level, setLevel] = useState<SwimLevel>('intermediate');
  const [poolLength, setPoolLength] = useState<SwimPoolLength>(state.swimPreferences?.poolLength ?? '25m');
  const [durationMin, setDurationMin] = useState(30);
  const [copiedPlan, setCopiedPlan] = useState(false);

  // Live stopwatch
  const [running, setRunning] = useState(false);
  const [elapsedSec, setElapsedSec] = useState(0);
  const [restSec, setRestSec] = useState(0);
  const [isResting, setIsResting] = useState(false);
  const [liveLaps, setLiveLaps] = useState(0);

  // Manual log
  const [stroke, setStroke] = useState<SwimStroke>('freestyle');
  const [distInput, setDistInput] = useState('1000');
  const [minInput, setMinInput] = useState('22');
  const [restInput, setRestInput] = useState('120');
  const [strokesInput, setStrokesInput] = useState('680');
  const [notice, setNotice] = useState<string | null>(null);

  // CSS
  const [css400, setCss400] = useState(state.swimPreferences?.css400Sec ?? 460);
  const [css200, setCss200] = useState(state.swimPreferences?.css200Sec ?? 215);

  useEffect(() => {
    if (!running) return;
    const id = window.setInterval(() => {
      setElapsedSec((p) => p + 1);
      if (isResting) setRestSec((r) => r + 1);
    }, 1000);
    return () => window.clearInterval(id);
  }, [running, isResting]);

  const hasUpperFatigue = useMemo(() => {
    const cutoff = Date.now() - 24 * 3_600_000;
    return state.sessions.some((s) => s.endedAt && new Date(s.startedAt).getTime() >= cutoff);
  }, [state.sessions]);

  const plan = useMemo(
    () =>
      generateSwimPlan({
        goal,
        level,
        poolLength,
        durationMinutes: durationMin,
        recentUpperBodyFatigue: hasUpperFatigue,
      }),
    [goal, level, poolLength, durationMin, hasUpperFatigue],
  );

  const previewMetrics = useMemo(() => {
    const d = Math.max(0, Number(distInput) || 0);
    const t = Math.max(1, (Number(minInput) || 0) * 60);
    const r = Math.max(0, Number(restInput) || 0);
    const s = Number(strokesInput) || 0;
    return analyzeSwimSession({
      distanceMeters: d,
      totalSeconds: t,
      restSeconds: r,
      poolLength,
      strokeCount: s > 0 ? s : undefined,
    });
  }, [distInput, minInput, restInput, strokesInput, poolLength]);

  const cssZones = useMemo(() => calculateCSS(css400, css200), [css400, css200]);
  const swimLogs = state.swimLogs ?? [];

  if (!open) return null;

  const lapMeters = poolLength === 'open_water' ? 50 : Math.round(poolLengthMeters(poolLength));
  const liveDist = liveLaps * lapMeters;

  const flash = (msg: string) => {
    setNotice(msg);
    window.setTimeout(() => setNotice(null), 2600);
  };

  const monthKey = new Date().toISOString().slice(0, 7);
  const monthMeters = swimLogs
    .filter((l) => l.date.slice(0, 7) === monthKey)
    .reduce((acc, l) => acc + l.distanceMeters, 0);
  const swolfArr = swimLogs.map((l) => l.swolfScore).filter((v): v is number => typeof v === 'number');
  const avgSwolf = swolfArr.length ? Math.round(swolfArr.reduce((a, b) => a + b, 0) / swolfArr.length) : null;
  const dpsArr = swimLogs.map((l) => l.dpsMeters).filter((v): v is number => typeof v === 'number');
  const avgDps = dpsArr.length ? (dpsArr.reduce((a, b) => a + b, 0) / dpsArr.length).toFixed(2) : null;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4 backdrop-blur-sm">
      <div className="max-h-[90vh] w-full max-w-2xl overflow-y-auto rounded-3xl border border-white/10 bg-[#121215] p-5 text-white shadow-2xl">
        <div className="mb-4 flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Waves className="h-5 w-5 text-[#A6FF00]" />
            <h2 className="text-lg font-bold">Yüzme Pro Merkezi</h2>
          </div>
          <button
            type="button"
            onClick={() => {
              setRunning(false);
              onClose();
            }}
            className="rounded-full bg-white/10 p-2 text-zinc-300 hover:bg-white/20"
            aria-label="Kapat"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="mb-4 grid grid-cols-4 gap-1 rounded-xl bg-black/60 p-1 text-[11px] font-bold">
          {[
            { id: 'plan' as const, label: 'Plan Üret' },
            { id: 'live' as const, label: 'Canlı & Kayıt' },
            { id: 'css' as const, label: 'CSS & Driller' },
            { id: 'analytics' as const, label: 'Analiz' },
          ].map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setTab(t.id)}
              className={`rounded-lg py-2 transition ${tab === t.id ? 'bg-[#A6FF00] text-black' : 'text-zinc-400 hover:text-white'}`}
            >
              {t.label}
            </button>
          ))}
        </div>

        {notice && (
          <div className="mb-3 rounded-xl border border-[#A6FF00]/40 bg-[#A6FF00]/10 px-3 py-2 text-xs font-semibold text-[#A6FF00]">
            {notice}
          </div>
        )}

        {tab === 'plan' && (
          <div className="space-y-3">
            <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
              <select
                value={goal}
                onChange={(e) => setGoal(e.target.value as SwimGoal)}
                className="rounded-xl border border-white/10 bg-black/50 px-2.5 py-2 text-xs text-white"
              >
                {(Object.keys(SWIM_GOAL_LABELS) as SwimGoal[]).map((g) => (
                  <option key={g} value={g}>{SWIM_GOAL_LABELS[g]}</option>
                ))}
              </select>
              <select
                value={level}
                onChange={(e) => setLevel(e.target.value as SwimLevel)}
                className="rounded-xl border border-white/10 bg-black/50 px-2.5 py-2 text-xs text-white"
              >
                {(Object.keys(SWIM_LEVEL_LABELS) as SwimLevel[]).map((l) => (
                  <option key={l} value={l}>{SWIM_LEVEL_LABELS[l]}</option>
                ))}
              </select>
              <select
                value={poolLength}
                onChange={(e) => setPoolLength(e.target.value as SwimPoolLength)}
                className="rounded-xl border border-white/10 bg-black/50 px-2.5 py-2 text-xs text-white"
              >
                {SWIM_POOL_OPTIONS.map((p) => (
                  <option key={p.id} value={p.id}>{p.labelTR}</option>
                ))}
              </select>
              <select
                value={durationMin}
                onChange={(e) => setDurationMin(Number(e.target.value))}
                className="rounded-xl border border-white/10 bg-black/50 px-2.5 py-2 text-xs text-white"
              >
                {[20, 30, 40, 50, 60].map((m) => (
                  <option key={m} value={m}>{m} dk</option>
                ))}
              </select>
            </div>

            {plan.hybridWarningTR && (
              <div className="flex items-start gap-2 rounded-xl border border-amber-500/30 bg-amber-500/10 p-3 text-xs text-amber-200">
                <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0 text-amber-400" />
                <span>{plan.hybridWarningTR}</span>
              </div>
            )}

            <div className="rounded-2xl border border-white/10 bg-black/40 p-4">
              <div className="mb-3 flex items-center justify-between">
                <div>
                  <div className="text-base font-bold">{plan.titleTR}</div>
                  <div className="text-xs text-zinc-400">{poolLength} · ~{plan.estimatedMinutes} dk</div>
                </div>
                <div className="font-mono text-2xl font-bold text-[#A6FF00]">{plan.totalMeters}m</div>
              </div>
              <div className="space-y-2 border-t border-white/10 pt-3">
                {plan.blocks.map((b) => (
                  <div key={b.id} className="rounded-xl bg-white/[0.03] px-3 py-2">
                    <div className="flex items-center justify-between text-xs">
                      <span className="font-bold uppercase text-[#A6FF00]">{b.phaseTR}</span>
                      <span className="font-mono font-bold text-white">
                        {b.repeats}×{b.distanceMeters}m · {SWIM_STROKE_LABELS[b.stroke]}
                      </span>
                    </div>
                    <div className="mt-0.5 text-[11px] text-zinc-400">
                      {b.cueTR} ({b.targetZoneTR}{b.restSeconds > 0 ? ` · ${b.restSeconds}sn dinlenme` : ''})
                    </div>
                  </div>
                ))}
              </div>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <button
                type="button"
                onClick={() => {
                  const text = [
                    `DemirFit Yüzme — ${plan.titleTR} (${poolLength})`,
                    ...plan.blocks.map((b) => `- ${b.phaseTR}: ${b.repeats}x${b.distanceMeters}m ${SWIM_STROKE_LABELS[b.stroke]} (${b.restSeconds}sn)`),
                  ].join('\n');
                  navigator.clipboard?.writeText(text).catch(() => {});
                  setCopiedPlan(true);
                  window.setTimeout(() => setCopiedPlan(false), 2000);
                }}
                className="flex items-center justify-center gap-1.5 rounded-xl bg-[#A6FF00] py-2.5 text-xs font-bold text-black"
              >
                {copiedPlan ? <CheckCircle2 className="h-4 w-4" /> : <Copy className="h-4 w-4" />}
                {copiedPlan ? 'Kopyalandı' : 'Planı Kopyala'}
              </button>
              <button
                type="button"
                onClick={() => {
                  setTab('live');
                  setRunning(true);
                }}
                className="flex items-center justify-center gap-1.5 rounded-xl border border-white/15 bg-white/5 py-2.5 text-xs font-semibold text-white"
              >
                <Timer className="h-4 w-4 text-[#A6FF00]" /> Kronometreyi Başlat
              </button>
            </div>
          </div>
        )}

        {tab === 'live' && (
          <div className="space-y-4">
            <div className="rounded-2xl border border-[#A6FF00]/30 bg-black/40 p-4">
              <div className="flex items-baseline justify-between">
                <span className="font-mono text-4xl font-bold">
                  {String(Math.floor(elapsedSec / 60)).padStart(2, '0')}:{String(elapsedSec % 60).padStart(2, '0')}
                </span>
                <div className="text-right">
                  <div className="font-mono text-2xl font-bold text-[#A6FF00]">{liveDist} m</div>
                  <div className="text-[11px] text-zinc-400">{liveLaps} tur · Dinlenme {restSec}sn</div>
                </div>
              </div>
              <div className="mt-3 grid grid-cols-3 gap-2">
                <button
                  type="button"
                  onClick={() => setRunning((r) => !r)}
                  className="rounded-xl bg-[#A6FF00] py-2.5 text-xs font-bold text-black"
                >
                  {running ? 'Duraklat' : 'Başlat'}
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setLiveLaps((l) => l + 1);
                    setIsResting(false);
                  }}
                  className="rounded-xl bg-white/10 py-2.5 text-xs font-bold text-[#A6FF00]"
                >
                  +1 Tur
                </button>
                <button
                  type="button"
                  onClick={() => setIsResting((r) => !r)}
                  className={`rounded-xl py-2.5 text-xs font-bold ${isResting ? 'bg-amber-500/25 text-amber-300' : 'bg-white/10 text-zinc-200'}`}
                >
                  {isResting ? 'Yüz' : 'Dinlen'}
                </button>
              </div>
              {liveDist > 0 && (
                <button
                  type="button"
                  onClick={() => {
                    const m = analyzeSwimSession({
                      distanceMeters: liveDist,
                      totalSeconds: Math.max(1, elapsedSec),
                      restSeconds: restSec,
                      poolLength,
                    });
                    const now = new Date();
                    onAddSwimLog({
                      id: `swim-${Date.now()}`,
                      date: now.toISOString(),
                      dateKey: now.toISOString().slice(0, 10),
                      poolLength,
                      stroke,
                      distanceMeters: liveDist,
                      durationSeconds: Math.max(1, elapsedSec),
                      restSeconds: restSec,
                      calories: Math.round(liveDist * 0.22),
                      swolfScore: m.swolfScore ?? undefined,
                      dpsMeters: m.dpsMeters ?? undefined,
                      pacePer100mSec: m.movingPacePer100mSec ?? undefined,
                      source: 'timer',
                    });
                    setRunning(false);
                    setIsResting(false);
                    setElapsedSec(0);
                    setRestSec(0);
                    setLiveLaps(0);
                    flash(`Canlı seans kaydedildi (${liveDist}m) ✓`);
                  }}
                  className="mt-2 w-full text-xs font-bold text-[#A6FF00] hover:underline"
                >
                  Canlı Seansı Kaydet ({liveDist}m)
                </button>
              )}
            </div>

            <div className="rounded-2xl border border-white/10 bg-black/40 p-4 space-y-3">
              <div className="text-[11px] font-bold uppercase text-zinc-400">Manuel Yüzme Kaydı</div>
              <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
                <select
                  value={stroke}
                  onChange={(e) => setStroke(e.target.value as SwimStroke)}
                  className="rounded-lg border border-white/10 bg-[#18181c] px-2 py-2 text-xs text-white"
                >
                  {(Object.keys(SWIM_STROKE_LABELS) as SwimStroke[]).map((s) => (
                    <option key={s} value={s}>{SWIM_STROKE_LABELS[s]}</option>
                  ))}
                </select>
                <input value={distInput} onChange={(e) => setDistInput(e.target.value)} placeholder="Mesafe (m)" className="rounded-lg border border-white/10 bg-[#18181c] px-2.5 py-2 text-xs text-white" />
                <input value={minInput} onChange={(e) => setMinInput(e.target.value)} placeholder="Süre (dk)" className="rounded-lg border border-white/10 bg-[#18181c] px-2.5 py-2 text-xs text-white" />
                <input value={strokesInput} onChange={(e) => setStrokesInput(e.target.value)} placeholder="Kulaç" className="rounded-lg border border-white/10 bg-[#18181c] px-2.5 py-2 text-xs text-white" />
              </div>
              <input value={restInput} onChange={(e) => setRestInput(e.target.value)} placeholder="Toplam dinlenme (sn)" className="w-full rounded-lg border border-white/10 bg-[#18181c] px-2.5 py-2 text-xs text-white" />

              <div className="grid grid-cols-4 gap-2 text-center">
                {[
                  { k: 'Tempo', v: formatSwimPace(previewMetrics.movingPacePer100mSec) },
                  { k: 'SWOLF', v: previewMetrics.swolfScore ? String(previewMetrics.swolfScore) : '—' },
                  { k: 'DPS', v: previewMetrics.dpsMeters ? `${previewMetrics.dpsMeters.toFixed(2)}m` : '—' },
                  { k: 'SPM', v: previewMetrics.spm ? String(previewMetrics.spm) : '—' },
                ].map((item) => (
                  <div key={item.k} className="rounded-xl bg-black/50 py-2">
                    <div className="text-[10px] text-zinc-400">{item.k}</div>
                    <div className="font-mono text-xs font-bold text-[#A6FF00]">{item.v}</div>
                  </div>
                ))}
              </div>

              <button
                type="button"
                onClick={() => {
                  const d = Number(distInput) || 0;
                  if (d <= 0) return;
                  const now = new Date();
                  onAddSwimLog({
                    id: `swim-${Date.now()}`,
                    date: now.toISOString(),
                    dateKey: now.toISOString().slice(0, 10),
                    poolLength,
                    stroke,
                    distanceMeters: d,
                    durationSeconds: Math.max(1, (Number(minInput) || 0) * 60),
                    restSeconds: Math.max(0, Number(restInput) || 0),
                    strokeCount: (Number(strokesInput) || 0) > 0 ? Number(strokesInput) : undefined,
                    calories: Math.round(d * 0.22),
                    swolfScore: previewMetrics.swolfScore ?? undefined,
                    dpsMeters: previewMetrics.dpsMeters ?? undefined,
                    pacePer100mSec: previewMetrics.movingPacePer100mSec ?? undefined,
                    source: 'manual',
                  });
                  flash(`${d}m ${SWIM_STROKE_LABELS[stroke]} kaydedildi ✓`);
                }}
                className="w-full rounded-xl bg-[#A6FF00] py-2.5 text-xs font-bold text-black"
              >
                Yüzmeyi Kaydet
              </button>
            </div>
          </div>
        )}

        {tab === 'css' && (
          <div className="space-y-3">
            <div className="rounded-2xl border border-white/10 bg-black/40 p-4 space-y-3">
              <div className="text-xs font-bold uppercase text-[#A6FF00]">CSS (Kritik Yüzme Hızı) Bölgeleri</div>
              <div className="grid grid-cols-2 gap-2">
                <label className="text-[11px] text-zinc-400">
                  400m Süre (sn)
                  <input type="number" value={css400} onChange={(e) => setCss400(Number(e.target.value) || 460)} className="mt-1 w-full rounded-lg border border-white/10 bg-[#18181c] px-2.5 py-2 text-xs text-white" />
                </label>
                <label className="text-[11px] text-zinc-400">
                  200m Süre (sn)
                  <input type="number" value={css200} onChange={(e) => setCss200(Number(e.target.value) || 215)} className="mt-1 w-full rounded-lg border border-white/10 bg-[#18181c] px-2.5 py-2 text-xs text-white" />
                </label>
              </div>
              <div className="flex items-center justify-between border-t border-white/10 pt-2">
                <span className="text-xs text-zinc-300">CSS Eşik Tempo</span>
                <span className="font-mono text-lg font-bold text-[#A6FF00]">{formatSwimPace(cssZones.cssPacePer100mSec)}</span>
              </div>
              <div className="grid grid-cols-2 gap-2 text-xs">
                <div className="rounded-xl bg-white/[0.04] p-2">B1 Toparlanma: <strong className="font-mono">{formatSwimPace(cssZones.z1RecoverySec)}</strong></div>
                <div className="rounded-xl bg-white/[0.04] p-2">B2 Aerobik: <strong className="font-mono">{formatSwimPace(cssZones.z2AerobicSec)}</strong></div>
                <div className="rounded-xl bg-white/[0.04] p-2">B3 CSS Eşik: <strong className="font-mono">{formatSwimPace(cssZones.z3ThresholdSec)}</strong></div>
                <div className="rounded-xl bg-white/[0.04] p-2">B4 Sprint: <strong className="font-mono">{formatSwimPace(cssZones.z4SprintSec)}</strong></div>
              </div>
              <button
                type="button"
                onClick={() => {
                  onUpdatePrefs({ poolLength, css400Sec: css400, css200Sec: css200 });
                  flash('CSS ve havuz tercihleri kaydedildi ✓');
                }}
                className="text-xs font-bold text-[#A6FF00] hover:underline"
              >
                Tercihleri Kaydet
              </button>
            </div>

            <div className="grid gap-2 sm:grid-cols-2">
              {SWIM_DRILLS.map((drill) => (
                <div key={drill.id} className="rounded-2xl border border-white/10 bg-black/30 p-3">
                  <div className="text-xs font-bold text-white">{drill.nameTR}</div>
                  <div className="text-[11px] font-semibold text-[#A6FF00]">{drill.focusTR}</div>
                  <div className="mt-1 text-[11px] text-zinc-300">İpucu: {drill.cueTR}</div>
                  <div className="mt-0.5 text-[10px] text-zinc-500">Kaçın: {drill.commonMistakeTR}</div>
                </div>
              ))}
            </div>
          </div>
        )}

        {tab === 'analytics' && (
          <div className="space-y-3">
            <div className="grid grid-cols-3 gap-2">
              <div className="rounded-2xl border border-white/10 bg-black/40 p-3 text-center">
                <div className="text-[10px] text-zinc-400">Bu Ay</div>
                <div className="font-mono text-lg font-bold text-[#A6FF00]">{(monthMeters / 1000).toFixed(2)} km</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-black/40 p-3 text-center">
                <div className="text-[10px] text-zinc-400">Ort. SWOLF</div>
                <div className="font-mono text-lg font-bold text-white">{avgSwolf ?? '—'}</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-black/40 p-3 text-center">
                <div className="text-[10px] text-zinc-400">Ort. DPS</div>
                <div className="font-mono text-lg font-bold text-white">{avgDps ? `${avgDps}m` : '—'}</div>
              </div>
            </div>

            {swimLogs.length === 0 ? (
              <div className="rounded-2xl border border-white/10 bg-black/30 p-6 text-center text-xs text-zinc-400">
                <TrendingUp className="mx-auto mb-2 h-6 w-6 text-zinc-600" />
                Henüz yüzme kaydı yok. Canlı &amp; Kayıt sekmesinden ilk seansını ekle.
              </div>
            ) : (
              <div className="space-y-2">
                {swimLogs.map((log) => (
                  <div key={log.id} className="flex items-center justify-between rounded-2xl border border-white/10 bg-black/35 px-3 py-2.5">
                    <div>
                      <div className="text-xs font-bold text-white">
                        {log.distanceMeters}m · {SWIM_STROKE_LABELS[log.stroke]} ({log.poolLength})
                      </div>
                      <div className="font-mono text-[10px] text-zinc-400">
                        {new Date(log.date).toLocaleDateString('tr-TR')} · {formatSwimPace(log.pacePer100mSec)}
                        {log.swolfScore ? ` · SWOLF ${log.swolfScore}` : ''}
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => onDeleteSwimLog(log.id)}
                      className="rounded-lg p-1.5 text-zinc-500 hover:bg-white/10 hover:text-rose-400"
                      aria-label="Sil"
                    >
                      <Trash2 className="h-3.5 w-3.5" />
                    </button>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
};
