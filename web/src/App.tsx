import React, { Suspense, lazy, useEffect, useState } from 'react';
import {
  Activity,
  BookOpen,
  Dumbbell,
  Home,
  Sliders,
  TrendingUp,
  Watch,
} from 'lucide-react';
import { buildExerciseMap, PROGRAMS } from '@/data/catalog';
import { speakTurkish } from '@/engines/coach';
import { getMesocyclePrescription } from '@/engines/mesocycle';
import { calculateSEReadiness } from '@/engines/seReadiness';
import { getAdjustedOverloadSuggestion } from '@/engines/smartCoach';
import { createEmptyState, createSeedState } from '@/engines/seedData';
import { buildCheckInBrief, decodeGymFromToken, type GymCheckInBrief } from '@/engines/gymSetup';
import type { BleHrConnection, JointGuard } from '@/engines/jointGuardAndBle';
import { recommendAdaptiveNextDay } from '@/engines/smartCoach';
import { decodeProgramFromToken } from '@/engines/shareProgram';
import { GymSetupWizardModal } from '@/components/GymSetupWizardModal';
import { playRestFinishedAlert, playSetCompleteClick } from '@/engines/sound';
import { loadState, saveState } from '@/engines/storage';
import { ActiveWorkoutView } from '@/views/ActiveWorkoutView';
import { DashboardView } from '@/views/DashboardView';
import type {
  AppState,
  CardioRecoveryLog,
  Exercise,
  GymCheckIn,
  GymFacility,
  MesocycleState,
  NavTab,
  Program,
  ProgramDay,
  WorkoutSession,
} from '@/types/models';

const GymQRModal = lazy(() =>
  import('@/components/GymQRModal').then((m) => ({ default: m.GymQRModal })),
);
const SwimHubModal = lazy(() =>
  import('@/components/SwimHubModal').then((m) => ({ default: m.SwimHubModal })),
);

const WatchCompanionModal = lazy(() =>
  import('@/components/WatchCompanionModal').then((m) => ({ default: m.WatchCompanionModal })),
);
const BodyNutritionView = lazy(() =>
  import('@/views/BodyNutritionView').then((m) => ({ default: m.BodyNutritionView })),
);
const EquipmentLibraryView = lazy(() =>
  import('@/views/EquipmentLibraryView').then((m) => ({ default: m.EquipmentLibraryView })),
);
const GymAnalyzerView = lazy(() =>
  import('@/views/GymAnalyzerView').then((m) => ({ default: m.GymAnalyzerView })),
);
const ProgressView = lazy(() =>
  import('@/views/ProgressView').then((m) => ({ default: m.ProgressView })),
);

export function App() {
  const [state, setState] = useState<AppState>(() => loadState());
  const [tab, setTab] = useState<NavTab>('dashboard');
  const [analysisSubTab, setAnalysisSubTab] = useState<'progress' | 'body'>('progress');
  const [gymSubTab, setGymSubTab] = useState<'gym' | 'analyze' | 'generator'>('gym');
  const [selectedExerciseId, setSelectedExerciseId] = useState<string | null>(null);
  const [watchOpen, setWatchOpen] = useState(false);
  const [wizardOpen, setWizardOpen] = useState(false);
  const [qrModalOpen, setQrModalOpen] = useState(false);
  const [qrModalMode, setQrModalMode] = useState<'scan' | 'poster'>('scan');
  const [swimHubOpen, setSwimHubOpen] = useState(false);
  const [bleHrBpm, setBleHrBpm] = useState<number | null>(null);
  const [bleDeviceName, setBleDeviceName] = useState<string | null>(null);
  const bleConnRef = React.useRef<BleHrConnection | null>(null);
  const [restRemaining, setRestRemaining] = useState(0);
  const [restFinishedPulse, setRestFinishedPulse] = useState(false);
  const [pendingImportGym, setPendingImportGym] = useState<GymFacility | null>(() => {
    try {
      const token = new URLSearchParams(window.location.search).get('importGym');
      return token ? decodeGymFromToken(token) : null;
    } catch {
      return null;
    }
  });
  const [pendingImportProgram, setPendingImportProgram] = useState<Program | null>(() => {
    try {
      const token = new URLSearchParams(window.location.search).get('importProgram');
      return token ? decodeProgramFromToken(token) : null;
    } catch {
      return null;
    }
  });

  const clearImportGymQuery = () => {
    try {
      const url = new URL(window.location.href);
      url.searchParams.delete('importGym');
      window.history.replaceState({}, '', url.toString());
    } catch {
      // ignore
    }
    setPendingImportGym(null);
  };

  const clearImportQuery = () => {
    try {
      const url = new URL(window.location.href);
      url.searchParams.delete('importProgram');
      window.history.replaceState({}, '', url.toString());
    } catch {
      // ignore
    }
    setPendingImportProgram(null);
  };

  // Persist to localStorage
  useEffect(() => {
    saveState(state);
  }, [state]);

  // Support ?machine=<equipmentId> deep link on initial load
  useEffect(() => {
    try {
      const machineId = new URLSearchParams(window.location.search).get('machine');
      if (!machineId) return;
      const match = Object.values(exerciseMap).find((e) => e.equipmentId === machineId);
      if (match) {
        setSelectedExerciseId(match.id);
        setTab('library');
      }
      const url = new URL(window.location.href);
      url.searchParams.delete('machine');
      window.history.replaceState({}, '', url.toString());
    } catch {
      // ignore
    }
  }, []);

  const handleGymCheckIn = (
    gym: GymFacility,
    isNewlyImported: boolean,
    source: GymCheckIn['source'],
  ): GymCheckInBrief => {
    const normalized = gym.name.trim().toLocaleLowerCase('tr-TR');
    const existing = state.savedGyms.find(
      (g) => g.id === gym.id || g.name.trim().toLocaleLowerCase('tr-TR') === normalized,
    );
    const resolvedGym = existing ?? gym;
    const actuallyNew = !existing && isNewlyImported;
    const nextGyms = existing ? state.savedGyms : [gym, ...state.savedGyms];
    const now = new Date();
    const checkIn: GymCheckIn = {
      id: `ci-${Date.now()}`,
      gymId: resolvedGym.id,
      gymName: resolvedGym.name,
      checkedInAt: now.toISOString(),
      dateKey: now.toISOString().slice(0, 10),
      source,
    };
    const nextCheckIns = [checkIn, ...(state.checkIns ?? [])];

    setState((prev) => ({
      ...prev,
      savedGyms: nextGyms,
      activeGymId: resolvedGym.id,
      gymProfile: {
        preset: 'custom',
        name: resolvedGym.name,
        availableEquipmentIds: [...resolvedGym.availableEquipmentIds],
      },
      checkIns: nextCheckIns,
      hasCompletedSetup: true,
    }));

    const allProgs = [...state.customPrograms, ...PROGRAMS];
    const activeProg = allProgs.find((p) => p.id === state.activeProgramId) ?? PROGRAMS[0];
    const adaptive = recommendAdaptiveNextDay(activeProg, state.sessions, state.watchSEReadiness);
    return buildCheckInBrief({
      gym: resolvedGym,
      isNewlyImported: actuallyNew,
      checkIns: nextCheckIns,
      sessions: state.sessions,
      readinessInput: state.watchSEReadiness,
      recommendedDayName: adaptive.day.name,
      recommendedDayId: adaptive.day.id,
      now,
    });
  };

  const handleBindTurnstileQr = (fingerprint: string, gymId: string): GymCheckInBrief | null => {
    const target = state.savedGyms.find((g) => g.id === gymId);
    if (!target) return null;
    setState((prev) => ({
      ...prev,
      gymQrBindings: { ...(prev.gymQrBindings ?? {}), [fingerprint]: target.id },
    }));
    return handleGymCheckIn(target, false, 'turnstile_qr');
  };

  const exerciseMap = buildExerciseMap(state.customExercises);

  // Active workout elapsed timer (1s)
  useEffect(() => {
    if (!state.activeWorkout) return;
    const id = window.setInterval(() => {
      setState((prev) =>
        prev.activeWorkout
          ? {
              ...prev,
              activeWorkout: {
                ...prev.activeWorkout,
                durationSeconds: prev.activeWorkout.durationSeconds + 1,
              },
            }
          : prev,
      );
    }, 1000);
    return () => clearInterval(id);
  }, [!!state.activeWorkout]);

  // Rest countdown timer with 10s & full next-set voice coach cues
  useEffect(() => {
    if (restRemaining <= 0) return;
    const id = window.setInterval(() => {
      setRestRemaining((prev) => {
        if (prev === 11 && state.voiceCoachEnabled) {
          speakTurkish('Son on saniye, hazırlan.');
        }
        if (prev <= 1) {
          playRestFinishedAlert();
          if (state.voiceCoachEnabled) {
            const nextExLog = state.activeWorkout?.exercises.find((e) => e.sets.some((s) => !s.completed));
            const nextSetIdx = nextExLog ? nextExLog.sets.findIndex((s) => !s.completed) : -1;
            const nextSet = nextExLog && nextSetIdx >= 0 ? nextExLog.sets[nextSetIdx] : null;
            const nextEx = nextExLog ? exerciseMap[nextExLog.exerciseId] : null;
            const nextName = nextEx?.name.split('(')[0].trim() ?? '';
            const setupNote = nextEx ? (state.exerciseNotes[nextEx.id] ?? '') : '';
            if (nextName && nextSet) {
              speakTurkish(
                `Dinlenme bitti. Sıradaki: ${nextName}, set ${nextSetIdx + 1}. Hedef ${nextSet.weight} kilo, ${nextSet.reps} tekrar.${setupNote ? ` Not: ${setupNote}.` : ''}`,
              );
            } else {
              speakTurkish('Dinlenme bitti. Yeni sete geçebilirsin.');
            }
          }
          setRestFinishedPulse(true);
          setTimeout(() => setRestFinishedPulse(false), 3500);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => clearInterval(id);
  }, [restRemaining > 0, state.voiceCoachEnabled]);

  const startRest = (seconds: number) => {
    playSetCompleteClick();
    setRestFinishedPulse(false);
    setRestRemaining(Math.max(15, seconds));
  };

  const handleStartDay = (programId: string, day: ProgramDay) => {
    const prescription = getMesocyclePrescription(state.mesocycle);
    const isDeload =
      state.mesocycle.isDeloadActive || state.mesocycle.currentWeek >= state.mesocycle.totalWeeks;
    const readiness = calculateSEReadiness(
      state.watchSEReadiness ?? {
        date: new Date().toISOString().slice(0, 10),
        hrvMs: 54,
        restingHrBpm: 58,
        sleepHours: 7.5,
        baselineHrvMs: 50,
        baselineRhrBpm: 59,
      },
    );
    const applyReadinessScale = readiness.score < 65 && !isDeload;

    const newSession: WorkoutSession = {
      id: `ws-${Date.now()}`,
      programId,
      dayId: day.id,
      name: day.name,
      startedAt: new Date().toISOString(),
      durationSeconds: 0,
      estimatedCalories: 0,
      warmupId: day.warmupId,
      cooldownId: day.cooldownId,
      exercises: day.exercises.map((pe, idx) => {
        const ex = exerciseMap[pe.exerciseId];
        const suggestion = ex ? getAdjustedOverloadSuggestion(ex, state.sessions, readiness.score) : null;
        const baseWeight = suggestion?.suggestedWeight ?? (ex?.category === 'bodyweight' ? 0 : 20);
        const defaultWeight =
          isDeload && baseWeight > 0
            ? Math.round((baseWeight * prescription.weightMultiplier) / 2.5) * 2.5
            : baseWeight;
        const targetSets = isDeload
          ? Math.max(2, Math.round(pe.targetSets * prescription.setMultiplier))
          : applyReadinessScale
          ? Math.max(2, pe.targetSets - 1)
          : pe.targetSets;
        const defaultReps = suggestion?.suggestedReps ?? (Number(pe.targetReps.match(/\d+/)?.[0]) || 10);
        const logId = `log-${idx}-${Date.now()}`;
        return {
          id: logId,
          exerciseId: pe.exerciseId,
          targetReps: pe.targetReps,
          targetRpe: isDeload ? prescription.targetRpe : pe.targetRpe,
          restSeconds: pe.restSeconds,
          supersetGroup: pe.supersetGroup,
          note: state.exerciseNotes[pe.exerciseId] ?? pe.note,
          sets: Array.from({ length: targetSets }, (_, sIdx) => ({
            id: `${logId}-s${sIdx}`,
            type: pe.supersetGroup ? 'SS' : 'N',
            weight: defaultWeight,
            reps: defaultReps,
            completed: false,
          })),
        };
      }),
    };
    setState((prev) => ({ ...prev, activeProgramId: programId, activeWorkout: newSession }));
    setTab('workout');

    if (state.voiceCoachEnabled && newSession.exercises.length > 0) {
      const first = newSession.exercises[0];
      const firstEx = exerciseMap[first.exerciseId];
      const firstSet = first.sets[0];
      if (firstEx && firstSet) {
        const note = state.exerciseNotes[firstEx.id] ?? '';
        speakTurkish(
          `${day.name} başladı. İlk hareket: ${firstEx.name.split('(')[0].trim()}. Hedef ${firstSet.weight} kilo, ${firstSet.reps} tekrar.${note ? ` Kurulum: ${note}.` : ''}`,
        );
      }
    }
  };

  const handleStartEmpty = () => {
    const newSession: WorkoutSession = {
      id: `ws-${Date.now()}`,
      name: 'Serbest Antrenman',
      startedAt: new Date().toISOString(),
      durationSeconds: 0,
      estimatedCalories: 0,
      warmupId: 'full_body',
      cooldownId: 'full_stretch',
      exercises: [],
    };
    setState((prev) => ({ ...prev, activeWorkout: newSession }));
    setTab('workout');
  };

  const handleFinishWorkout = (completed: WorkoutSession) => {
    const allPrograms = [...state.customPrograms, ...PROGRAMS];
    const prog = allPrograms.find((p) => p.id === state.activeProgramId);
    setRestRemaining(0);
    setState((prev) => ({
      ...prev,
      activeWorkout: null,
      sessions: [...prev.sessions, completed],
      nextDayIndex: prog ? (prev.nextDayIndex + 1) % prog.days.length : prev.nextDayIndex,
    }));
  };

  const handleSelectGym = (gymId: string) => {
    setState((prev) => {
      const gym = prev.savedGyms.find((g) => g.id === gymId);
      if (!gym) return prev;
      return {
        ...prev,
        activeGymId: gym.id,
        gymProfile: {
          preset: 'custom',
          name: gym.name,
          availableEquipmentIds: [...gym.availableEquipmentIds],
        },
      };
    });
  };

  const handleSaveGym = (gym: GymFacility, makeActive = true) => {
    setState((prev) => {
      const exists = prev.savedGyms.some((g) => g.id === gym.id);
      const savedGyms = exists
        ? prev.savedGyms.map((g) => (g.id === gym.id ? gym : g))
        : [gym, ...prev.savedGyms];
      return {
        ...prev,
        savedGyms,
        activeGymId: makeActive ? gym.id : prev.activeGymId,
        gymProfile: makeActive
          ? { preset: 'custom', name: gym.name, availableEquipmentIds: [...gym.availableEquipmentIds] }
          : prev.gymProfile,
      };
    });
  };

  const handleUpdateGym = (gym: GymFacility) => {
    setState((prev) => ({
      ...prev,
      savedGyms: prev.savedGyms.map((g) => (g.id === gym.id ? gym : g)),
      gymProfile:
        prev.activeGymId === gym.id
          ? { preset: 'custom', name: gym.name, availableEquipmentIds: [...gym.availableEquipmentIds] }
          : prev.gymProfile,
    }));
  };

  const handleSaveProgram = (program: Program, activateNow: boolean) => {
    setState((prev) => ({
      ...prev,
      customPrograms: [program, ...prev.customPrograms.filter((p) => p.id !== program.id)],
      activeProgramId: activateNow ? program.id : prev.activeProgramId,
      nextDayIndex: activateNow ? 0 : prev.nextDayIndex,
    }));
    if (activateNow) {
      setTab('dashboard');
    }
  };

  const handleWatchCompleteCurrentSet = (rpe?: number) => {
    if (!state.activeWorkout) return;
    let foundRest = 90;
    let updated = false;
    const nextExercises = state.activeWorkout.exercises.map((ex) => {
      if (updated) return ex;
      const idx = ex.sets.findIndex((s) => !s.completed);
      if (idx === -1) return ex;
      updated = true;
      foundRest = ex.restSeconds;
      return {
        ...ex,
        sets: ex.sets.map((s, i) =>
          i === idx
            ? { ...s, completed: true, ...(rpe !== undefined ? { rpe } : {}) }
            : s,
        ),
      };
    });
    if (updated) {
      setState((prev) =>
        prev.activeWorkout
          ? { ...prev, activeWorkout: { ...prev.activeWorkout, exercises: nextExercises } }
          : prev,
      );
      startRest(foundRest);
    }
  };

  const handleWatchAdjustCurrentSet = (deltaWeight: number, deltaReps: number) => {
    if (!state.activeWorkout) return;
    let updated = false;
    const nextExercises = state.activeWorkout.exercises.map((ex) => {
      if (updated) return ex;
      const idx = ex.sets.findIndex((s) => !s.completed);
      if (idx === -1) return ex;
      updated = true;
      return {
        ...ex,
        sets: ex.sets.map((s, i) =>
          i === idx
            ? {
                ...s,
                weight: Math.max(0, Math.round((s.weight + deltaWeight) * 10) / 10),
                reps: Math.max(0, s.reps + deltaReps),
              }
            : s,
        ),
      };
    });
    if (updated) {
      setState((prev) =>
        prev.activeWorkout
          ? { ...prev, activeWorkout: { ...prev.activeWorkout, exercises: nextExercises } }
          : prev,
      );
    }
  };

  const openExerciseDetail = (exerciseId: string) => {
    setSelectedExerciseId(exerciseId);
    setTab('library');
  };

  const openGenerator = () => {
    setGymSubTab('generator');
    setTab('profile');
  };

  const activeGym =
    state.savedGyms.find((g) => g.id === state.activeGymId) ?? state.savedGyms[0];

  const navItems: Array<{ id: NavTab; label: string; icon: React.ComponentType<{ className?: string }> }> = [
    { id: 'dashboard', label: 'Bugün', icon: Home },
    { id: 'workout', label: 'Antrenman', icon: Dumbbell },
    { id: 'library', label: 'Hareketler', icon: BookOpen },
    { id: 'progress', label: 'Analiz', icon: TrendingUp },
  ];

  const isAnalysisTab = tab === 'progress' || tab === 'body';

  return (
    <div className="min-h-screen bg-black text-[#f5f5f7]">
      <div className="mx-auto flex min-h-screen max-w-[1440px]">
        {/* Desktop Sidebar */}
        <aside className="hidden w-60 shrink-0 flex-col justify-between border-r border-white/[0.08] bg-[#060608] p-4 lg:flex sticky top-0 h-screen">
          <div>
            <div className="flex items-center gap-2.5 px-2 py-2">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-[#A6FF00] text-black">
                <Dumbbell className="h-5 w-5" />
              </div>
              <div>
                <div className="text-base font-bold tracking-tight text-white">DemirFit</div>
                <div className="text-[10px] font-medium text-[#A6FF00] truncate max-w-[140px]">
                  {activeGym.name.split('(')[0].trim()}
                </div>
              </div>
            </div>

            <nav className="mt-6 space-y-1">
              {navItems.map((item) => {
                const Icon = item.icon;
                const active = item.id === 'progress' ? isAnalysisTab : tab === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => setTab(item.id)}
                    className={`flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-semibold transition ${
                      active
                        ? 'bg-[#A6FF00]/15 text-[#A6FF00] border border-[#A6FF00]/30'
                        : 'text-zinc-400 hover:bg-[#121215] hover:text-white border border-transparent'
                    }`}
                  >
                    <Icon className="h-4 w-4" />
                    <span>{item.label}</span>
                    {item.id === 'workout' && state.activeWorkout && (
                      <span className="ml-auto h-2 w-2 rounded-full bg-[#A6FF00] animate-pulse" />
                    )}
                  </button>
                );
              })}
              <button
                type="button"
                onClick={() => {
                  setGymSubTab('gym');
                  setTab('profile');
                }}
                className={`flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-medium transition ${
                  tab === 'profile'
                    ? 'bg-[#121215] text-white border border-white/[0.12]'
                    : 'text-zinc-500 hover:bg-[#121215] hover:text-zinc-200 border border-transparent'
                }`}
              >
                <Sliders className="h-4 w-4" />
                <span>Salon & Plan</span>
              </button>
            </nav>
          </div>

          <button
            type="button"
            onClick={() => setWatchOpen((v) => !v)}
            className="flex items-center justify-between rounded-2xl border border-white/[0.08] bg-[#121215] p-3 text-left hover:border-[#A6FF00]/50 transition"
          >
            <div className="flex items-center gap-2.5">
              <Watch className="h-5 w-5 text-[#A6FF00]" />
              <div>
                <div className="text-xs font-bold text-white">Apple Watch</div>
                <div className="text-[10px] text-zinc-400">{state.activeWorkout ? 'Canlı Senkron' : 'Simülatörü Aç'}</div>
              </div>
            </div>
            <span className="h-2 w-2 rounded-full bg-[#A6FF00]" />
          </button>
        </aside>

        {/* Main Content */}
        <main className="flex-1 min-w-0 px-4 pt-safe pb-28 lg:px-8 lg:py-6 lg:pb-16">
          {/* Mobile top brand bar */}
          <div className="mb-4 flex items-center justify-between lg:hidden">
            <div className="flex items-center gap-2">
              <div className="flex h-8 w-8 items-center justify-center rounded-xl bg-[#A6FF00] text-black">
                <Dumbbell className="h-4 w-4" />
              </div>
              <div>
                <div className="text-sm font-bold text-white leading-none">DemirFit</div>
                <div className="text-[10px] text-[#A6FF00]">{activeGym.name.split('(')[0].trim()}</div>
              </div>
            </div>
            <div className="flex items-center gap-1.5">
              <button
                type="button"
                onClick={() => {
                  setGymSubTab('gym');
                  setTab('profile');
                }}
                className="rounded-xl border border-white/[0.08] bg-[#121215] px-2.5 py-2 text-[11px] font-semibold text-zinc-200 flex items-center gap-1"
              >
                <Sliders className="h-3.5 w-3.5 text-[#A6FF00]" />
                Salon
              </button>
              <button
                type="button"
                onClick={() => setWatchOpen(true)}
                className="flex items-center gap-1 rounded-xl border border-white/[0.08] bg-[#121215] px-2.5 py-2 text-xs font-semibold text-[#A6FF00]"
              >
                <Watch className="h-4 w-4" />
              </button>
            </div>
          </div>

          {pendingImportGym && (
            <div className="mb-4 flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-[#A6FF00]/45 bg-[#121215] px-4 py-3 text-xs">
              <div className="text-zinc-100">
                <strong className="text-[#A6FF00]">Paylaşılan Salon Kurulumu:</strong> {pendingImportGym.name} ({pendingImportGym.availableEquipmentIds.length} alet)
              </div>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    handleGymCheckIn(pendingImportGym, true, 'deeplink');
                    clearImportGymQuery();
                  }}
                  className="rounded-xl bg-[#A6FF00] px-3 py-1.5 font-bold text-black"
                >
                  Salonu Ekle & Aktif Yap
                </button>
                <button
                  type="button"
                  onClick={clearImportGymQuery}
                  className="rounded-xl border border-white/[0.1] bg-[#1e1e22] px-3 py-1.5 font-semibold text-zinc-300"
                >
                  Kapat
                </button>
              </div>
            </div>
          )}

          {pendingImportProgram && (
            <div className="mb-4 flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-violet-500/40 bg-violet-500/10 px-4 py-3 text-xs">
              <div className="text-violet-100">
                <strong>Paylaşılan Program Bulundu:</strong> {pendingImportProgram.name} ({pendingImportProgram.days.length} gün)
              </div>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    handleSaveProgram(pendingImportProgram, true);
                    clearImportQuery();
                  }}
                  className="rounded-xl bg-emerald-400 px-3 py-1.5 font-bold text-[#090a0f]"
                >
                  Kaydet & Aktif Yap
                </button>
                <button
                  type="button"
                  onClick={clearImportQuery}
                  className="rounded-xl border border-[#2a3042] bg-[#181b26] px-3 py-1.5 font-semibold text-slate-300"
                >
                  Kapat
                </button>
              </div>
            </div>
          )}

          {isAnalysisTab && (
            <div className="mb-4 flex gap-1.5 rounded-xl border border-white/[0.08] bg-[#121215] p-1 w-fit">
              <button
                type="button"
                onClick={() => {
                  setAnalysisSubTab('progress');
                  setTab('progress');
                }}
                className={`rounded-lg px-4 py-1.5 text-xs font-semibold transition ${
                  tab === 'progress'
                    ? 'bg-[#A6FF00] text-black'
                    : 'text-zinc-400 hover:text-white'
                }`}
              >
                Toparlanma & Performans
              </button>
              <button
                type="button"
                onClick={() => {
                  setAnalysisSubTab('body');
                  setTab('body');
                }}
                className={`rounded-lg px-4 py-1.5 text-xs font-semibold transition ${
                  tab === 'body'
                    ? 'bg-[#A6FF00] text-black'
                    : 'text-zinc-400 hover:text-white'
                }`}
              >
                Beslenme & Sağlık
              </button>
            </div>
          )}

          {tab === 'dashboard' && (
            <DashboardView
              state={state}
              onStartDay={handleStartDay}
              onNavigate={setTab}
              onOpenWatch={() => setWatchOpen(true)}
              onOpenExerciseDetail={openExerciseDetail}
              onOpenGenerator={openGenerator}
              onOpenSetupWizard={() => setWizardOpen(true)}
              onOpenQrCheckIn={() => {
                setQrModalMode('scan');
                setQrModalOpen(true);
              }}
              onOpenSwimHub={() => setSwimHubOpen(true)}
              onUpdateMesocycle={(mesocycle: MesocycleState) =>
                setState((prev) => ({ ...prev, mesocycle }))
              }
              onAddCardioRecoveryLog={(log: CardioRecoveryLog) =>
                setState((prev) => ({
                  ...prev,
                  cardioRecoveryLogs: [log, ...prev.cardioRecoveryLogs],
                }))
              }
              onUpdateWatchReadiness={(next) =>
                setState((prev) => ({ ...prev, watchSEReadiness: next }))
              }
            />
          )}

          <Suspense fallback={<div className="p-8 text-center text-xs text-slate-400">Yükleniyor...</div>}>
            {tab === 'library' && (
              <EquipmentLibraryView
                availableEquipmentIds={state.gymProfile.availableEquipmentIds}
                customExercises={state.customExercises}
                exerciseNotes={state.exerciseNotes}
                selectedExerciseId={selectedExerciseId}
                onSelectExercise={setSelectedExerciseId}
                onAddCustomExercise={(ex: Exercise) =>
                  setState((prev) => ({
                    ...prev,
                    customExercises: [ex, ...prev.customExercises],
                  }))
                }
                onUpdateCustomExercise={(ex: Exercise) =>
                  setState((prev) => ({
                    ...prev,
                    customExercises: prev.customExercises.map((item) =>
                      item.id === ex.id ? ex : item,
                    ),
                  }))
                }
                onDeleteCustomExercise={(id: string) =>
                  setState((prev) => ({
                    ...prev,
                    customExercises: prev.customExercises.filter((item) => item.id !== id),
                  }))
                }
              />
            )}

            {tab === 'workout' && (
              <ActiveWorkoutView
                state={state}
                restRemaining={restRemaining}
                restFinishedPulse={restFinishedPulse}
                voiceCoachEnabled={!!state.voiceCoachEnabled}
                onToggleVoiceCoach={() =>
                  setState((prev) => ({ ...prev, voiceCoachEnabled: !prev.voiceCoachEnabled }))
                }
                onStartDay={handleStartDay}
                onStartEmpty={handleStartEmpty}
                onUpdateWorkout={(next) => setState((prev) => ({ ...prev, activeWorkout: next }))}
                onSaveExerciseNote={(exerciseId, note) =>
                  setState((prev) => ({
                    ...prev,
                    exerciseNotes: { ...prev.exerciseNotes, [exerciseId]: note },
                  }))
                }
                onFinishWorkout={handleFinishWorkout}
                onAddWater={(ml) =>
                  setState((prev) => {
                    const d = new Date().toISOString().slice(0, 10);
                    return {
                      ...prev,
                      waterByDate: { ...prev.waterByDate, [d]: (prev.waterByDate[d] ?? 0) + ml },
                    };
                  })
                }
                onDiscardWorkout={() => {
                  setRestRemaining(0);
                  setState((prev) => ({ ...prev, activeWorkout: null }));
                }}
                onStartRest={startRest}
                onAdjustRest={(delta) => setRestRemaining((p) => Math.max(0, p + delta))}
                onSkipRest={() => setRestRemaining(0)}
                onOpenWatch={() => setWatchOpen(true)}
                onSetProgram={(programId) => setState((prev) => ({ ...prev, activeProgramId: programId, nextDayIndex: 0 }))}
                bleHrBpm={bleHrBpm}
              />
            )}

            {tab === 'progress' && (
              <ProgressView
                state={state}
                onOpenExerciseDetail={openExerciseDetail}
                onDeleteSession={(id) =>
                  setState((prev) => ({
                    ...prev,
                    sessions: prev.sessions.filter((s) => s.id !== id),
                  }))
                }
                onDeleteCardioLog={(id) =>
                  setState((prev) => ({
                    ...prev,
                    cardioRecoveryLogs: prev.cardioRecoveryLogs.filter((l) => l.id !== id),
                  }))
                }
              />
            )}

            {tab === 'body' && (
              <BodyNutritionView
                state={state}
                onAddMeasurement={(m) =>
                  setState((prev) => ({ ...prev, measurements: [...prev.measurements, m] }))
                }
                onDeleteMeasurement={(id) =>
                  setState((prev) => ({
                    ...prev,
                    measurements: prev.measurements.filter((m) => m.id !== id),
                  }))
                }
                onAddWater={(date, delta) =>
                  setState((prev) => ({
                    ...prev,
                    waterByDate: { ...prev.waterByDate, [date]: (prev.waterByDate[date] ?? 0) + delta },
                  }))
                }
                onAddMeal={(meal) =>
                  setState((prev) => ({ ...prev, nutritionEntries: [...prev.nutritionEntries, meal] }))
                }
                onDeleteMeal={(id) =>
                  setState((prev) => ({
                    ...prev,
                    nutritionEntries: prev.nutritionEntries.filter((n) => n.id !== id),
                  }))
                }
                onUpdateTargets={(nutritionTargets, userBiometrics) =>
                  setState((prev) => ({ ...prev, nutritionTargets, userBiometrics }))
                }
                onAddBloodPressure={(bp) =>
                  setState((prev) => ({
                    ...prev,
                    bloodPressureLogs: [bp, ...prev.bloodPressureLogs],
                  }))
                }
                onDeleteBloodPressure={(id) =>
                  setState((prev) => ({
                    ...prev,
                    bloodPressureLogs: prev.bloodPressureLogs.filter((b) => b.id !== id),
                  }))
                }
                onUpdateCardioHealth={(cardioHealth) =>
                  setState((prev) => ({ ...prev, cardioHealth }))
                }
              />
            )}

            {tab === 'profile' && (
              <GymAnalyzerView
                key={gymSubTab}
                state={state}
                initialSubTab={gymSubTab}
                onSelectGym={handleSelectGym}
                onSaveGym={handleSaveGym}
                onUpdateGym={handleUpdateGym}
                onSaveProgram={handleSaveProgram}
                onDeleteProgram={(programId) =>
                  setState((prev) => ({
                    ...prev,
                    customPrograms: prev.customPrograms.filter((p) => p.id !== programId),
                    activeProgramId: prev.activeProgramId === programId ? 'ppl-hypertrophy' : prev.activeProgramId,
                  }))
                }
                onLoadDemoData={() => setState(createSeedState())}
                onClearData={() => setState(createEmptyState())}
                onImportState={(next) => setState(next)}
                onOpenQrPoster={() => {
                  setQrModalMode('poster');
                  setQrModalOpen(true);
                }}
                onOpenQrScanner={() => {
                  setQrModalMode('scan');
                  setQrModalOpen(true);
                }}
                onToggleJointGuard={(guard: JointGuard) =>
                  setState((prev) => {
                    const cur = prev.jointGuards ?? [];
                    const next = cur.includes(guard) ? cur.filter((g) => g !== guard) : [...cur, guard];
                    return { ...prev, jointGuards: next };
                  })
                }
                bleHrBpm={bleHrBpm}
                bleDeviceName={bleDeviceName}
                onBleConnected={(conn) => {
                  bleConnRef.current = conn;
                  setBleDeviceName(conn.deviceName);
                }}
                onBleBpmUpdate={(bpm) => setBleHrBpm(bpm)}
                onBleDisconnected={() => {
                  bleConnRef.current?.disconnect();
                  bleConnRef.current = null;
                  setBleDeviceName(null);
                  setBleHrBpm(null);
                }}
              />
            )}
          </Suspense>
        </main>
      </div>

      {/* Floating Glass Active Workout Mini-Bar */}
      {state.activeWorkout && tab !== 'workout' && (
        <button
          type="button"
          onClick={() => setTab('workout')}
          className="fixed bottom-[72px] left-3 right-3 z-40 mx-auto flex max-w-md items-center justify-between rounded-2xl border border-[#A6FF00]/45 bg-[#121215]/85 px-4 py-2.5 text-left backdrop-blur-md shadow-2xl transition hover:border-[#A6FF00] lg:bottom-5 lg:left-auto lg:right-6 lg:w-96"
        >
          <div className="flex min-w-0 items-center gap-2.5">
            <span className="h-2 w-2 shrink-0 rounded-full bg-[#A6FF00] animate-pulse" />
            <div className="min-w-0">
              <div className="truncate text-xs font-bold text-white">{state.activeWorkout.name}</div>
              <div className="font-mono text-[10px] text-zinc-400 tabular-nums">
                {restRemaining > 0
                  ? `Dinlenme ${String(Math.floor(restRemaining / 60)).padStart(2, '0')}:${String(restRemaining % 60).padStart(2, '0')}`
                  : `${String(Math.floor(state.activeWorkout.durationSeconds / 60)).padStart(2, '0')}:${String(state.activeWorkout.durationSeconds % 60).padStart(2, '0')}`}
              </div>
            </div>
          </div>
          <span className="ml-3 shrink-0 rounded-full bg-[#A6FF00] px-3 py-1 text-[11px] font-bold text-black">
            Dön
          </span>
        </button>
      )}

      {/* Mobile Bottom Nav (4 tabs) */}
      <nav className="fixed bottom-0 left-0 right-0 z-30 flex items-center justify-around border-t border-white/[0.08] bg-black/95 px-2 pt-2 pb-safe backdrop-blur lg:hidden">
        {navItems.map((item) => {
          const Icon = item.icon;
          const active = item.id === 'progress' ? isAnalysisTab : tab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setTab(item.id)}
              className={`flex flex-col items-center gap-0.5 rounded-xl px-4 py-1 text-[10px] font-semibold transition ${
                active ? 'text-[#A6FF00]' : 'text-zinc-500'
              }`}
            >
              <div className="relative">
                <Icon className="h-5 w-5" />
                {item.id === 'workout' && state.activeWorkout && (
                  <span className="absolute -right-1 -top-1 h-2 w-2 rounded-full bg-[#A6FF00] animate-pulse" />
                )}
              </div>
              <span>{item.label}</span>
            </button>
          );
        })}
      </nav>

      {/* Universal Gym Setup Wizard */}
      {wizardOpen && (
        <GymSetupWizardModal
          initialBiometrics={state.userBiometrics}
          onClose={() => setWizardOpen(false)}
          onComplete={({ gym, program, biometrics, targets }) => {
            setState((prev) => ({
              ...prev,
              savedGyms: [gym, ...prev.savedGyms.filter((g) => g.id !== gym.id)],
              activeGymId: gym.id,
              gymProfile: {
                preset: 'custom',
                name: gym.name,
                availableEquipmentIds: [...gym.availableEquipmentIds],
              },
              customPrograms: [program, ...prev.customPrograms.filter((p) => p.id !== program.id)],
              activeProgramId: program.id,
              nextDayIndex: 0,
              userBiometrics: biometrics,
              nutritionTargets: targets,
            }));
            setWizardOpen(false);
            setTab('dashboard');
          }}
        />
      )}

      {/* Yüzme Pro Merkezi Modal */}
      {swimHubOpen && (
        <Suspense fallback={null}>
          <SwimHubModal
            open={swimHubOpen}
            state={state}
            onClose={() => setSwimHubOpen(false)}
            onAddSwimLog={(log) =>
              setState((prev) => ({
                ...prev,
                swimLogs: [log, ...(prev.swimLogs ?? [])].sort((a, b) => (b.date > a.date ? 1 : -1)),
              }))
            }
            onDeleteSwimLog={(id) =>
              setState((prev) => ({
                ...prev,
                swimLogs: (prev.swimLogs ?? []).filter((l) => l.id !== id),
              }))
            }
            onUpdatePrefs={(swimPreferences) =>
              setState((prev) => ({ ...prev, swimPreferences }))
            }
          />
        </Suspense>
      )}

      {/* Salon QR Check-In & Poster Modal */}
      {qrModalOpen && (
        <Suspense fallback={null}>
          <GymQRModal
            open={qrModalOpen}
            initialMode={qrModalMode}
            state={state}
            onClose={() => setQrModalOpen(false)}
            onGymCheckIn={handleGymCheckIn}
            onBindTurnstileQr={handleBindTurnstileQr}
            onOpenMachineExercise={(exId) => openExerciseDetail(exId)}
            onStartRecommendedDay={(dayId) => {
              const allProgs = [...state.customPrograms, ...PROGRAMS];
              const prog = allProgs.find((p) => p.id === state.activeProgramId) ?? PROGRAMS[0];
              const day = prog.days.find((d) => d.id === dayId) ?? prog.days[0];
              handleStartDay(prog.id, day);
            }}
            onOpenAnalytics={() => setTab('progress')}
            onOpenWizard={() => setWizardOpen(true)}
          />
        </Suspense>
      )}

      {/* Apple Watch Companion Modal */}
      {watchOpen && (
        <Suspense fallback={null}>
          <WatchCompanionModal
            activeWorkout={state.activeWorkout}
            availableEquipmentIds={state.gymProfile.availableEquipmentIds}
            customExercises={state.customExercises}
            exerciseNotes={state.exerciseNotes}
            watchReadiness={state.watchSEReadiness}
            restRemaining={restRemaining}
            restFinishedPulse={restFinishedPulse}
            onCompleteCurrentSet={handleWatchCompleteCurrentSet}
            onAdjustCurrentSet={handleWatchAdjustCurrentSet}
            onSkipRest={() => setRestRemaining(0)}
            onSwapCurrentExercise={(newExerciseId) => {
              if (!state.activeWorkout) return;
              const targetIdx = state.activeWorkout.exercises.findIndex((ex) => ex.sets.some((s) => !s.completed));
              if (targetIdx === -1) return;
              const newEx = exerciseMap[newExerciseId];
              if (!newEx) return;
              const nextExercises = state.activeWorkout.exercises.map((ex, i) =>
                i === targetIdx
                  ? { ...ex, exerciseId: newExerciseId, restSeconds: newEx.defaultRestSeconds }
                  : ex,
              );
              setState((prev) =>
                prev.activeWorkout ? { ...prev, activeWorkout: { ...prev.activeWorkout, exercises: nextExercises } } : prev,
              );
            }}
            onClose={() => setWatchOpen(false)}
          />
        </Suspense>
      )}
    </div>
  );
}

export default App;
