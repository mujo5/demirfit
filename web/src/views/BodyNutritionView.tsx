import React, { useMemo, useState } from 'react';
import { Droplets, Plus, Scale, Trash2, Utensils } from 'lucide-react';
import type { AppState, BodyMeasurement, NutritionEntry } from '@/types/models';

interface BodyNutritionViewProps {
  state: AppState;
  onAddMeasurement: (m: BodyMeasurement) => void;
  onAddWater: (date: string, deltaMl: number) => void;
  onAddMeal: (meal: NutritionEntry) => void;
  onDeleteMeal: (id: string) => void;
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
  onAddWater,
  onAddMeal,
  onDeleteMeal,
}) => {
  const today = new Date().toISOString().slice(0, 10);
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

  const sortedMeasurements = useMemo(
    () => [...state.measurements].sort((a, b) => (a.date > b.date ? 1 : -1)),
    [state.measurements],
  );
  const latest = sortedMeasurements[sortedMeasurements.length - 1];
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
      <div className="flex flex-col items-center rounded-2xl border border-[#232736] bg-[#0e1017] p-3">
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
        <div className="font-mono text-[10px] text-slate-400">
          {val} / {target} {unit}
        </div>
      </div>
    );
  };

  const renderWeightChart = () => {
    if (sortedMeasurements.length === 0) {
      return <p className="text-xs text-slate-500">Grafik için ilk kilonu kaydet.</p>;
    }
    const w = 420;
    const h = 130;
    const padX = 28;
    const padY = 20;
    const vals = sortedMeasurements.map((m) => m.weightKg);
    const min = Math.min(...vals) - 0.8;
    const max = Math.max(...vals) + 0.8;
    const range = max - min || 1;
    const pts = sortedMeasurements.map((m, i) => ({
      ...m,
      x: sortedMeasurements.length === 1 ? w / 2 : padX + (i / (sortedMeasurements.length - 1)) * (w - padX * 2),
      y: h - padY - ((m.weightKg - min) / range) * (h - padY * 2),
    }));
    return (
      <svg viewBox={`0 0 ${w} ${h}`} className="w-full h-auto rounded-xl bg-[#0e1017] p-2 border border-[#232736]">
        {pts.length > 1 && (
          <polyline
            fill="none"
            stroke="#fb923c"
            strokeWidth="2.5"
            points={pts.map((p) => `${p.x},${p.y}`).join(' ')}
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
    );
  };

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-2xl font-bold text-white">Vücut Ölçümleri & Günlük Beslenme</h1>
        <p className="text-xs text-slate-400">
          Kilo/bel trendi, günlük kalori/protein/su halkaları ve hızlı Türkçe öğün ekleme.
        </p>
      </div>

      {/* Macro Rings */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-5">
        {renderMacroRing('Kalori', totals.calories, state.nutritionTargets.calories, '#fb923c', 'kcal')}
        {renderMacroRing('Protein', totals.proteinG, state.nutritionTargets.proteinG, '#34d399', 'g')}
        {renderMacroRing('Karb.', totals.carbsG, state.nutritionTargets.carbsG, '#38bdf8', 'g')}
        {renderMacroRing('Yağ', totals.fatG, state.nutritionTargets.fatG, '#f43f5e', 'g')}
        {renderMacroRing('Su', todayWater, state.nutritionTargets.waterMl, '#0ea5e9', 'ml')}
      </div>

      {/* Water Quick Add */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-sky-500/30 bg-sky-500/10 px-4 py-3">
        <div className="flex items-center gap-2 text-sm font-semibold text-sky-200">
          <Droplets className="h-5 w-5 text-sky-400" />
          <span>Su: {todayWater} / {state.nutritionTargets.waterMl} ml</span>
        </div>
        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => onAddWater(today, 250)}
            className="rounded-xl bg-sky-400 px-3 py-1.5 text-xs font-bold text-[#090a0f] hover:bg-sky-300"
          >
            +250 ml
          </button>
          <button
            type="button"
            onClick={() => onAddWater(today, 500)}
            className="rounded-xl bg-sky-500/30 border border-sky-400/50 px-3 py-1.5 text-xs font-bold text-sky-200 hover:bg-sky-500/40"
          >
            +500 ml
          </button>
        </div>
      </div>

      <div className="grid gap-4 lg:grid-cols-2">
        {/* Nutrition Panel */}
        <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-4">
          <h2 className="flex items-center gap-2 text-base font-bold text-white">
            <Utensils className="h-4 w-4 text-emerald-400" />
            Günlük Öğün Kayıtları
          </h2>

          {/* Quick Turkish meal buttons */}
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
                className="rounded-lg border border-[#2a3042] bg-[#181b26] px-2.5 py-1.5 text-[11px] text-slate-200 hover:border-emerald-400/60"
              >
                + {qm.name} <span className="text-emerald-400">({qm.proteinG}g P)</span>
              </button>
            ))}
          </div>

          {/* Custom meal form */}
          <form onSubmit={handleAddCustomMeal} className="grid grid-cols-2 gap-2 sm:grid-cols-4">
            <input
              type="text"
              placeholder="Öğün adı"
              value={mealName}
              onChange={(e) => setMealName(e.target.value)}
              className="col-span-2 rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs text-white focus:border-emerald-400 focus:outline-none sm:col-span-4"
            />
            <input type="number" placeholder="kcal" value={mealCal} onChange={(e) => setMealCal(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-2 text-xs text-white" />
            <input type="number" placeholder="Protein g" value={mealPro} onChange={(e) => setMealPro(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-2 text-xs text-white" />
            <input type="number" placeholder="Karb g" value={mealCarb} onChange={(e) => setMealCarb(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-2 text-xs text-white" />
            <input type="number" placeholder="Yağ g" value={mealFat} onChange={(e) => setMealFat(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-2 text-xs text-white" />
            <button type="submit" className="col-span-2 flex items-center justify-center gap-1 rounded-xl bg-emerald-400 py-2 text-xs font-bold text-[#090a0f] sm:col-span-4">
              <Plus className="h-3.5 w-3.5" /> Öğün Ekle
            </button>
          </form>

          {/* Meal list */}
          <div className="space-y-1.5">
            {todayMeals.map((m) => (
              <div key={m.id} className="flex items-center justify-between rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs">
                <div>
                  <div className="font-semibold text-white">{m.name}</div>
                  <div className="text-[10px] text-slate-400">
                    {m.time} · {m.calories} kcal · P:{m.proteinG}g · K:{m.carbsG}g · Y:{m.fatG}g
                  </div>
                </div>
                <button type="button" onClick={() => onDeleteMeal(m.id)} className="text-slate-600 hover:text-rose-400">
                  <Trash2 className="h-3.5 w-3.5" />
                </button>
              </div>
            ))}
          </div>
        </div>

        {/* Body Measurements */}
        <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="flex items-center gap-2 text-base font-bold text-white">
              <Scale className="h-4 w-4 text-orange-400" />
              Vücut Ölçümleri & Kilo Trendi
            </h2>
            {latest && (
              <span className={`rounded-full px-2.5 py-0.5 font-mono text-[11px] font-bold ${
                weightDelta <= 0 ? 'bg-emerald-500/15 text-emerald-300' : 'bg-orange-500/15 text-orange-300'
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
                <div key={st.label} className="rounded-xl border border-[#232736] bg-[#0e1017] p-2">
                  <div className="text-[10px] text-slate-500">{st.label}</div>
                  <div className="font-mono text-xs font-bold text-white">{st.val}</div>
                </div>
              ))}
            </div>
          )}

          <form onSubmit={handleSaveMeasurement} className="grid grid-cols-2 gap-2 sm:grid-cols-3">
            <input type="number" step="0.1" placeholder="Kilo (kg) *" value={weightInput} onChange={(e) => setWeightInput(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.1" placeholder="Yağ oranı (%)" value={fatInput} onChange={(e) => setFatInput(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.5" placeholder="Bel (cm)" value={waistInput} onChange={(e) => setWaistInput(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.5" placeholder="Göğüs (cm)" value={chestInput} onChange={(e) => setChestInput(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs text-white" />
            <input type="number" step="0.5" placeholder="Kol (cm)" value={armInput} onChange={(e) => setArmInput(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs text-white" />
            <button type="submit" className="rounded-xl bg-orange-400 py-2 text-xs font-bold text-[#090a0f] hover:bg-orange-300">
              Kaydet
            </button>
          </form>
        </div>
      </div>
    </div>
  );
};
