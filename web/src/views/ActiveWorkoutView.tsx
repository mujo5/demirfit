import React, { useMemo, useState } from 'react';
import {
  ArrowDown,
  ArrowLeftRight,
  ArrowUp,
  Calculator,
  Camera,
  Check,
  ChevronDown,
  ChevronUp,
  Copy,
  Download,
  Droplets,
  ExternalLink,
  Flame,
  Image as ImageIcon,
  Link2,
  Mic,
  MicOff,
  Play,
  Plus,
  Search,
  Settings2,
  SkipForward,
  Sun,
  Timer,
  Trash2,
  Trophy,
  Volume2,
  VolumeX,
  Watch,
  X,
} from 'lucide-react';
import {
  buildExerciseMap,
  COOLDOWN_MAP,
  EQUIPMENT_MAP,
  getAllExercises,
  PROGRAMS,
  SET_TYPE_META,
  WARMUP_MAP,
} from '@/data/catalog';
import { acquireWakeLock, isWakeLockSupported, releaseWakeLock, speakTurkish } from '@/engines/coach';
import { findAlternatives, isExerciseAvailable } from '@/engines/equipment';
import { buildAppleShortcutRunUrl, downloadTextFile, exportSessionsCSV } from '@/engines/exportIntegrations';
import { estimateWorkoutHydrationMl, evaluateBloodPressure } from '@/engines/healthSafety';
import { calculatePlates, estimated1RM, getOverloadSuggestion } from '@/engines/overload';
import { downloadWorkoutShareCardPNG } from '@/engines/shareCard';
import { playRestFinishedAlert, playSetCompleteClick } from '@/engines/sound';
import { buildAppleHealthShortcutPayload } from '@/engines/storage';
import { calculatePersonalRecords, calculateSessionTonnage } from '@/engines/volume';
import { Exercise3DViewer } from '@/components/Exercise3DViewer';
import { recommendedFormMode } from '@/engines/formPoseAnalyzer';
import { isWebSpeechRecognitionSupported, parseTurkishWorkoutCommand } from '@/engines/voiceCommandParser';

const CameraFormAnalyzerModal = React.lazy(() =>
  import('@/components/CameraFormAnalyzerModal').then((m) => ({ default: m.CameraFormAnalyzerModal })),
);
import type {
  AppState,
  ExerciseLog,
  ProgramDay,
  SetType,
  WorkoutSession,
  WorkoutSetLog,
} from '@/types/models';

interface ActiveWorkoutViewProps {
  state: AppState;
  restRemaining: number;
  restFinishedPulse: boolean;
  voiceCoachEnabled: boolean;
  onToggleVoiceCoach: () => void;
  onStartDay: (programId: string, day: ProgramDay) => void;
  onStartEmpty: () => void;
  onUpdateWorkout: (next: WorkoutSession) => void;
  onSaveExerciseNote: (exerciseId: string, note: string) => void;
  onFinishWorkout: (completed: WorkoutSession) => void;
  onAddWater?: (ml: number) => void;
  onDiscardWorkout: () => void;
  onStartRest: (seconds: number) => void;
  onAdjustRest: (delta: number) => void;
  onSkipRest: () => void;
  onOpenWatch: () => void;
  onSetProgram: (programId: string) => void;
  bleHrBpm?: number | null;
}

const SET_TYPES: SetType[] = ['N', 'W', 'D', 'SS', 'F'];

function fmtSec(sec: number): string {
  const m = Math.floor(sec / 60);
  const s = sec % 60;
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
}

export const ActiveWorkoutView: React.FC<ActiveWorkoutViewProps> = ({
  state,
  restRemaining,
  restFinishedPulse,
  voiceCoachEnabled,
  onToggleVoiceCoach,
  onStartDay,
  onStartEmpty,
  onUpdateWorkout,
  onSaveExerciseNote,
  onFinishWorkout,
  onAddWater,
  onDiscardWorkout,
  onStartRest,
  onAdjustRest,
  onSkipRest,
  onOpenWatch,
  onSetProgram,
  bleHrBpm,
}) => {
  const [warmupOpen, setWarmupOpen] = useState(false);
  const [checkedWarmups, setCheckedWarmups] = useState<Record<string, boolean>>({});
  const [wakeLockActive, setWakeLockActive] = useState(false);
  const [formCamOpen, setFormCamOpen] = useState(false);
  const [voiceListening, setVoiceListening] = useState(false);
  const [voiceNotice, setVoiceNotice] = useState<string | null>(null);
  const recognitionRef = React.useRef<{ stop: () => void } | null>(null);
  const [focusMode, setFocusMode] = useState(false);
  const [focusIdx, setFocusIdx] = useState(0);
  const [openSetupIds, setOpenSetupIds] = useState<Record<string, boolean>>({});
  const [swapTargetLogId, setSwapTargetLogId] = useState<string | null>(null);
  const [plateWeight, setPlateWeight] = useState<number | null>(null);
  const [addExerciseOpen, setAddExerciseOpen] = useState(false);
  const [addExSearch, setAddExSearch] = useState('');
  const [addExOnlyAvailable, setAddExOnlyAvailable] = useState(true);
  const [finishedSummary, setFinishedSummary] = useState<{
    session: WorkoutSession;
    tonnage: number;
    newPrNames: string[];
  } | null>(null);
  const [copiedShortcut, setCopiedShortcut] = useState(false);
  const [addedHydration, setAddedHydration] = useState(false);
  const [showShortcutGuide, setShowShortcutGuide] = useState(false);
  const [activeStretchName, setActiveStretchName] = useState<string | null>(null);
  const [stretchRemaining, setStretchRemaining] = useState(0);
  const [completedStretches, setCompletedStretches] = useState<Record<string, boolean>>({});

  React.useEffect(() => {
    if (!activeStretchName || stretchRemaining <= 0) return;
    const id = window.setInterval(() => {
      setStretchRemaining((prev) => {
        if (prev <= 1) {
          playRestFinishedAlert();
          if (voiceCoachEnabled) speakTurkish(`${activeStretchName} tamamlandı.`);
          setCompletedStretches((c) => ({ ...c, [activeStretchName]: true }));
          setActiveStretchName(null);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => clearInterval(id);
  }, [activeStretchName, stretchRemaining, voiceCoachEnabled]);

  const toggleWakeLock = async () => {
    if (wakeLockActive) {
      await releaseWakeLock();
      setWakeLockActive(false);
    } else {
      const ok = await acquireWakeLock();
      setWakeLockActive(ok);
    }
  };

  const availableSet = useMemo(
    () => new Set(state.gymProfile.availableEquipmentIds),
    [state.gymProfile.availableEquipmentIds],
  );
  const allExercises = useMemo(
    () => getAllExercises(state.customExercises),
    [state.customExercises],
  );
  const exerciseMap = useMemo(
    () => buildExerciseMap(state.customExercises),
    [state.customExercises],
  );

  // If user just finished a workout, show summary + cooldown guide
  if (finishedSummary) {
    const cooldown = finishedSummary.session.cooldownId
      ? COOLDOWN_MAP[finishedSummary.session.cooldownId]
      : COOLDOWN_MAP.full_stretch;

    const handleCopyHealthPayload = () => {
      const payload = buildAppleHealthShortcutPayload(finishedSummary.session);
      navigator.clipboard?.writeText(JSON.stringify(payload, null, 2)).catch(() => {});
      setCopiedShortcut(true);
      setTimeout(() => setCopiedShortcut(false), 2500);
    };

    return (
      <div className="space-y-5">
        <div className="rounded-3xl border border-[#A6FF00]/45 bg-gradient-to-br from-emerald-500/15 via-[#12141c] to-[#12141c] p-6 text-center">
          <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-[#A6FF00] text-[#090a0f]">
            <Trophy className="h-7 w-7" />
          </div>
          <h1 className="mt-3 text-2xl font-bold text-white">Antrenman Tamamlandı!</h1>
          <p className="mt-1 text-sm text-slate-300">{finishedSummary.session.name}</p>

          <div className="mt-5 grid grid-cols-3 gap-3">
            <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-3">
              <div className="text-[11px] text-slate-400">Süre</div>
              <div className="mt-1 font-mono text-lg font-bold text-white">
                {Math.max(1, Math.round(finishedSummary.session.durationSeconds / 60))} dk
              </div>
            </div>
            <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-3">
              <div className="text-[11px] text-slate-400">Tonaj</div>
              <div className="mt-1 font-mono text-lg font-bold text-[#A6FF00]">
                {finishedSummary.tonnage.toLocaleString('tr-TR')} kg
              </div>
            </div>
            <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-3">
              <div className="text-[11px] text-slate-400">Tahmini Kalori</div>
              <div className="mt-1 font-mono text-lg font-bold text-orange-400">
                {finishedSummary.session.estimatedCalories} kcal
              </div>
            </div>
          </div>

          {finishedSummary.newPrNames.length > 0 && (
            <div className="mt-4 rounded-2xl border border-amber-500/30 bg-amber-500/10 p-3 text-xs text-amber-200">
              <strong>Yeni Kişisel Rekor (PR)!</strong> {finishedSummary.newPrNames.join(', ')}
            </div>
          )}

          <div className="mt-5 flex flex-wrap justify-center gap-2">
            {onAddWater && (() => {
              const durationMin = Math.max(1, Math.round(finishedSummary.session.durationSeconds / 60));
              const recMl = estimateWorkoutHydrationMl(durationMin, finishedSummary.session.avgHeartRate ?? 134, 0);
              return (
                <button
                  type="button"
                  disabled={addedHydration}
                  onClick={() => {
                    onAddWater(recMl);
                    setAddedHydration(true);
                  }}
                  className={`flex items-center gap-1.5 rounded-xl px-4 py-2.5 text-xs font-bold ${
                    addedHydration
                      ? 'bg-cyan-500/20 border border-cyan-500/40 text-cyan-200'
                      : 'bg-cyan-400 text-[#090a0f] hover:bg-cyan-300'
                  }`}
                >
                  <Droplets className="h-3.5 w-3.5" />
                  {addedHydration ? `+${recMl} ml Suya Eklendi ✓` : `Önerilen Su: +${recMl} ml`}
                </button>
              );
            })()}
            <button
              type="button"
              onClick={() =>
                downloadWorkoutShareCardPNG(
                  finishedSummary.session,
                  state.gymProfile.name,
                  finishedSummary.newPrNames,
                  state.customExercises,
                )
              }
              className="flex items-center gap-1.5 rounded-xl bg-emerald-500/20 border border-[#A6FF00]/45 px-4 py-2.5 text-xs font-bold text-emerald-200 hover:bg-emerald-500/30"
            >
              <ImageIcon className="h-3.5 w-3.5" />
              Paylaşım Kartı (PNG)
            </button>
            <a
              href={buildAppleShortcutRunUrl(finishedSummary.session)}
              className="flex items-center gap-1.5 rounded-xl bg-sky-400 px-4 py-2.5 text-xs font-bold text-[#090a0f] hover:bg-sky-300"
            >
              <ExternalLink className="h-3.5 w-3.5" />
              Apple Sağlık&apos;a Gönder
            </a>
            <button
              type="button"
              onClick={handleCopyHealthPayload}
              className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-4 py-2.5 text-xs font-semibold text-slate-200 hover:border-[#A6FF00]/60"
            >
              <Copy className="h-3.5 w-3.5 text-[#A6FF00]" />
              {copiedShortcut ? 'Kopyalandı!' : 'JSON Kopyala'}
            </button>
            <button
              type="button"
              onClick={() =>
                downloadTextFile(
                  `demirfit-seans-${new Date().toISOString().slice(0, 10)}.csv`,
                  exportSessionsCSV([...state.sessions]),
                  'text/csv;charset=utf-8',
                )
              }
              className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-4 py-2.5 text-xs font-semibold text-slate-200 hover:border-[#A6FF00]/60"
            >
              <Download className="h-3.5 w-3.5 text-orange-400" />
              CSV İndir
            </button>
            <button
              type="button"
              onClick={() => setFinishedSummary(null)}
              className="rounded-xl bg-[#A6FF00] px-5 py-2.5 text-xs font-bold text-[#090a0f]"
            >
              Tamam
            </button>
          </div>

          <button
            type="button"
            onClick={() => setShowShortcutGuide((v) => !v)}
            className="mt-3 text-[11px] text-sky-300 underline"
          >
            {showShortcutGuide ? 'Kestirme kurulum rehberini gizle' : 'iPhone Kestirmeler (Apple Sağlık) 3 adımlı kurulum rehberi'}
          </button>
          {showShortcutGuide && (
            <ol className="mt-2 mx-auto max-w-md rounded-xl border border-[#232736] bg-[#0e1017] p-3 text-left text-[11px] text-slate-300 space-y-1">
              <li>1. iPhone&apos;da <strong>Kestirmeler</strong> uygulamasını aç ve <strong>&quot;DemirFit Kaydet&quot;</strong> adında yeni kestirme oluştur.</li>
              <li>2. <strong>Sözlükten Değer Al</strong> (<code>Shortcut Input</code>) → <code>activeEnergyBurnedKcal</code> ve <code>durationMinutes</code> alanlarını oku.</li>
              <li>3. <strong>Antrenmanı Kaydet (Log Workout)</strong> aksiyonunu ekle: Tür = <em>Geleneksel Kuvvet Antrenmanı</em>. Artık her bitişte tek dokunuşla Apple Sağlık&apos;a yazılır!</li>
            </ol>
          )}
        </div>

        {/* Interactive Cooldown Stretch Routine */}
        {cooldown && (
          <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5">
            <h2 className="text-base font-bold text-white">{cooldown.name} ({cooldown.durationMinutes} dk)</h2>
            <p className="text-xs text-slate-400 mb-4">Her esnetmenin zamanlayıcısını tek tıkla başlat; süre bitince sesli uyarı al.</p>
            <div className="grid gap-2.5 sm:grid-cols-2">
              {cooldown.stretches.map((st) => {
                const isActive = activeStretchName === st.name;
                const isDone = !!completedStretches[st.name];
                return (
                  <div
                    key={st.name}
                    className={`rounded-2xl border p-3 transition ${
                      isDone
                        ? 'border-[#A6FF00]/45 bg-[#A6FF00]/12'
                        : isActive
                        ? 'border-orange-400 bg-orange-500/10'
                        : 'border-[#232736] bg-[#0e1017]'
                    }`}
                  >
                    <div className="flex items-center justify-between gap-2 text-xs">
                      <span className="font-semibold text-white">{st.name}</span>
                      <button
                        type="button"
                        onClick={() => {
                          if (isActive) {
                            setActiveStretchName(null);
                            setStretchRemaining(0);
                          } else {
                            playSetCompleteClick();
                            setActiveStretchName(st.name);
                            setStretchRemaining(st.durationSeconds);
                          }
                        }}
                        className={`rounded-lg px-2.5 py-1 font-mono text-[10px] font-bold ${
                          isDone
                            ? 'bg-[#A6FF00] text-[#090a0f]'
                            : isActive
                            ? 'bg-orange-400 text-[#090a0f]'
                            : 'bg-[#1a1f2e] text-[#A6FF00]'
                        }`}
                      >
                        {isDone ? 'Bitti ✓' : isActive ? `${stretchRemaining} sn` : `Başlat (${st.durationSeconds}s)`}
                      </button>
                    </div>
                    <div className="mt-0.5 text-[10px] text-orange-300">{st.targetMuscle}</div>
                    <p className="mt-1 text-[11px] text-slate-400">{st.cue}</p>
                  </div>
                );
              })}
            </div>
          </div>
        )}
      </div>
    );
  }

  // No active workout: program chooser
  if (!state.activeWorkout) {
    const allPrograms = [...state.customPrograms, ...PROGRAMS];
    const activeProgram = allPrograms.find((p) => p.id === state.activeProgramId) ?? allPrograms[0];
    return (
      <div className="space-y-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h1 className="text-2xl font-bold text-white">Antrenman Başlat</h1>
            <p className="text-xs text-slate-400">
              Salona özel üretilen planlar ve hazır program günlerinden birini seç.
            </p>
          </div>
          <button
            type="button"
            onClick={onStartEmpty}
            className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-4 py-2.5 text-xs font-semibold text-slate-200 hover:border-[#A6FF00]/60"
          >
            <Plus className="h-4 w-4 text-[#A6FF00]" />
            Boş Serbest Antrenman
          </button>
        </div>

        {/* Program tabs */}
        <div className="grid gap-2.5 sm:grid-cols-2 lg:grid-cols-4">
          {allPrograms.map((prog) => {
            const selected = prog.id === activeProgram.id;
            return (
              <button
                key={prog.id}
                type="button"
                onClick={() => onSetProgram(prog.id)}
                className={`rounded-2xl border p-4 text-left transition ${
                  selected
                    ? 'border-emerald-400 bg-[#A6FF00]/12'
                    : 'border-[#232736] bg-[#12141c] hover:border-[#343b52]'
                }`}
              >
                <div className="text-[10px] font-semibold uppercase tracking-wider text-[#A6FF00]">
                  {prog.isCustom ? '★ Özel · ' : ''}{prog.daysPerWeek} Gün · {prog.level}
                </div>
                <div className="mt-1 text-sm font-bold text-white">{prog.name}</div>
                <div className="mt-0.5 text-[11px] text-slate-400">{prog.equipmentHint}</div>
              </button>
            );
          })}
        </div>

        {/* Days list */}
        <div className="grid gap-3 md:grid-cols-2">
          {activeProgram.days.map((day) => (
            <div key={day.id} className="rounded-2xl border border-[#232736] bg-[#12141c] p-5 flex flex-col justify-between">
              <div>
                <div className="flex items-center justify-between text-xs text-slate-400">
                  <span>{day.focus}</span>
                  <span>~{day.estimatedMinutes} dk</span>
                </div>
                <h3 className="mt-1 text-lg font-bold text-white">{day.name}</h3>
                <ul className="mt-3 space-y-1.5">
                  {day.exercises.map((pe) => {
                    const ex = exerciseMap[pe.exerciseId];
                    if (!ex) return null;
                    const avail = isExerciseAvailable(ex, availableSet);
                    return (
                      <li key={pe.exerciseId} className="flex items-center justify-between text-xs text-slate-300">
                        <span className="flex items-center gap-2">
                          <span className={`h-1.5 w-1.5 rounded-full ${avail ? 'bg-emerald-400' : 'bg-amber-400'}`} />
                          {ex.name.split('(')[0].trim()}
                          {pe.supersetGroup && (
                            <span className="rounded bg-violet-500/20 px-1 py-0.2 text-[9px] text-violet-300">
                              SS-{pe.supersetGroup}
                            </span>
                          )}
                        </span>
                        <span className="font-mono text-[11px] text-slate-500">
                          {pe.targetSets}×{pe.targetReps}
                        </span>
                      </li>
                    );
                  })}
                </ul>
              </div>
              <button
                type="button"
                onClick={() => onStartDay(activeProgram.id, day)}
                className="mt-4 flex w-full items-center justify-center gap-2 rounded-xl bg-[#A6FF00] py-2.5 text-sm font-bold text-[#090a0f] hover:bg-[#b8ff33] transition"
              >
                <Play className="h-4 w-4 fill-current" />
                Başlat
              </button>
            </div>
          ))}
        </div>
      </div>
    );
  }

  // Active workout UI
  const workout = state.activeWorkout;
  const warmup = workout.warmupId ? WARMUP_MAP[workout.warmupId] : WARMUP_MAP.full_body;

  const updateSet = (logId: string, setId: string, patch: Partial<WorkoutSetLog>) => {
    const nextExercises = workout.exercises.map((exLog) => {
      if (exLog.id !== logId) return exLog;
      return {
        ...exLog,
        sets: exLog.sets.map((s) => (s.id === setId ? { ...s, ...patch } : s)),
      };
    });
    onUpdateWorkout({ ...workout, exercises: nextExercises });
  };

  const toggleSetCompleted = (exLog: ExerciseLog, setObj: WorkoutSetLog) => {
    const becomingComplete = !setObj.completed;
    updateSet(exLog.id, setObj.id, { completed: becomingComplete });
    if (becomingComplete) {
      onStartRest(exLog.restSeconds);
    }
  };

  const cycleSetType = (exLog: ExerciseLog, setObj: WorkoutSetLog) => {
    const idx = SET_TYPES.indexOf(setObj.type);
    const nextType = SET_TYPES[(idx + 1) % SET_TYPES.length];
    updateSet(exLog.id, setObj.id, { type: nextType });
  };

  const addSet = (logId: string) => {
    const nextExercises = workout.exercises.map((exLog) => {
      if (exLog.id !== logId) return exLog;
      const last = exLog.sets[exLog.sets.length - 1];
      const newSet: WorkoutSetLog = {
        id: `${logId}-${Date.now()}`,
        type: 'N',
        weight: last?.weight ?? 20,
        reps: last?.reps ?? 10,
        completed: false,
      };
      return { ...exLog, sets: [...exLog.sets, newSet] };
    });
    onUpdateWorkout({ ...workout, exercises: nextExercises });
  };

  const removeSet = (logId: string, setId: string) => {
    const nextExercises = workout.exercises.map((exLog) => {
      if (exLog.id !== logId) return exLog;
      return { ...exLog, sets: exLog.sets.filter((s) => s.id !== setId) };
    });
    onUpdateWorkout({ ...workout, exercises: nextExercises });
  };

  const swapExercise = (logId: string, newExerciseId: string) => {
    const newEx = exerciseMap[newExerciseId];
    if (!newEx) return;
    const suggestion = getOverloadSuggestion(newEx, state.sessions);
    const nextExercises = workout.exercises.map((exLog) => {
      if (exLog.id !== logId) return exLog;
      return {
        ...exLog,
        exerciseId: newExerciseId,
        restSeconds: newEx.defaultRestSeconds,
        note: state.exerciseNotes[newExerciseId] ?? exLog.note,
        sets: exLog.sets.map((s) =>
          s.completed
            ? s
            : {
                ...s,
                weight: suggestion?.suggestedWeight ?? s.weight,
                reps: suggestion?.suggestedReps ?? s.reps,
              },
        ),
      };
    });
    onUpdateWorkout({ ...workout, exercises: nextExercises });
    setSwapTargetLogId(null);
  };

  const moveExercise = (logId: string, direction: -1 | 1) => {
    const idx = workout.exercises.findIndex((e) => e.id === logId);
    const target = idx + direction;
    if (idx === -1 || target < 0 || target >= workout.exercises.length) return;
    const next = [...workout.exercises];
    [next[idx], next[target]] = [next[target], next[idx]];
    onUpdateWorkout({ ...workout, exercises: next });
  };

  const removeExercise = (logId: string) => {
    onUpdateWorkout({
      ...workout,
      exercises: workout.exercises.filter((e) => e.id !== logId),
    });
  };

  const addExerciseToWorkout = (exerciseId: string) => {
    const ex = exerciseMap[exerciseId];
    if (!ex) return;
    const suggestion = getOverloadSuggestion(ex, state.sessions);
    const logId = `ex-${Date.now()}`;
    const newLog: ExerciseLog = {
      id: logId,
      exerciseId: ex.id,
      targetReps: ex.defaultRepRange,
      restSeconds: ex.defaultRestSeconds,
      note: state.exerciseNotes[ex.id],
      sets: Array.from({ length: ex.defaultSets }, (_, i) => ({
        id: `${logId}-s${i}`,
        type: 'N',
        weight: suggestion?.suggestedWeight ?? 20,
        reps: suggestion?.suggestedReps ?? 10,
        completed: false,
      })),
    };
    onUpdateWorkout({ ...workout, exercises: [...workout.exercises, newLog] });
    setAddExerciseOpen(false);
    setAddExSearch('');
  };

  const handleFinish = () => {
    const prevPrs = calculatePersonalRecords(state.sessions);
    const totalWorking = workout.exercises.reduce(
      (sum, ex) => sum + ex.sets.filter((s) => s.completed && s.type !== 'W').length,
      0,
    );
    const completed: WorkoutSession = {
      ...workout,
      endedAt: new Date().toISOString(),
      estimatedCalories: Math.max(45, Math.round(workout.durationSeconds * 0.11 + totalWorking * 9)),
      avgHeartRate: 134,
    };
    const nextPrs = calculatePersonalRecords([...state.sessions, completed]);
    const newPrNames = Object.keys(nextPrs)
      .filter((eid) => {
        const before = prevPrs[eid]?.max1RM ?? 0;
        return nextPrs[eid].max1RM > before && before > 0;
      })
      .map((eid) => exerciseMap[eid]?.name.split('(')[0].trim() ?? eid);

    onFinishWorkout(completed);
    setFinishedSummary({
      session: completed,
      tonnage: calculateSessionTonnage(completed),
      newPrNames,
    });
  };

  const liveTonnage = calculateSessionTonnage(workout);
  const completedSetCount = workout.exercises.reduce(
    (s, ex) => s + ex.sets.filter((x) => x.completed && x.type !== 'W').length,
    0,
  );

  return (
    <div className="space-y-4 pb-8">
      {/* Sticky Top Control Bar */}
      <div className="sticky top-0 z-20 -mx-1 rounded-2xl border border-[#232736] bg-[#0e1017]/95 p-3 backdrop-blur shadow-xl">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <div className="flex items-center gap-2">
              <span className="h-2 w-2 rounded-full bg-[#A6FF00] animate-pulse" />
              <span className="font-mono text-sm font-bold text-white">{fmtSec(workout.durationSeconds)}</span>
              {typeof bleHrBpm === 'number' && (
                <span className="rounded-full bg-rose-500/20 px-2 py-0.5 font-mono text-[11px] font-bold text-rose-300">
                  {bleHrBpm} bpm BLE
                </span>
              )}
              <span className="text-xs text-slate-400 truncate max-w-[160px] sm:max-w-none">{workout.name}</span>
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">
              {completedSetCount} çalışma seti · {liveTonnage.toLocaleString('tr-TR')} kg tonaj
            </div>
            {(voiceListening || voiceNotice) && (
              <div className="mt-1 inline-block rounded-full bg-[#A6FF00]/15 px-2.5 py-0.5 text-[10px] font-bold text-[#A6FF00]">
                {voiceNotice ?? 'Türkçe sesli komut dinleniyor… ("80 kilo 8 tekrar", "set bitti", "alet dolu")'}
              </div>
            )}
          </div>

          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => setFormCamOpen(true)}
              title="MediaPipe Canlı Form & Tekrar Analizi"
              className="flex items-center gap-1 rounded-xl border border-[#A6FF00]/40 bg-[#A6FF00]/10 px-2.5 py-2 text-xs font-bold text-[#A6FF00] hover:bg-[#A6FF00]/20"
            >
              <Camera className="h-3.5 w-3.5" />
            </button>
            <button
              type="button"
              onClick={() => {
                if (voiceListening) {
                  recognitionRef.current?.stop();
                  setVoiceListening(false);
                  return;
                }
                if (!isWebSpeechRecognitionSupported()) {
                  setVoiceNotice('Tarayıcın Türkçe sesli komut desteklemiyor (Chrome/Safari/Edge dene).');
                  window.setTimeout(() => setVoiceNotice(null), 3000);
                  return;
                }
                const w = window as unknown as {
                  SpeechRecognition?: new () => {
                    lang: string;
                    continuous: boolean;
                    interimResults: boolean;
                    onresult: (ev: { results: ArrayLike<{ isFinal: boolean; 0: { transcript: string } }> }) => void;
                    onend: () => void;
                    start: () => void;
                    stop: () => void;
                  };
                  webkitSpeechRecognition?: new () => {
                    lang: string;
                    continuous: boolean;
                    interimResults: boolean;
                    onresult: (ev: { results: ArrayLike<{ isFinal: boolean; 0: { transcript: string } }> }) => void;
                    onend: () => void;
                    start: () => void;
                    stop: () => void;
                  };
                };
                const Ctor = w.SpeechRecognition || w.webkitSpeechRecognition;
                if (!Ctor) return;
                const rec = new Ctor();
                rec.lang = 'tr-TR';
                rec.continuous = true;
                rec.interimResults = false;
                rec.onresult = (ev) => {
                  const last = ev.results[ev.results.length - 1];
                  const text = last?.[0]?.transcript ?? '';
                  const cmd = parseTurkishWorkoutCommand(text);
                  if (!cmd) return;
                  if (cmd.kind === 'skipRest') {
                    onSkipRest();
                    setVoiceNotice('Dinlenme geçildi');
                  } else if (cmd.kind === 'adjustRest') {
                    onAdjustRest(cmd.deltaSeconds);
                    setVoiceNotice(`Dinlenme ${cmd.deltaSeconds >= 0 ? '+' : ''}${cmd.deltaSeconds}sn`);
                  } else if (cmd.kind === 'swapBusyMachine') {
                    const ex = workout.exercises.find((e) => e.sets.some((s) => !s.completed));
                    if (ex) setSwapTargetLogId(ex.id);
                    setVoiceNotice('Alternatifler açıldı');
                  } else if (cmd.kind === 'logSet' || cmd.kind === 'completeCurrentSet') {
                    const targetEx = workout.exercises.find((e) => e.sets.some((s) => !s.completed));
                    const targetSet = targetEx?.sets.find((s) => !s.completed);
                    if (targetEx && targetSet) {
                      const nextW = cmd.kind === 'logSet' && cmd.weightKg !== undefined ? cmd.weightKg : targetSet.weight;
                      const nextR = cmd.kind === 'logSet' && cmd.reps !== undefined ? cmd.reps : targetSet.reps;
                      const nextWorkout: WorkoutSession = {
                        ...workout,
                        exercises: workout.exercises.map((e) =>
                          e.id === targetEx.id
                            ? {
                                ...e,
                                sets: e.sets.map((s) =>
                                  s.id === targetSet.id ? { ...s, weight: nextW, reps: nextR, completed: true } : s,
                                ),
                              }
                            : e,
                        ),
                      };
                      onUpdateWorkout(nextWorkout);
                      onStartRest(targetEx.restSeconds);
                      setVoiceNotice(`Kaydedildi: ${nextW} kg × ${nextR}`);
                    }
                  }
                  window.setTimeout(() => setVoiceNotice(null), 2800);
                };
                rec.onend = () => setVoiceListening(false);
                recognitionRef.current = rec;
                rec.start();
                setVoiceListening(true);
              }}
              title="Eller serbest Türkçe sesli komut"
              className={`flex items-center gap-1 rounded-xl border px-2.5 py-2 text-xs font-bold ${
                voiceListening
                  ? 'border-[#A6FF00] bg-[#A6FF00] text-black'
                  : 'border-[#2b3145] bg-[#181b26] text-slate-300 hover:text-white'
              }`}
            >
              {voiceListening ? <Mic className="h-3.5 w-3.5" /> : <MicOff className="h-3.5 w-3.5" />}
            </button>
            {isWakeLockSupported() && (
              <button
                type="button"
                onClick={toggleWakeLock}
                title={wakeLockActive ? 'Ekran açık tutma aktif' : 'Antrenman boyunca ekranı açık tut'}
                className={`flex items-center gap-1 rounded-xl border px-2 py-2 text-xs font-semibold ${
                  wakeLockActive
                    ? 'border-amber-400/50 bg-amber-500/15 text-amber-300'
                    : 'border-[#2b3145] bg-[#181b26] text-slate-400 hover:text-white'
                }`}
              >
                <Sun className="h-3.5 w-3.5" />
              </button>
            )}
            <button
              type="button"
              onClick={onToggleVoiceCoach}
              title={voiceCoachEnabled ? 'Sesli Koç açık (AirPods)' : 'Sesli Koç kapalı'}
              className={`flex items-center gap-1 rounded-xl border px-2 py-2 text-xs font-semibold ${
                voiceCoachEnabled
                  ? 'border-sky-400/50 bg-sky-500/15 text-sky-300'
                  : 'border-[#2b3145] bg-[#181b26] text-slate-400 hover:text-white'
              }`}
            >
              {voiceCoachEnabled ? <Volume2 className="h-3.5 w-3.5" /> : <VolumeX className="h-3.5 w-3.5" />}
            </button>
            <button
              type="button"
              onClick={() => setFocusMode((v) => !v)}
              title={focusMode ? 'Liste görünümü' : 'Odak Modu'}
              className={`flex items-center gap-1 rounded-xl border px-2.5 py-2 text-xs font-semibold transition ${
                focusMode
                  ? 'border-[#A6FF00]/60 bg-[#A6FF00]/15 text-[#A6FF00]'
                  : 'border-white/[0.1] bg-[#1e1e22] text-zinc-300 hover:text-white'
              }`}
            >
              <span>{focusMode ? 'Liste' : 'Odak'}</span>
            </button>
            <button
              type="button"
              onClick={onOpenWatch}
              className="flex items-center gap-1 rounded-xl border border-white/[0.1] bg-[#1e1e22] px-2.5 py-2 text-xs font-semibold text-[#A6FF00] hover:border-[#A6FF00]/50"
            >
              <Watch className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">Watch</span>
            </button>
            <button
              type="button"
              onClick={handleFinish}
              className="rounded-xl bg-[#A6FF00] px-3.5 py-2 text-xs font-bold text-black hover:bg-[#b8ff33]"
            >
              Bitir ✓
            </button>
          </div>
        </div>

        {/* Deload Banner */}
        {state.mesocycle.isDeloadActive && (
          <div className="mt-2 rounded-xl border border-amber-500/35 bg-amber-500/10 px-3 py-1.5 text-[11px] font-semibold text-amber-200">
            Deload Haftası Aktif: Ağırlıkları %85 seviyesinde tut, RPE 6–7 bandında eklemleri dinlendir.
          </div>
        )}

        {/* Blood Pressure Breathing Safety Banner */}
        {(() => {
          const latestBP = [...state.bloodPressureLogs].sort((a, b) =>
            `${b.date} ${b.time}` > `${a.date} ${a.time}` ? 1 : -1,
          )[0];
          if (!latestBP) return null;
          const assess = evaluateBloodPressure(latestBP.systolic, latestBP.diastolic);
          if (!assess.avoidValsalva) return null;
          return (
            <div className={`mt-2 rounded-xl border px-3 py-1.5 text-[11px] font-semibold ${
              assess.severity === 'critical'
                ? 'border-rose-500/50 bg-rose-500/15 text-rose-200'
                : 'border-amber-500/40 bg-amber-500/10 text-amber-200'
            }`}>
              Tansiyon Notu ({latestBP.systolic}/{latestBP.diastolic} mmHg): Nefesi kilitleme (Valsalva yok), kaldırırken ver; RPE ≤ 8 koru.
            </div>
          );
        })()}

        {/* Rest Timer Strip */}
        {(restRemaining > 0 || restFinishedPulse) && (
          <div className={`mt-2.5 flex items-center justify-between rounded-xl border px-3 py-2 text-xs backdrop-blur-md ${
            restFinishedPulse
              ? 'border-[#A6FF00] bg-[#A6FF00]/20 text-[#A6FF00] animate-pulse'
              : 'border-[#A6FF00]/40 bg-[#121215]/85 text-white'
          }`}>
            <div className="flex items-center gap-2 font-semibold">
              <Timer className="h-4 w-4 text-[#A6FF00]" />
              <span>{restFinishedPulse ? 'Dinlenme Bitti — Yeni Sete Geç!' : 'Dinlenme'}</span>
              {!restFinishedPulse && <span className="font-mono text-base font-bold text-[#A6FF00] tabular-nums">{fmtSec(restRemaining)}</span>}
            </div>
            <div className="flex items-center gap-1">
              <button type="button" onClick={() => onAdjustRest(-15)} className="rounded-lg bg-white/10 px-2 py-1 text-[11px] font-semibold hover:bg-white/20">-15s</button>
              <button type="button" onClick={() => onAdjustRest(15)} className="rounded-lg bg-white/10 px-2 py-1 text-[11px] font-semibold hover:bg-white/20">+15s</button>
              <button type="button" onClick={onSkipRest} className="flex items-center gap-0.5 rounded-lg bg-[#A6FF00] px-2.5 py-1 text-[11px] font-bold text-black">
                <SkipForward className="h-3 w-3" /> Atla
              </button>
            </div>
          </div>
        )}
      </div>

      {/* Focus Mode: 1 Exercise at a Time */}
      {focusMode && workout.exercises.length > 0 && (() => {
        const safeIdx = Math.min(focusIdx, workout.exercises.length - 1);
        const exLog = workout.exercises[safeIdx];
        const ex = exerciseMap[exLog.exerciseId];
        if (!ex) return null;
        const activeSetIdx = exLog.sets.findIndex((s) => !s.completed);
        const setIndex = activeSetIdx === -1 ? exLog.sets.length - 1 : activeSetIdx;
        const activeSet = exLog.sets[setIndex];
        return (
          <div className="space-y-4 rounded-2xl border border-white/[0.08] bg-[#121215] p-4">
            <div className="flex items-center justify-between text-xs font-semibold">
              <button
                type="button"
                disabled={safeIdx === 0}
                onClick={() => setFocusIdx((i) => Math.max(0, i - 1))}
                className="rounded-lg border border-white/[0.08] bg-[#1e1e22] px-3 py-1.5 text-zinc-200 disabled:opacity-35"
              >
                ← Önceki
              </button>
              <span className="font-mono text-[#A6FF00] tabular-nums">
                {safeIdx + 1} / {workout.exercises.length}
              </span>
              <button
                type="button"
                disabled={safeIdx >= workout.exercises.length - 1}
                onClick={() => setFocusIdx((i) => Math.min(workout.exercises.length - 1, i + 1))}
                className="rounded-lg border border-white/[0.08] bg-[#1e1e22] px-3 py-1.5 text-zinc-200 disabled:opacity-35"
              >
                Sonraki →
              </button>
            </div>

            <div>
              <h2 className="text-lg font-bold text-white">{ex.name}</h2>
              <p className="text-xs text-zinc-400">
                Hedef {exLog.targetReps} tekrar · Dinlenme {exLog.restSeconds} sn
              </p>
            </div>

            <Exercise3DViewer exercise={ex} compact />

            <div className="space-y-3 rounded-2xl border border-white/[0.08] bg-black/50 p-4">
              <div className="flex items-center justify-between">
                <span className="text-xs font-bold text-[#A6FF00]">
                  SET {setIndex + 1} / {exLog.sets.length}
                </span>
                <div className="flex items-center gap-1.5">
                  {exLog.sets.map((st, idx) => (
                    <span
                      key={st.id}
                      className={`rounded-full ${
                        st.completed
                          ? 'h-2 w-2 bg-[#A6FF00]'
                          : idx === setIndex
                          ? 'h-2.5 w-2.5 bg-white'
                          : 'h-2 w-2 bg-white/20'
                      }`}
                    />
                  ))}
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="rounded-xl bg-[#121215] p-3 text-center">
                  <div className="text-[10px] font-bold text-zinc-500">AĞIRLIK (KG)</div>
                  <div className="mt-1 font-mono text-2xl font-bold text-white tabular-nums">{activeSet.weight}</div>
                  <div className="mt-2 grid grid-cols-2 gap-1.5">
                    <button
                      type="button"
                      onClick={() => updateSet(exLog.id, activeSet.id, { weight: Math.max(0, activeSet.weight - 2.5) })}
                      className="rounded-lg bg-[#1e1e22] py-1.5 text-sm font-bold text-white hover:bg-[#2a2a31]"
                    >
                      −
                    </button>
                    <button
                      type="button"
                      onClick={() => updateSet(exLog.id, activeSet.id, { weight: activeSet.weight + 2.5 })}
                      className="rounded-lg bg-[#1e1e22] py-1.5 text-sm font-bold text-white hover:bg-[#2a2a31]"
                    >
                      +
                    </button>
                  </div>
                </div>

                <div className="rounded-xl bg-[#121215] p-3 text-center">
                  <div className="text-[10px] font-bold text-zinc-500">TEKRAR</div>
                  <div className="mt-1 font-mono text-2xl font-bold text-white tabular-nums">{activeSet.reps}</div>
                  <div className="mt-2 grid grid-cols-2 gap-1.5">
                    <button
                      type="button"
                      onClick={() => updateSet(exLog.id, activeSet.id, { reps: Math.max(0, activeSet.reps - 1) })}
                      className="rounded-lg bg-[#1e1e22] py-1.5 text-sm font-bold text-white hover:bg-[#2a2a31]"
                    >
                      −
                    </button>
                    <button
                      type="button"
                      onClick={() => updateSet(exLog.id, activeSet.id, { reps: activeSet.reps + 1 })}
                      className="rounded-lg bg-[#1e1e22] py-1.5 text-sm font-bold text-white hover:bg-[#2a2a31]"
                    >
                      +
                    </button>
                  </div>
                </div>
              </div>

              <button
                type="button"
                onClick={() => toggleSetCompleted(exLog, activeSet)}
                className="w-full rounded-xl bg-[#A6FF00] py-3.5 text-sm font-bold text-black transition hover:bg-[#b8ff33] active:scale-[0.98]"
              >
                {activeSet.completed ? 'Set Tamamlandı ✓' : 'Seti Tamamla'}
              </button>
            </div>
          </div>
        );
      })()}

      {/* Collapsible Warmup & Ramp Guide */}
      {warmup && (
        <div className="rounded-2xl border border-[#232736] bg-[#12141c] overflow-hidden">
          <button
            type="button"
            onClick={() => setWarmupOpen((v) => !v)}
            className="flex w-full items-center justify-between px-4 py-3 text-left"
          >
            <div className="flex items-center gap-2">
              <Flame className="h-4 w-4 text-orange-400" />
              <span className="text-xs font-bold text-white">Isınma & Rampa Set Rehberi — {warmup.name}</span>
              <span className="text-[11px] text-slate-500">({warmup.durationMinutes} dk)</span>
            </div>
            {warmupOpen ? <ChevronUp className="h-4 w-4 text-slate-400" /> : <ChevronDown className="h-4 w-4 text-slate-400" />}
          </button>
          {warmupOpen && (() => {
            const firstCompWeight = workout.exercises[0]?.sets.find((s) => s.type !== 'W')?.weight ?? 60;
            return (
              <div className="border-t border-[#232736] p-4 space-y-3">
                <div className="grid gap-2 sm:grid-cols-2">
                  {warmup.drills.map((d) => {
                    const checked = !!checkedWarmups[d.name];
                    return (
                      <button
                        key={d.name}
                        type="button"
                        onClick={() => setCheckedWarmups((p) => ({ ...p, [d.name]: !p[d.name] }))}
                        className={`flex items-start gap-2 rounded-xl border p-2.5 text-left text-xs transition ${
                          checked ? 'border-[#A6FF00]/45 bg-[#A6FF00]/12' : 'border-[#232736] bg-[#0e1017]'
                        }`}
                      >
                        <span className={`mt-0.5 flex h-4 w-4 shrink-0 items-center justify-center rounded border ${checked ? 'border-emerald-400 bg-[#A6FF00] text-[#090a0f]' : 'border-slate-600'}`}>
                          {checked && <Check className="h-3 w-3 stroke-[3]" />}
                        </span>
                        <div className="flex-1">
                          <div className="flex items-center justify-between font-semibold text-white">
                            <span>{d.name}</span>
                            <span className="text-orange-300 text-[10px]">{d.durationOrReps}</span>
                          </div>
                          <p className="mt-1 text-[11px] text-slate-400">{d.cue}</p>
                        </div>
                      </button>
                    );
                  })}
                </div>
                <div className="rounded-xl border border-emerald-500/20 bg-emerald-500/5 p-3">
                  <div className="text-[10px] font-semibold uppercase tracking-wider text-[#A6FF00] mb-1.5">
                    Otomatik Ağırlık Rampa Protokolü (İlk hareket: {firstCompWeight} kg baz alındı)
                  </div>
                  <div className="grid gap-2 sm:grid-cols-3">
                    {warmup.rampProtocol.map((r) => {
                      const calcKg = Math.round(((firstCompWeight * r.percent) / 100) / 2.5) * 2.5;
                      return (
                        <div key={r.percent} className="rounded-lg bg-black/25 p-2 text-[11px]">
                          <span className="font-mono font-bold text-[#A6FF00]">{calcKg} kg</span>{' '}
                          <span className="font-mono text-white">(%{r.percent} × {r.reps})</span>
                          <p className="mt-0.5 text-slate-400">{r.note}</p>
                        </div>
                      );
                    })}
                  </div>
                </div>
              </div>
            );
          })()}
        </div>
      )}

      {/* Exercise Cards */}
      <div className="space-y-4">
        {workout.exercises.map((exLog, exIdx) => {
          const ex = exerciseMap[exLog.exerciseId];
          if (!ex) return null;
          const eq = EQUIPMENT_MAP[ex.equipmentId];
          const avail = isExerciseAvailable(ex, availableSet);
          const suggestion = getOverloadSuggestion(ex, state.sessions);
          const setupOpen = !!openSetupIds[exLog.id];
          const usesBarbell = ex.equipmentId === 'barbell';

          return (
            <div key={exLog.id} className="rounded-3xl border border-[#232736] bg-[#12141c] p-4 space-y-3">
              {/* Header */}
              <div className="flex flex-wrap items-start justify-between gap-2">
                <div>
                  <div className="flex flex-wrap items-center gap-1.5">
                    <span className="rounded-md bg-[#1a1f2e] px-2 py-0.5 text-[10px] text-slate-300">
                      {eq?.name.split('(')[0].trim()}
                    </span>
                    {!avail && (
                      <span className="rounded-md bg-amber-500/20 px-2 py-0.5 text-[10px] font-semibold text-amber-300">
                        Profilde Eksik
                      </span>
                    )}
                    {exLog.supersetGroup && (
                      <span className="flex items-center gap-0.5 rounded-md bg-violet-500/20 px-2 py-0.5 text-[10px] font-semibold text-violet-300">
                        <Link2 className="h-2.5 w-2.5" /> Süperset {exLog.supersetGroup}
                      </span>
                    )}
                  </div>
                  <h3 className="mt-1 text-base font-bold text-white">{ex.name}</h3>
                  <p className="text-[11px] text-slate-400">
                    Hedef: {exLog.targetReps} tekrar · Dinlenme {exLog.restSeconds} sn
                  </p>
                </div>

                <div className="flex flex-wrap items-center gap-1.5">
                  <button
                    type="button"
                    onClick={() => setOpenSetupIds((p) => ({ ...p, [exLog.id]: !p[exLog.id] }))}
                    className={`flex items-center gap-1 rounded-xl border px-2.5 py-1.5 text-[11px] font-semibold transition ${
                      setupOpen
                        ? 'border-emerald-400 bg-[#A6FF00]/15 text-[#A6FF00]'
                        : 'border-[#2a3042] bg-[#181b26] text-slate-200 hover:border-[#A6FF00]/50'
                    }`}
                  >
                    <Settings2 className="h-3.5 w-3.5" />
                    3D Form & Kurulum
                  </button>
                  <button
                    type="button"
                    onClick={() => setSwapTargetLogId(exLog.id)}
                    className="flex items-center gap-1 rounded-xl border border-orange-500/30 bg-orange-500/10 px-2.5 py-1.5 text-[11px] font-semibold text-orange-300 hover:bg-orange-500/20"
                  >
                    <ArrowLeftRight className="h-3.5 w-3.5" />
                    Alet Dolu?
                  </button>
                  <button
                    type="button"
                    disabled={exIdx === 0}
                    onClick={() => moveExercise(exLog.id, -1)}
                    title="Yukarı taşı"
                    className="flex h-7 w-7 items-center justify-center rounded-lg border border-[#2a3042] bg-[#181b26] text-slate-300 disabled:opacity-30 hover:border-[#A6FF00]/50"
                  >
                    <ArrowUp className="h-3.5 w-3.5" />
                  </button>
                  <button
                    type="button"
                    disabled={exIdx === workout.exercises.length - 1}
                    onClick={() => moveExercise(exLog.id, 1)}
                    title="Aşağı taşı"
                    className="flex h-7 w-7 items-center justify-center rounded-lg border border-[#2a3042] bg-[#181b26] text-slate-300 disabled:opacity-30 hover:border-[#A6FF00]/50"
                  >
                    <ArrowDown className="h-3.5 w-3.5" />
                  </button>
                  <button
                    type="button"
                    onClick={() => removeExercise(exLog.id)}
                    title="Hareketi çıkar"
                    className="flex h-7 w-7 items-center justify-center rounded-lg border border-rose-500/30 bg-rose-500/10 text-rose-300 hover:bg-rose-500/20"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                  </button>
                </div>
              </div>

              {/* Progressive Overload Banner */}
              {suggestion && (
                <div className={`flex flex-wrap items-center justify-between gap-2 rounded-xl border px-3 py-2 text-[11px] ${
                  suggestion.type === 'weight_up'
                    ? 'border-[#A6FF00]/35 bg-[#A6FF00]/12 text-emerald-200'
                    : suggestion.type === 'deload'
                    ? 'border-rose-500/30 bg-rose-500/10 text-rose-200'
                    : 'border-sky-500/30 bg-sky-500/10 text-sky-200'
                }`}>
                  <span>
                    <strong>Öneri:</strong> {suggestion.suggestedWeight} kg × {suggestion.suggestedReps} tekrar — {suggestion.reason}
                  </span>
                  <span className="font-mono text-[10px] opacity-80">
                    Son: {suggestion.previousWeight}×{suggestion.previousReps} (1RM {suggestion.previous1RM})
                  </span>
                </div>
              )}

              {/* Inline Machine Setup + 3D Animation Drawer */}
              {setupOpen && (
                <div className="grid gap-3 rounded-2xl border border-emerald-500/25 bg-[#0c0e15] p-3 md:grid-cols-2">
                  <Exercise3DViewer exercise={ex} compact />
                  <div className="space-y-2 text-[11px]">
                    <div className="rounded-lg bg-[#12141c] p-2">
                      <span className="font-semibold text-[#A6FF00]">Koltuk/Yükseklik: </span>
                      <span className="text-slate-200">{ex.machineSetup.seatHeight}</span>
                    </div>
                    <div className="rounded-lg bg-[#12141c] p-2">
                      <span className="font-semibold text-[#A6FF00]">Pim/Ağırlık: </span>
                      <span className="text-slate-200">{ex.machineSetup.pinAndWeight}</span>
                    </div>
                    <div className="rounded-lg bg-[#12141c] p-2">
                      <span className="font-semibold text-[#A6FF00]">Tutuş & Duruş: </span>
                      <span className="text-slate-200">{ex.machineSetup.gripAndStance}</span>
                    </div>
                    <div className="rounded-lg bg-orange-500/10 p-2 text-orange-200">
                      <span className="font-semibold">Nefes ({ex.tempo}): </span>
                      {ex.breathing}
                    </div>
                  </div>
                </div>
              )}

              {/* Sets Table with Previous Set Quick-Fill */}
              {(() => {
                const prevSession = [...state.sessions]
                  .filter((s) => s.endedAt)
                  .sort((a, b) => (b.startedAt > a.startedAt ? 1 : -1))
                  .find((s) => s.exercises.some((item) => item.exerciseId === exLog.exerciseId));
                const prevSets = prevSession?.exercises
                  .find((item) => item.exerciseId === exLog.exerciseId)
                  ?.sets.filter((ps) => ps.completed && ps.type !== 'W') ?? [];

                return (
                  <div className="space-y-1.5">
                    {prevSets.length > 0 && (
                      <div className="flex justify-end">
                        <button
                          type="button"
                          onClick={() => {
                            const nextExercises = workout.exercises.map((item) =>
                              item.id !== exLog.id
                                ? item
                                : {
                                    ...item,
                                    sets: item.sets.map((s, sIdx) => {
                                      const ps = prevSets[sIdx];
                                      if (s.completed || !ps) return s;
                                      return { ...s, weight: ps.weight, reps: ps.reps };
                                    }),
                                  },
                            );
                            onUpdateWorkout({ ...workout, exercises: nextExercises });
                          }}
                          className="rounded-lg border border-[#A6FF00]/35 bg-[#A6FF00]/12 px-2.5 py-1 text-[10px] font-semibold text-[#A6FF00] hover:bg-emerald-500/20"
                        >
                          Öncekileri Doldur
                        </button>
                      </div>
                    )}
                    <div className="grid grid-cols-[40px_60px_1fr_1fr_54px_38px_24px] gap-1 px-1 text-[9px] font-semibold uppercase tracking-wider text-slate-500">
                      <span>Tip</span>
                      <span className="text-center">Önceki</span>
                      <span className="text-center">Ağırlık</span>
                      <span className="text-center">Tekrar</span>
                      <span className="text-center">RPE</span>
                      <span className="text-center">Onay</span>
                      <span />
                    </div>

                    {exLog.sets.map((st, idx) => {
                      const prevSet = prevSets[idx];
                      return (
                        <div
                          key={st.id}
                          className={`grid grid-cols-[40px_60px_1fr_1fr_54px_38px_24px] items-center gap-1 rounded-xl border p-1.5 transition ${
                            st.completed
                              ? 'border-[#A6FF00]/35 bg-[#A6FF00]/12'
                              : 'border-[#232736] bg-[#0e1017]'
                          }`}
                        >
                          <button
                            type="button"
                            onClick={() => cycleSetType(exLog, st)}
                            title={`Set tipi: ${SET_TYPE_META[st.type].label}`}
                            className={`h-8 rounded-lg border text-[10px] font-bold ${SET_TYPE_META[st.type].color}`}
                          >
                            {st.type === 'N' ? idx + 1 : st.type}
                          </button>

                          <button
                            type="button"
                            disabled={!prevSet}
                            onClick={() =>
                              prevSet && updateSet(exLog.id, st.id, { weight: prevSet.weight, reps: prevSet.reps })
                            }
                            title={prevSet ? 'Tıkla ve bu sete uygula' : 'Önceki kayıt yok'}
                            className={`h-8 rounded-lg border font-mono text-[9px] ${
                              prevSet
                                ? 'border-[#262b3d] bg-[#141722] text-slate-300 hover:border-[#A6FF00]/60 hover:text-[#A6FF00]'
                                : 'border-transparent text-slate-600'
                            }`}
                          >
                            {prevSet ? `${prevSet.weight}×${prevSet.reps}` : '—'}
                          </button>

                          <div className="flex items-center gap-1">
                            <input
                              type="number"
                              step="0.5"
                              min="0"
                              value={st.weight}
                              onChange={(e) => updateSet(exLog.id, st.id, { weight: Number(e.target.value) })}
                              className="h-8 w-full rounded-lg border border-[#252a3b] bg-[#151822] text-center font-mono text-xs font-semibold text-white focus:border-emerald-400 focus:outline-none"
                            />
                            {usesBarbell && (
                              <button
                                type="button"
                                onClick={() => setPlateWeight(st.weight)}
                                title="Plaka Hesaplayıcı"
                                className="flex h-8 w-6 shrink-0 items-center justify-center rounded-lg border border-[#252a3b] bg-[#181b26] text-slate-400 hover:text-[#A6FF00]"
                              >
                                <Calculator className="h-3 w-3" />
                              </button>
                            )}
                          </div>

                          <input
                            type="number"
                            min="0"
                            value={st.reps}
                            onChange={(e) => updateSet(exLog.id, st.id, { reps: Number(e.target.value) })}
                            className="h-8 w-full rounded-lg border border-[#252a3b] bg-[#151822] text-center font-mono text-xs font-semibold text-white focus:border-emerald-400 focus:outline-none"
                          />

                          <select
                            value={st.rpe ?? ''}
                            onChange={(e) =>
                              updateSet(exLog.id, st.id, {
                                rpe: e.target.value ? Number(e.target.value) : undefined,
                              })
                            }
                            className="h-8 rounded-lg border border-[#252a3b] bg-[#151822] text-center font-mono text-[11px] text-slate-200 focus:border-emerald-400 focus:outline-none"
                          >
                            <option value="">—</option>
                            {[6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10].map((v) => (
                              <option key={v} value={v}>{v}</option>
                            ))}
                          </select>

                          <button
                            type="button"
                            onClick={() => toggleSetCompleted(exLog, st)}
                            className={`flex h-8 w-9 items-center justify-center rounded-lg transition active:scale-90 ${
                              st.completed
                                ? 'bg-[#A6FF00] text-[#090a0f]'
                                : 'bg-[#1c2030] text-slate-400 hover:bg-[#272c40] hover:text-white'
                            }`}
                          >
                            <Check className="h-4 w-4 stroke-[3]" />
                          </button>

                          <button
                            type="button"
                            onClick={() => removeSet(exLog.id, st.id)}
                            className="flex h-7 w-6 items-center justify-center rounded-lg text-slate-600 hover:text-rose-400"
                          >
                            <Trash2 className="h-3 w-3" />
                          </button>
                        </div>
                      );
                    })}
                  </div>
                );
              })()}

              {/* Exercise personal note (e.g. seat/pin reminder) & Live 1RM */}
              {(() => {
                const bestSet = exLog.sets
                  .filter((s) => s.completed && s.type !== 'W' && s.reps > 0)
                  .reduce<{ e1rm: number; w: number; r: number } | null>((acc, s) => {
                    const val = estimated1RM(s.weight, s.reps);
                    return !acc || val > acc.e1rm ? { e1rm: val, w: s.weight, r: s.reps } : acc;
                  }, null);
                return (
                  <div className="space-y-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <input
                        type="text"
                        value={exLog.note ?? ''}
                        onChange={(e) => {
                          const val = e.target.value;
                          onSaveExerciseNote(exLog.exerciseId, val);
                          onUpdateWorkout({
                            ...workout,
                            exercises: workout.exercises.map((item) =>
                              item.id === exLog.id ? { ...item, note: val } : item,
                            ),
                          });
                        }}
                        placeholder="Kişisel makine notu (örn. Koltuk 4, pim 55 kg)..."
                        className="flex-1 min-w-[200px] rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-1.5 text-[11px] text-slate-200 placeholder:text-slate-600 focus:border-emerald-400 focus:outline-none"
                      />
                      {bestSet && bestSet.e1rm > 0 && (
                        <span className="rounded-lg border border-[#A6FF00]/35 bg-[#A6FF00]/12 px-2.5 py-1 font-mono text-[10px] font-bold text-[#A6FF00]">
                          Tahmini 1RM: {bestSet.e1rm} kg
                        </span>
                      )}
                    </div>
                    <p className="px-1 text-[9px] text-slate-500">
                      Notun kalıcı kaydedilir; bir sonraki antrenmanda ve Watch ekranında otomatik hatırlanır.
                    </p>
                  </div>
                );
              })()}

              <button
                type="button"
                onClick={() => addSet(exLog.id)}
                className="flex w-full items-center justify-center gap-1 rounded-xl border border-dashed border-[#2b3145] py-2 text-xs font-semibold text-slate-400 hover:border-[#A6FF00]/50 hover:text-[#A6FF00] transition"
              >
                <Plus className="h-3.5 w-3.5" /> Set Ekle
              </button>
            </div>
          );
        })}
      </div>

      {/* Add Exercise & Discard */}
      <div className="flex flex-wrap items-center justify-between gap-2 pt-2">
        <button
          type="button"
          onClick={() => setAddExerciseOpen(true)}
          className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-4 py-2.5 text-xs font-semibold text-[#A6FF00] hover:border-[#A6FF00]/60"
        >
          <Plus className="h-4 w-4" /> Hareket Ekle
        </button>
        <button
          type="button"
          onClick={onDiscardWorkout}
          className="rounded-xl border border-rose-500/30 bg-rose-500/10 px-4 py-2.5 text-xs font-semibold text-rose-300 hover:bg-rose-500/20"
        >
          Antrenmanı İptal Et
        </button>
      </div>

      {/* Swap Alternative Modal */}
      {swapTargetLogId && (() => {
        const log = workout.exercises.find((e) => e.id === swapTargetLogId);
        const curEx = log ? exerciseMap[log.exerciseId] : null;
        if (!curEx) return null;
        const alts = findAlternatives(
          curEx,
          state.gymProfile.availableEquipmentIds,
          workout.exercises.map((e) => e.exerciseId),
          6,
        );
        return (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
            <div className="w-full max-w-md rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-sm font-bold text-white">Alet Dolu — Alternatif Seç</h3>
                <button type="button" onClick={() => setSwapTargetLogId(null)} className="text-slate-400 hover:text-white">
                  <X className="h-4 w-4" />
                </button>
              </div>
              <p className="text-xs text-slate-400">
                <strong className="text-slate-200">{curEx.name.split('(')[0]}</strong> yerine profiline uygun hareket seç:
              </p>
              <div className="max-h-[55vh] space-y-2 overflow-y-auto">
                {alts.map((a) => (
                  <button
                    key={a.exercise.id}
                    type="button"
                    onClick={() => swapExercise(swapTargetLogId, a.exercise.id)}
                    className="flex w-full flex-col items-start rounded-xl border border-[#232736] bg-[#0e1017] p-3 text-left hover:border-[#A6FF00]/60 transition"
                  >
                    <div className="flex w-full items-center justify-between gap-2">
                      <span className="text-xs font-bold text-white">{a.exercise.name.split('(')[0].trim()}</span>
                      <span className={`rounded px-1.5 py-0.5 text-[9px] font-semibold ${
                        a.available ? 'bg-emerald-500/20 text-[#A6FF00]' : 'bg-amber-500/20 text-amber-300'
                      }`}>
                        {a.available ? 'Mevcut' : 'Eksik'}
                      </span>
                    </div>
                    <p className="mt-0.5 text-[11px] text-slate-400">{a.reason}</p>
                  </button>
                ))}
              </div>
            </div>
          </div>
        );
      })()}

      {/* Plate Calculator Modal */}
      {plateWeight !== null && (() => {
        const res = calculatePlates(plateWeight, 20);
        return (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
            <div className="w-full max-w-sm rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-sm font-bold text-white">Plaka Hesaplayıcı (20 kg Bar)</h3>
                <button type="button" onClick={() => setPlateWeight(null)} className="text-slate-400 hover:text-white">
                  <X className="h-4 w-4" />
                </button>
              </div>
              <div className="rounded-xl border border-[#232736] bg-[#0e1017] p-3 text-center">
                <div className="text-xs text-slate-400">Hedef Toplam</div>
                <div className="font-mono text-2xl font-bold text-[#A6FF00]">{res.targetKg} kg</div>
                <div className="mt-1 text-[11px] text-slate-400">Bar: {res.barKg} kg · Her tarafa: <strong className="text-white">{res.perSideKg} kg</strong></div>
              </div>
              {res.plates.length === 0 ? (
                <p className="text-center text-xs text-slate-400">Sadece boş 20 kg bar yeterli.</p>
              ) : (
                <div className="flex flex-wrap justify-center gap-2">
                  {res.plates.map((pl) => (
                    <div key={pl.weight} className="rounded-xl border border-[#A6FF00]/45 bg-[#A6FF00]/15 px-3 py-2 text-center">
                      <div className="font-mono text-sm font-bold text-white">{pl.weight} kg</div>
                      <div className="text-[10px] text-[#A6FF00]">× {pl.count} (her taraf)</div>
                    </div>
                  ))}
                </div>
              )}
              {res.remainderKg > 0 && (
                <p className="text-center text-[11px] text-amber-300">
                  Kalan fark: {res.remainderKg} kg (mikro plaka gerekli olabilir).
                </p>
              )}
            </div>
          </div>
        );
      })()}

      {/* Add Exercise Modal */}
      {addExerciseOpen && (() => {
        const q = addExSearch.trim().toLowerCase();
        const filteredAddExercises = allExercises.filter((ex) => {
          if (addExOnlyAvailable && !isExerciseAvailable(ex, availableSet)) return false;
          if (!q) return true;
          const eqName = EQUIPMENT_MAP[ex.equipmentId]?.name.toLowerCase() ?? '';
          return (
            ex.name.toLowerCase().includes(q) ||
            ex.englishName.toLowerCase().includes(q) ||
            eqName.includes(q)
          );
        });
        return (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
            <div className="w-full max-w-md rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-sm font-bold text-white">
                  Antrenmana Hareket Ekle ({filteredAddExercises.length})
                </h3>
                <button
                  type="button"
                  onClick={() => {
                    setAddExerciseOpen(false);
                    setAddExSearch('');
                  }}
                  className="text-slate-400 hover:text-white"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>
              <div className="relative">
                <Search className="absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-500" />
                <input
                  type="text"
                  value={addExSearch}
                  onChange={(e) => setAddExSearch(e.target.value)}
                  placeholder="Hareket veya alet ara..."
                  className="w-full rounded-xl border border-[#232736] bg-[#0e1017] py-2 pl-8 pr-3 text-xs text-white placeholder:text-slate-500 focus:border-emerald-400 focus:outline-none"
                />
              </div>
              <label className="flex cursor-pointer items-center gap-2 text-[11px] text-slate-300 select-none">
                <input
                  type="checkbox"
                  checked={addExOnlyAvailable}
                  onChange={(e) => setAddExOnlyAvailable(e.target.checked)}
                  className="accent-[#A6FF00]"
                />
                Sadece salonumdaki aletleri göster
              </label>
              <div className="max-h-[55vh] space-y-1.5 overflow-y-auto">
                {filteredAddExercises.map((ex) => {
                  const avail = isExerciseAvailable(ex, availableSet);
                  const isCustom = state.customExercises.some((c) => c.id === ex.id);
                  return (
                    <button
                      key={ex.id}
                      type="button"
                      onClick={() => addExerciseToWorkout(ex.id)}
                      className="flex w-full items-center justify-between gap-2 rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-left text-xs hover:border-[#A6FF00]/60"
                    >
                      <span className="truncate font-semibold text-white">
                        {isCustom ? '★ ' : ''}{ex.name}
                      </span>
                      <span className={`h-2 w-2 shrink-0 rounded-full ${avail ? 'bg-emerald-400' : 'bg-amber-400'}`} />
                    </button>
                  );
                })}
              </div>
            </div>
          </div>
        );
      })()}
      {formCamOpen && (
        <React.Suspense fallback={null}>
          <CameraFormAnalyzerModal
            open={formCamOpen}
            initialMode={recommendedFormMode(
              workout.exercises[0] ? exerciseMap[workout.exercises[0].exerciseId] : null,
            )}
            exerciseName={
              workout.exercises[0] ? exerciseMap[workout.exercises[0].exerciseId]?.name : workout.name
            }
            onClose={() => setFormCamOpen(false)}
          />
        </React.Suspense>
      )}
    </div>
  );
};
