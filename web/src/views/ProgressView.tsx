import React, { useMemo, useState } from 'react';
import { Calendar, ChevronDown, ChevronUp, Download, Flame, Trophy, Waves } from 'lucide-react';
import { EXERCISE_MAP, EXERCISES, MUSCLE_LABELS } from '@/data/catalog';
import { downloadTextFile, exportSessionsCSV } from '@/engines/exportIntegrations';
import { calculateMuscleRecovery } from '@/engines/recovery';
import {
  calculatePersonalRecords,
  calculateSessionTonnage,
  calculateWeeklyMuscleVolume,
  get1RMHistory,
} from '@/engines/volume';
import { MuscleMapSVG } from '@/components/MuscleMapSVG';
import type { AppState, MuscleId } from '@/types/models';

interface ProgressViewProps {
  state: AppState;
  onOpenExerciseDetail: (exerciseId: string) => void;
}

export const ProgressView: React.FC<ProgressViewProps> = ({
  state,
  onOpenExerciseDetail,
}) => {
  const [selectedMuscle, setSelectedMuscle] = useState<MuscleId | null>(null);
  const [mapMode, setMapMode] = useState<'heatmap' | 'recovery'>('recovery');
  const [chartExerciseId, setChartExerciseId] = useState<string>('barbell-bench-press');
  const [expandedSessionId, setExpandedSessionId] = useState<string | null>(null);

  const volumeMap = useMemo(() => calculateWeeklyMuscleVolume(state.sessions, 7), [state.sessions]);
  const recoveryMap = useMemo(
    () => calculateMuscleRecovery(state.sessions, state.customExercises),
    [state.sessions, state.customExercises],
  );
  const prs = useMemo(() => calculatePersonalRecords(state.sessions), [state.sessions]);
  const prList = useMemo(
    () => Object.values(prs).sort((a, b) => b.max1RM - a.max1RM),
    [prs],
  );

  const history = useMemo(
    () => get1RMHistory(state.sessions, chartExerciseId),
    [state.sessions, chartExerciseId],
  );

  const sortedSessions = useMemo(
    () => [...state.sessions].filter((s) => s.endedAt).sort((a, b) => (b.startedAt > a.startedAt ? 1 : -1)),
    [state.sessions],
  );

  const muscleExercises = selectedMuscle
    ? EXERCISES.filter((e) => e.primaryMuscles.includes(selectedMuscle))
    : [];

  // Build simple crisp SVG line chart points
  const renderLineChart = () => {
    if (history.length === 0) {
      return (
        <div className="flex h-44 items-center justify-center rounded-2xl border border-[#232736] bg-[#0e1017] text-xs text-slate-500">
          Bu hareket için henüz tamamlanmış çalışma seti yok.
        </div>
      );
    }
    const width = 460;
    const height = 160;
    const padX = 36;
    const padY = 22;
    const vals = history.map((h) => h.e1rm);
    const min = Math.min(...vals) * 0.94;
    const max = Math.max(...vals) * 1.05 || 100;
    const range = max - min || 10;

    const pts = history.map((h, i) => {
      const x = history.length === 1 ? width / 2 : padX + (i / (history.length - 1)) * (width - padX * 2);
      const y = height - padY - ((h.e1rm - min) / range) * (height - padY * 2);
      return { ...h, x, y };
    });

    const polyline = pts.map((p) => `${p.x},${p.y}`).join(' ');
    const areaPath = `M ${pts[0].x},${height - padY} L ${pts.map((p) => `${p.x},${p.y}`).join(' L ')} L ${pts[pts.length - 1].x},${height - padY} Z`;

    return (
      <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-3">
        <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-auto">
          <defs>
            <linearGradient id="e1rmArea" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#34d399" stopOpacity="0.3" />
              <stop offset="100%" stopColor="#34d399" stopOpacity="0" />
            </linearGradient>
          </defs>
          {[0.25, 0.5, 0.75].map((f) => (
            <line
              key={f}
              x1={padX}
              x2={width - padX}
              y1={padY + f * (height - padY * 2)}
              y2={padY + f * (height - padY * 2)}
              stroke="#1f2433"
              strokeWidth="1"
              strokeDasharray="3 3"
            />
          ))}
          {pts.length > 1 && <path d={areaPath} fill="url(#e1rmArea)" />}
          {pts.length > 1 && (
            <polyline fill="none" stroke="#34d399" strokeWidth="2.5" strokeLinejoin="round" points={polyline} />
          )}
          {pts.map((p) => (
            <g key={p.date}>
              <circle cx={p.x} cy={p.y} r="4.5" fill="#34d399" stroke="#090a0f" strokeWidth="2" />
              <text x={p.x} y={p.y - 10} textAnchor="middle" fill="#e2e8f0" fontSize="10" fontWeight="600">
                {p.e1rm}
              </text>
              <text x={p.x} y={height - 5} textAnchor="middle" fill="#64748b" fontSize="9">
                {p.date.slice(5)}
              </text>
            </g>
          ))}
        </svg>
      </div>
    );
  };

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-2xl font-bold text-white">İlerleme, PR & Kas Hacim Haritası</h1>
        <p className="text-xs text-slate-400">
          Son 7 günlük kas set dağılımı, tahmini 1RM gelişimi ve kişisel rekor duvarın.
        </p>
      </div>

      <div className="grid gap-4 lg:grid-cols-2">
        {/* Muscle Volume Heatmap / Recovery Map */}
        <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <h2 className="text-base font-bold text-white">
                {mapMode === 'recovery' ? 'Canlı Kas Toparlanma (%)' : 'Haftalık Kas Hacim Haritası'}
              </h2>
              <p className="text-[11px] text-slate-400">
                {mapMode === 'recovery'
                  ? 'Son antrenman saati ve RPE değerine göre hazırlık durumu'
                  : 'Ana kas +1.0 set · Yardımcı kas +0.5 set (tıkla ve incele)'}
              </p>
            </div>
            <div className="flex rounded-xl border border-[#232736] bg-[#0e1017] p-0.5 text-[10px] font-semibold">
              <button
                type="button"
                onClick={() => setMapMode('recovery')}
                className={`rounded-lg px-2.5 py-1 transition ${mapMode === 'recovery' ? 'bg-emerald-400 text-[#090a0f]' : 'text-slate-400'}`}
              >
                Toparlanma
              </button>
              <button
                type="button"
                onClick={() => setMapMode('heatmap')}
                className={`rounded-lg px-2.5 py-1 transition ${mapMode === 'heatmap' ? 'bg-emerald-400 text-[#090a0f]' : 'text-slate-400'}`}
              >
                Hacim
              </button>
            </div>
          </div>

          <MuscleMapSVG
            mode={mapMode}
            volumeMap={volumeMap}
            recoveryMap={recoveryMap}
            selectedMuscle={selectedMuscle}
            onSelectMuscle={(m) => setSelectedMuscle((prev) => (prev === m ? null : m))}
          />

          {selectedMuscle && (
            <div className="rounded-2xl border border-emerald-500/30 bg-[#0e1017] p-3 space-y-2">
              <div className="flex items-center justify-between text-xs">
                <span className="font-bold text-white">{MUSCLE_LABELS[selectedMuscle]}</span>
                {mapMode === 'recovery' ? (
                  <span className="font-mono text-emerald-400">
                    %{recoveryMap[selectedMuscle].readinessPercent} · {recoveryMap[selectedMuscle].status}
                    {recoveryMap[selectedMuscle].hoursSinceTrained !== null
                      ? ` (${recoveryMap[selectedMuscle].hoursSinceTrained} sa önce)`
                      : ''}
                  </span>
                ) : (
                  <span className="font-mono text-emerald-400">
                    {volumeMap[selectedMuscle].sets} set · {volumeMap[selectedMuscle].status}
                  </span>
                )}
              </div>
              <div className="flex flex-wrap gap-1.5">
                {muscleExercises.map((ex) => (
                  <button
                    key={ex.id}
                    type="button"
                    onClick={() => onOpenExerciseDetail(ex.id)}
                    className="rounded-lg border border-[#2a3042] bg-[#151822] px-2.5 py-1 text-[11px] text-slate-200 hover:border-emerald-400/50"
                  >
                    {ex.name.split('(')[0].trim()}
                  </button>
                ))}
              </div>
            </div>
          )}
        </div>

        {/* 1RM Chart + PR Wall */}
        <div className="space-y-4">
          <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <h2 className="text-base font-bold text-white">Tahmini 1RM Gelişimi</h2>
              <select
                value={chartExerciseId}
                onChange={(e) => setChartExerciseId(e.target.value)}
                className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-1.5 text-xs text-slate-200 focus:border-emerald-400 focus:outline-none"
              >
                {EXERCISES.filter((e) => prList.some((p) => p.exerciseId === e.id)).map((ex) => (
                  <option key={ex.id} value={ex.id}>
                    {ex.name.split('(')[0].trim()}
                  </option>
                ))}
              </select>
            </div>
            {renderLineChart()}
          </div>

          {/* PR Wall */}
          <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5">
            <h2 className="mb-3 flex items-center gap-2 text-base font-bold text-white">
              <Trophy className="h-4 w-4 text-amber-400" />
              Kişisel Rekorlar (PR)
            </h2>
            <div className="grid max-h-[220px] gap-2 overflow-y-auto pr-1 sm:grid-cols-2">
              {prList.slice(0, 8).map((pr) => {
                const ex = EXERCISE_MAP[pr.exerciseId];
                if (!ex) return null;
                return (
                  <button
                    key={pr.exerciseId}
                    type="button"
                    onClick={() => setChartExerciseId(pr.exerciseId)}
                    className="rounded-xl border border-[#232736] bg-[#0e1017] p-3 text-left hover:border-amber-400/50 transition"
                  >
                    <div className="truncate text-xs font-semibold text-white">
                      {ex.name.split('(')[0].trim()}
                    </div>
                    <div className="mt-1 flex items-baseline justify-between font-mono text-xs">
                      <span className="font-bold text-emerald-400">{pr.max1RM} kg 1RM</span>
                      <span className="text-[10px] text-slate-400">
                        {pr.maxWeight}×{pr.maxWeightReps}
                      </span>
                    </div>
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      </div>

      {/* Berlika Pool & Recovery Logs */}
      {state.cardioRecoveryLogs.length > 0 && (() => {
        const totalMeters = state.cardioRecoveryLogs
          .filter((l) => l.type === 'swim_25m')
          .reduce((s, l) => s + (l.meters ?? 0), 0);
        const saunaCount = state.cardioRecoveryLogs.filter((l) => l.type === 'sauna_hamam').length;
        return (
          <div className="rounded-3xl border border-sky-500/30 bg-[#12141c] p-5 space-y-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <h2 className="flex items-center gap-2 text-base font-bold text-white">
                <Waves className="h-4 w-4 text-sky-400" />
                Havuz & Toparlanma Kayıtları
              </h2>
              <div className="flex items-center gap-2 text-[11px] font-mono">
                <span className="rounded-lg bg-cyan-500/15 px-2 py-0.5 text-cyan-300">Toplam {totalMeters} m</span>
                <span className="rounded-lg bg-orange-500/15 px-2 py-0.5 text-orange-300">{saunaCount} sauna seansı</span>
              </div>
            </div>
            <div className="grid gap-2 sm:grid-cols-2">
              {state.cardioRecoveryLogs.slice(0, 8).map((log) => (
                <div key={log.id} className="flex items-center justify-between rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-xs">
                  <div>
                    <div className="font-semibold text-white">{log.title}</div>
                    <div className="text-[10px] text-slate-400">{log.date} · {log.durationMinutes} dk</div>
                  </div>
                  <div className="font-mono text-[11px] text-cyan-300">
                    {log.type === 'swim_25m' ? `${log.laps ?? 0} tur (${log.meters ?? 0}m)` : `${log.calories ?? 0} kcal`}
                  </div>
                </div>
              ))}
            </div>
          </div>
        );
      })()}

      {/* Workout History */}
      <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="flex items-center gap-2 text-base font-bold text-white">
            <Calendar className="h-4 w-4 text-emerald-400" />
            Antrenman Geçmişi ({sortedSessions.length})
          </h2>
          {sortedSessions.length > 0 && (
            <button
              type="button"
              onClick={() =>
                downloadTextFile(
                  `demirfit-gecmis-${new Date().toISOString().slice(0, 10)}.csv`,
                  exportSessionsCSV(state.sessions),
                  'text/csv;charset=utf-8',
                )
              }
              className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-3 py-1.5 text-[11px] font-semibold text-slate-200 hover:border-emerald-400/50"
            >
              <Download className="h-3.5 w-3.5 text-emerald-400" /> CSV İndir
            </button>
          )}
        </div>

        {sortedSessions.length === 0 ? (
          <p className="text-xs text-slate-500">Henüz kayıtlı antrenman yok.</p>
        ) : (
          <div className="space-y-2">
            {sortedSessions.map((s) => {
              const expanded = expandedSessionId === s.id;
              const tonnage = calculateSessionTonnage(s);
              return (
                <div key={s.id} className="rounded-2xl border border-[#232736] bg-[#0e1017] overflow-hidden">
                  <button
                    type="button"
                    onClick={() => setExpandedSessionId(expanded ? null : s.id)}
                    className="flex w-full items-center justify-between gap-2 px-4 py-3 text-left"
                  >
                    <div>
                      <div className="text-sm font-semibold text-white">{s.name}</div>
                      <div className="mt-0.5 flex flex-wrap items-center gap-2 text-[11px] text-slate-400">
                        <span>{new Date(s.startedAt).toLocaleDateString('tr-TR', { day: 'numeric', month: 'long' })}</span>
                        <span>· {Math.round(s.durationSeconds / 60)} dk</span>
                        <span>· {tonnage.toLocaleString('tr-TR')} kg</span>
                        <span className="flex items-center gap-0.5 text-orange-300">
                          <Flame className="h-3 w-3" /> {s.estimatedCalories} kcal
                        </span>
                      </div>
                    </div>
                    {expanded ? <ChevronUp className="h-4 w-4 text-slate-400" /> : <ChevronDown className="h-4 w-4 text-slate-400" />}
                  </button>

                  {expanded && (
                    <div className="border-t border-[#232736] px-4 py-3 space-y-2">
                      {s.exercises.map((exLog) => {
                        const ex = EXERCISE_MAP[exLog.exerciseId];
                        if (!ex) return null;
                        return (
                          <div key={exLog.id} className="flex flex-wrap items-center justify-between gap-2 text-xs">
                            <span className="font-medium text-slate-200">{ex.name.split('(')[0].trim()}</span>
                            <div className="flex flex-wrap gap-1.5 font-mono text-[10px] text-slate-400">
                              {exLog.sets.filter((st) => st.completed).map((st) => (
                                <span key={st.id} className="rounded bg-[#181b26] px-1.5 py-0.5">
                                  {st.weight}×{st.reps}{st.rpe ? ` @${st.rpe}` : ''}
                                </span>
                              ))}
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
};
