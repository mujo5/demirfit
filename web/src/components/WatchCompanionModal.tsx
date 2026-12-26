import React, { useEffect, useState } from 'react';
import {
  ArrowLeftRight,
  Check,
  Droplets,
  Flame,
  Hand,
  Heart,
  Minus,
  Moon,
  Plus,
  Timer,
  Watch,
  Waves,
  X,
  Zap,
} from 'lucide-react';
import { EQUIPMENT_MAP, EXERCISE_MAP } from '@/data/catalog';
import { findAlternatives } from '@/engines/equipment';
import type { WorkoutSession } from '@/types/models';

type WatchSimMode = 'strength' | 'swim' | 'sauna';

interface WatchCompanionProps {
  activeWorkout: WorkoutSession | null;
  availableEquipmentIds?: string[];
  restRemaining: number;
  restFinishedPulse: boolean;
  onCompleteCurrentSet: () => void;
  onAdjustCurrentSet: (deltaWeight: number, deltaReps: number) => void;
  onSkipRest: () => void;
  onSwapCurrentExercise?: (newExerciseId: string) => void;
  onClose?: () => void;
  inline?: boolean;
}

function getKarvonenZone(hr: number, age = 29, rest = 60): { zone: number; label: string; color: string } {
  const maxHr = Math.max(140, 220 - age);
  const pct = Math.max(0, (hr - rest) / Math.max(1, maxHr - rest));
  if (pct < 0.6) return { zone: 1, label: 'Bölge 1', color: 'bg-sky-400' };
  if (pct < 0.7) return { zone: 2, label: 'Bölge 2', color: 'bg-emerald-400' };
  if (pct < 0.8) return { zone: 3, label: 'Bölge 3', color: 'bg-amber-400' };
  if (pct < 0.9) return { zone: 4, label: 'Bölge 4', color: 'bg-orange-500' };
  return { zone: 5, label: 'Bölge 5', color: 'bg-rose-500' };
}

function fmtSec(sec: number): string {
  const m = Math.floor(sec / 60);
  const s = sec % 60;
  return `${m}:${String(s).padStart(2, '0')}`;
}

export const WatchCompanionModal: React.FC<WatchCompanionProps> = ({
  activeWorkout,
  availableEquipmentIds = [],
  restRemaining,
  restFinishedPulse,
  onCompleteCurrentSet,
  onAdjustCurrentSet,
  onSkipRest,
  onSwapCurrentExercise,
  onClose,
  inline = false,
}) => {
  const [mode, setMode] = useState<WatchSimMode>('strength');
  const [heartRate, setHeartRate] = useState(122);
  const [peakHr, setPeakHr] = useState(148);
  const [crownMode, setCrownMode] = useState<'weight' | 'reps'>('weight');
  const [aod, setAod] = useState(false);
  const [autoRep, setAutoRep] = useState(true);
  const [repCount, setRepCount] = useState(0);
  const [swapMenuOpen, setSwapMenuOpen] = useState(false);
  const [modeSeconds, setModeSeconds] = useState(0);
  const [waterLock, setWaterLock] = useState(false);

  const isResting = restRemaining > 0;

  // Heart rate simulation aligned with mode
  useEffect(() => {
    const id = window.setInterval(() => {
      setHeartRate((prev) => {
        const target =
          mode === 'sauna'
            ? 142
            : mode === 'swim'
            ? 136
            : !activeWorkout
            ? 70
            : isResting
            ? 116
            : 150;
        const drift = (target - prev) * 0.25 + (Math.random() * 6 - 3);
        const next = Math.round(Math.max(64, Math.min(176, prev + drift)));
        if (!isResting && next > peakHr) setPeakHr(next);
        return next;
      });
    }, 1500);
    return () => clearInterval(id);
  }, [activeWorkout, isResting, mode, peakHr]);

  // Mode timer (for swim / sauna)
  useEffect(() => {
    if (mode === 'strength') return;
    const id = window.setInterval(() => setModeSeconds((s) => s + 1), 1000);
    return () => clearInterval(id);
  }, [mode]);

  // CoreMotion simulated Auto-Rep counter
  useEffect(() => {
    if (!autoRep || mode !== 'strength' || !activeWorkout || isResting) return;
    const id = window.setInterval(() => setRepCount((r) => (r >= 12 ? 1 : r + 1)), 2800);
    return () => clearInterval(id);
  }, [autoRep, mode, activeWorkout, isResting]);

  // Find first incomplete set
  let currentExLog = null as WorkoutSession['exercises'][number] | null;
  let currentSet = null as WorkoutSession['exercises'][number]['sets'][number] | null;
  let currentSetIndex = 0;

  if (activeWorkout) {
    for (const ex of activeWorkout.exercises) {
      const idx = ex.sets.findIndex((s) => !s.completed);
      if (idx !== -1) {
        currentExLog = ex;
        currentSet = ex.sets[idx];
        currentSetIndex = idx;
        break;
      }
    }
  }

  const exercise = currentExLog ? EXERCISE_MAP[currentExLog.exerciseId] : null;
  const equipment = exercise ? EQUIPMENT_MAP[exercise.equipmentId] : null;
  const zoneInfo = getKarvonenZone(heartRate);
  const hrrDrop = Math.max(0, peakHr - heartRate);
  const strainScore = activeWorkout
    ? Math.min(100, Math.round((activeWorkout.durationSeconds / 60) * 0.9 + (zoneInfo.zone * 4)))
    : 0;

  const alternatives =
    exercise && availableEquipmentIds.length > 0
      ? findAlternatives(exercise, availableEquipmentIds, [], 3)
      : [];

  const totalWorkingCompleted = activeWorkout
    ? activeWorkout.exercises.reduce(
        (sum, ex) => sum + ex.sets.filter((s) => s.completed && s.type !== 'W').length,
        0,
      )
    : 0;
  const kcal = activeWorkout
    ? Math.max(12, Math.round(activeWorkout.durationSeconds * 0.11 + totalWorkingCompleted * 8))
    : Math.round(modeSeconds * 0.12);

  const handleActionButton = () => {
    if (mode !== 'strength') {
      setMode('strength');
      return;
    }
    if (isResting) {
      onSkipRest();
    } else if (activeWorkout && currentSet) {
      setRepCount(0);
      onCompleteCurrentSet();
    }
  };

  const saunaCritical = mode === 'sauna' && (heartRate >= 155 || modeSeconds >= 15 * 60);
  const restReady = isResting && zoneInfo.zone <= 2 && hrrDrop >= 22;

  const content = (
    <div className="flex flex-col items-center">
      {!inline && (
        <div className="mb-2.5 flex w-full items-center justify-between">
          <div className="flex items-center gap-2 text-sm font-semibold text-slate-200">
            <Watch className="h-4 w-4 text-emerald-400" />
            Watch Ultra Simülatör
          </div>
          {onClose && (
            <button
              type="button"
              onClick={onClose}
              className="rounded-lg border border-[#232736] bg-[#181b26] p-1.5 text-slate-400 hover:text-white"
            >
              <X className="h-4 w-4" />
            </button>
          )}
        </div>
      )}

      {/* Mode Switcher */}
      <div className="mb-2.5 grid w-full grid-cols-3 gap-1 rounded-xl border border-[#232736] bg-[#0e1017] p-1 text-[10px] font-semibold">
        <button
          type="button"
          onClick={() => {
            setMode('strength');
            setWaterLock(false);
          }}
          className={`rounded-lg py-1 transition ${mode === 'strength' ? 'bg-emerald-400 text-[#090a0f]' : 'text-slate-400'}`}
        >
          Kuvvet
        </button>
        <button
          type="button"
          onClick={() => {
            setMode('swim');
            setModeSeconds(0);
            setWaterLock(true);
          }}
          className={`rounded-lg py-1 transition ${mode === 'swim' ? 'bg-cyan-400 text-[#090a0f]' : 'text-slate-400'}`}
        >
          Havuz 25m
        </button>
        <button
          type="button"
          onClick={() => {
            setMode('sauna');
            setModeSeconds(0);
            setWaterLock(false);
          }}
          className={`rounded-lg py-1 transition ${mode === 'sauna' ? 'bg-orange-400 text-[#090a0f]' : 'text-slate-400'}`}
        >
          Sauna 12d
        </button>
      </div>

      {/* Watch Ultra chassis */}
      <div className="relative flex items-center">
        {/* Ultra Action Button (Left orange) */}
        <button
          type="button"
          onClick={handleActionButton}
          title="Watch Ultra Action Button — Seti Tamamla / Atla"
          className="h-10 w-2 -mr-1 rounded-l-md bg-orange-500 shadow-lg shadow-orange-500/40 hover:bg-orange-400 transition"
        />

        <div
          className={`relative w-[238px] rounded-[46px] border-[6px] border-[#394156] bg-black p-3 shadow-2xl shadow-black/80 ${
            restFinishedPulse || saunaCritical ? 'animate-haptic border-orange-400' : ''
          }`}
        >
          {/* Screen */}
          <div className={`flex min-h-[282px] flex-col justify-between rounded-[34px] p-3 text-white transition ${aod ? 'bg-black opacity-65' : 'bg-[#050608]'}`}>
            {/* Top bar */}
            <div className="flex items-center justify-between text-[10px] font-semibold">
              <span className="flex items-center gap-1 text-emerald-400">
                <span className="h-1.5 w-1.5 rounded-full bg-emerald-400 animate-pulse" />
                {mode === 'strength'
                  ? activeWorkout
                    ? fmtSec(activeWorkout.durationSeconds)
                    : 'Hazır'
                  : fmtSec(modeSeconds)}
              </span>
              <div className="flex items-center gap-1.5 text-slate-400">
                {waterLock && <Droplets className="h-3 w-3 text-cyan-400" />}
                <span>{new Date().toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit' })}</span>
              </div>
            </div>

            {aod ? (
              <div className="my-auto flex flex-col items-center gap-1 py-10 text-center">
                <span className="text-[11px] font-bold text-slate-400">
                  {mode === 'strength' ? (exercise?.name.split('(')[0] ?? 'DemirFit') : mode === 'swim' ? 'Havuz 25m' : 'Sauna'}
                </span>
                <span className="font-mono text-4xl font-bold text-rose-400/80">{heartRate}</span>
                <span className="text-[10px] text-slate-500">Always-On Display · Düşük Güç</span>
              </div>
            ) : mode === 'swim' ? (
              <div className="my-auto flex flex-col items-center gap-2 py-4 text-center">
                <Waves className="h-8 w-8 text-cyan-400" />
                <div className="text-xs font-bold text-cyan-300">Berlika Havuz · 25m</div>
                <div className="font-mono text-3xl font-bold">{Math.floor(modeSeconds / 26)} <span className="text-xs text-slate-400">tur</span></div>
                <div className="rounded-full bg-cyan-500/15 border border-cyan-500/30 px-2.5 py-0.5 text-[10px] text-cyan-200">
                  💧 Su Kilidi Aktif ({Math.floor(modeSeconds / 26) * 25} m)
                </div>
              </div>
            ) : mode === 'sauna' ? (
              <div className="my-auto flex flex-col items-center gap-2 py-3 text-center">
                <Flame className={`h-8 w-8 ${saunaCritical ? 'text-rose-500 animate-bounce' : 'text-orange-400'}`} />
                <div className="text-xs font-bold text-orange-300">Sauna / Hamam Koruma</div>
                <div className="font-mono text-3xl font-bold">{fmtSec(modeSeconds)} <span className="text-[10px] text-slate-400">/ 12:00</span></div>
                <div className={`rounded-xl px-2.5 py-1 text-[10px] font-semibold ${
                  saunaCritical ? 'bg-rose-500/20 text-rose-300 border border-rose-500/40' : 'bg-emerald-500/15 text-emerald-300'
                }`}>
                  {saunaCritical ? '⚠ Nabız/süre yüksek! Çıkıp serinle.' : 'Güvenli aralık · Derin nefes al'}
                </div>
              </div>
            ) : restFinishedPulse ? (
              <div className="my-auto flex flex-col items-center gap-2 text-center py-6">
                <Timer className="h-8 w-8 text-orange-400" />
                <p className="text-sm font-bold text-orange-300">Dinlenme Bitti!</p>
                <p className="text-[10px] text-slate-400">Bilek titreşimi gönderildi</p>
              </div>
            ) : !activeWorkout ? (
              <div className="my-auto flex flex-col items-center gap-2 py-6 text-center">
                <Watch className="h-9 w-9 text-emerald-400/80" />
                <p className="text-sm font-semibold">DemirFit Watch Ultra</p>
                <p className="text-[10px] text-slate-400">
                  Telefondan antrenman başlatınca CoreMotion tekrar, HRR ve alet ayarı buraya akar.
                </p>
              </div>
            ) : isResting ? (
              <div className="my-auto flex flex-col items-center gap-1.5 py-2 text-center">
                <span className="text-[10px] font-semibold uppercase tracking-widest text-orange-400">
                  Akıllı Dinlenme
                </span>
                <div className="font-mono text-4xl font-bold">{fmtSec(restRemaining)}</div>
                <div className={`rounded-full px-2 py-0.5 text-[9px] font-semibold ${
                  restReady ? 'bg-emerald-500/20 text-emerald-300' : 'bg-white/5 text-slate-300'
                }`}>
                  {restReady ? `Toparlandın (-${hrrDrop} BPM)` : `HRR Düşüş: -${hrrDrop} BPM`}
                </div>
                <button
                  type="button"
                  onClick={onSkipRest}
                  className="mt-1.5 w-full rounded-full bg-orange-500/20 py-1.5 text-xs font-semibold text-orange-300 border border-orange-500/40"
                >
                  Double Tap / Atla →
                </button>
              </div>
            ) : swapMenuOpen ? (
              <div className="flex flex-1 flex-col justify-between py-1">
                <div className="flex items-center justify-between text-[10px] font-bold text-orange-300">
                  <span>Alet Dolu? Değiştir</span>
                  <button type="button" onClick={() => setSwapMenuOpen(false)}>✕</button>
                </div>
                <div className="space-y-1 my-1">
                  {alternatives.map((a) => (
                    <button
                      key={a.exercise.id}
                      type="button"
                      onClick={() => {
                        onSwapCurrentExercise?.(a.exercise.id);
                        setSwapMenuOpen(false);
                      }}
                      className="w-full rounded-lg bg-[#141722] border border-[#262b3d] px-2 py-1.5 text-left text-[10px] text-white hover:border-emerald-400"
                    >
                      {a.exercise.name.split('(')[0].trim()}
                    </button>
                  ))}
                </div>
              </div>
            ) : (
              <div className="flex flex-1 flex-col justify-between py-1">
                <div>
                  <div className="flex items-center justify-between gap-1">
                    <p className="line-clamp-1 text-xs font-bold text-white">
                      {exercise ? exercise.name.split('(')[0].trim() : 'Bitti!'}
                    </p>
                    {alternatives.length > 0 && onSwapCurrentExercise && (
                      <button
                        type="button"
                        onClick={() => setSwapMenuOpen(true)}
                        className="rounded bg-orange-500/20 p-1 text-orange-300"
                        title="Alet Dolu?"
                      >
                        <ArrowLeftRight className="h-3 w-3" />
                      </button>
                    )}
                  </div>
                  {equipment && (
                    <p className="line-clamp-1 text-[9px] text-emerald-300/90 mt-0.5">
                      ⚙ {equipment.setupSummary}
                    </p>
                  )}
                </div>

                {currentSet && (
                  <div className="my-1.5 rounded-2xl bg-[#11131a] p-2 border border-[#232736]">
                    <div className="flex items-center justify-between text-[9px] text-slate-400 mb-1">
                      <span>Set {currentSetIndex + 1}</span>
                      <span className="text-cyan-300 font-semibold">
                        {autoRep ? `AI Tekrar: ${repCount} (2.8↓/1.1↑)` : 'Manuel'}
                      </span>
                    </div>
                    <div className="flex items-center justify-between gap-1">
                      <button
                        type="button"
                        onClick={() => setCrownMode('weight')}
                        className={`flex-1 rounded-xl py-1 text-center ${
                          crownMode === 'weight' ? 'bg-emerald-500/20 text-emerald-300 ring-1 ring-emerald-500/50' : ''
                        }`}
                      >
                        <div className="font-mono text-sm font-bold">{currentSet.weight}</div>
                        <div className="text-[8px] uppercase text-slate-400">kg</div>
                      </button>
                      <span className="text-slate-600 text-xs">×</span>
                      <button
                        type="button"
                        onClick={() => setCrownMode('reps')}
                        className={`flex-1 rounded-xl py-1 text-center ${
                          crownMode === 'reps' ? 'bg-emerald-500/20 text-emerald-300 ring-1 ring-emerald-500/50' : ''
                        }`}
                      >
                        <div className="font-mono text-sm font-bold">{currentSet.reps}</div>
                        <div className="text-[8px] uppercase text-slate-400">tekrar</div>
                      </button>
                    </div>
                    <div className="mt-1 flex gap-1">
                      <button type="button" onClick={() => (crownMode === 'weight' ? onAdjustCurrentSet(-2.5, 0) : onAdjustCurrentSet(0, -1))} className="flex h-6 flex-1 items-center justify-center rounded-full bg-[#1e2230]">
                        <Minus className="h-3 w-3" />
                      </button>
                      <button type="button" onClick={() => (crownMode === 'weight' ? onAdjustCurrentSet(2.5, 0) : onAdjustCurrentSet(0, 1))} className="flex h-6 flex-1 items-center justify-center rounded-full bg-[#1e2230]">
                        <Plus className="h-3 w-3" />
                      </button>
                    </div>
                  </div>
                )}

                {currentSet && (
                  <button
                    type="button"
                    onClick={() => {
                      setRepCount(0);
                      onCompleteCurrentSet();
                    }}
                    className="flex w-full items-center justify-center gap-1 rounded-full bg-emerald-400 py-2 text-xs font-bold text-[#090a0f]"
                  >
                    <Check className="h-3.5 w-3.5 stroke-[3]" />
                    Seti Tamamla
                  </button>
                )}
              </div>
            )}

            {/* Bottom Karvonen / TRIMP bar */}
            <div className="mt-1.5 pt-1.5 border-t border-white/10">
              <div className="flex items-center justify-between text-[10px]">
                <span className="flex items-center gap-1 font-mono font-bold text-rose-400">
                  <Heart className="h-3 w-3 fill-rose-500 text-rose-500" />
                  {heartRate}
                </span>
                <span className="flex items-center gap-0.5 font-mono text-emerald-300">
                  <Zap className="h-3 w-3" />
                  Yük {strainScore}
                </span>
                <span className="flex items-center gap-0.5 font-mono text-orange-300">
                  <Flame className="h-3 w-3" />
                  {kcal}
                </span>
              </div>
              <div className="mt-1 grid grid-cols-5 gap-0.5">
                {[1, 2, 3, 4, 5].map((z) => (
                  <div key={z} className={`h-1 rounded-full ${z <= zoneInfo.zone ? zoneInfo.color : 'bg-white/10'}`} />
                ))}
              </div>
            </div>
          </div>
        </div>

        {/* Digital Crown + Side Button */}
        <div className="flex flex-col gap-5 -ml-1">
          <div className="flex flex-col gap-0.5">
            <button type="button" title="Digital Crown (+)" onClick={() => (crownMode === 'weight' ? onAdjustCurrentSet(2.5, 0) : onAdjustCurrentSet(0, 1))} className="h-6 w-2.5 rounded-r-md bg-gradient-to-b from-slate-400 to-slate-600 hover:from-emerald-300 hover:to-emerald-500 transition" />
            <button type="button" title="Digital Crown (-)" onClick={() => (crownMode === 'weight' ? onAdjustCurrentSet(-2.5, 0) : onAdjustCurrentSet(0, -1))} className="h-6 w-2.5 rounded-r-md bg-gradient-to-b from-slate-500 to-slate-700 hover:from-emerald-400 hover:to-emerald-600 transition" />
          </div>
          <div className="h-12 w-1.5 rounded-r-md bg-[#3c4357]" />
        </div>
      </div>

      {/* Hardware Feature Controls */}
      <div className="mt-3 flex flex-wrap justify-center gap-1.5 text-[10px]">
        <button type="button" onClick={handleActionButton} className="flex items-center gap-1 rounded-lg border border-orange-500/40 bg-orange-500/15 px-2.5 py-1 font-semibold text-orange-200">
          <Hand className="h-3 w-3" /> Double Tap
        </button>
        <button type="button" onClick={() => setAutoRep((v) => !v)} className={`rounded-lg border px-2.5 py-1 font-semibold ${autoRep ? 'border-cyan-500/40 bg-cyan-500/15 text-cyan-200' : 'border-[#232736] text-slate-400'}`}>
          CoreMotion {autoRep ? 'Açık' : 'Kapalı'}
        </button>
        <button type="button" onClick={() => setAod((v) => !v)} className={`flex items-center gap-1 rounded-lg border px-2.5 py-1 font-semibold ${aod ? 'border-slate-500 bg-slate-800 text-white' : 'border-[#232736] text-slate-400'}`}>
          <Moon className="h-3 w-3" /> AOD
        </button>
      </div>
    </div>
  );

  if (inline) return content;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 backdrop-blur-sm p-4">
      <div className="w-full max-w-xs rounded-3xl border border-[#232736] bg-[#12141c] p-5 shadow-2xl">
        {content}
      </div>
    </div>
  );
};
