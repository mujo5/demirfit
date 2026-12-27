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
import { getOverloadSuggestion } from '@/engines/overload';
import { createEmptyState, createSeedState } from '@/engines/seedData';
import { decodeProgramFromToken } from '@/engines/shareProgram';
import { playRestFinishedAlert, playSetCompleteClick } from '@/engines/sound';
import { loadState, saveState } from '@/engines/storage';
import { ActiveWorkoutView } from '@/views/ActiveWorkoutView';
import { DashboardView } from '@/views/DashboardView';
import type {
  AppState,
  CardioRecoveryLog,
  Exercise,
  GymFacility,
  MesocycleState,
  NavTab,
  Program,
  ProgramDay,
  WorkoutSession,
} from '@/types/models';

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
  const [gymSubTab, setGymSubTab] = useState<'gym' | 'analyze' | 'generator'>('gym');
  const [selectedExerciseId, setSelectedExerciseId] = useState<string | null>(null);
  const [watchOpen, setWatchOpen] = useState(false);
  const [restRemaining, setRestRemaining] = useState(0);
  const [restFinishedPulse, setRestFinishedPulse] = useState(false);
  const [pendingImportProgram, setPendingImportProgram] = useState<Program | null>(() => {
    try {
      const token = new URLSearchParams(window.location.search).get('importProgram');
      return token ? decodeProgramFromToken(token) : null;
    } catch {
      return null;
    }
  });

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

  // Rest countdown timer
  useEffect(() => {
    if (restRemaining <= 0) return;
    const id = window.setInterval(() => {
      setRestRemaining((prev) => {
        if (prev <= 1) {
          playRestFinishedAlert();
          if (state.voiceCoachEnabled) {
            const nextEx = state.activeWorkout?.exercises.find((e) => e.sets.some((s) => !s.completed));
            const nextName = nextEx ? exerciseMap[nextEx.exerciseId]?.name.split('(')[0].trim() : '';
            speakTurkish(nextName ? `Dinlenme bitti. Sıradaki hareket: ${nextName}.` : 'Dinlenme bitti. Yeni sete geçebilirsin.');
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
        const suggestion = ex ? getOverloadSuggestion(ex, state.sessions) : null;
        const baseWeight = suggestion?.suggestedWeight ?? (ex?.category === 'bodyweight' ? 0 : 20);
        const defaultWeight =
          isDeload && baseWeight > 0
            ? Math.round((baseWeight * prescription.weightMultiplier) / 2.5) * 2.5
            : baseWeight;
        const targetSets = isDeload
          ? Math.max(2, Math.round(pe.targetSets * prescription.setMultiplier))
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
    { id: 'library', label: 'Aletler', icon: BookOpen },
    { id: 'workout', label: 'Antrenman', icon: Dumbbell },
    { id: 'progress', label: 'İlerleme', icon: TrendingUp },
    { id: 'body', label: 'Vücut', icon: Activity },
    { id: 'profile', label: 'Salon & Plan', icon: Sliders },
  ];

  return (
    <div className="min-h-screen bg-[#090a0f] text-slate-100">
      <div className="mx-auto flex min-h-screen max-w-[1440px]">
        {/* Desktop Sidebar */}
        <aside className="hidden w-60 shrink-0 flex-col justify-between border-r border-[#1b1f2d] bg-[#0c0e15] p-4 lg:flex sticky top-0 h-screen">
          <div>
            <div className="flex items-center gap-2.5 px-2 py-2">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-emerald-400 text-[#090a0f]">
                <Dumbbell className="h-5 w-5" />
              </div>
              <div>
                <div className="text-base font-bold tracking-tight text-white">DemirFit</div>
                <div className="text-[10px] font-medium text-emerald-400 truncate max-w-[140px]">
                  {activeGym.name.split('(')[0].trim()}
                </div>
              </div>
            </div>

            <nav className="mt-6 space-y-1">
              {navItems.map((item) => {
                const Icon = item.icon;
                const active = tab === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      if (item.id === 'profile') setGymSubTab('gym');
                      setTab(item.id);
                    }}
                    className={`flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-medium transition ${
                      active
                        ? 'bg-emerald-500/15 text-emerald-300 border border-emerald-500/30'
                        : 'text-slate-400 hover:bg-[#151822] hover:text-white border border-transparent'
                    }`}
                  >
                    <Icon className="h-4 w-4" />
                    <span>{item.label}</span>
                    {item.id === 'workout' && state.activeWorkout && (
                      <span className="ml-auto h-2 w-2 rounded-full bg-emerald-400 animate-pulse" />
                    )}
                  </button>
                );
              })}
            </nav>
          </div>

          <button
            type="button"
            onClick={() => setWatchOpen((v) => !v)}
            className="flex items-center justify-between rounded-2xl border border-[#232736] bg-[#12141c] p-3 text-left hover:border-emerald-400/50 transition"
          >
            <div className="flex items-center gap-2.5">
              <Watch className="h-5 w-5 text-emerald-400" />
              <div>
                <div className="text-xs font-bold text-white">Apple Watch</div>
                <div className="text-[10px] text-slate-400">{state.activeWorkout ? 'Canlı Senkron' : 'Simülatörü Aç'}</div>
              </div>
            </div>
            <span className="h-2 w-2 rounded-full bg-emerald-400" />
          </button>
        </aside>

        {/* Main Content */}
        <main className="flex-1 min-w-0 px-4 pt-safe pb-24 lg:px-8 lg:py-6 lg:pb-10">
          {/* Mobile top brand bar */}
          <div className="mb-4 flex items-center justify-between lg:hidden">
            <div className="flex items-center gap-2">
              <div className="flex h-8 w-8 items-center justify-center rounded-xl bg-emerald-400 text-[#090a0f]">
                <Dumbbell className="h-4 w-4" />
              </div>
              <div>
                <div className="text-sm font-bold text-white leading-none">DemirFit</div>
                <div className="text-[10px] text-emerald-400">{activeGym.name.split('(')[0].trim()}</div>
              </div>
            </div>
            <div className="flex items-center gap-1.5">
              <button
                type="button"
                onClick={() => {
                  setGymSubTab('gym');
                  setTab('profile');
                }}
                className="rounded-xl border border-[#232736] bg-[#12141c] px-2.5 py-2 text-[11px] font-semibold text-slate-200 flex items-center gap-1"
              >
                <Sliders className="h-3.5 w-3.5 text-emerald-400" />
                Salon
              </button>
              <button
                type="button"
                onClick={() => setWatchOpen(true)}
                className="flex items-center gap-1 rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-2.5 py-2 text-xs font-semibold text-emerald-300"
              >
                <Watch className="h-4 w-4" />
              </button>
            </div>
          </div>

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

          {state.activeWorkout && tab !== 'workout' && (
            <button
              type="button"
              onClick={() => setTab('workout')}
              className="mb-4 flex w-full items-center justify-between rounded-2xl border border-emerald-500/40 bg-emerald-500/10 px-4 py-2.5 text-left text-xs transition hover:bg-emerald-500/20"
            >
              <span className="flex items-center gap-2 font-semibold text-emerald-200 truncate">
                <span className="h-2 w-2 shrink-0 rounded-full bg-emerald-400 animate-pulse" />
                <span className="truncate">Aktif Antrenman: {state.activeWorkout.name}</span>
                <span className="font-mono text-emerald-300 shrink-0">
                  {String(Math.floor(state.activeWorkout.durationSeconds / 60)).padStart(2, '0')}:
                  {String(state.activeWorkout.durationSeconds % 60).padStart(2, '0')}
                </span>
              </span>
              <span className="ml-2 shrink-0 font-bold text-emerald-300">Antrenmana Dön →</span>
            </button>
          )}

          {tab === 'dashboard' && (
            <DashboardView
              state={state}
              onStartDay={handleStartDay}
              onNavigate={setTab}
              onOpenWatch={() => setWatchOpen(true)}
              onOpenExerciseDetail={openExerciseDetail}
              onOpenGenerator={openGenerator}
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
              />
            )}
          </Suspense>
        </main>
      </div>

      {/* Mobile Bottom Nav (5 tabs) */}
      <nav className="fixed bottom-0 left-0 right-0 z-30 flex items-center justify-around border-t border-[#1e2230] bg-[#0c0e15]/95 px-2 pt-2 pb-safe backdrop-blur lg:hidden">
        {navItems.slice(0, 5).map((item) => {
          const Icon = item.icon;
          const active = tab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setTab(item.id)}
              className={`flex flex-col items-center gap-0.5 rounded-xl px-3 py-1 text-[10px] font-medium transition ${
                active ? 'text-emerald-400' : 'text-slate-500'
              }`}
            >
              <div className="relative">
                <Icon className="h-5 w-5" />
                {item.id === 'workout' && state.activeWorkout && (
                  <span className="absolute -right-1 -top-1 h-2 w-2 rounded-full bg-emerald-400 animate-pulse" />
                )}
              </div>
              <span>{item.label}</span>
            </button>
          );
        })}
      </nav>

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
