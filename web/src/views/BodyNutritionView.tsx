import React, { useEffect, useMemo, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  Calculator,
  Camera,
  ChevronDown,
  ChevronUp,
  Droplets,
  HeartPulse,
  Plus,
  Scale,
  Trash2,
  Utensils,
  Wind,
} from 'lucide-react';
import { calculateRollingWeightAverage, calculateWeeklyNutritionAdherence } from '@/engines/analytics';
import { speakTurkish } from '@/engines/coach';
import {
  detectStressOrIllnessSignal,
  evaluateBloodPressure,
  evaluateCardioHealth,
  getBreathingPhase,
} from '@/engines/healthSafety';
import { getDailyNutritionPrescription } from '@/engines/smartCoach';
import { createUniversalBarcodeDetector } from '@/engines/jointGuardAndBle';
import { calculateTDEEAndTargets } from '@/engines/tdee';
import type {
  AppState,
  BloodPressureLog,
  BodyMeasurement,
  CardioHealthSnapshot,
  NutritionEntry,
  NutritionTargets,
  UserBiometrics,
} from '@/types/models';

interface BodyNutritionViewProps {
  state: AppState;
  onAddMeasurement: (m: BodyMeasurement) => void;
  onDeleteMeasurement?: (id: string) => void;
  onAddWater: (date: string, deltaMl: number) => void;
  onAddMeal: (meal: NutritionEntry) => void;
  onDeleteMeal: (id: string) => void;
  onUpdateTargets: (targets: NutritionTargets, bio: UserBiometrics) => void;
  onAddBloodPressure?: (bp: BloodPressureLog) => void;
  onDeleteBloodPressure?: (id: string) => void;
  onUpdateCardioHealth?: (ch: CardioHealthSnapshot) => void;
}

const QUICK_MEALS = [
  { name: '3 Yumurta + 1 Dilim Tam Buğday', calories: 310, proteinG: 21, carbsG: 18, fatG: 16 },
  { name: 'Tavuk Göğsü (200g) + Pirinç', calories: 580, proteinG: 54, carbsG: 64, fatG: 9 },
  { name: 'Whey Protein Shake (1 Ölçek)', calories: 120, proteinG: 24, carbsG: 3, fatG: 2 },
  { name: 'Süzme Yoğurt (200g) + Muz', calories: 250, proteinG: 20, carbsG: 32, fatG: 4 },
  { name: 'Ton Balıklı Salata (160g)', calories: 290, proteinG: 36, carbsG: 10, fatG: 11 },
  { name: 'Izgara Somon (180g) + Sebze', calories: 420, proteinG: 38, carbsG: 12, fatG: 24 },
];

export const BodyNutritionView: React.FC<BodyNutritionViewProps> = ({
  state,
  onAddMeasurement,
  onDeleteMeasurement,
  onAddWater,
  onAddMeal,
  onDeleteMeal,
  onUpdateTargets,
  onAddBloodPressure,
  onDeleteBloodPressure,
  onUpdateCardioHealth,
}) => {
  const today = new Date().toISOString().slice(0, 10);
  const [bpSys, setBpSys] = useState('');
  const [bpDia, setBpDia] = useState('');
  const [bpPulse, setBpPulse] = useState('');
  const [bpContext, setBpContext] = useState<BloodPressureLog['context']>('morning');
  const [vo2Input, setVo2Input] = useState(state.cardioHealth?.vo2Max?.toString() ?? '');
  const [hrrInput, setHrrInput] = useState(state.cardioHealth?.hrr1MinBpm?.toString() ?? '');
  const [breathingActive, setBreathingActive] = useState(false);
  const [breathingSec, setBreathingSec] = useState(0);

  const sortedBP = useMemo(
    () =>
      [...state.bloodPressureLogs].sort((a, b) =>
        `${b.date} ${b.time}` > `${a.date} ${a.time}` ? 1 : -1,
      ),
    [state.bloodPressureLogs],
  );
  const latestBP = sortedBP[0];
  const latestBPAssessment = latestBP
    ? evaluateBloodPressure(latestBP.systolic, latestBP.diastolic)
    : null;
  const cardioEval = useMemo(
    () => evaluateCardioHealth(state.cardioHealth),
    [state.cardioHealth],
  );
  const stressSignal = useMemo(
    () => detectStressOrIllnessSignal(state.watchSEReadiness),
    [state.watchSEReadiness],
  );
  const breathingPhase = getBreathingPhase(breathingSec);

  useEffect(() => {
    if (!breathingActive) return;
    const id = window.setInterval(() => {
      setBreathingSec((prev) => {
        const next = prev + 1;
        if (next >= 120) {
          setBreathingActive(false);
          if (state.voiceCoachEnabled) speakTurkish('2 dakikalık soğuma nefesi tamamlandı.');
          return 0;
        }
        return next;
      });
    }, 1000);
    return () => clearInterval(id);
  }, [breathingActive, state.voiceCoachEnabled]);
  const [tdeeOpen, setTdeeOpen] = useState(false);
  const [tdeeSavedNotice, setTdeeSavedNotice] = useState(false);
  const [bio, setBio] = useState<UserBiometrics>(
    state.userBiometrics ?? {
      gender: 'male',
      age: 29,
      heightCm: 178,
      weightKg: state.measurements[state.measurements.length - 1]?.weightKg ?? 80,
      activity: 'moderate',
      goal: 'cut',
    },
  );

  const tdeeResult = useMemo(() => calculateTDEEAndTargets(bio), [bio]);

  const [weightInput, setWeightInput] = useState('');
  const [waistInput, setWaistInput] = useState('');
  const [fatInput, setFatInput] = useState('');
  const [chestInput, setChestInput] = useState('');
  const [armInput, setArmInput] = useState('');

  const [mealName, setMealName] = useState('');
  const [mealCal, setMealCal] = useState('');
  const [mealPro, setMealPro] = useState('');
  const [mealCarb, setMealCarb] = useState('');
  const [mealFat, setMealFat] = useState('');

  const [barcodeInput, setBarcodeInput] = useState('');
  const [barcodeLoading, setBarcodeLoading] = useState(false);
  const [barcodeError, setBarcodeError] = useState<string | null>(null);
  const [barcodeGrams, setBarcodeGrams] = useState(100);
  const [scanOpen, setScanOpen] = useState(false);
  const scanVideoRef = React.useRef<HTMLVideoElement | null>(null);
  const scanStreamRef = React.useRef<MediaStream | null>(null);
  const scanTimerRef = React.useRef<number | null>(null);
  const [barcodeItem, setBarcodeItem] = useState<{
    name: string;
    brand: string;
    kcalPer100g: number;
    proteinPer100g: number;
    carbsPer100g: number;
    fatPer100g: number;
  } | null>(null);

  const stopBarcodeCamera = () => {
    if (scanTimerRef.current !== null) {
      window.clearInterval(scanTimerRef.current);
      scanTimerRef.current = null;
    }
    if (scanStreamRef.current) {
      scanStreamRef.current.getTracks().forEach((t) => t.stop());
      scanStreamRef.current = null;
    }
    setScanOpen(false);
  };

  useEffect(() => () => stopBarcodeCamera(), []);

  const lookupBarcodeCode = async (rawCode: string) => {
    const cleaned = rawCode.replace(/\D/g, '');
    if (cleaned.length < 8) {
      setBarcodeError('En az 8 haneli barkod gir.');
      return;
    }
    setBarcodeInput(cleaned);
    setBarcodeLoading(true);
    setBarcodeError(null);
    setBarcodeItem(null);
    try {
      const res = await fetch(
        `https://world.openfoodfacts.org/api/v2/product/${cleaned}.json?fields=product_name,product_name_tr,brands,nutriments`,
      );
      if (!res.ok) throw new Error('Bulunamadı');
      const json = (await res.json()) as {
        status?: number;
        product?: {
          product_name?: string;
          product_name_tr?: string;
          brands?: string;
          nutriments?: Record<string, number | string>;
        };
      };
      if (json.status !== 1 || !json.product) {
        setBarcodeError('Ürün OpenFoodFacts veritabanında bulunamadı.');
        return;
      }
      const n = json.product.nutriments ?? {};
      const num = (k: string) => Number(String(n[k] ?? 0).replace(',', '.')) || 0;
      const name = json.product.product_name_tr?.trim() || json.product.product_name?.trim() || `Ürün ${cleaned}`;
      setBarcodeItem({
        name,
        brand: json.product.brands?.trim() ?? '',
        kcalPer100g: num('energy-kcal_100g') || num('energy_100g') / 4.184,
        proteinPer100g: num('proteins_100g'),
        carbsPer100g: num('carbohydrates_100g'),
        fatPer100g: num('fat_100g'),
      });
      setBarcodeGrams(100);
    } catch {
      setBarcodeError('Ürün aranırken bağlantı hatası oluştu.');
    } finally {
      setBarcodeLoading(false);
    }
  };

  const sortedMeasurements = useMemo(
    () => [...state.measurements].sort((a, b) => (a.date > b.date ? 1 : -1)),
    [state.measurements],
  );
  const rollingWeights = useMemo(
    () => calculateRollingWeightAverage(sortedMeasurements, 7),
    [sortedMeasurements],
  );
  const weeklyAdherence = useMemo(
    () => calculateWeeklyNutritionAdherence(state.nutritionEntries, state.nutritionTargets, 7),
    [state.nutritionEntries, state.nutritionTargets],
  );
  const latest = sortedMeasurements[sortedMeasurements.length - 1];
  const latestRolling = rollingWeights[rollingWeights.length - 1];
  const first = sortedMeasurements[0];
  const weightDelta = latest && first ? Math.round((latest.weightKg - first.weightKg) * 10) / 10 : 0;

  const todayMeals = state.nutritionEntries.filter((n) => n.date === today);
  const totals = todayMeals.reduce(
    (acc, m) => ({
      calories: acc.calories + m.calories,
      proteinG: acc.proteinG + m.proteinG,
      carbsG: acc.carbsG + m.carbsG,
      fatG: acc.fatG + m.fatG,
    }),
    { calories: 0, proteinG: 0, carbsG: 0, fatG: 0 },
  );
  const todayWater = state.waterByDate[today] ?? 0;
  const didStrengthToday = state.sessions.some((s) => s.endedAt && s.startedAt.slice(0, 10) === today);
  const todayCardio = state.cardioRecoveryLogs.filter((l) => l.date === today);
  const nutritionRx = useMemo(
    () =>
      getDailyNutritionPrescription(
        bio,
        state.nutritionTargets,
        !!state.activeWorkout || didStrengthToday,
        todayCardio.some((l) => l.type === 'swim_25m' || l.type === 'cardio'),
        todayCardio.filter((l) => l.type === 'sauna_hamam').length,
      ),
    [bio, state.nutritionTargets, state.activeWorkout, didStrengthToday, todayCardio],
  );

  const handleSaveMeasurement = (e: React.FormEvent) => {
    e.preventDefault();
    const w = Number(weightInput);
    if (!w || w <= 0) return;
    onAddMeasurement({
      id: `m-${Date.now()}`,
      date: today,
      weightKg: w,
      bodyFatPercent: fatInput ? Number(fatInput) : undefined,
      waistCm: waistInput ? Number(waistInput) : undefined,
      chestCm: chestInput ? Number(chestInput) : undefined,
      armCm: armInput ? Number(armInput) : undefined,
    });
    setWeightInput('');
    setFatInput('');
    setWaistInput('');
    setChestInput('');
    setArmInput('');
  };

  const handleAddCustomMeal = (e: React.FormEvent) => {
    e.preventDefault();
    if (!mealName.trim()) return;
    onAddMeal({
      id: `n-${Date.now()}`,
      date: today,
      name: mealName.trim(),
      calories: Number(mealCal) || 0,
      proteinG: Number(mealPro) || 0,
      carbsG: Number(mealCarb) || 0,
      fatG: Number(mealFat) || 0,
      time: new Date().toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit' }),
    });
    setMealName('');
    setMealCal('');
    setMealPro('');
    setMealCarb('');
    setMealFat('');
  };

  const renderMacroRing = (label: string, val: number, target: number, color: string, unit: string) => {
    const pct = Math.min(1, target > 0 ? val / target : 0);
    const r = 28;
    const c = 2 * Math.PI * r;
    const offset = c * (1 - pct);
    return (
      <div className="flex flex-col items-center rounded-2xl border border-white/[0.08] bg-[#09090b] p-3">
        <div className="relative h-16 w-16">
          <svg className="h-16 w-16 -rotate-90" viewBox="0 0 70 70">
            <circle cx="35" cy="35" r={r} fill="none" stroke="#1e2230" strokeWidth="6" />
            <circle
              cx="35"
              cy="35"
              r={r}
              fill="none"
              stroke={color}
              strokeWidth="6"
              strokeLinecap="round"
              strokeDasharray={c}
              strokeDashoffset={offset}
            />
          </svg>
          <span className="absolute inset-0 flex items-center justify-center font-mono text-xs font-bold text-white">
            {Math.round(pct * 100)}%
          </span>
        </div>
        <div className="mt-1.5 text-[11px] font-semibold text-white">{label}</div>
        <div className="font-mono text-[10px] text-zinc-400">
          {val} / {target} {unit}
        </div>
      </div>
    );
  };

  const renderWeightChart = () => {
    if (rollingWeights.length === 0) {
      return <p className="text-xs text-zinc-500">Grafik için ilk kilonu kaydet.</p>;
    }
    const w = 420;
    const h = 140;
    const padX = 28;
    const padY = 22;
    const vals = rollingWeights.flatMap((m) => [m.weightKg, m.rollingAvgKg]);
    const min = Math.min(...vals) - 0.8;
    const max = Math.max(...vals) + 0.8;
    const range = max - min || 1;
    const pts = rollingWeights.map((m, i) => ({
      ...m,
      x: rollingWeights.length === 1 ? w / 2 : padX + (i / (rollingWeights.length - 1)) * (w - padX * 2),
      y: h - padY - ((m.weightKg - min) / range) * (h - padY * 2),
      avgY: h - padY - ((m.rollingAvgKg - min) / range) * (h - padY * 2),
    }));
    return (
      <div className="space-y-1.5">
        <svg viewBox={`0 0 ${w} ${h}`} className="w-full h-auto rounded-xl bg-[#09090b] p-2 border border-white/[0.08]">
          {pts.length > 1 && (
            <polyline
              fill="none"
              stroke="#fb923c"
              strokeWidth="2.5"
              points={pts.map((p) => `${p.x},${p.y}`).join(' ')}
            />
          )}
          {pts.length > 1 && (
            <polyline
              fill="none"
              stroke="#34d399"
              strokeWidth="2"
              strokeDasharray="4 3"
              points={pts.map((p) => `${p.x},${p.avgY}`).join(' ')}
            />
          )}
          {pts.map((p) => (
            <g key={p.id}>
              <circle cx={p.x} cy={p.y} r="4" fill="#fb923c" stroke="#090a0f" strokeWidth="2" />
              <text x={p.x} y={p.y - 9} textAnchor="middle" fill="#f1f5f9" fontSize="10" fontWeight="600">
                {p.weightKg}
              </text>
              <text x={p.x} y={h - 4} textAnchor="middle" fill="#64748b" fontSize="9">
                {p.date.slice(5)}
              </text>
            </g>
          ))}
        </svg>
        <div className="flex flex-wrap items-center justify-between gap-2 text-[10px] text-zinc-400">
          <div className="flex items-center gap-3">
            <span className="flex items-center gap-1"><span className="h-0.5 w-3 bg-orange-400 inline-block" /> Tartı</span>
            <span className="flex items-center gap-1"><span className="h-0.5 w-3 border-t border-dashed border-emerald-400 inline-block" /> 7 günlük trend</span>
          </div>
          {latestRolling && (
            <span className="font-mono text-[#A6FF00]">Ort: {latestRolling.rollingAvgKg.toFixed(1)} kg</span>
          )}
        </div>
      </div>
    );
  };

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-2xl font-bold text-white">Vücut Ölçümleri & Günlük Beslenme</h1>
        <p className="text-xs text-zinc-400">
          Kişisel TDEE/Makro hesaplayıcı, kilo trendi, makro halkaları ve hızlı Türkçe öğün kayıtları.
        </p>
      </div>

      {/* Recomposition Carb-Cycling Banner */}
      <div className="rounded-2xl border border-white/[0.08] bg-[#121215] p-4 space-y-1">
        <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
          <span className={`font-bold ${nutritionRx.isTrainingDay ? 'text-[#A6FF00]' : 'text-white'}`}>
            {nutritionRx.modeLabelTR}
          </span>
          <span className="font-mono text-zinc-300 tabular-nums">
            {nutritionRx.calories} kcal · {nutritionRx.proteinG}g P · {nutritionRx.carbsG}g K · {(nutritionRx.waterMl / 1000).toFixed(1)}L su
          </span>
        </div>
        <p className="text-xs text-zinc-400">{nutritionRx.coachNoteTR}</p>
      </div>

      {/* Collapsible TDEE / Macro Calculator */}
      <div className="rounded-3xl border border-[#A6FF00]/35 bg-[#121215] overflow-hidden">
        <button
          type="button"
          onClick={() => setTdeeOpen((v) => !v)}
          className="flex w-full items-center justify-between px-5 py-3.5 text-left"
        >
          <div className="flex items-center gap-2">
            <Calculator className="h-4 w-4 text-[#A6FF00]" />
            <span className="text-sm font-bold text-white">Kişisel Kalori / Protein / Su Hesaplayıcı (BMR & TDEE)</span>
          </div>
          {tdeeOpen ? <ChevronUp className="h-4 w-4 text-zinc-400" /> : <ChevronDown className="h-4 w-4 text-zinc-400" />}
        </button>

        {tdeeOpen && (
          <div className="border-t border-white/[0.08] p-5 space-y-4">
            <div className="grid gap-2.5 grid-cols-2 sm:grid-cols-3 lg:grid-cols-6">
              <label className="text-xs space-y-1">
                <span className="text-zinc-400">Cinsiyet</span>
                <select value={bio.gender} onChange={(e) => setBio({ ...bio, gender: e.target.value as 'male'|'female' })} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-white">
                  <option value="male">Erkek</option>
                  <option value="female">Kadın</option>
                </select>
              </label>
              <label className="text-xs space-y-1">
                <span className="text-zinc-400">Yaş</span>
                <input type="number" value={bio.age} onChange={(e) => setBio({ ...bio, age: Number(e.target.value) })} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-white" />
              </label>
              <label className="text-xs space-y-1">
                <span className="text-zinc-400">Boy (cm)</span>
                <input type="number" value={bio.heightCm} onChange={(e) => setBio({ ...bio, heightCm: Number(e.target.value) })} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-white" />
              </label>
              <label className="text-xs space-y-1">
                <span className="text-zinc-400">Kilo (kg)</span>
                <input type="number" step="0.5" value={bio.weightKg} onChange={(e) => setBio({ ...bio, weightKg: Number(e.target.value) })} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-white" />
              </label>
              <label className="text-xs space-y-1">
                <span className="text-zinc-400">Aktivite</span>
                <select value={bio.activity} onChange={(e) => setBio({ ...bio, activity: e.target.value as UserBiometrics['activity'] })} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-white">
                  <option value="sedentary">Hareketsiz</option>
                  <option value="light">Hafif (1–2 gün)</option>
                  <option value="moderate">Orta (3–4 gün)</option>
                  <option value="active">Aktif (5–6 gün)</option>
                  <option value="athlete">Atlet (7 gün)</option>
                </select>
              </label>
              <label className="text-xs space-y-1">
                <span className="text-zinc-400">Hedef</span>
                <select value={bio.goal} onChange={(e) => setBio({ ...bio, goal: e.target.value as UserBiometrics['goal'] })} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-white">
                  <option value="cut">Yağ Yakımı (Definasyon)</option>
                  <option value="maintain">Kilo Koruma</option>
                  <option value="bulk">Temiz Kas (Lean Bulk)</option>
                </select>
              </label>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-white/[0.08] bg-[#09090b] p-4">
              <div className="space-y-1">
                <div className="flex flex-wrap items-center gap-3 text-xs font-mono">
                  <span className="text-zinc-400">BMR: <strong className="text-white">{tdeeResult.bmr}</strong></span>
                  <span className="text-zinc-400">TDEE: <strong className="text-white">{tdeeResult.tdee}</strong></span>
                  <span className="text-orange-400">Hedef: <strong>{tdeeResult.targets.calories} kcal</strong></span>
                  <span className="text-[#A6FF00]">P: <strong>{tdeeResult.targets.proteinG}g</strong></span>
                  <span className="text-sky-400">K: <strong>{tdeeResult.targets.carbsG}g</strong></span>
                  <span className="text-rose-400">Y: <strong>{tdeeResult.targets.fatG}g</strong></span>
                  <span className="text-cyan-400">Su: <strong>{tdeeResult.targets.waterMl}ml</strong></span>
                </div>
                <p className="text-[11px] text-zinc-400">{tdeeResult.goalNote}</p>
              </div>
              <button
                type="button"
                onClick={() => {
                  onUpdateTargets(tdeeResult.targets, bio);
                  setTdeeSavedNotice(true);
                  setTimeout(() => setTdeeSavedNotice(false), 2500);
                }}
                className="rounded-xl bg-[#A6FF00] px-4 py-2 text-xs font-bold text-[#090a0f] hover:bg-[#b8ff33]"
              >
                {tdeeSavedNotice ? 'Hedefler Uygulandı ✓' : 'Günlük Hedeflere Uygula'}
              </button>
            </div>
          </div>
        )}
      </div>

      {/* Macro Rings */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-5">
        {renderMacroRing('Kalori', totals.calories, state.nutritionTargets.calories, '#fb923c', 'kcal')}
        {renderMacroRing('Protein', totals.proteinG, state.nutritionTargets.proteinG, '#34d399', 'g')}
        {renderMacroRing('Karb.', totals.carbsG, state.nutritionTargets.carbsG, '#38bdf8', 'g')}
        {renderMacroRing('Yağ', totals.fatG, state.nutritionTargets.fatG, '#f43f5e', 'g')}
        {renderMacroRing('Su', todayWater, state.nutritionTargets.waterMl, '#0ea5e9', 'ml')}
      </div>

      {/* Weekly Nutrition Adherence Summary */}
      {weeklyAdherence.loggedDays > 0 && (
        <div className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-white/[0.08] bg-[#121215] px-4 py-2.5 text-xs">
          <span className="font-semibold text-zinc-300">
            Son 7 Gün Beslenme Özeti ({weeklyAdherence.loggedDays} kayıtlı gün)
          </span>
          <div className="flex flex-wrap items-center gap-3 font-mono text-[11px]">
            <span className="text-orange-300">Ort. {weeklyAdherence.avgCalories} kcal</span>
            <span className="text-[#A6FF00]">Ort. {weeklyAdherence.avgProteinG}g P</span>
            <span className="rounded-lg bg-[#A6FF00]/15 px-2 py-0.5 text-[#A6FF00]">
              Protein Uyumu %{weeklyAdherence.proteinAdherencePct}
            </span>
          </div>
        </div>
      )}

      {/* Health & Cardiovascular Safety Section (Watch SE + Cuff BP Bridge) */}
      <div className="grid gap-4 lg:grid-cols-2">
        {/* Blood Pressure Log & Exercise Safety */}
        <div className="rounded-3xl border border-rose-500/30 bg-[#121215] p-5 space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h2 className="flex items-center gap-2 text-base font-bold text-white">
              <HeartPulse className="h-4 w-4 text-rose-400" />
              Tansiyon Günlüğü & Egzersiz Güvenliği
            </h2>
            {latestBPAssessment && (
              <span className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${
                latestBPAssessment.severity === 'critical' || latestBPAssessment.severity === 'high'
                  ? 'bg-rose-500/20 text-rose-300'
                  : latestBPAssessment.severity === 'elevated'
                  ? 'bg-amber-500/20 text-amber-300'
                  : 'bg-emerald-500/20 text-[#A6FF00]'
              }`}>
                {latestBPAssessment.category}
              </span>
            )}
          </div>
          <p className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-[11px] text-zinc-300 leading-snug">
            <strong>Önemli:</strong> Akıllı saatler doğrudan tansiyon ölçmez. Üst kol manşonlu tansiyon aleti (veya Apple Sağlık) ölçümlerini buraya kaydet; DemirFit antrenman nefes ve yük önerisini otomatik uyarlasın.
          </p>

          {latestBP && latestBPAssessment && (
            <div className="rounded-xl border border-rose-500/25 bg-rose-500/5 p-3 text-xs space-y-1">
              <div className="flex items-center justify-between font-mono">
                <span className="font-bold text-white text-sm">
                  Son Ölçüm: {latestBP.systolic}/{latestBP.diastolic} mmHg
                </span>
                <span className="text-[10px] text-zinc-400">{latestBP.date} {latestBP.time}</span>
              </div>
              <p className="text-[11px] text-zinc-300">{latestBPAssessment.workoutGuidanceTR}</p>
            </div>
          )}

          {sortedBP.length > 1 && (() => {
            const ptsData = [...sortedBP].reverse().slice(-8);
            const w = 360;
            const h = 90;
            const px = 24;
            const py = 14;
            const allV = ptsData.flatMap((p) => [p.systolic, p.diastolic]);
            const min = Math.min(...allV) - 6;
            const max = Math.max(...allV) + 6;
            const rng = max - min || 1;
            const mapPts = (valFn: (p: BloodPressureLog) => number) =>
              ptsData
                .map((p, i) => {
                  const x = ptsData.length === 1 ? w / 2 : px + (i / (ptsData.length - 1)) * (w - px * 2);
                  const y = h - py - ((valFn(p) - min) / rng) * (h - py * 2);
                  return `${x},${y}`;
                })
                .join(' ');
            return (
              <svg viewBox={`0 0 ${w} ${h}`} className="w-full h-auto rounded-xl bg-[#09090b] p-1 border border-white/[0.08]">
                <polyline fill="none" stroke="#fb7185" strokeWidth="2" points={mapPts((p) => p.systolic)} />
                <polyline fill="none" stroke="#38bdf8" strokeWidth="2" points={mapPts((p) => p.diastolic)} />
                <text x={6} y={14} fill="#fb7185" fontSize="8">Sistolik</text>
                <text x={6} y={24} fill="#38bdf8" fontSize="8">Diyastolik</text>
              </svg>
            );
          })()}

          {onAddBloodPressure && (
            <form
              onSubmit={(e) => {
                e.preventDefault();
                const s = Number(bpSys);
                const d = Number(bpDia);
                if (!s || !d) return;
                onAddBloodPressure({
                  id: `bp-${Date.now()}`,
                  date: today,
                  time: new Date().toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit' }),
                  systolic: s,
                  diastolic: d,
                  pulseBpm: bpPulse ? Number(bpPulse) : undefined,
                  context: bpContext,
                  source: 'manual_cuff',
                });
                setBpSys('');
                setBpDia('');
                setBpPulse('');
              }}
              className="grid grid-cols-2 gap-2 sm:grid-cols-4"
            >
              <input type="number" min="70" max="240" required placeholder="Sistolik (120)" value={bpSys} onChange={(e) => setBpSys(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-xs text-white" />
              <input type="number" min="40" max="150" required placeholder="Diyastolik (80)" value={bpDia} onChange={(e) => setBpDia(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-xs text-white" />
              <select value={bpContext} onChange={(e) => setBpContext(e.target.value as BloodPressureLog['context'])} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-2 py-2 text-xs text-white">
                <option value="morning">Sabah</option>
                <option value="evening">Akşam</option>
                <option value="pre_workout">Antrenman Öncesi</option>
                <option value="post_workout">Antrenman Sonrası</option>
              </select>
              <button type="submit" className="rounded-xl bg-rose-400 py-2 text-xs font-bold text-[#090a0f] hover:bg-rose-300">
                Kaydet
              </button>
            </form>
          )}

          {sortedBP.length > 0 && (
            <div className="max-h-28 space-y-1 overflow-y-auto pr-1">
              {sortedBP.slice(0, 5).map((bp) => (
                <div key={bp.id} className="flex items-center justify-between rounded-lg border border-white/[0.08] bg-[#09090b] px-3 py-1.5 text-[11px] font-mono">
                  <span>
                    <strong className="text-white">{bp.systolic}/{bp.diastolic}</strong>{' '}
                    <span className="text-zinc-400">· {bp.date} {bp.time}</span>
                  </span>
                  {onDeleteBloodPressure && (
                    <button type="button" onClick={() => onDeleteBloodPressure(bp.id)} className="text-slate-600 hover:text-rose-400">
                      <Trash2 className="h-3.5 w-3.5" />
                    </button>
                  )}
                </div>
              ))}
            </div>
          )}
        </div>

        {/* VO2max + HRR-1min + Stress Warning + 2-min 4-4-6 Breathing */}
        <div className="rounded-3xl border border-white/[0.08] bg-[#121215] p-5 space-y-3">
          <h2 className="flex items-center gap-2 text-base font-bold text-white">
            <Activity className="h-4 w-4 text-cyan-400" />
            Kardiyo Sağlık, Erken Uyarı & Soğuma Nefesi
          </h2>

          {/* Stress / Illness Early Warning */}
          <div className={`flex items-start gap-2 rounded-xl border p-3 text-[11px] ${
            stressSignal.level === 'alert'
              ? 'border-rose-500/40 bg-rose-500/10 text-rose-200'
              : stressSignal.level === 'caution'
              ? 'border-amber-500/40 bg-amber-500/10 text-amber-200'
              : 'border-[#A6FF00]/35 bg-[#A6FF00]/12 text-emerald-200'
          }`}>
            <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
            <div>
              <div className="font-bold">{stressSignal.titleTR}</div>
              <p className="mt-0.5 opacity-90">{stressSignal.adviceTR}</p>
            </div>
          </div>

          {/* VO2max & HRR-1min */}
          <div className="rounded-xl border border-white/[0.08] bg-[#09090b] p-3 space-y-2">
            <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
              <span className="font-semibold text-white">VO₂max & 1 Dk Nabız Düşüşü (HRR)</span>
              <span className="font-mono text-[10px] text-cyan-300">
                {cardioEval.vo2LabelTR} · {cardioEval.hrrLabelTR}
              </span>
            </div>
            <p className="text-[11px] text-zinc-400">{cardioEval.summaryTR}</p>
            {onUpdateCardioHealth && (
              <div className="grid grid-cols-3 gap-2 pt-1">
                <input type="number" step="0.1" placeholder="VO₂max (44.2)" value={vo2Input} onChange={(e) => setVo2Input(e.target.value)} className="rounded-lg border border-white/[0.08] bg-[#141722] px-2.5 py-1.5 text-xs text-white" />
                <input type="number" placeholder="HRR-1dk (28)" value={hrrInput} onChange={(e) => setHrrInput(e.target.value)} className="rounded-lg border border-white/[0.08] bg-[#141722] px-2.5 py-1.5 text-xs text-white" />
                <button
                  type="button"
                  onClick={() =>
                    onUpdateCardioHealth({
                      vo2Max: vo2Input ? Number(vo2Input) : undefined,
                      hrr1MinBpm: hrrInput ? Number(hrrInput) : undefined,
                      updatedAt: today,
                    })
                  }
                  className="rounded-lg bg-cyan-400 py-1.5 text-xs font-bold text-[#090a0f]"
                >
                  Güncelle
                </button>
              </div>
            )}
          </div>

          {/* 2-min 4-4-6 Cooldown Breathing */}
          <div className="rounded-xl border border-[#A6FF00]/35 bg-emerald-500/5 p-3 space-y-2">
            <div className="flex items-center justify-between">
              <span className="flex items-center gap-1.5 text-xs font-bold text-white">
                <Wind className="h-4 w-4 text-[#A6FF00]" />
                2 Dk 4-4-6 Soğuma Nefesi
              </span>
              <button
                type="button"
                onClick={() => {
                  if (breathingActive) {
                    setBreathingActive(false);
                    setBreathingSec(0);
                  } else {
                    setBreathingSec(0);
                    setBreathingActive(true);
                  }
                }}
                className={`rounded-lg px-3 py-1 text-[11px] font-bold ${
                  breathingActive ? 'bg-rose-400 text-[#090a0f]' : 'bg-[#A6FF00] text-[#090a0f]'
                }`}
              >
                {breathingActive ? 'Durdur' : 'Başlat (2 dk)'}
              </button>
            </div>
            {breathingActive ? (
              <div className="flex items-center gap-3 pt-1">
                <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full border-2 border-emerald-400 bg-emerald-500/20 font-mono text-base font-bold text-white">
                  {breathingPhase.remainingInPhase}s
                </div>
                <div className="flex-1 space-y-1">
                  <div className="flex items-center justify-between text-xs font-semibold text-[#A6FF00]">
                    <span>{breathingPhase.labelTR}</span>
                    <span className="font-mono text-[10px] text-zinc-400">
                      Döngü {breathingPhase.cycleNumber} · {120 - breathingSec}s kaldı
                    </span>
                  </div>
                  <div className="h-2 w-full rounded-full bg-[#1a2030] overflow-hidden">
                    <div className="h-full rounded-full bg-[#A6FF00] transition-all duration-500" style={{ width: `${breathingPhase.progressPct}%` }} />
                  </div>
                </div>
              </div>
            ) : (
              <p className="text-[11px] text-zinc-400">
                Antrenman veya stres sonrası 4 sn al · 4 sn tut · 6 sn yavaşça ver. Titreşim veya ekran takibiyle göz kapalı da uygulanır.
              </p>
            )}
          </div>
        </div>
      </div>

      {/* Water Quick Add */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-white/[0.08] bg-sky-500/10 px-4 py-3">
        <div className="flex items-center gap-2 text-sm font-semibold text-sky-200">
          <Droplets className="h-5 w-5 text-sky-400" />
          <span>Su: {todayWater} / {state.nutritionTargets.waterMl} ml</span>
        </div>
        <div className="flex flex-wrap gap-2">
          <button type="button" onClick={() => onAddWater(today, 250)} className="rounded-xl bg-sky-400 px-3 py-1.5 text-xs font-bold text-[#090a0f] hover:bg-sky-300">
            +250 ml
          </button>
          <button type="button" onClick={() => onAddWater(today, 500)} className="rounded-xl bg-sky-500/30 border border-sky-400/50 px-3 py-1.5 text-xs font-bold text-sky-200 hover:bg-sky-500/40">
            +500 ml (Sauna/Havuz)
          </button>
        </div>
      </div>

      <div className="grid gap-4 lg:grid-cols-2">
        {/* Nutrition Panel */}
        <div className="rounded-3xl border border-white/[0.08] bg-[#121215] p-5 space-y-4">
          <h2 className="flex items-center gap-2 text-base font-bold text-white">
            <Utensils className="h-4 w-4 text-[#A6FF00]" />
            Günlük Öğün Kayıtları
          </h2>

          <div className="flex flex-wrap gap-1.5">
            {QUICK_MEALS.map((qm) => (
              <button
                key={qm.name}
                type="button"
                onClick={() =>
                  onAddMeal({
                    id: `n-${Date.now()}-${Math.random()}`,
                    date: today,
                    ...qm,
                    time: new Date().toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit' }),
                  })
                }
                className="rounded-lg border border-white/[0.1] bg-[#1a1a20] px-2.5 py-1.5 text-[11px] text-zinc-200 hover:border-[#A6FF00]/60"
              >
                + {qm.name} <span className="text-[#A6FF00]">({qm.proteinG}g P)</span>
              </button>
            ))}
          </div>

          <form onSubmit={handleAddCustomMeal} className="grid grid-cols-2 gap-2 sm:grid-cols-4">
            <input type="text" placeholder="Öğün adı" value={mealName} onChange={(e) => setMealName(e.target.value)} className="col-span-2 rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white focus:border-emerald-400 focus:outline-none sm:col-span-4" />
            <input type="number" placeholder="kcal" value={mealCal} onChange={(e) => setMealCal(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-xs text-white" />
            <input type="number" placeholder="Protein g" value={mealPro} onChange={(e) => setMealPro(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-xs text-white" />
            <input type="number" placeholder="Karb g" value={mealCarb} onChange={(e) => setMealCarb(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-xs text-white" />
            <input type="number" placeholder="Yağ g" value={mealFat} onChange={(e) => setMealFat(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-2.5 py-2 text-xs text-white" />
            <button type="submit" className="col-span-2 flex items-center justify-center gap-1 rounded-xl bg-[#A6FF00] py-2 text-xs font-bold text-[#090a0f] sm:col-span-4">
              <Plus className="h-3.5 w-3.5" /> Öğün Ekle
            </button>
          </form>

          <div className="space-y-1.5">
            {todayMeals.map((m) => (
              <div key={m.id} className="flex items-center justify-between rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs">
                <div>
                  <div className="font-semibold text-white">{m.name}</div>
                  <div className="text-[10px] text-zinc-400">
                    {m.time} · {m.calories} kcal · P:{m.proteinG}g · K:{m.carbsG}g · Y:{m.fatG}g
                  </div>
                </div>
                <button type="button" onClick={() => onDeleteMeal(m.id)} className="text-slate-600 hover:text-rose-400">
                  <Trash2 className="h-3.5 w-3.5" />
                </button>
              </div>
            ))}
          </div>

          {/* OpenFoodFacts Barcode Lookup */}
          <div className="border-t border-white/[0.08] pt-3 space-y-2.5">
            <div className="flex items-center justify-between">
              <div className="text-xs font-bold text-white">Barkod ile Öğün Ekle</div>
              <button
                type="button"
                onClick={async () => {
                  if (scanOpen) {
                    stopBarcodeCamera();
                    return;
                  }
                  setBarcodeError(null);
                  setScanOpen(true);
                  try {
                    const stream = await navigator.mediaDevices.getUserMedia({
                      video: { facingMode: 'environment' },
                    });
                    scanStreamRef.current = stream;
                    if (scanVideoRef.current) {
                      scanVideoRef.current.srcObject = stream;
                      await scanVideoRef.current.play();
                    }
                    const detector = await createUniversalBarcodeDetector(['ean_13', 'ean_8', 'upc_e', 'code_128']);
                    scanTimerRef.current = window.setInterval(async () => {
                      if (!scanVideoRef.current || scanVideoRef.current.readyState < 2) return;
                      try {
                        const hits = await detector.detect(scanVideoRef.current);
                        const code = hits[0]?.rawValue;
                        if (code && code.replace(/\D/g, '').length >= 8) {
                          stopBarcodeCamera();
                          void lookupBarcodeCode(code);
                        }
                      } catch {
                        // ignore transient frame error
                      }
                    }, 420);
                  } catch {
                    stopBarcodeCamera();
                    setBarcodeError('Kamera açılamadı; barkodu elle girebilirsin.');
                  }
                }}
                className="inline-flex items-center gap-1.5 rounded-lg border border-[#A6FF00]/40 bg-[#A6FF00]/10 px-2.5 py-1 text-[11px] font-bold text-[#A6FF00] hover:bg-[#A6FF00]/20"
              >
                <Camera className="h-3.5 w-3.5" /> {scanOpen ? 'Kamerayı Kapat' : 'Kamerayla Tara'}
              </button>
            </div>
            {scanOpen && (
              <div className="relative overflow-hidden rounded-xl border border-[#A6FF00]/40 bg-black">
                <video ref={scanVideoRef} playsInline muted className="h-44 w-full object-cover" />
                <div className="pointer-events-none absolute inset-0 flex items-center justify-center">
                  <div className="h-20 w-52 rounded-lg border-2 border-[#A6FF00]" />
                </div>
              </div>
            )}
            <form
              onSubmit={(e) => {
                e.preventDefault();
                void lookupBarcodeCode(barcodeInput);
              }}
              className="flex gap-2"
            >
              <input
                type="text"
                inputMode="numeric"
                placeholder="Barkod (örn. 869...)"
                value={barcodeInput}
                onChange={(e) => setBarcodeInput(e.target.value)}
                className="flex-1 rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white"
              />
              <button
                type="submit"
                disabled={barcodeLoading}
                className="rounded-xl bg-[#A6FF00] px-4 py-2 text-xs font-bold text-black hover:bg-[#b8ff33] disabled:opacity-50"
              >
                {barcodeLoading ? '...' : 'Ara'}
              </button>
            </form>
            {barcodeError && <p className="text-[11px] text-amber-300">{barcodeError}</p>}
            {barcodeItem && (() => {
              const f = barcodeGrams / 100;
              const kcal = Math.round(barcodeItem.kcalPer100g * f);
              const pro = Math.round(barcodeItem.proteinPer100g * f);
              const carb = Math.round(barcodeItem.carbsPer100g * f);
              const fat = Math.round(barcodeItem.fatPer100g * f);
              return (
                <div className="rounded-xl border border-[#A6FF00]/35 bg-[#09090b] p-3 space-y-2 text-xs">
                  <div className="flex items-center justify-between gap-2">
                    <div>
                      <div className="font-bold text-white">{barcodeItem.name}</div>
                      {barcodeItem.brand && <div className="text-[10px] text-zinc-400">{barcodeItem.brand}</div>}
                    </div>
                    <span className="font-mono text-[#A6FF00] font-bold">{barcodeGrams}g</span>
                  </div>
                  <input
                    type="range"
                    min={20}
                    max={500}
                    step={10}
                    value={barcodeGrams}
                    onChange={(e) => setBarcodeGrams(Number(e.target.value))}
                    className="w-full accent-[#A6FF00]"
                  />
                  <div className="flex items-center justify-between font-mono text-[11px] text-zinc-300">
                    <span>{kcal} kcal · P:{pro}g · K:{carb}g · Y:{fat}g</span>
                    <button
                      type="button"
                      onClick={() => {
                        onAddMeal({
                          id: `meal-bc-${Date.now()}`,
                          date: today,
                          name: `${barcodeItem.name} (${barcodeGrams}g)`,
                          calories: kcal,
                          proteinG: pro,
                          carbsG: carb,
                          fatG: fat,
                          time: new Date().toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit' }),
                        });
                        setBarcodeItem(null);
                        setBarcodeInput('');
                      }}
                      className="rounded-lg bg-[#A6FF00] px-3 py-1 font-sans font-bold text-black hover:bg-[#b8ff33]"
                    >
                      Ekle
                    </button>
                  </div>
                </div>
              );
            })()}
          </div>
        </div>

        {/* Body Measurements */}
        <div className="rounded-3xl border border-white/[0.08] bg-[#121215] p-5 space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="flex items-center gap-2 text-base font-bold text-white">
              <Scale className="h-4 w-4 text-orange-400" />
              Vücut Ölçümleri & Kilo Trendi
            </h2>
            {latest && (
              <span className={`rounded-full px-2.5 py-0.5 font-mono text-[11px] font-bold ${
                weightDelta <= 0 ? 'bg-[#A6FF00]/15 text-[#A6FF00]' : 'bg-orange-500/15 text-orange-300'
              }`}>
                {weightDelta > 0 ? `+${weightDelta}` : weightDelta} kg
              </span>
            )}
          </div>

          {renderWeightChart()}

          {latest && (
            <div className="grid grid-cols-4 gap-2 text-center">
              {[
                { label: 'Kilo', val: `${latest.weightKg} kg` },
                { label: 'Yağ %', val: latest.bodyFatPercent ? `%${latest.bodyFatPercent}` : '—' },
                { label: 'Bel', val: latest.waistCm ? `${latest.waistCm} cm` : '—' },
                { label: 'Kol', val: latest.armCm ? `${latest.armCm} cm` : '—' },
              ].map((st) => (
                <div key={st.label} className="rounded-xl border border-white/[0.08] bg-[#09090b] p-2">
                  <div className="text-[10px] text-zinc-500">{st.label}</div>
                  <div className="font-mono text-xs font-bold text-white">{st.val}</div>
                </div>
              ))}
            </div>
          )}

          <form onSubmit={handleSaveMeasurement} className="grid grid-cols-2 gap-2 sm:grid-cols-3">
            <input type="number" step="0.1" placeholder="Kilo (kg) *" value={weightInput} onChange={(e) => setWeightInput(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.1" placeholder="Yağ oranı (%)" value={fatInput} onChange={(e) => setFatInput(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.5" placeholder="Bel (cm)" value={waistInput} onChange={(e) => setWaistInput(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.5" placeholder="Göğüs (cm)" value={chestInput} onChange={(e) => setChestInput(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.5" placeholder="Kol (cm)" value={armInput} onChange={(e) => setArmInput(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white" />
            <button type="submit" className="rounded-xl bg-orange-400 py-2 text-xs font-bold text-[#090a0f] hover:bg-orange-300">
              Kaydet
            </button>
          </form>

          {sortedMeasurements.length > 0 && (
            <div className="max-h-36 space-y-1.5 overflow-y-auto pr-1">
              {[...sortedMeasurements].reverse().slice(0, 6).map((m) => (
                <div key={m.id} className="flex items-center justify-between rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-[11px]">
                  <div className="flex items-center gap-2 font-mono">
                    <span className="text-zinc-400">{m.date}</span>
                    <span className="font-bold text-white">{m.weightKg} kg</span>
                    {m.bodyFatPercent !== undefined && <span className="text-orange-300">%{m.bodyFatPercent}</span>}
                    {m.waistCm !== undefined && <span className="text-zinc-400">Bel {m.waistCm}cm</span>}
                  </div>
                  {onDeleteMeasurement && (
                    <button
                      type="button"
                      onClick={() => onDeleteMeasurement(m.id)}
                      title="Ölçümü sil"
                      className="text-slate-600 hover:text-rose-400"
                    >
                      <Trash2 className="h-3.5 w-3.5" />
                    </button>
                  )}
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
