import React, { useEffect, useState } from 'react';
import { Check, Flame, Heart, Minus, Plus, Timer, Watch, X } from 'lucide-react';
import { EQUIPMENT_MAP, EXERCISE_MAP } from '@/data/catalog';
import type { WorkoutSession } from '@/types/models';

interface WatchCompanionProps {
  activeWorkout: WorkoutSession | null;
  restRemaining: number;
  restFinishedPulse: boolean;
  onCompleteCurrentSet: () => void;
  onAdjustCurrentSet: (deltaWeight: number, deltaReps: number) => void;
  onSkipRest: () => void;
  onClose?: () => void;
  inline?: boolean;
}

function getHrZone(hr: number): { zone: number; label: string; color: string } {
  if (hr < 110) return { zone: 1, label: 'Bölge 1', color: 'bg-sky-400' };
  if (hr < 128) return { zone: 2, label: 'Bölge 2', color: 'bg-emerald-400' };
  if (hr < 146) return { zone: 3, label: 'Bölge 3', color: 'bg-amber-400' };
  if (hr < 164) return { zone: 4, label: 'Bölge 4', color: 'bg-orange-500' };
  return { zone: 5, label: 'Bölge 5', color: 'bg-rose-500' };
}

function fmtSec(sec: number): string {
  const m = Math.floor(sec / 60);
  const s = sec % 60;
  return `${m}:${String(s).padStart(2, '0')}`;
}

export const WatchCompanionModal: React.FC<WatchCompanionProps> = ({
  activeWorkout,
  restRemaining,
  restFinishedPulse,
  onCompleteCurrentSet,
  onAdjustCurrentSet,
  onSkipRest,
  onClose,
  inline = false,
}) => {
  const [heartRate, setHeartRate] = useState(118);
  const [crownMode, setCrownMode] = useState<'weight' | 'reps'>('weight');

  const isResting = restRemaining > 0;

  useEffect(() => {
    const id = window.setInterval(() => {
      setHeartRate((prev) => {
        if (!activeWorkout) return 68 + Math.floor(Math.random() * 6);
        const target = isResting ? 114 : 148;
        const drift = (target - prev) * 0.25 + (Math.random() * 6 - 3);
        return Math.round(Math.max(64, Math.min(176, prev + drift)));
      });
    }, 1500);
    return () => clearInterval(id);
  }, [activeWorkout, isResting]);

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
  const zoneInfo = getHrZone(heartRate);

  const totalWorkingCompleted = activeWorkout
    ? activeWorkout.exercises.reduce(
        (sum, ex) => sum + ex.sets.filter((s) => s.completed && s.type !== 'W').length,
        0,
      )
    : 0;
  const kcal = activeWorkout
    ? Math.max(12, Math.round(activeWorkout.durationSeconds * 0.11 + totalWorkingCompleted * 8))
    : 0;

  const content = (
    <div className="flex flex-col items-center">
      {!inline && (
        <div className="mb-3 flex w-full items-center justify-between">
          <div className="flex items-center gap-2 text-sm font-semibold text-slate-200">
            <Watch className="h-4 w-4 text-emerald-400" />
            Apple Watch Canlı Eşlikçi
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

      {/* Watch chassis */}
      <div className="relative flex items-center">
        <div
          className={`relative w-[228px] rounded-[46px] border-[6px] border-[#2e3445] bg-black p-3 shadow-2xl shadow-black/80 ${
            restFinishedPulse ? 'animate-haptic border-orange-400' : ''
          }`}
        >
          {/* Screen */}
          <div className="flex min-h-[268px] flex-col justify-between rounded-[34px] bg-[#050608] p-3 text-white">
            {/* Top status row */}
            <div className="flex items-center justify-between text-[11px] font-semibold">
              <span className="flex items-center gap-1 text-emerald-400">
                <span className="h-1.5 w-1.5 rounded-full bg-emerald-400 animate-pulse" />
                {activeWorkout ? fmtSec(activeWorkout.durationSeconds) : 'Hazır'}
              </span>
              <span className="text-slate-400">
                {new Date().toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit' })}
              </span>
            </div>

            {restFinishedPulse ? (
              <div className="my-auto flex flex-col items-center gap-2 text-center py-6">
                <div className="flex h-12 w-12 items-center justify-center rounded-full bg-orange-500/20 text-orange-400">
                  <Timer className="h-6 w-6" />
                </div>
                <p className="text-sm font-bold text-orange-300">Dinlenme Bitti!</p>
                <p className="text-[10px] text-slate-400">Bilek titreşimi gönderildi</p>
              </div>
            ) : !activeWorkout ? (
              <div className="my-auto flex flex-col items-center gap-2 py-8 text-center">
                <Watch className="h-9 w-9 text-emerald-400/80" />
                <p className="text-sm font-semibold">DemirFit Watch</p>
                <p className="text-[11px] text-slate-400">
                  Telefondan antrenman başlatınca canlı nabız ve alet ayarı buraya akar.
                </p>
                <div className="mt-2 flex items-center gap-1.5 rounded-full bg-white/5 px-3 py-1 text-xs">
                  <Heart className="h-3.5 w-3.5 text-rose-500 fill-rose-500" />
                  <span className="font-mono font-bold">{heartRate}</span>
                  <span className="text-[10px] text-slate-400">BPM</span>
                </div>
              </div>
            ) : isResting ? (
              <div className="my-auto flex flex-col items-center gap-2 py-2 text-center">
                <span className="text-[10px] font-semibold uppercase tracking-widest text-orange-400">
                  Dinlenme Sayacı
                </span>
                <div className="font-mono text-4xl font-bold tracking-tight text-white">
                  {fmtSec(restRemaining)}
                </div>
                {exercise && (
                  <p className="line-clamp-1 max-w-[175px] text-[10px] text-slate-400">
                    Sıradaki: {exercise.name.split('(')[0]}
                  </p>
                )}
                <div className="mt-1 flex items-center gap-3 text-xs text-slate-300">
                  <span className="flex items-center gap-1">
                    <Heart className="h-3 w-3 text-rose-500 fill-rose-500" />
                    {heartRate}
                  </span>
                  <span className="flex items-center gap-1">
                    <Flame className="h-3 w-3 text-orange-400" />
                    {kcal}
                  </span>
                </div>
                <button
                  type="button"
                  onClick={onSkipRest}
                  className="mt-2 w-full rounded-full bg-orange-500/20 py-1.5 text-xs font-semibold text-orange-300 border border-orange-500/40"
                >
                  Atla →
                </button>
              </div>
            ) : (
              <div className="flex flex-1 flex-col justify-between py-1">
                {/* Exercise & setup snippet */}
                <div>
                  <p className="line-clamp-1 text-xs font-bold text-white">
                    {exercise ? exercise.name.split('(')[0].trim() : 'Tüm Setler Bitti!'}
                  </p>
                  {equipment && (
                    <p className="line-clamp-2 text-[9px] leading-tight text-emerald-300/90 mt-0.5">
                      ⚙ {equipment.setupSummary}
                    </p>
                  )}
                </div>

                {/* Set / Weight / Reps with crown switcher */}
                {currentSet && (
                  <div className="my-2 rounded-2xl bg-[#11131a] p-2 border border-[#232736]">
                    <div className="flex items-center justify-between text-[9px] text-slate-400 mb-1">
                      <span>Set {currentSetIndex + 1}</span>
                      <span className="uppercase">{currentSet.type}</span>
                    </div>
                    <div className="flex items-center justify-between gap-1">
                      <button
                        type="button"
                        onClick={() => setCrownMode('weight')}
                        className={`flex-1 rounded-xl px-1.5 py-1 text-center transition ${
                          crownMode === 'weight'
                            ? 'bg-emerald-500/20 text-emerald-300 ring-1 ring-emerald-500/50'
                            : 'text-slate-200'
                        }`}
                      >
                        <div className="font-mono text-sm font-bold">{currentSet.weight}</div>
                        <div className="text-[8px] uppercase text-slate-400">kg</div>
                      </button>
                      <span className="text-slate-600 text-xs">×</span>
                      <button
                        type="button"
                        onClick={() => setCrownMode('reps')}
                        className={`flex-1 rounded-xl px-1.5 py-1 text-center transition ${
                          crownMode === 'reps'
                            ? 'bg-emerald-500/20 text-emerald-300 ring-1 ring-emerald-500/50'
                            : 'text-slate-200'
                        }`}
                      >
                        <div className="font-mono text-sm font-bold">{currentSet.reps}</div>
                        <div className="text-[8px] uppercase text-slate-400">tekrar</div>
                      </button>
                    </div>
                    <div className="mt-1.5 flex items-center justify-between gap-1.5">
                      <button
                        type="button"
                        onClick={() =>
                          crownMode === 'weight'
                            ? onAdjustCurrentSet(-2.5, 0)
                            : onAdjustCurrentSet(0, -1)
                        }
                        className="flex h-6 flex-1 items-center justify-center rounded-full bg-[#1e2230] text-slate-200 active:scale-95"
                      >
                        <Minus className="h-3 w-3" />
                      </button>
                      <button
                        type="button"
                        onClick={() =>
                          crownMode === 'weight'
                            ? onAdjustCurrentSet(2.5, 0)
                            : onAdjustCurrentSet(0, 1)
                        }
                        className="flex h-6 flex-1 items-center justify-center rounded-full bg-[#1e2230] text-slate-200 active:scale-95"
                      >
                        <Plus className="h-3 w-3" />
                      </button>
                    </div>
                  </div>
                )}

                {/* Complete button */}
                {currentSet && (
                  <button
                    type="button"
                    onClick={onCompleteCurrentSet}
                    className="flex w-full items-center justify-center gap-1.5 rounded-full bg-emerald-400 py-2 text-xs font-bold text-[#090a0f] shadow-lg shadow-emerald-500/20 active:scale-95"
                  >
                    <Check className="h-3.5 w-3.5 stroke-[3]" />
                    Seti Tamamla
                  </button>
                )}
              </div>
            )}

            {/* Bottom HR / Zone / kcal bar */}
            <div className="mt-2 pt-1.5 border-t border-white/10">
              <div className="flex items-center justify-between text-[11px]">
                <span className="flex items-center gap-1 font-mono font-bold text-rose-400">
                  <Heart className="h-3 w-3 fill-rose-500 text-rose-500" />
                  {heartRate}
                </span>
                <span className="text-[9px] font-semibold text-slate-400">{zoneInfo.label}</span>
                <span className="flex items-center gap-0.5 font-mono text-orange-300">
                  <Flame className="h-3 w-3" />
                  {kcal}
                </span>
              </div>
              <div className="mt-1 grid grid-cols-5 gap-0.5">
                {[1, 2, 3, 4, 5].map((z) => (
                  <div
                    key={z}
                    className={`h-1 rounded-full ${
                      z <= zoneInfo.zone ? zoneInfo.color : 'bg-white/10'
                    }`}
                  />
                ))}
              </div>
            </div>
          </div>
        </div>

        {/* Digital Crown + Side Button */}
        <div className="flex flex-col gap-5 -ml-1">
          <div className="flex flex-col gap-0.5">
            <button
              type="button"
              title="Digital Crown (+)"
              onClick={() =>
                crownMode === 'weight'
                  ? onAdjustCurrentSet(2.5, 0)
                  : onAdjustCurrentSet(0, 1)
              }
              className="h-6 w-2.5 rounded-r-md bg-gradient-to-b from-slate-400 to-slate-600 hover:from-emerald-300 hover:to-emerald-500 transition"
            />
            <button
              type="button"
              title="Digital Crown (-)"
              onClick={() =>
                crownMode === 'weight'
                  ? onAdjustCurrentSet(-2.5, 0)
                  : onAdjustCurrentSet(0, -1)
              }
              className="h-6 w-2.5 rounded-r-md bg-gradient-to-b from-slate-500 to-slate-700 hover:from-emerald-400 hover:to-emerald-600 transition"
            />
          </div>
          <div className="h-12 w-1.5 rounded-r-md bg-[#3c4357]" />
        </div>
      </div>

      <p className="mt-3 text-center text-[11px] text-slate-500 max-w-[230px]">
        Canlı çift yönlü senkronizasyon aktif: saatten seti tamamladığında telefon da güncellenir.
      </p>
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
