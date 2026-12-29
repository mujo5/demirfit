import React, { useEffect, useMemo, useState } from 'react';
import {
  CalendarOff,
  ChevronDown,
  ChevronUp,
  Clock,
  Droplets,
  Dumbbell,
  Flame,
  Play,
  QrCode,
  Sliders,
  Smartphone,
  TrendingUp,
  Wand2,
  Watch,
  Waves,
  X,
  Zap,
} from 'lucide-react';
import { buildExerciseMap, PROGRAMS } from '@/data/catalog';
import { isExerciseAvailable } from '@/engines/equipment';
import { detectStressOrIllnessSignal } from '@/engines/healthSafety';
import { detectDeloadNeed, getMesocyclePrescription } from '@/engines/mesocycle';
import { calculateMuscleRecovery, recommendBestNextDay } from '@/engines/recovery';
import { calculateSEReadiness } from '@/engines/seReadiness';
import { getDailyNutritionPrescription, recommendAdaptiveNextDay } from '@/engines/smartCoach';
import { getTabataState } from '@/engines/shareProgram';
import { playRestFinishedAlert, playSetCompleteClick } from '@/engines/sound';
import { calculateStreakDays, calculateWeeklyMuscleVolume } from '@/engines/volume';
import type {
  AppState,
  CardioRecoveryLog,
  MesocycleState,
  NavTab,
  ProgramDay,
  WatchSEReadinessInput,
} from '@/types/models';

interface DashboardViewProps {
  state: AppState;
  onStartDay: (programId: string, day: ProgramDay) => void;
  onNavigate: (tab: NavTab) => void;
  onOpenWatch: () => void;
  onOpenExerciseDetail: (exerciseId: string) => void;
  onOpenGenerator: () => void;
  onOpenSetupWizard?: () => void;
  onOpenQrCheckIn?: () => void;
  onOpenSwimHub?: () => void;
  onUpdateMesocycle: (next: MesocycleState) => void;
  onAddCardioRecoveryLog: (log: CardioRecoveryLog) => void;
  onUpdateWatchReadiness?: (next: WatchSEReadinessInput) => void;
}

const TURKISH_WEEKDAYS = ['Pazar', 'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi'];

export const DashboardView: React.FC<DashboardViewProps> = ({
  state,
  onStartDay,
  onNavigate,
  onOpenWatch,
  onOpenExerciseDetail,
  onOpenGenerator,
  onOpenSetupWizard,
  onOpenQrCheckIn,
  onOpenSwimHub,
  onUpdateMesocycle,
  onAddCardioRecoveryLog,
  onUpdateWatchReadiness,
}) => {
  const [swimLapsInput, setSwimLapsInput] = useState(12);
  const [recoveryNotice, setRecoveryNotice] = useState<string | null>(null);
  const [quickLogOpen, setQuickLogOpen] = useState(false);
  const [tabataOpen, setTabataOpen] = useState(false);
  const [tabataRunning, setTabataRunning] = useState(false);
  const [tabataSec, setTabataSec] = useState(0);
  const tabataState = getTabataState(tabataSec);

  useEffect(() => {
    if (!tabataRunning) return;
    const id = window.setInterval(() => {
      setTabataSec((prev) => {
        const next = prev + 1;
        const curPhase = getTabataState(prev).phase;
        const nextState = getTabataState(next);
        if (nextState.phase !== curPhase) {
          if (nextState.phase === 'done') {
            playRestFinishedAlert();
            setTabataRunning(false);
            onAddCardioRecoveryLog({
              id: `cr-tabata-${Date.now()}`,
              date: new Date().toISOString().slice(0, 10),
              type: 'cardio',
              title: 'HIIT Tabata (4 dk · 8 Tur)',
              durationMinutes: 4,
              calories: 52,
            });
            setRecoveryNotice('+4 dk HIIT Tabata kaydedildi');
            setTimeout(() => setRecoveryNotice(null), 3000);
          } else {
            playSetCompleteClick();
          }
        }
        return next >= 240 ? 240 : next;
      });
    }, 1000);
    return () => clearInterval(id);
  }, [tabataRunning, onAddCardioRecoveryLog]);

  const [editingReadiness, setEditingReadiness] = useState(false);
  const readinessData: WatchSEReadinessInput = state.watchSEReadiness ?? {
    date: new Date().toISOString().slice(0, 10),
    hrvMs: 50,
    restingHrBpm: 60,
    sleepHours: 7.2,
    baselineHrvMs: 50,
    baselineRhrBpm: 60,
  };
  const [hrvInput, setHrvInput] = useState(readinessData.hrvMs);
  const [rhrInput, setRhrInput] = useState(readinessData.restingHrBpm);
  const [sleepInput, setSleepInput] = useState(readinessData.sleepHours);
  const seReadiness = useMemo(() => calculateSEReadiness(readinessData), [readinessData]);
  const stressWarning = useMemo(
    () => detectStressOrIllnessSignal(state.watchSEReadiness),
    [state.watchSEReadiness],
  );
  const [showPwaHint, setShowPwaHint] = useState<boolean>(() => {
    try {
      const isStandalone = window.matchMedia('(display-mode: standalone)').matches;
      return !isStandalone && localStorage.getItem('demirfit_pwa_hint_dismissed') !== '1';
    } catch {
      return false;
    }
  });

  const exerciseMap = useMemo(
    () => buildExerciseMap(state.customExercises),
    [state.customExercises],
  );

  const allPrograms = [...state.customPrograms, ...PROGRAMS];
  const activeProgram = allPrograms.find((p) => p.id === state.activeProgramId) ?? allPrograms[0];
  const dayIdx = state.nextDayIndex % activeProgram.days.length;
  const adaptiveRec = useMemo(
    () =>
      recommendAdaptiveNextDay(
        activeProgram,
        state.sessions,
        state.watchSEReadiness,
        state.customExercises,
      ),
    [activeProgram, state.sessions, state.watchSEReadiness, state.customExercises],
  );
  const nextDay = adaptiveRec.day;
  const activeGym = state.savedGyms.find((g) => g.id === state.activeGymId) ?? state.savedGyms[0];
  const availableSet = new Set(activeGym.availableEquipmentIds);
  const todayWeekday = TURKISH_WEEKDAYS[new Date().getDay()];
  const isClosedToday = activeGym.closedDays.includes(todayWeekday);

  const recoveryMap = useMemo(
    () => calculateMuscleRecovery(state.sessions, state.customExercises),
    [state.sessions, state.customExercises],
  );
  const bestDay = useMemo(
    () => recommendBestNextDay(activeProgram.days, recoveryMap, state.customExercises),
    [activeProgram.days, recoveryMap, state.customExercises],
  );
  const mesoPrescription = useMemo(() => getMesocyclePrescription(state.mesocycle), [state.mesocycle]);
  const deloadSignal = useMemo(() => detectDeloadNeed(state.sessions), [state.sessions]);

  const unavailableCount = nextDay.exercises.filter((pe) => {
    const ex = exerciseMap[pe.exerciseId];
    return ex && !isExerciseAvailable(ex, availableSet);
  }).length;

  const weeklyWorkouts = calculateStreakDays(state.sessions);
  const volumeMap = calculateWeeklyMuscleVolume(state.sessions, 7);
  const optimalMuscles = Object.values(volumeMap).filter((m) => m.status === 'Optimal').length;

  const today = new Date().toISOString().slice(0, 10);
  const todayEntries = state.nutritionEntries.filter((n) => n.date === today);
  const todayCardioLogs = state.cardioRecoveryLogs.filter((l) => l.date === today);
  const didStrengthToday = state.sessions.some((s) => s.endedAt && s.startedAt.slice(0, 10) === today);
  const nutritionRx = useMemo(
    () =>
      getDailyNutritionPrescription(
        state.userBiometrics ?? {
          gender: 'male',
          age: 29,
          heightCm: 178,
          weightKg: state.measurements[state.measurements.length - 1]?.weightKg ?? 80,
          activity: 'moderate',
          goal: 'cut',
        },
        state.nutritionTargets,
        !!state.activeWorkout || didStrengthToday,
        todayCardioLogs.some((l) => l.type === 'swim_25m' || l.type === 'cardio'),
        todayCardioLogs.filter((l) => l.type === 'sauna_hamam').length,
      ),
    [state.userBiometrics, state.measurements, state.nutritionTargets, state.activeWorkout, didStrengthToday, todayCardioLogs],
  );
  const todayCalories = todayEntries.reduce((s, n) => s + n.calories, 0);
  const todayProtein = todayEntries.reduce((s, n) => s + n.proteinG, 0);
  const todayWater = state.waterByDate[today] ?? 0;

  const calPct = Math.min(100, Math.round((todayCalories / state.nutritionTargets.calories) * 100));
  const proPct = Math.min(100, Math.round((todayProtein / state.nutritionTargets.proteinG) * 100));
  const watPct = Math.min(100, Math.round((todayWater / state.nutritionTargets.waterMl) * 100));

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-semibold tracking-tight text-white">Bugün</h1>
        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => onNavigate('profile')}
            className="flex items-center gap-2 rounded-lg border border-white/[0.08] bg-[#121215] px-3 py-1.5 text-xs font-medium text-zinc-200 hover:border-white/[0.16] transition"
          >
            <Sliders className="h-3.5 w-3.5 text-zinc-400" />
            <span>{activeGym.name}</span>
            <span className="font-mono text-[11px] text-zinc-500">
              {activeGym.availableEquipmentIds.length}
            </span>
          </button>
          {onOpenSwimHub && (
            <button
              type="button"
              onClick={onOpenSwimHub}
              className="flex items-center gap-1.5 rounded-lg border border-cyan-400/35 bg-cyan-500/10 px-3 py-1.5 text-xs font-bold text-cyan-300 hover:bg-cyan-500/20 transition"
            >
              <Waves className="h-3.5 w-3.5" /> Yüzme Pro
            </button>
          )}
          {onOpenQrCheckIn && (
            <button
              type="button"
              onClick={onOpenQrCheckIn}
              className="flex items-center gap-1.5 rounded-lg bg-[#A6FF00] px-3 py-1.5 text-xs font-bold text-black hover:bg-[#b8ff33] transition"
            >
              <QrCode className="h-3.5 w-3.5" /> QR Giriş
            </button>
          )}
          {onOpenSetupWizard && (
            <button
              type="button"
              onClick={onOpenSetupWizard}
              className="flex items-center gap-1.5 rounded-lg border border-[#A6FF00]/40 bg-[#A6FF00]/10 px-3 py-1.5 text-xs font-bold text-[#A6FF00] hover:bg-[#A6FF00]/20 transition"
            >
              + Salon Kur
            </button>
          )}
          <button
            type="button"
            onClick={onOpenGenerator}
            className="flex items-center gap-1.5 rounded-lg border border-white/[0.08] bg-[#121215] px-3 py-1.5 text-xs font-medium text-zinc-200 hover:border-white/[0.16] transition"
          >
            <Wand2 className="h-3.5 w-3.5 text-zinc-400" />
            Program Üret
          </button>
        </div>
      </div>

      {onOpenQrCheckIn && (() => {
        const monthKey = new Date().toISOString().slice(0, 7);
        const monthlyCount = (state.checkIns ?? []).filter((c) => c.checkedInAt.slice(0, 7) === monthKey).length;
        const lastCi = (state.checkIns ?? []).find((c) => c.gymId === activeGym.id);
        return (
          <button
            type="button"
            onClick={onOpenQrCheckIn}
            className="flex w-full items-center justify-between gap-2 rounded-xl border border-white/[0.08] bg-[#121215] px-4 py-2.5 text-left text-xs transition hover:border-[#A6FF00]/40"
          >
            <div className="flex items-center gap-2 text-zinc-200">
              <QrCode className="h-4 w-4 shrink-0 text-[#A6FF00]" />
              {lastCi ? (
                <span>
                  Bu ay <strong className="font-mono text-[#A6FF00]">{monthlyCount}</strong> giriş · Son:{' '}
                  {new Date(lastCi.checkedInAt).toLocaleString('tr-TR', { dateStyle: 'short', timeStyle: 'short' })}
                </span>
              ) : (
                <span className="text-zinc-400">
                  Salona girişte QR okut → girişini, serini ve gelişimini takip et
                </span>
              )}
            </div>
            <span className="text-[11px] font-semibold text-[#A6FF00]">Aç →</span>
          </button>
        );
      })()}

      {isClosedToday && (
        <div className="flex items-center gap-2.5 rounded-xl border border-amber-500/25 bg-[#121215] px-4 py-2.5 text-xs text-amber-200/90">
          <CalendarOff className="h-4 w-4 shrink-0 text-amber-400" />
          <span>
            Bugün {todayWeekday}: {activeGym.name} kapalı görünüyor ({activeGym.hours}). Ev profiline geçebilir veya dinlenme günü yapabilirsin.
          </span>
        </div>
      )}

      {showPwaHint && (
        <div className="flex items-center justify-between gap-3 rounded-xl border border-white/[0.08] bg-[#121215] px-4 py-2.5 text-xs text-zinc-300">
          <div className="flex items-center gap-2">
            <Smartphone className="h-4 w-4 shrink-0 text-zinc-400" />
            <span>
              Safari <em>Paylaş</em> → <em>Ana Ekrana Ekle</em> ile tam ekran ve çevrimdışı kullanabilirsin.
            </span>
          </div>
          <button
            type="button"
            onClick={() => {
              setShowPwaHint(false);
              try {
                localStorage.setItem('demirfit_pwa_hint_dismissed', '1');
              } catch {
                // ignore
              }
            }}
            aria-label="Kapat"
            className="rounded-md p-1 text-zinc-500 hover:bg-white/[0.06] hover:text-white"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>
      )}

      {/* Whoop Readiness Ring Hero Card */}
      <div className="rounded-2xl border border-white/[0.08] bg-[#121215] p-5">
        <div className="flex items-center gap-5">
          {(() => {
            const pct = Math.max(0, Math.min(100, seReadiness.score));
            const r = 40;
            const c = 2 * Math.PI * r;
            const strokeColor =
              seReadiness.tier === 'Tam Yük'
                ? '#A6FF00'
                : seReadiness.tier === 'Kontrollü'
                ? '#FF9F0A'
                : '#FF453A';
            return (
              <div className="relative flex h-24 w-24 shrink-0 items-center justify-center">
                <svg className="h-24 w-24 -rotate-90" viewBox="0 0 96 96">
                  <circle cx="48" cy="48" r={r} fill="none" stroke="rgba(255,255,255,0.08)" strokeWidth="8" />
                  <circle
                    cx="48"
                    cy="48"
                    r={r}
                    fill="none"
                    stroke={strokeColor}
                    strokeWidth="8"
                    strokeLinecap="round"
                    strokeDasharray={c}
                    strokeDashoffset={c * (1 - pct / 100)}
                  />
                </svg>
                <div className="absolute inset-0 flex flex-col items-center justify-center">
                  <span className="font-mono text-2xl font-bold leading-none text-white tabular-nums">{seReadiness.score}</span>
                  <span className="mt-0.5 text-[9px] font-semibold uppercase tracking-wider text-zinc-500">hazırlık</span>
                </div>
              </div>
            );
          })()}

          <div className="min-w-0 flex-1 space-y-2">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <span className="text-lg font-bold text-white">{seReadiness.tier}</span>
              <div className="flex items-center gap-1.5">
                {onUpdateWatchReadiness && (
                  <button
                    type="button"
                    onClick={() => {
                      setHrvInput(readinessData.hrvMs);
                      setRhrInput(readinessData.restingHrBpm);
                      setSleepInput(readinessData.sleepHours);
                      setEditingReadiness((v) => !v);
                    }}
                    className="rounded-full border border-white/[0.08] bg-[#1e1e22] px-3 py-1 text-[11px] font-semibold text-zinc-200 hover:border-white/20"
                  >
                    {editingReadiness ? 'Kapat' : 'Düzenle'}
                  </button>
                )}
              </div>
            </div>
            <div className="flex flex-wrap gap-1.5 font-mono text-[11px] tabular-nums">
              <span className="rounded-full bg-[#1e1e22] px-2.5 py-0.5 text-zinc-200">HRV {readinessData.hrvMs}</span>
              <span className="rounded-full bg-[#1e1e22] px-2.5 py-0.5 text-zinc-200">Nabız {readinessData.restingHrBpm}</span>
              <span className="rounded-full bg-[#1e1e22] px-2.5 py-0.5 text-zinc-200">{readinessData.sleepHours} sa</span>
            </div>
            <p className="text-xs text-zinc-400">{seReadiness.coachNoteTR}</p>
          </div>
        </div>
      </div>

      {/* Next Workout Card */}
      <div className="rounded-2xl border border-white/[0.08] bg-[#121215] p-5 sm:p-6">
        <div className="flex flex-col gap-5 lg:flex-row lg:items-center lg:justify-between">
          <div className="space-y-3">
            <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-zinc-400">
              <span className="font-bold text-[#A6FF00]">AKILLI ÖNERİ · %{adaptiveRec.avgReadinessPct} HAZIR</span>
              <span className="text-zinc-600">·</span>
              <span className="flex items-center gap-1 font-mono tabular-nums">
                <Clock className="h-3.5 w-3.5" />~{nextDay.estimatedMinutes} dk
              </span>
              <span className="text-zinc-600">·</span>
              <span className="flex items-center gap-1 font-mono tabular-nums">
                <Dumbbell className="h-3.5 w-3.5" />
                {nextDay.exercises.length} hareket
              </span>
            </div>

            <div>
              <h2 className="text-xl font-semibold tracking-tight text-white sm:text-2xl">
                {nextDay.name}
              </h2>
              <p className="mt-1 text-sm text-zinc-400">{nextDay.focus}</p>
              <p className="mt-1 text-xs text-zinc-300">{adaptiveRec.reasonTR}</p>
              {adaptiveRec.autoRegulatedNoteTR && (
                <p className="mt-1.5 rounded-lg bg-[#1e1e22] px-2.5 py-1.5 text-[11px] font-medium text-amber-300">
                  {adaptiveRec.autoRegulatedNoteTR}
                </p>
              )}
            </div>

            {unavailableCount > 0 && (
              <p className="text-xs text-amber-300/90">
                Salon profilinde eksik {unavailableCount} alet var; başlarken alternatif önerilir.
              </p>
            )}

            <div className="flex flex-wrap gap-1.5 pt-0.5">
              {nextDay.exercises.map((pe) => {
                const ex = exerciseMap[pe.exerciseId];
                if (!ex) return null;
                const avail = isExerciseAvailable(ex, availableSet);
                return (
                  <button
                    key={pe.exerciseId}
                    type="button"
                    onClick={() => onOpenExerciseDetail(ex.id)}
                    className={`rounded-md border px-2.5 py-1 text-[11px] transition hover:border-white/25 ${
                      avail
                        ? 'border-white/[0.08] bg-[#09090b] text-zinc-200'
                        : 'border-amber-500/30 bg-[#09090b] text-amber-200/90'
                    }`}
                  >
                    {ex.name.split('(')[0].trim()} · {pe.targetSets}×{pe.targetReps}
                  </button>
                );
              })}
            </div>
          </div>

          <div className="flex flex-col gap-2 sm:flex-row lg:flex-col lg:min-w-[196px]">
            {state.activeWorkout ? (
              <button
                type="button"
                onClick={() => onNavigate('workout')}
                className="flex items-center justify-center gap-2 rounded-xl bg-[#A6FF00] px-5 py-3 text-sm font-semibold text-black hover:bg-[#A6FF00] transition active:scale-[0.98]"
              >
                <Zap className="h-4 w-4 fill-current" />
                Antrenmana Dön
              </button>
            ) : (
              <button
                type="button"
                onClick={() => onStartDay(activeProgram.id, nextDay)}
                className="flex items-center justify-center gap-2 rounded-xl bg-[#A6FF00] px-5 py-3 text-sm font-semibold text-black hover:bg-[#A6FF00] transition active:scale-[0.98]"
              >
                <Play className="h-4 w-4 fill-current" />
                Antrenmanı Başlat
              </button>
            )}
            <button
              type="button"
              onClick={onOpenWatch}
              className="flex items-center justify-center gap-2 rounded-xl border border-white/[0.08] bg-[#09090b] px-5 py-2.5 text-sm font-medium text-zinc-200 hover:border-white/20 transition"
            >
              <Watch className="h-4 w-4 text-zinc-400" />
              Saat / Eşlikçi
            </button>
          </div>
        </div>
      </div>

      {/* Recomposition Daily Target Strip */}
      <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-white/[0.08] bg-[#121215] px-4 py-3 text-xs">
        <span className={`font-bold ${nutritionRx.isTrainingDay ? 'text-[#A6FF00]' : 'text-zinc-200'}`}>
          {nutritionRx.modeLabelTR}
        </span>
        <span className="font-mono text-zinc-400 tabular-nums">
          {nutritionRx.calories} kcal · {nutritionRx.proteinG}g P · {nutritionRx.carbsG}g K · {(nutritionRx.waterMl / 1000).toFixed(1)}L su
        </span>
      </div>

      {/* KPI Strip */}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <div className="rounded-xl border border-white/[0.08] bg-[#121215] p-4">
          <div className="flex items-center justify-between text-xs text-zinc-400">
            <span>Bu Hafta</span>
            <Flame className="h-3.5 w-3.5 text-zinc-500" />
          </div>
          <div className="mt-2 font-mono text-2xl font-semibold tabular-nums text-white">
            {weeklyWorkouts} <span className="text-xs font-normal text-zinc-500">gün</span>
          </div>
          <p className="mt-1 text-[11px] text-zinc-500">{state.sessions.length} kayıtlı seans</p>
        </div>

        <button
          type="button"
          onClick={() => onNavigate('progress')}
          className="rounded-xl border border-white/[0.08] bg-[#121215] p-4 text-left hover:border-white/[0.16] transition"
        >
          <div className="flex items-center justify-between text-xs text-zinc-400">
            <span>Optimal Kas</span>
            <TrendingUp className="h-3.5 w-3.5 text-zinc-500" />
          </div>
          <div className="mt-2 font-mono text-2xl font-semibold tabular-nums text-white">
            {optimalMuscles} <span className="text-xs font-normal text-zinc-500">/ 17</span>
          </div>
          <p className="mt-1 text-[11px] text-[#A6FF00]/90">Hacim haritası →</p>
        </button>

        <div className="rounded-xl border border-white/[0.08] bg-[#121215] p-4">
          <div className="flex items-center justify-between text-xs text-zinc-400">
            <span>Protein</span>
            <span className="font-mono text-[11px] tabular-nums text-zinc-500">{proPct}%</span>
          </div>
          <div className="mt-2 font-mono text-2xl font-semibold tabular-nums text-white">
            {todayProtein}
            <span className="text-xs font-normal text-zinc-500"> / {state.nutritionTargets.proteinG}g</span>
          </div>
          <div className="mt-2.5 h-1 w-full rounded-full bg-white/[0.06] overflow-hidden">
            <div className="h-full rounded-full bg-[#A6FF00] transition-all" style={{ width: `${proPct}%` }} />
          </div>
        </div>

        <div className="rounded-xl border border-white/[0.08] bg-[#121215] p-4">
          <div className="flex items-center justify-between text-xs text-zinc-400">
            <span>Su</span>
            <Droplets className="h-3.5 w-3.5 text-zinc-500" />
          </div>
          <div className="mt-2 font-mono text-2xl font-semibold tabular-nums text-white">
            {(todayWater / 1000).toFixed(2)}
            <span className="text-xs font-normal text-zinc-500"> / {(state.nutritionTargets.waterMl / 1000).toFixed(1)}L</span>
          </div>
          <div className="mt-2.5 h-1 w-full rounded-full bg-white/[0.06] overflow-hidden">
            <div className="h-full rounded-full bg-zinc-300 transition-all" style={{ width: `${watPct}%` }} />
          </div>
        </div>
      </div>

      {/* Readiness, Mesocycle & Recovery Row */}
      <div className="grid gap-3 lg:grid-cols-3">
        {/* Watch SE Readiness */}
        <div className="rounded-xl border border-white/[0.08] bg-[#121215] p-4 flex flex-col justify-between space-y-3">
          <div className="space-y-2">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <Watch className="h-4 w-4 text-zinc-400" />
                <span className="text-xs font-semibold text-white">Hazırlık</span>
              </div>
              <div className="flex items-baseline gap-1.5 font-mono tabular-nums">
                <span className="text-lg font-semibold text-white">{seReadiness.score}</span>
                <span className={`text-[11px] font-medium ${
                  seReadiness.tier === 'Tam Yük'
                    ? 'text-[#A6FF00]'
                    : seReadiness.tier === 'Kontrollü'
                    ? 'text-amber-400'
                    : 'text-rose-400'
                }`}>
                  {seReadiness.tier} · %{Math.round(seReadiness.loadMultiplier * 100)}
                </span>
              </div>
            </div>
            <p className="font-mono text-[11px] text-zinc-400 tabular-nums">
              HRV {readinessData.hrvMs} ms · Nabız {readinessData.restingHrBpm} · Uyku {readinessData.sleepHours} sa
            </p>
            <p className="text-[11px] leading-relaxed text-zinc-500">{seReadiness.coachNoteTR}</p>

            {stressWarning.level !== 'normal' && (
              <div className={`rounded-lg border px-2.5 py-1.5 text-[11px] ${
                stressWarning.level === 'alert'
                  ? 'border-rose-500/30 bg-[#09090b] text-rose-300'
                  : 'border-amber-500/30 bg-[#09090b] text-amber-300'
              }`}>
                <strong className="font-semibold">{stressWarning.titleTR}:</strong> {stressWarning.adviceTR}
              </div>
            )}
          </div>

          <div className="flex gap-2">
            {onUpdateWatchReadiness && (
              <button
                type="button"
                onClick={() => {
                  setHrvInput(readinessData.hrvMs);
                  setRhrInput(readinessData.restingHrBpm);
                  setSleepInput(readinessData.sleepHours);
                  setEditingReadiness((v) => !v);
                }}
                className="flex-1 rounded-lg border border-white/[0.08] bg-[#09090b] py-1.5 text-[11px] font-medium text-zinc-200 hover:border-white/20 transition"
              >
                {editingReadiness ? 'Kapat' : 'Veri Gir'}
              </button>
            )}
            <button
              type="button"
              onClick={onOpenWatch}
              className="rounded-lg border border-white/[0.08] bg-[#09090b] px-3 py-1.5 text-[11px] font-medium text-zinc-300 hover:border-white/20 transition"
            >
              SE Pro
            </button>
          </div>

          {editingReadiness && onUpdateWatchReadiness && (
            <form
              onSubmit={(e) => {
                e.preventDefault();
                onUpdateWatchReadiness({
                  ...readinessData,
                  date: today,
                  hrvMs: Math.max(15, Number(hrvInput) || 50),
                  restingHrBpm: Math.max(35, Number(rhrInput) || 60),
                  sleepHours: Math.max(1, Math.min(14, Number(sleepInput) || 7)),
                });
                setEditingReadiness(false);
              }}
              className="grid grid-cols-2 gap-2 border-t border-white/[0.06] pt-3"
            >
              <label className="space-y-1 text-[10px] text-zinc-500">
                <span>HRV (ms)</span>
                <input
                  type="number"
                  min="15"
                  max="180"
                  value={hrvInput}
                  onChange={(e) => setHrvInput(Number(e.target.value))}
                  className="w-full rounded-lg border border-white/[0.08] bg-[#09090b] px-2 py-1.5 text-xs text-white focus:border-emerald-500/60 focus:outline-none"
                />
              </label>
              <label className="space-y-1 text-[10px] text-zinc-500">
                <span>Nabız</span>
                <input
                  type="number"
                  min="35"
                  max="120"
                  value={rhrInput}
                  onChange={(e) => setRhrInput(Number(e.target.value))}
                  className="w-full rounded-lg border border-white/[0.08] bg-[#09090b] px-2 py-1.5 text-xs text-white focus:border-emerald-500/60 focus:outline-none"
                />
              </label>
              <label className="space-y-1 text-[10px] text-zinc-500">
                <span>Uyku (sa)</span>
                <input
                  type="number"
                  step="0.1"
                  min="1"
                  max="14"
                  value={sleepInput}
                  onChange={(e) => setSleepInput(Number(e.target.value))}
                  className="w-full rounded-lg border border-white/[0.08] bg-[#09090b] px-2 py-1.5 text-xs text-white focus:border-emerald-500/60 focus:outline-none"
                />
              </label>
              <div className="flex items-end">
                <button
                  type="submit"
                  className="w-full rounded-lg bg-[#A6FF00] py-1.5 text-xs font-semibold text-black hover:bg-[#A6FF00]"
                >
                  Kaydet
                </button>
              </div>
            </form>
          )}
        </div>

        {/* Mesocycle & Deload */}
        <div className="rounded-xl border border-white/[0.08] bg-[#121215] p-4 flex flex-col justify-between space-y-3">
          <div className="space-y-1.5">
            <div className="flex items-center justify-between text-xs">
              <span className="font-semibold text-white">
                Mezösiklus · H{state.mesocycle.currentWeek}/{state.mesocycle.totalWeeks}
              </span>
              <span className={`text-[11px] font-medium ${
                state.mesocycle.isDeloadActive ? 'text-amber-400' : 'text-[#A6FF00]'
              }`}>
                {mesoPrescription.phaseLabel}
              </span>
            </div>
            <p className="text-[11px] leading-relaxed text-zinc-400">{mesoPrescription.coachNoteTR}</p>
            {deloadSignal.recommended && !state.mesocycle.isDeloadActive && (
              <p className="rounded-lg border border-amber-500/25 bg-[#09090b] px-2.5 py-1.5 text-[11px] text-amber-300/90">
                {deloadSignal.reasonTR}
              </p>
            )}
          </div>
          <div className="flex gap-2">
            <button
              type="button"
              onClick={() =>
                onUpdateMesocycle({
                  ...state.mesocycle,
                  currentWeek: (state.mesocycle.currentWeek % state.mesocycle.totalWeeks) + 1,
                })
              }
              className="flex-1 rounded-lg border border-white/[0.08] bg-[#09090b] py-1.5 text-[11px] font-medium text-zinc-200 hover:border-white/20 transition"
            >
              Sonraki Hafta →
            </button>
            <button
              type="button"
              onClick={() =>
                onUpdateMesocycle({
                  ...state.mesocycle,
                  isDeloadActive: !state.mesocycle.isDeloadActive,
                })
              }
              className={`rounded-lg border px-3 py-1.5 text-[11px] font-medium transition ${
                state.mesocycle.isDeloadActive
                  ? 'border-amber-500/40 bg-amber-500/10 text-amber-300'
                  : 'border-white/[0.08] bg-[#09090b] text-zinc-400 hover:text-zinc-200'
              }`}
            >
              {state.mesocycle.isDeloadActive ? 'Deload Açık' : 'Deload'}
            </button>
          </div>
        </div>

        {/* Recovery Recommendation */}
        <div className="rounded-xl border border-white/[0.08] bg-[#121215] p-4 flex flex-col justify-between space-y-3">
          <div className="space-y-1.5">
            <div className="flex items-center justify-between text-xs">
              <span className="font-semibold text-white">Önerilen Gün</span>
              {bestDay && (
                <span className="font-mono text-[11px] font-medium tabular-nums text-[#A6FF00]">
                  %{bestDay.avgReadiness} hazır
                </span>
              )}
            </div>
            <p className="text-sm font-medium text-white">
              {bestDay ? bestDay.day.name : nextDay.name}
            </p>
            <p className="text-[11px] leading-relaxed text-zinc-400">
              Dinlenmiş kas gruplarına göre en uygun antrenman günü.
            </p>
          </div>
          {bestDay && (
            <button
              type="button"
              onClick={() => onStartDay(activeProgram.id, bestDay.day)}
              className="w-full rounded-lg border border-white/[0.08] bg-[#09090b] py-1.5 text-[11px] font-medium text-[#A6FF00] hover:border-[#A6FF00]/40 transition"
            >
              Önerilen Günü Başlat
            </button>
          )}
        </div>
      </div>

      {/* Collapsible Quick Log Strip */}
      <div className="rounded-xl border border-white/[0.08] bg-[#121215]">
        <button
          type="button"
          onClick={() => setQuickLogOpen((v) => !v)}
          className="flex w-full items-center justify-between px-4 py-3 text-left"
        >
          <div className="flex items-center gap-2">
            <Waves className="h-4 w-4 text-zinc-400" />
            <span className="text-xs font-semibold text-white">Hızlı Kayıt</span>
            <span className="text-[11px] text-zinc-500">Havuz · Sauna · Reformer · Tabata</span>
          </div>
          <div className="flex items-center gap-2">
            {recoveryNotice && (
              <span className="text-[11px] font-medium text-[#A6FF00]">{recoveryNotice}</span>
            )}
            {quickLogOpen ? (
              <ChevronUp className="h-4 w-4 text-zinc-500" />
            ) : (
              <ChevronDown className="h-4 w-4 text-zinc-500" />
            )}
          </div>
        </button>

        {quickLogOpen && (
          <div className="space-y-3 border-t border-white/[0.06] px-4 py-3.5">
            <div className="flex flex-wrap items-center gap-3">
              <div className="flex min-w-[200px] flex-1 items-center gap-3">
                <span className="font-mono text-[11px] text-zinc-400 tabular-nums whitespace-nowrap">
                  25m × {swimLapsInput} = {swimLapsInput * 25}m
                </span>
                <input
                  type="range"
                  min={4}
                  max={40}
                  step={2}
                  value={swimLapsInput}
                  onChange={(e) => setSwimLapsInput(Number(e.target.value))}
                  className="flex-1 accent-[#A6FF00]"
                />
              </div>
              <div className="flex flex-wrap gap-1.5">
                <button
                  type="button"
                  onClick={() => {
                    const meters = swimLapsInput * 25;
                    onAddCardioRecoveryLog({
                      id: `cr-${Date.now()}`,
                      date: today,
                      type: 'swim_25m',
                      title: `${activeGym.name.split('(')[0].trim()} Havuz`,
                      durationMinutes: Math.round(swimLapsInput * 1.4),
                      laps: swimLapsInput,
                      meters,
                      calories: Math.round(meters * 0.48),
                    });
                    setRecoveryNotice(`+${meters}m havuz kaydedildi`);
                    setTimeout(() => setRecoveryNotice(null), 2500);
                  }}
                  className="rounded-lg bg-[#A6FF00] px-3 py-1.5 text-[11px] font-semibold text-black hover:bg-[#A6FF00]"
                >
                  + Havuz
                </button>
                <button
                  type="button"
                  onClick={() => {
                    onAddCardioRecoveryLog({
                      id: `cr-${Date.now()}`,
                      date: today,
                      type: 'sauna_hamam',
                      title: 'Sauna / Hamam Toparlanma',
                      durationMinutes: 12,
                      calories: 35,
                    });
                    setRecoveryNotice('+12 dk sauna kaydedildi');
                    setTimeout(() => setRecoveryNotice(null), 2500);
                  }}
                  className="rounded-lg border border-white/[0.08] bg-[#09090b] px-3 py-1.5 text-[11px] font-medium text-zinc-200 hover:border-white/20"
                >
                  +12d Sauna
                </button>
                <button
                  type="button"
                  onClick={() => {
                    onAddCardioRecoveryLog({
                      id: `cr-${Date.now()}`,
                      date: today,
                      type: 'cardio',
                      title: 'Reformer Pilates',
                      durationMinutes: 45,
                      calories: 190,
                    });
                    setRecoveryNotice('+45 dk Reformer kaydedildi');
                    setTimeout(() => setRecoveryNotice(null), 2500);
                  }}
                  className="rounded-lg border border-white/[0.08] bg-[#09090b] px-3 py-1.5 text-[11px] font-medium text-zinc-200 hover:border-white/20"
                >
                  +45d Reformer
                </button>
                <button
                  type="button"
                  onClick={() => setTabataOpen((v) => !v)}
                  className={`rounded-lg border px-3 py-1.5 text-[11px] font-medium transition ${
                    tabataOpen
                      ? 'border-[#A6FF00]/45 bg-[#A6FF00]/12 text-[#A6FF00]'
                      : 'border-white/[0.08] bg-[#09090b] text-zinc-200 hover:border-white/20'
                  }`}
                >
                  Tabata 4d
                </button>
              </div>
            </div>

            {tabataOpen && (
              <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-white/[0.08] bg-[#09090b] px-3 py-2.5 text-xs">
                <div className="flex items-center gap-3">
                  <span className="font-medium text-white">Tur {tabataState.round}/8</span>
                  <span className={`font-medium ${
                    tabataState.phase === 'work'
                      ? 'text-[#A6FF00]'
                      : tabataState.phase === 'rest'
                      ? 'text-amber-400'
                      : 'text-zinc-400'
                  }`}>
                    {tabataState.labelTR}
                  </span>
                </div>
                <div className="flex items-center gap-3 font-mono tabular-nums">
                  <span className="text-base font-semibold text-white">{tabataState.remainingInPhase}s</span>
                  <span className="text-[11px] text-zinc-500">Kalan {tabataState.totalRemaining}s</span>
                  <button
                    type="button"
                    onClick={() => {
                      if (tabataState.phase === 'done') setTabataSec(0);
                      setTabataRunning((r) => !r);
                    }}
                    className="rounded-md bg-[#A6FF00] px-2.5 py-1 text-[11px] font-semibold text-black hover:bg-[#A6FF00]"
                  >
                    {tabataRunning ? 'Duraklat' : 'Başlat'}
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setTabataRunning(false);
                      setTabataSec(0);
                    }}
                    className="rounded-md border border-white/[0.08] px-2.5 py-1 text-[11px] text-zinc-300 hover:border-white/20"
                  >
                    Sıfırla
                  </button>
                </div>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Program Days */}
      <div className="rounded-2xl border border-white/[0.08] bg-[#121215] p-5">
        <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
          <div>
            <h3 className="text-sm font-semibold text-white">Program Günleri</h3>
            <p className="text-xs text-zinc-500">{activeProgram.subtitle}</p>
          </div>
          <span className="font-mono text-[11px] tabular-nums text-zinc-500">
            {todayCalories} / {state.nutritionTargets.calories} kcal ({calPct}%)
          </span>
        </div>

        <div className="grid gap-2.5 md:grid-cols-2 lg:grid-cols-4">
          {activeProgram.days.map((day, idx) => (
            <div
              key={day.id}
              className={`flex flex-col justify-between rounded-xl border p-3.5 transition ${
                idx === dayIdx
                  ? 'border-[#A6FF00]/45 bg-[#09090b]'
                  : 'border-white/[0.06] bg-[#09090b] hover:border-white/[0.16]'
              }`}
            >
              <div>
                <div className="flex items-center justify-between text-[11px]">
                  <span className={idx === dayIdx ? 'font-medium text-[#A6FF00]' : 'text-zinc-500'}>
                    {idx === dayIdx ? 'Sıradaki' : day.weekdayLabel || `Gün ${idx + 1}`}
                  </span>
                  <span className="font-mono tabular-nums text-zinc-500">~{day.estimatedMinutes} dk</span>
                </div>
                <h4 className="mt-1.5 text-sm font-medium text-white">{day.name}</h4>
                <p className="mt-0.5 text-xs text-zinc-500">{day.focus}</p>
              </div>
              <button
                type="button"
                onClick={() => onStartDay(activeProgram.id, day)}
                className="mt-3.5 flex w-full items-center justify-center gap-1.5 rounded-lg border border-white/[0.08] bg-[#121215] py-1.5 text-xs font-medium text-zinc-200 hover:bg-[#A6FF00] hover:text-black hover:border-[#A6FF00] transition"
              >
                <Play className="h-3 w-3" />
                Başlat
              </button>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};
