export type EquipmentCategory =
  | 'machine'
  | 'cable'
  | 'free_weight'
  | 'bodyweight'
  | 'bench_rack';

export type ExerciseCategory = 'compound' | 'isolation' | 'bodyweight';

export type MuscleId =
  | 'chest'
  | 'upper_chest'
  | 'lats'
  | 'upper_back'
  | 'front_delts'
  | 'side_delts'
  | 'rear_delts'
  | 'biceps'
  | 'triceps'
  | 'forearms'
  | 'quads'
  | 'hamstrings'
  | 'glutes'
  | 'calves'
  | 'abs'
  | 'obliques'
  | 'lower_back';

export interface EquipmentItem {
  id: string;
  name: string;
  englishName: string;
  category: EquipmentCategory;
  icon: string;
  description: string;
  setupSummary: string;
  inCommercialGym: boolean;
  inMediumGym: boolean;
  inHomeMinimal: boolean;
}

export interface MachineSetup {
  seatHeight: string;
  pinAndWeight: string;
  gripAndStance: string;
  bodyPosition: string;
  safetyCheck: string;
}

export interface CommonMistake {
  mistake: string;
  fix: string;
}

export interface AlternativeRef {
  exerciseId: string;
  reason: string;
}

export interface Exercise {
  id: string;
  name: string;
  englishName: string;
  equipmentId: string;
  secondaryEquipmentIds: string[];
  category: ExerciseCategory;
  difficulty: 'Başlangıç' | 'Orta' | 'İleri';
  primaryMuscles: MuscleId[];
  secondaryMuscles: MuscleId[];
  machineSetup: MachineSetup;
  executionSteps: string[];
  breathing: string;
  tempo: string;
  tempoNote: string;
  commonMistakes: CommonMistake[];
  proTips: string[];
  alternatives: AlternativeRef[];
  defaultRestSeconds: number;
  defaultSets: number;
  defaultRepRange: string;
  animationType: string;
}

export interface ProgramExercise {
  exerciseId: string;
  targetSets: number;
  targetReps: string;
  targetRpe: number;
  restSeconds: number;
  supersetGroup?: string;
  note?: string;
}

export interface ProgramDay {
  id: string;
  name: string;
  focus: string;
  warmupId: string;
  cooldownId: string;
  estimatedMinutes: number;
  weekdayLabel?: string;
  recoveryTip?: string;
  exercises: ProgramExercise[];
}

export interface Program {
  id: string;
  name: string;
  subtitle: string;
  level: string;
  daysPerWeek: number;
  equipmentHint: string;
  gymId?: string;
  isCustom?: boolean;
  days: ProgramDay[];
}

export interface GymFacility {
  id: string;
  name: string;
  city: string;
  address: string;
  phone: string;
  sourceUrl: string;
  hours: string;
  closedDays: string[];
  equipmentBrand: string;
  analysisSummary: string;
  recoveryAmenities: string[];
  verifiedEquipmentIds: string[];
  unverifiedEquipmentIds: string[];
  availableEquipmentIds: string[];
  isCustom: boolean;
}

export type ProgramGoal = 'hypertrophy' | 'fat_loss' | 'strength' | 'conditioning';
export type ProgramFocus = 'balanced' | 'upper_push' | 'back_shoulders' | 'legs_glutes' | 'core_posture';

export interface ProgramGeneratorConfig {
  goal: ProgramGoal;
  daysPerWeek: 2 | 3 | 4 | 5 | 6;
  level: 'Başlangıç' | 'Orta' | 'İleri';
  durationMinutes: 40 | 55 | 75;
  focus: ProgramFocus;
  includeCardio: boolean;
  respectClosedDays: boolean;
  jointGuards?: import('@/engines/jointGuardAndBle').JointGuard[];
}

export interface WarmupDrill {
  name: string;
  durationOrReps: string;
  cue: string;
}

export interface RampStep {
  percent: number;
  reps: string;
  note: string;
}

export interface WarmupRoutine {
  id: string;
  name: string;
  durationMinutes: number;
  description: string;
  drills: WarmupDrill[];
  rampProtocol: RampStep[];
}

export interface StretchItem {
  name: string;
  durationSeconds: number;
  targetMuscle: string;
  cue: string;
}

export interface CooldownRoutine {
  id: string;
  name: string;
  durationMinutes: number;
  stretches: StretchItem[];
}

export type SetType = 'N' | 'W' | 'D' | 'SS' | 'F';

export interface WorkoutSetLog {
  id: string;
  type: SetType;
  weight: number;
  reps: number;
  rpe?: number;
  completed: boolean;
}

export interface ExerciseLog {
  id: string;
  exerciseId: string;
  targetReps: string;
  targetRpe?: number;
  restSeconds: number;
  supersetGroup?: string;
  note?: string;
  sets: WorkoutSetLog[];
}

export interface WorkoutSession {
  id: string;
  programId?: string;
  dayId?: string;
  name: string;
  startedAt: string; // ISO
  endedAt?: string; // ISO
  durationSeconds: number;
  estimatedCalories: number;
  avgHeartRate?: number;
  warmupId?: string;
  cooldownId?: string;
  exercises: ExerciseLog[];
}

export interface BodyMeasurement {
  id: string;
  date: string; // YYYY-MM-DD
  weightKg: number;
  bodyFatPercent?: number;
  chestCm?: number;
  waistCm?: number;
  armCm?: number;
  thighCm?: number;
  shoulderCm?: number;
}

export interface NutritionEntry {
  id: string;
  date: string; // YYYY-MM-DD
  name: string;
  calories: number;
  proteinG: number;
  carbsG: number;
  fatG: number;
  time: string;
}

export interface NutritionTargets {
  calories: number;
  proteinG: number;
  carbsG: number;
  fatG: number;
  waterMl: number;
}

export type GymProfilePreset = 'commercial' | 'medium' | 'home' | 'custom';

export interface GymProfile {
  preset: GymProfilePreset;
  name: string;
  availableEquipmentIds: string[];
}

export interface UserBiometrics {
  gender: 'male' | 'female';
  age: number;
  heightCm: number;
  weightKg: number;
  activity: 'sedentary' | 'light' | 'moderate' | 'active' | 'athlete';
  goal: 'cut' | 'maintain' | 'bulk';
}

export interface MesocycleState {
  name: string;
  totalWeeks: 4 | 5 | 6;
  currentWeek: number;
  isDeloadActive: boolean;
  startedAt: string;
}

export interface CardioRecoveryLog {
  id: string;
  date: string; // YYYY-MM-DD
  type: 'swim_25m' | 'sauna_hamam' | 'cardio';
  title: string;
  durationMinutes: number;
  laps?: number;
  meters?: number;
  calories?: number;
  notes?: string;
}

export interface WatchSEReadinessInput {
  date: string; // YYYY-MM-DD
  hrvMs: number;        // Watch SE HealthKit SDNN (örn. 48 ms)
  restingHrBpm: number; // Watch SE Dinlenme Nabzı (örn. 58 bpm)
  sleepHours: number;   // Watch SE Uyku Süresi (örn. 7.4 saat)
  baselineHrvMs?: number;
  baselineRhrBpm?: number;
}

export type ExerciseMotionProfile =
  | 'vertical_press'
  | 'horizontal_pull'
  | 'curl_arc'
  | 'lower_body';

export interface BloodPressureLog {
  id: string;
  date: string; // YYYY-MM-DD
  time: string; // HH:mm
  systolic: number;
  diastolic: number;
  pulseBpm?: number;
  context: 'morning' | 'evening' | 'pre_workout' | 'post_workout';
  source: 'manual_cuff' | 'apple_health_cuff';
}

export interface CardioHealthSnapshot {
  vo2Max?: number;      // ml/kg/dk (Watch SE yürüyüş/koşu tahmini)
  hrr1MinBpm?: number;  // 1 dk nabız düşüşü (BPM)
  updatedAt: string;
}

export interface GymCheckIn {
  id: string;
  gymId: string;
  gymName: string;
  checkedInAt: string; // ISO
  dateKey: string;     // YYYY-MM-DD
  source: 'qr' | 'turnstile_qr' | 'machine_qr' | 'deeplink' | 'manual';
  machineId?: string;
}

export interface AppState {
  activeProgramId: string;
  nextDayIndex: number;
  activeGymId: string;
  savedGyms: GymFacility[];
  customPrograms: Program[];
  customExercises: Exercise[];
  exerciseNotes: Record<string, string>;
  mesocycle: MesocycleState;
  cardioRecoveryLogs: CardioRecoveryLog[];
  gymProfile: GymProfile;
  sessions: WorkoutSession[];
  activeWorkout: WorkoutSession | null;
  measurements: BodyMeasurement[];
  nutritionEntries: NutritionEntry[];
  waterByDate: Record<string, number>;
  nutritionTargets: NutritionTargets;
  userBiometrics?: UserBiometrics;
  voiceCoachEnabled?: boolean;
  watchSEReadiness?: WatchSEReadinessInput;
  bloodPressureLogs: BloodPressureLog[];
  cardioHealth?: CardioHealthSnapshot;
  checkIns?: GymCheckIn[];
  gymQrBindings?: Record<string, string>;
  hasCompletedSetup?: boolean;
  swimLogs?: import('@/engines/swimEngine').SwimSessionLog[];
  swimPreferences?: {
    poolLength: import('@/engines/swimEngine').SwimPoolLength;
    css400Sec: number;
    css200Sec: number;
  };
  jointGuards?: import('@/engines/jointGuardAndBle').JointGuard[];
}

export type NavTab = 'dashboard' | 'library' | 'workout' | 'progress' | 'body' | 'profile';
