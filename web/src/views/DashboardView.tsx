import React, { useEffect, useMemo, useState } from 'react';
import {
  ArrowRight,
  CalendarOff,
  Clock,
  Droplets,
  Dumbbell,
  Flame,
  Play,
  Sliders,
  Smartphone,
  Sparkles,
  TrendingUp,
  Wand2,
  Watch,
  Waves,
  X,
  Zap,
} from 'lucide-react';
import { buildExerciseMap, EQUIPMENT, EXERCISES, PROGRAMS } from '@/data/catalog';
import { isExerciseAvailable } from '@/engines/equipment';
import { detectStressOrIllnessSignal } from '@/engines/healthSafety';
import { detectDeloadNeed, getMesocyclePrescription } from '@/engines/mesocycle';
import { calculateMuscleRecovery, recommendBestNextDay } from '@/engines/recovery';
import { calculateSEReadiness } from '@/engines/seReadiness';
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
  onUpdateMesocycle,
  onAddCardioRecoveryLog,
  onUpdateWatchReadiness,
}) => {
  const [swimLapsInput, setSwimLapsInput] = useState(12);
  const [recoveryNotice, setRecoveryNotice] = useState<string | null>(null);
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
            setRecoveryNotice('+4 dk HIIT Tabata kaydedildi ✓');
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
  const nextDay = activeProgram.days[dayIdx];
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
  const todayCalories = todayEntries.reduce((s, n) => s + n.calories, 0);
  const todayProtein = todayEntries.reduce((s, n) => s + n.proteinG, 0);
  const todayWater = state.waterByDate[today] ?? 0;

  const calPct = Math.min(100, Math.round((todayCalories / state.nutritionTargets.calories) * 100));
  const proPct = Math.min(100, Math.round((todayProtein / state.nutritionTargets.proteinG) * 100));
  const watPct = Math.min(100, Math.round((todayWater / state.nutritionTargets.waterMl) * 100));

  return (
    <div className="space-y-5">
      {/* Header greeting */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <p className="text-xs font-medium uppercase tracking-widest text-emerald-400">
            DemirFit · Kişisel Komuta Merkezi
          </p>
          <h1 className="mt-1 text-2xl font-bold tracking-tight text-white sm:text-3xl">
            Bugünkü Antrenmanına Hazır mısın?
          </h1>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => onNavigate('profile')}
            className="flex items-center gap-1.5 rounded-xl border border-[#232736] bg-[#12141c] px-3 py-2 text-xs font-medium text-slate-300 hover:border-emerald-500/50 hover:text-white transition"
          >
            <Sliders className="h-3.5 w-3.5 text-emerald-400" />
            <span>{activeGym.name}</span>
            <span className="rounded-md bg-[#1d2130] px-1.5 py-0.5 text-[10px] text-emerald-300">
              {activeGym.availableEquipmentIds.length} alet
            </span>
          </button>
          <button
            type="button"
            onClick={onOpenGenerator}
            className="flex items-center gap-1.5 rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-3 py-2 text-xs font-semibold text-emerald-300 hover:bg-emerald-500/20 transition"
          >
            <Wand2 className="h-3.5 w-3.5" />
            Program Üret
          </button>
        </div>
      </div>

      {isClosedToday && (
        <div className="flex items-center gap-2 rounded-2xl border border-rose-500/35 bg-rose-500/10 px-4 py-3 text-xs text-rose-200">
          <CalendarOff className="h-4 w-4 shrink-0 text-rose-400" />
          <span>
            <strong>Bugün {todayWeekday}:</strong> {activeGym.name} temizlik/bakım nedeniyle kapalı görünüyor ({activeGym.hours}). Ev profilini seçebilir veya dinlenme günü yapabilirsin.
          </span>
        </div>
      )}

      {showPwaHint && (
        <div className="flex items-center justify-between gap-3 rounded-2xl border border-sky-500/30 bg-sky-500/10 px-4 py-2.5 text-xs text-sky-200">
          <div className="flex items-center gap-2">
            <Smartphone className="h-4 w-4 shrink-0 text-sky-400" />
            <span>
              <strong>iPhone&apos;da tam ekran uygulama gibi kullan:</strong> Safari <em>Paylaş</em> → <em>Ana Ekrana Ekle</em>. Çevrimdışı da çalışır.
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
            className="rounded-lg p-1 text-sky-300/70 hover:bg-sky-500/20 hover:text-white"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>
      )}

      {/* Hero Next Workout Card */}
      <div className="relative overflow-hidden rounded-3xl border border-[#232736] bg-gradient-to-br from-[#141926] via-[#12141c] to-[#0d1512] p-5 sm:p-6">
        <div className="pointer-events-none absolute -right-12 -top-12 h-52 w-52 rounded-full bg-emerald-500/10 blur-3xl" />
        <div className="relative flex flex-col gap-5 lg:flex-row lg:items-center lg:justify-between">
          <div className="space-y-3">
            <div className="flex flex-wrap items-center gap-2">
              <span className="rounded-full bg-emerald-500/15 px-3 py-1 text-[11px] font-semibold text-emerald-300 border border-emerald-500/30">
                {activeProgram.name}
              </span>
              <span className="flex items-center gap-1 text-xs text-slate-400">
                <Clock className="h-3.5 w-3.5" />~{nextDay.estimatedMinutes} dk
              </span>
              <span className="flex items-center gap-1 text-xs text-slate-400">
                <Dumbbell className="h-3.5 w-3.5" />
                {nextDay.exercises.length} hareket
              </span>
            </div>

            <div>
              <h2 className="text-xl font-bold text-white sm:text-2xl">{nextDay.name}</h2>
              <p className="mt-1 text-sm text-slate-400">Hedef: {nextDay.focus}</p>
              {nextDay.recoveryTip && (
                <p className="mt-1 text-xs text-sky-300">{nextDay.recoveryTip}</p>
              )}
            </div>

            {unavailableCount > 0 && (
              <div className="inline-flex items-center gap-2 rounded-xl border border-amber-500/30 bg-amber-500/10 px-3 py-1.5 text-xs text-amber-200">
                <Sparkles className="h-3.5 w-3.5 text-amber-400" />
                Salon profilinde eksik {unavailableCount} alet var — başlarken tek tıkla alternatif önerilir.
              </div>
            )}

            {/* Quick exercise preview chips */}
            <div className="flex flex-wrap gap-1.5 pt-1">
              {nextDay.exercises.map((pe) => {
                const ex = exerciseMap[pe.exerciseId];
                if (!ex) return null;
                const avail = isExerciseAvailable(ex, availableSet);
                return (
                  <button
                    key={pe.exerciseId}
                    type="button"
                    onClick={() => onOpenExerciseDetail(ex.id)}
                    className={`rounded-lg border px-2.5 py-1 text-[11px] transition hover:border-emerald-400/60 ${
                      avail
                        ? 'border-[#262b3d] bg-[#181c28] text-slate-200'
                        : 'border-amber-500/30 bg-amber-500/10 text-amber-200'
                    }`}
                  >
                    {ex.name.split('(')[0].trim()} · {pe.targetSets}×{pe.targetReps}
                  </button>
                );
              })}
            </div>
          </div>

          <div className="flex flex-col gap-2.5 sm:flex-row lg:flex-col lg:min-w-[210px]">
            {state.activeWorkout ? (
              <button
                type="button"
                onClick={() => onNavigate('workout')}
                className="flex items-center justify-center gap-2 rounded-2xl bg-emerald-400 px-5 py-3.5 text-sm font-bold text-[#090a0f] shadow-lg shadow-emerald-500/20 hover:bg-emerald-300 transition active:scale-[0.98]"
              >
                <Zap className="h-4 w-4 fill-current" />
                Aktif Antrenmana Dön
              </button>
            ) : (
              <button
                type="button"
                onClick={() => onStartDay(activeProgram.id, nextDay)}
                className="flex items-center justify-center gap-2 rounded-2xl bg-emerald-400 px-5 py-3.5 text-sm font-bold text-[#090a0f] shadow-lg shadow-emerald-500/20 hover:bg-emerald-300 transition active:scale-[0.98]"
              >
                <Play className="h-4 w-4 fill-current" />
                Antrenmanı Başlat
              </button>
            )}
            <button
              type="button"
              onClick={onOpenWatch}
              className="flex items-center justify-center gap-2 rounded-2xl border border-[#2b3145] bg-[#171b26] px-5 py-3 text-sm font-semibold text-slate-200 hover:border-emerald-400/50 transition"
            >
              <Watch className="h-4 w-4 text-emerald-400" />
              Apple Watch Simülatör
            </button>
          </div>
        </div>
      </div>

      {/* KPI Grid */}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <div className="rounded-2xl border border-[#232736] bg-[#12141c] p-4">
          <div className="flex items-center justify-between text-xs text-slate-400">
            <span>Bu Hafta</span>
            <Flame className="h-4 w-4 text-orange-400" />
          </div>
          <div className="mt-2 font-mono text-2xl font-bold text-white">
            {weeklyWorkouts} <span className="text-sm font-normal text-slate-400">gün</span>
          </div>
          <p className="mt-1 text-[11px] text-slate-500">Toplam {state.sessions.length} kayıtlı seans</p>
        </div>

        <div className="rounded-2xl border border-[#232736] bg-[#12141c] p-4">
          <div className="flex items-center justify-between text-xs text-slate-400">
            <span>Optimal Kas</span>
            <TrendingUp className="h-4 w-4 text-emerald-400" />
          </div>
          <div className="mt-2 font-mono text-2xl font-bold text-white">
            {optimalMuscles} <span className="text-sm font-normal text-slate-400">/ 17</span>
          </div>
          <button
            type="button"
            onClick={() => onNavigate('progress')}
            className="mt-1 inline-flex items-center gap-1 text-[11px] text-emerald-400 hover:underline"
          >
            Hacim haritasını aç <ArrowRight className="h-3 w-3" />
          </button>
        </div>

        <div className="rounded-2xl border border-[#232736] bg-[#12141c] p-4">
          <div className="flex items-center justify-between text-xs text-slate-400">
            <span>Protein</span>
            <span className="font-mono text-[11px] text-emerald-400">{proPct}%</span>
          </div>
          <div className="mt-2 font-mono text-2xl font-bold text-white">
            {todayProtein}
            <span className="text-sm font-normal text-slate-400"> / {state.nutritionTargets.proteinG}g</span>
          </div>
          <div className="mt-2 h-1.5 w-full rounded-full bg-[#1e2230] overflow-hidden">
            <div className="h-full rounded-full bg-emerald-400 transition-all" style={{ width: `${proPct}%` }} />
          </div>
        </div>

        <div className="rounded-2xl border border-[#232736] bg-[#12141c] p-4">
          <div className="flex items-center justify-between text-xs text-slate-400">
            <span>Su Takibi</span>
            <Droplets className="h-4 w-4 text-sky-400" />
          </div>
          <div className="mt-2 font-mono text-2xl font-bold text-white">
            {(todayWater / 1000).toFixed(2)}
            <span className="text-sm font-normal text-slate-400"> / {(state.nutritionTargets.waterMl / 1000).toFixed(1)}L</span>
          </div>
          <div className="mt-2 h-1.5 w-full rounded-full bg-[#1e2230] overflow-hidden">
            <div className="h-full rounded-full bg-sky-400 transition-all" style={{ width: `${watPct}%` }} />
          </div>
        </div>
      </div>

      {/* Apple Watch SE Morning Readiness Card */}
      <div className="rounded-2xl border border-cyan-500/30 bg-gradient-to-r from-cyan-500/10 via-[#12141c] to-[#12141c] p-4 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2.5">
            <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-cyan-500/15 border border-cyan-500/35 font-mono text-sm font-bold text-cyan-300">
              {seReadiness.score}
            </div>
            <div>
              <div className="flex flex-wrap items-center gap-1.5 text-xs font-bold text-white">
                <Watch className="h-3.5 w-3.5 text-cyan-400" />
                <span>Watch SE Sabah Hazırlık</span>
                <span className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${
                  seReadiness.tier === 'Tam Yük'
                    ? 'bg-emerald-500/20 text-emerald-300'
                    : seReadiness.tier === 'Kontrollü'
                    ? 'bg-amber-500/20 text-amber-300'
                    : 'bg-rose-500/20 text-rose-300'
                }`}>
                  {seReadiness.tier} (%{Math.round(seReadiness.loadMultiplier * 100)})
                </span>
              </div>
              <p className="text-[11px] text-slate-400">
                HRV {readinessData.hrvMs} ms · Dinlenme {readinessData.restingHrBpm} BPM · Uyku {readinessData.sleepHours} sa
              </p>
            </div>
          </div>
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
                className="rounded-xl border border-[#2a3042] bg-[#181b26] px-2.5 py-1.5 text-[11px] font-semibold text-slate-200 hover:border-cyan-400/50"
              >
                {editingReadiness ? 'Kapat' : 'Veri Gir'}
              </button>
            )}
            <button
              type="button"
              onClick={onOpenWatch}
              className="rounded-xl bg-cyan-400/20 border border-cyan-500/40 px-2.5 py-1.5 text-[11px] font-bold text-cyan-200 hover:bg-cyan-400/30"
            >
              SE Pro Aç
            </button>
          </div>
        </div>
        <p className="text-[11px] text-slate-300">{seReadiness.coachNoteTR}</p>

        {stressWarning.level !== 'normal' && (
          <div className={`rounded-xl border px-3 py-1.5 text-[10px] font-semibold ${
            stressWarning.level === 'alert'
              ? 'border-rose-500/40 bg-rose-500/10 text-rose-200'
              : 'border-amber-500/35 bg-amber-500/10 text-amber-200'
          }`}>
            <strong>{stressWarning.titleTR}:</strong> {stressWarning.adviceTR}
          </div>
        )}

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
            className="grid grid-cols-2 gap-2 pt-2 border-t border-[#232736] sm:grid-cols-4"
          >
            <label className="text-[10px] text-slate-400 space-y-1">
              <span>HRV (ms)</span>
              <input type="number" min="15" max="180" value={hrvInput} onChange={(e) => setHrvInput(Number(e.target.value))} className="w-full rounded-lg border border-[#232736] bg-[#0e1017] px-2 py-1.5 text-xs text-white" />
            </label>
            <label className="text-[10px] text-slate-400 space-y-1">
              <span>Dinlenme Nabız</span>
              <input type="number" min="35" max="120" value={rhrInput} onChange={(e) => setRhrInput(Number(e.target.value))} className="w-full rounded-lg border border-[#232736] bg-[#0e1017] px-2 py-1.5 text-xs text-white" />
            </label>
            <label className="text-[10px] text-slate-400 space-y-1">
              <span>Uyku (saat)</span>
              <input type="number" step="0.1" min="1" max="14" value={sleepInput} onChange={(e) => setSleepInput(Number(e.target.value))} className="w-full rounded-lg border border-[#232736] bg-[#0e1017] px-2 py-1.5 text-xs text-white" />
            </label>
            <div className="flex items-end">
              <button type="submit" className="w-full rounded-lg bg-cyan-400 py-1.5 text-xs font-bold text-[#090a0f]">
                Kaydet
              </button>
            </div>
          </form>
        )}
      </div>

      {/* Mesocycle + Recovery Recommendation + Berlika Quick Pool/Sauna */}
      <div className="grid gap-3 lg:grid-cols-3">
        {/* Mesocycle & Deload Card */}
        <div className="rounded-2xl border border-[#232736] bg-[#12141c] p-4 flex flex-col justify-between space-y-3">
          <div>
            <div className="flex items-center justify-between text-xs">
              <span className="font-bold text-white">Mezösiklus · Hafta {state.mesocycle.currentWeek}/{state.mesocycle.totalWeeks}</span>
              <span className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${
                state.mesocycle.isDeloadActive ? 'bg-amber-500/20 text-amber-300' : 'bg-emerald-500/15 text-emerald-300'
              }`}>
                {mesoPrescription.phaseLabel}
              </span>
            </div>
            <p className="mt-1.5 text-[11px] text-slate-400">{mesoPrescription.coachNoteTR}</p>
            {deloadSignal.recommended && !state.mesocycle.isDeloadActive && (
              <p className="mt-1.5 rounded-lg bg-amber-500/10 border border-amber-500/30 px-2 py-1 text-[10px] text-amber-200">
                {deloadSignal.reasonTR}
              </p>
            )}
          </div>
          <div className="flex gap-1.5">
            <button
              type="button"
              onClick={() =>
                onUpdateMesocycle({
                  ...state.mesocycle,
                  currentWeek: (state.mesocycle.currentWeek % state.mesocycle.totalWeeks) + 1,
                })
              }
              className="flex-1 rounded-xl border border-[#2a3042] bg-[#181b26] py-1.5 text-[11px] font-semibold text-slate-200 hover:border-emerald-400/50"
            >
              Haftayı İlerlet →
            </button>
            <button
              type="button"
              onClick={() =>
                onUpdateMesocycle({
                  ...state.mesocycle,
                  isDeloadActive: !state.mesocycle.isDeloadActive,
                })
              }
              className={`rounded-xl border px-3 py-1.5 text-[11px] font-semibold ${
                state.mesocycle.isDeloadActive
                  ? 'border-amber-400 bg-amber-500/20 text-amber-200'
                  : 'border-[#2a3042] bg-[#181b26] text-slate-300'
              }`}
            >
              {state.mesocycle.isDeloadActive ? 'Deload Açık' : 'Deload'}
            </button>
          </div>
        </div>

        {/* Recovery Recommendation */}
        <div className="rounded-2xl border border-[#232736] bg-[#12141c] p-4 flex flex-col justify-between space-y-3">
          <div>
            <div className="flex items-center justify-between text-xs">
              <span className="font-bold text-white">Kas Hazırlığına Göre Öneri</span>
              {bestDay && (
                <span className="font-mono text-[11px] font-bold text-emerald-400">%{bestDay.avgReadiness} hazır</span>
              )}
            </div>
            <p className="mt-1.5 text-sm font-semibold text-emerald-300">
              {bestDay ? bestDay.day.name : nextDay.name}
            </p>
            <p className="mt-0.5 text-[11px] text-slate-400">
              En taze kas grubu eşleşmesine göre bugün en yüksek performans alacağın gün.
            </p>
          </div>
          {bestDay && (
            <button
              type="button"
              onClick={() => onStartDay(activeProgram.id, bestDay.day)}
              className="w-full rounded-xl bg-emerald-500/15 border border-emerald-500/40 py-1.5 text-[11px] font-bold text-emerald-300 hover:bg-emerald-500/25"
            >
              Önerilen Günü Başlat
            </button>
          )}
        </div>

        {/* Berlika Quick Pool / Sauna Log */}
        <div className="rounded-2xl border border-sky-500/30 bg-[#12141c] p-4 flex flex-col justify-between space-y-2.5">
          <div>
            <div className="flex items-center justify-between text-xs">
              <span className="flex items-center gap-1.5 font-bold text-white">
                <Waves className="h-4 w-4 text-sky-400" />
                Hızlı Havuz & Sauna
              </span>
              <span className="text-[10px] text-sky-300">25m × {swimLapsInput} = {swimLapsInput * 25}m</span>
            </div>
            <div className="mt-2 flex items-center gap-2">
              <input
                type="range"
                min={4}
                max={40}
                step={2}
                value={swimLapsInput}
                onChange={(e) => setSwimLapsInput(Number(e.target.value))}
                className="flex-1 accent-sky-400"
              />
            </div>
            {recoveryNotice && (
              <p className="mt-1 text-[10px] text-emerald-300">{recoveryNotice}</p>
            )}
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
                setRecoveryNotice(`+${meters}m havuz kaydedildi ✓`);
                setTimeout(() => setRecoveryNotice(null), 2500);
              }}
              className="flex-1 rounded-xl bg-sky-400 py-1.5 text-[11px] font-bold text-[#090a0f]"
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
                setRecoveryNotice('+12 dk sauna kaydedildi ✓');
                setTimeout(() => setRecoveryNotice(null), 2500);
              }}
              className="rounded-xl bg-orange-500/20 border border-orange-500/40 px-2.5 py-1.5 text-[11px] font-bold text-orange-300"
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
                  title: 'Reformer Pilates (Berlika)',
                  durationMinutes: 45,
                  calories: 190,
                });
                setRecoveryNotice('+45 dk Reformer kaydedildi ✓');
                setTimeout(() => setRecoveryNotice(null), 2500);
              }}
              className="rounded-xl bg-violet-500/20 border border-violet-500/40 px-2.5 py-1.5 text-[11px] font-bold text-violet-200"
            >
              +45d Reformer
            </button>
            <button
              type="button"
              onClick={() => setTabataOpen((v) => !v)}
              className="rounded-xl bg-emerald-500/20 border border-emerald-500/40 px-2.5 py-1.5 text-[11px] font-bold text-emerald-200"
            >
              Tabata 4d
            </button>
          </div>
          {tabataOpen && (
            <div className="mt-2 rounded-xl border border-emerald-500/30 bg-[#0e1017] p-2.5 space-y-2 text-xs">
              <div className="flex items-center justify-between">
                <span className="font-bold text-white">
                  HIIT Tabata · Tur {tabataState.round}/8
                </span>
                <span className={`rounded px-1.5 py-0.5 text-[10px] font-bold ${
                  tabataState.phase === 'work'
                    ? 'bg-emerald-500/20 text-emerald-300'
                    : tabataState.phase === 'rest'
                    ? 'bg-amber-500/20 text-amber-300'
                    : 'bg-sky-500/20 text-sky-300'
                }`}>
                  {tabataState.labelTR}
                </span>
              </div>
              <div className="flex items-center justify-between font-mono">
                <span className="text-lg font-bold text-white">{tabataState.remainingInPhase}s</span>
                <span className="text-[10px] text-slate-400">Kalan: {tabataState.totalRemaining}s</span>
                <div className="flex gap-1">
                  <button
                    type="button"
                    onClick={() => {
                      if (tabataState.phase === 'done') setTabataSec(0);
                      setTabataRunning((r) => !r);
                    }}
                    className="rounded-lg bg-emerald-400 px-2.5 py-1 text-[10px] font-bold text-[#090a0f]"
                  >
                    {tabataRunning ? 'Duraklat' : 'Başlat'}
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setTabataRunning(false);
                      setTabataSec(0);
                    }}
                    className="rounded-lg border border-[#2a3042] px-2 py-1 text-[10px] text-slate-300"
                  >
                    Sıfırla
                  </button>
                </div>
              </div>
            </div>
          )}
        </div>
      </div>

      {/* Program Days Switcher */}
      <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5">
        <div className="flex flex-wrap items-center justify-between gap-2 mb-4">
          <div>
            <h3 className="text-base font-bold text-white">Aktif Program Günleri</h3>
            <p className="text-xs text-slate-400">{activeProgram.subtitle}</p>
          </div>
          <span className="text-xs text-slate-500">Kalori: {todayCalories} / {state.nutritionTargets.calories} kcal ({calPct}%)</span>
        </div>

        <div className="grid gap-3 md:grid-cols-2 lg:grid-cols-4">
          {activeProgram.days.map((day, idx) => (
            <div
              key={day.id}
              className={`flex flex-col justify-between rounded-2xl border p-4 transition ${
                idx === dayIdx
                  ? 'border-emerald-500/50 bg-emerald-500/5'
                  : 'border-[#232736] bg-[#0e1017] hover:border-[#343b52]'
              }`}
            >
              <div>
                <div className="flex items-center justify-between text-[11px]">
                  <span className={idx === dayIdx ? 'font-semibold text-emerald-400' : 'text-slate-500'}>
                    {idx === dayIdx ? 'Sıradaki Gün' : day.weekdayLabel || `Gün ${idx + 1}`}
                  </span>
                  <span className="text-slate-500">~{day.estimatedMinutes} dk</span>
                </div>
                <h4 className="mt-1.5 font-semibold text-white text-sm">{day.name}</h4>
                <p className="mt-0.5 text-xs text-slate-400">{day.focus}</p>
              </div>
              <button
                type="button"
                onClick={() => onStartDay(activeProgram.id, day)}
                className="mt-4 flex w-full items-center justify-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] py-2 text-xs font-semibold text-slate-200 hover:bg-emerald-400 hover:text-[#090a0f] hover:border-emerald-400 transition"
              >
                <Play className="h-3.5 w-3.5" />
                Bu Günü Başlat
              </button>
            </div>
          ))}
        </div>
      </div>

      {/* Shortcuts */}
      <div className="grid gap-3 sm:grid-cols-2">
        <button
          type="button"
          onClick={() => onNavigate('library')}
          className="flex items-center justify-between rounded-2xl border border-[#232736] bg-[#12141c] p-4 text-left hover:border-emerald-500/50 transition group"
        >
          <div>
            <h4 className="font-semibold text-white">Detaylı Alet & Hareket Ansiklopedisi</h4>
            <p className="mt-0.5 text-xs text-slate-400">
              {EQUIPMENT.length} ekipman · {EXERCISES.length + state.customExercises.length} hareket · koltuk/pim ayarı, nefes, hatalar ve animasyonlar
            </p>
          </div>
          <ArrowRight className="h-5 w-5 text-slate-500 group-hover:text-emerald-400 group-hover:translate-x-1 transition" />
        </button>

        <button
          type="button"
          onClick={onOpenGenerator}
          className="flex items-center justify-between rounded-2xl border border-[#232736] bg-[#12141c] p-4 text-left hover:border-emerald-500/50 transition group"
        >
          <div>
            <h4 className="font-semibold text-white">Başka Salon Analiz Et & Program Üret</h4>
            <p className="mt-0.5 text-xs text-slate-400">
              Berlika doğrulama listesi, yeni salon tarayıcı ve %100 uyumlu plan oluşturucu
            </p>
          </div>
          <ArrowRight className="h-5 w-5 text-slate-500 group-hover:text-emerald-400 group-hover:translate-x-1 transition" />
        </button>
      </div>
    </div>
  );
};
