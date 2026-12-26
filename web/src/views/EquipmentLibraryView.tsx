import React, { useMemo, useState } from 'react';
import {
  AlertTriangle,
  ArrowLeftRight,
  CheckCircle2,
  Dumbbell,
  Lightbulb,
  Pencil,
  Plus,
  Search,
  Settings2,
  ShieldCheck,
  Trash2,
  Wind,
  X,
} from 'lucide-react';
import {
  ALL_MUSCLES,
  EQUIPMENT,
  EQUIPMENT_CATEGORY_LABELS,
  EQUIPMENT_MAP,
  EXERCISES,
  MUSCLE_LABELS,
} from '@/data/catalog';
import { findAlternatives, isExerciseAvailable } from '@/engines/equipment';
import { ExerciseAnimationSVG } from '@/components/ExerciseAnimationSVG';
import { MuscleMapSVG } from '@/components/MuscleMapSVG';
import type { Exercise, MuscleId } from '@/types/models';

interface EquipmentLibraryViewProps {
  availableEquipmentIds: string[];
  customExercises?: Exercise[];
  exerciseNotes?: Record<string, string>;
  selectedExerciseId: string | null;
  onSelectExercise: (id: string | null) => void;
  onAddCustomExercise?: (ex: Exercise) => void;
  onUpdateCustomExercise?: (ex: Exercise) => void;
  onDeleteCustomExercise?: (id: string) => void;
}

export const EquipmentLibraryView: React.FC<EquipmentLibraryViewProps> = ({
  availableEquipmentIds,
  customExercises = [],
  exerciseNotes = {},
  selectedExerciseId,
  onSelectExercise,
  onAddCustomExercise,
  onUpdateCustomExercise,
  onDeleteCustomExercise,
}) => {
  const [subTab, setSubTab] = useState<'exercises' | 'equipment'>('exercises');
  const [search, setSearch] = useState('');
  const [muscleFilter, setMuscleFilter] = useState<MuscleId | 'all'>('all');
  const [eqFilter, setEqFilter] = useState<string>('all');
  const [onlyAvailable, setOnlyAvailable] = useState(false);
  const [addModalOpen, setAddModalOpen] = useState(false);
  const [editingExerciseId, setEditingExerciseId] = useState<string | null>(null);
  const [newName, setNewName] = useState('');
  const [newEqId, setNewEqId] = useState('dumbbell');
  const [newMuscle, setNewMuscle] = useState<MuscleId>('chest');
  const [newSetup, setNewSetup] = useState('');

  const allExercises = useMemo(() => [...customExercises, ...EXERCISES], [customExercises]);
  const availableSet = useMemo(() => new Set(availableEquipmentIds), [availableEquipmentIds]);

  const filteredExercises = useMemo(() => {
    const q = search.trim().toLowerCase();
    return allExercises.filter((ex) => {
      if (onlyAvailable && !isExerciseAvailable(ex, availableSet)) return false;
      if (eqFilter !== 'all' && ex.equipmentId !== eqFilter) return false;
      if (muscleFilter !== 'all' && !ex.primaryMuscles.includes(muscleFilter) && !ex.secondaryMuscles.includes(muscleFilter)) {
        return false;
      }
      if (!q) return true;
      const eqName = EQUIPMENT_MAP[ex.equipmentId]?.name.toLowerCase() ?? '';
      return (
        ex.name.toLowerCase().includes(q) ||
        ex.englishName.toLowerCase().includes(q) ||
        eqName.includes(q)
      );
    });
  }, [allExercises, search, muscleFilter, eqFilter, onlyAvailable, availableSet]);

  const filteredEquipment = useMemo(() => {
    const q = search.trim().toLowerCase();
    return EQUIPMENT.filter((eq) => {
      if (onlyAvailable && !availableSet.has(eq.id)) return false;
      if (!q) return true;
      return (
        eq.name.toLowerCase().includes(q) ||
        eq.englishName.toLowerCase().includes(q) ||
        eq.description.toLowerCase().includes(q)
      );
    });
  }, [search, onlyAvailable, availableSet]);

  const selectedExercise: Exercise | null = selectedExerciseId
    ? allExercises.find((e) => e.id === selectedExerciseId) ?? null
    : null;

  const handleOpenEditCustom = (ex: Exercise) => {
    setEditingExerciseId(ex.id);
    setNewName(ex.name);
    setNewEqId(ex.equipmentId);
    setNewMuscle(ex.primaryMuscles[0] ?? 'chest');
    setNewSetup(ex.machineSetup.seatHeight);
    setAddModalOpen(true);
  };

  const handleSaveCustomExercise = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newName.trim()) return;

    if (editingExerciseId && onUpdateCustomExercise) {
      const existing = customExercises.find((c) => c.id === editingExerciseId);
      if (existing) {
        const updated: Exercise = {
          ...existing,
          name: newName.trim(),
          englishName: newName.trim(),
          equipmentId: newEqId,
          primaryMuscles: [newMuscle],
          machineSetup: {
            ...existing.machineSetup,
            seatHeight: newSetup.trim() || 'Vücut ölçüne göre konforlu yüksekliği ayarla.',
          },
        };
        onUpdateCustomExercise(updated);
        setEditingExerciseId(null);
        setNewName('');
        setNewSetup('');
        setAddModalOpen(false);
        onSelectExercise(updated.id);
        return;
      }
    }

    if (!onAddCustomExercise) return;
    const ex: Exercise = {
      id: `custom-ex-${Date.now()}`,
      name: newName.trim(),
      englishName: newName.trim(),
      equipmentId: newEqId,
      secondaryEquipmentIds: [],
      category: 'compound',
      difficulty: 'Orta',
      primaryMuscles: [newMuscle],
      secondaryMuscles: [],
      machineSetup: {
        seatHeight: newSetup.trim() || 'Vücut ölçüne göre konforlu yüksekliği ayarla.',
        pinAndWeight: 'Kontrollü 10–12 tekrar çıkacak başlangıç ağırlığı seç.',
        gripAndStance: 'Simetrik ve doğal eklem açısıyla kavra.',
        bodyPosition: 'Omurga nötr, karın kasları aktif.',
        safetyCheck: 'Set bitiminde ağırlığı kontrollü geri bırak.',
      },
      executionSteps: [
        'Başlangıç pozisyonunda derin nefes alıp karnını sık.',
        'Hedef kası hissederek kontrollü hareket et.',
        'Tepe noktada 1 saniye sıkıp 2–3 saniyede geri dön.',
      ],
      breathing: 'Efor sırasında nefes ver, başlangıca dönerken nefes al.',
      tempo: '2-0-1-1',
      tempoNote: 'Özel eklenen hareket.',
      commonMistakes: [
        { mistake: 'Momentumla hızlı yapmak', fix: 'Kontrollü tempo koru.' },
        { mistake: 'Nefesi tutmak', fix: 'Ritmik nefes alıp ver.' },
        { mistake: 'Aşırı ağır seçmek', fix: 'Temiz form önceliklidir.' },
      ],
      proTips: ['İlk set öncesi koltuk ve pim numaranı antrenman notuna kaydet.'],
      alternatives: [],
      defaultRestSeconds: 90,
      defaultSets: 3,
      defaultRepRange: '10-12',
      animationType: 'bench_press',
    };
    onAddCustomExercise(ex);
    setNewName('');
    setNewSetup('');
    setAddModalOpen(false);
    onSelectExercise(ex.id);
  };

  const renderExerciseModal = (ex: Exercise) => {
    const eq = EQUIPMENT_MAP[ex.equipmentId];
    const available = isExerciseAvailable(ex, availableSet);
    const alternatives = findAlternatives(ex, availableEquipmentIds, [], 4);
    const isCustom = ex.id.startsWith('custom-ex-') || customExercises.some((c) => c.id === ex.id);
    const savedPersonalNote = exerciseNotes[ex.id]?.trim();

    return (
      <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/80 backdrop-blur-sm sm:items-center sm:p-4">
        <div className="max-h-[92vh] w-full max-w-3xl overflow-y-auto rounded-t-3xl border border-[#232736] bg-[#12141c] shadow-2xl sm:rounded-3xl">
          {/* Sticky Header */}
          <div className="sticky top-0 z-10 flex items-start justify-between gap-3 border-b border-[#232736] bg-[#12141c]/95 px-5 py-4 backdrop-blur">
            <div>
              <div className="flex flex-wrap items-center gap-2">
                {isCustom && (
                  <span className="rounded-full bg-violet-500/20 px-2.5 py-0.5 text-[10px] font-semibold text-violet-300 border border-violet-500/30">
                    Özel
                  </span>
                )}
                <span className={`rounded-full px-2.5 py-0.5 text-[10px] font-semibold border ${
                  available
                    ? 'bg-emerald-500/15 text-emerald-300 border-emerald-500/30'
                    : 'bg-amber-500/15 text-amber-300 border-amber-500/30'
                }`}>
                  {available ? 'Salonunda Mevcut' : 'Profilde Eksik Ekipman'}
                </span>
                <span className="rounded-full bg-[#1a1f2e] px-2.5 py-0.5 text-[10px] font-medium text-slate-300">
                  {ex.difficulty}
                </span>
                <span className="rounded-full bg-[#1a1f2e] px-2.5 py-0.5 text-[10px] font-medium text-slate-300">
                  Tempo: {ex.tempo}
                </span>
              </div>
              <h2 className="mt-1.5 text-xl font-bold text-white">{ex.name}</h2>
              <p className="text-xs text-slate-400">
                {eq?.name} · Varsayılan {ex.defaultSets}×{ex.defaultRepRange} · Dinlenme {ex.defaultRestSeconds} sn
              </p>
            </div>
            <div className="flex items-center gap-1.5">
              {isCustom && onUpdateCustomExercise && (
                <button
                  type="button"
                  onClick={() => handleOpenEditCustom(ex)}
                  title="Özel hareketi düzenle"
                  className="rounded-xl border border-[#232736] bg-[#181b26] p-2 text-sky-300 hover:border-sky-400/50"
                >
                  <Pencil className="h-4 w-4" />
                </button>
              )}
              {isCustom && onDeleteCustomExercise && (
                <button
                  type="button"
                  onClick={() => {
                    onDeleteCustomExercise(ex.id);
                    onSelectExercise(null);
                  }}
                  title="Özel hareketi sil"
                  className="rounded-xl border border-rose-500/30 bg-rose-500/10 p-2 text-rose-300 hover:bg-rose-500/20"
                >
                  <Trash2 className="h-4 w-4" />
                </button>
              )}
              <button
                type="button"
                onClick={() => onSelectExercise(null)}
                className="rounded-xl border border-[#232736] bg-[#181b26] p-2 text-slate-400 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
          </div>

          <div className="space-y-5 p-5">
            {savedPersonalNote && (
              <div className="rounded-2xl border border-sky-500/35 bg-sky-500/10 px-4 py-3 text-xs text-sky-200">
                <strong className="text-sky-300">Senin Kayıtlı Makine Ayarın:</strong> {savedPersonalNote}
              </div>
            )}
            {/* Animation + Muscle Map */}
            <div className="grid gap-4 md:grid-cols-2">
              <ExerciseAnimationSVG animationType={ex.animationType} />
              <div className="flex flex-col justify-center rounded-2xl border border-[#232736] bg-[#0c0e15] p-3">
                <MuscleMapSVG
                  mode="highlight"
                  primaryMuscles={ex.primaryMuscles}
                  secondaryMuscles={ex.secondaryMuscles}
                  compact
                />
                <div className="mt-2 flex flex-wrap justify-center gap-1.5">
                  {ex.primaryMuscles.map((m) => (
                    <span key={m} className="rounded-md bg-emerald-500/15 px-2 py-0.5 text-[10px] font-semibold text-emerald-300">
                      {MUSCLE_LABELS[m]}
                    </span>
                  ))}
                  {ex.secondaryMuscles.map((m) => (
                    <span key={m} className="rounded-md bg-orange-500/15 px-2 py-0.5 text-[10px] font-medium text-orange-300">
                      {MUSCLE_LABELS[m]}
                    </span>
                  ))}
                </div>
              </div>
            </div>

            {/* Machine Setup Checklist */}
            <div className="rounded-2xl border border-emerald-500/30 bg-emerald-500/5 p-4">
              <div className="mb-3 flex items-center gap-2 text-sm font-bold text-emerald-300">
                <Settings2 className="h-4 w-4" />
                Alet Kurulum & Ayar Kontrol Listesi
              </div>
              <div className="grid gap-2.5 sm:grid-cols-2">
                {[
                  { label: 'Koltuk / Sehpa / Yükseklik', val: ex.machineSetup.seatHeight },
                  { label: 'Pim / Ağırlık / Aparat', val: ex.machineSetup.pinAndWeight },
                  { label: 'Tutuş & Ayak Duruşu', val: ex.machineSetup.gripAndStance },
                  { label: 'Vücut Pozisyonu', val: ex.machineSetup.bodyPosition },
                ].map((item) => (
                  <div key={item.label} className="rounded-xl border border-[#232736] bg-[#0f121a] p-3">
                    <div className="text-[10px] font-semibold uppercase tracking-wider text-emerald-400">
                      {item.label}
                    </div>
                    <p className="mt-1 text-xs leading-relaxed text-slate-200">{item.val}</p>
                  </div>
                ))}
              </div>
              <div className="mt-2.5 flex items-start gap-2 rounded-xl border border-orange-500/30 bg-orange-500/10 p-3 text-xs text-orange-200">
                <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-orange-400" />
                <span><strong className="text-orange-300">Güvenlik Kontrolü:</strong> {ex.machineSetup.safetyCheck}</span>
              </div>
            </div>

            {/* Step-by-step execution */}
            <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-4">
              <h3 className="mb-3 flex items-center gap-2 text-sm font-bold text-white">
                <CheckCircle2 className="h-4 w-4 text-emerald-400" />
                Adım Adım Doğru Yapılış
              </h3>
              <ol className="space-y-2.5">
                {ex.executionSteps.map((step, i) => (
                  <li key={i} className="flex items-start gap-3 text-xs leading-relaxed text-slate-200">
                    <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-emerald-500/20 font-mono text-[10px] font-bold text-emerald-300">
                      {i + 1}
                    </span>
                    <span>{step}</span>
                  </li>
                ))}
              </ol>
              <div className="mt-4 flex items-start gap-2 rounded-xl border border-sky-500/30 bg-sky-500/10 p-3 text-xs text-sky-200">
                <Wind className="mt-0.5 h-4 w-4 shrink-0 text-sky-400" />
                <div>
                  <strong className="text-sky-300">Nefes & Tempo ({ex.tempo}):</strong> {ex.breathing}{' '}
                  <span className="text-sky-300/80">{ex.tempoNote}</span>
                </div>
              </div>
            </div>

            {/* Common mistakes */}
            <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-4">
              <h3 className="mb-3 flex items-center gap-2 text-sm font-bold text-white">
                <AlertTriangle className="h-4 w-4 text-rose-400" />
                Sık Yapılan Hatalar & Çözümleri
              </h3>
              <div className="space-y-2">
                {ex.commonMistakes.map((m, i) => (
                  <div key={i} className="rounded-xl border border-[#232736] bg-[#12141c] p-3 text-xs">
                    <p className="font-semibold text-rose-300">✕ {m.mistake}</p>
                    <p className="mt-1 text-emerald-300">✓ {m.fix}</p>
                  </div>
                ))}
              </div>
            </div>

            {/* Pro tips */}
            <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-4">
              <h3 className="mb-2.5 flex items-center gap-2 text-sm font-bold text-white">
                <Lightbulb className="h-4 w-4 text-amber-400" />
                Koç İpuçları
              </h3>
              <ul className="space-y-1.5 text-xs text-slate-300">
                {ex.proTips.map((tip, i) => (
                  <li key={i} className="flex items-start gap-2">
                    <span className="text-amber-400">•</span>
                    <span>{tip}</span>
                  </li>
                ))}
              </ul>
            </div>

            {/* Alternatives */}
            <div className="rounded-2xl border border-[#232736] bg-[#0e1017] p-4">
              <h3 className="mb-3 flex items-center gap-2 text-sm font-bold text-white">
                <ArrowLeftRight className="h-4 w-4 text-emerald-400" />
                Bu Alet Doluysa Alternatifler
              </h3>
              <div className="grid gap-2 sm:grid-cols-2">
                {alternatives.map((alt) => (
                  <button
                    key={alt.exercise.id}
                    type="button"
                    onClick={() => onSelectExercise(alt.exercise.id)}
                    className="flex flex-col items-start rounded-xl border border-[#232736] bg-[#12141c] p-3 text-left hover:border-emerald-500/50 transition"
                  >
                    <div className="flex w-full items-center justify-between gap-2">
                      <span className="text-xs font-semibold text-white">
                        {alt.exercise.name.split('(')[0].trim()}
                      </span>
                      <span className={`shrink-0 rounded px-1.5 py-0.5 text-[9px] font-semibold ${
                        alt.available ? 'bg-emerald-500/20 text-emerald-300' : 'bg-amber-500/20 text-amber-300'
                      }`}>
                        {alt.available ? 'Mevcut' : 'Eksik'}
                      </span>
                    </div>
                    <p className="mt-1 text-[11px] text-slate-400">{alt.reason}</p>
                  </button>
                ))}
              </div>
            </div>
          </div>
        </div>
      </div>
    );
  };

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold text-white">Aletler & Hareket Rehberi</h1>
          <p className="text-xs text-slate-400">
            Her makine için koltuk/pim ayarı, animasyon, hedef kas haritası, nefes ve hata düzeltmeleri.
          </p>
        </div>

        <div className="flex items-center gap-2">
          {onAddCustomExercise && (
            <button
              type="button"
              onClick={() => setAddModalOpen(true)}
              className="flex items-center gap-1 rounded-xl bg-emerald-400 px-3 py-2 text-xs font-bold text-[#090a0f] hover:bg-emerald-300"
            >
              <Plus className="h-3.5 w-3.5" /> Özel Hareket
            </button>
          )}
          <div className="flex rounded-xl border border-[#232736] bg-[#12141c] p-1">
            <button
              type="button"
              onClick={() => setSubTab('exercises')}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                subTab === 'exercises' ? 'bg-emerald-400 text-[#090a0f]' : 'text-slate-400 hover:text-white'
              }`}
            >
              Hareketler ({allExercises.length})
            </button>
            <button
              type="button"
              onClick={() => setSubTab('equipment')}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                subTab === 'equipment' ? 'bg-emerald-400 text-[#090a0f]' : 'text-slate-400 hover:text-white'
              }`}
            >
              Ekipmanlar ({EQUIPMENT.length})
            </button>
          </div>
        </div>
      </div>

      {/* Filters */}
      <div className="flex flex-col gap-2.5 sm:flex-row sm:items-center">
        <div className="relative flex-1">
          <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-500" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={subTab === 'exercises' ? 'Hareket veya alet ara...' : 'Makine veya ekipman ara...'}
            className="w-full rounded-xl border border-[#232736] bg-[#12141c] py-2.5 pl-9 pr-3 text-sm text-white placeholder:text-slate-500 focus:border-emerald-500 focus:outline-none"
          />
        </div>

        {subTab === 'exercises' && (
          <select
            value={muscleFilter}
            onChange={(e) => setMuscleFilter(e.target.value as MuscleId | 'all')}
            className="rounded-xl border border-[#232736] bg-[#12141c] px-3 py-2.5 text-xs text-slate-200 focus:border-emerald-500 focus:outline-none"
          >
            <option value="all">Tüm Kas Grupları</option>
            {ALL_MUSCLES.map((m) => (
              <option key={m} value={m}>{MUSCLE_LABELS[m]}</option>
            ))}
          </select>
        )}

        <label className="flex cursor-pointer items-center gap-2 rounded-xl border border-[#232736] bg-[#12141c] px-3 py-2.5 text-xs text-slate-200 select-none">
          <input
            type="checkbox"
            checked={onlyAvailable}
            onChange={(e) => setOnlyAvailable(e.target.checked)}
            className="accent-emerald-400"
          />
          Sadece Salonumdaki Aletler
        </label>
      </div>

      {eqFilter !== 'all' && subTab === 'exercises' && (
        <div className="flex items-center gap-2 text-xs text-emerald-300">
          <span>Filtrelenen alet: <strong>{EQUIPMENT_MAP[eqFilter]?.name}</strong></span>
          <button type="button" onClick={() => setEqFilter('all')} className="underline text-slate-400 hover:text-white">
            Temizle
          </button>
        </div>
      )}

      {/* Grid */}
      {subTab === 'exercises' ? (
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          {filteredExercises.map((ex) => {
            const eq = EQUIPMENT_MAP[ex.equipmentId];
            const avail = isExerciseAvailable(ex, availableSet);
            return (
              <button
                key={ex.id}
                type="button"
                onClick={() => onSelectExercise(ex.id)}
                className="flex flex-col justify-between rounded-2xl border border-[#232736] bg-[#12141c] p-4 text-left hover:border-emerald-500/50 transition group"
              >
                <div>
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-1.5">
                      <span className="rounded-md bg-[#1a1f2e] px-2 py-0.5 text-[10px] font-medium text-slate-300">
                        {eq?.name.split('(')[0].trim()}
                      </span>
                      {customExercises.some((c) => c.id === ex.id) && (
                        <span className="rounded-md bg-violet-500/20 px-1.5 py-0.5 text-[9px] font-semibold text-violet-300">
                          Özel
                        </span>
                      )}
                    </div>
                    <span className={`h-2 w-2 rounded-full ${avail ? 'bg-emerald-400' : 'bg-amber-400'}`} title={avail ? 'Salonunda mevcut' : 'Profilde eksik'} />
                  </div>
                  <h3 className="mt-2.5 text-sm font-bold text-white group-hover:text-emerald-300 transition">
                    {ex.name}
                  </h3>
                  <p className="mt-1 line-clamp-2 text-[11px] text-slate-400">
                    ⚙ {ex.machineSetup.seatHeight}
                  </p>
                </div>

                <div className="mt-3 flex flex-wrap items-center gap-1.5 pt-2 border-t border-[#1c2030]">
                  {ex.primaryMuscles.map((m) => (
                    <span key={m} className="rounded bg-emerald-500/15 px-1.5 py-0.5 text-[10px] font-medium text-emerald-300">
                      {MUSCLE_LABELS[m]}
                    </span>
                  ))}
                  <span className="ml-auto font-mono text-[10px] text-slate-500">
                    {ex.defaultSets}×{ex.defaultRepRange}
                  </span>
                </div>
              </button>
            );
          })}
        </div>
      ) : (
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          {filteredEquipment.map((eq) => {
            const avail = availableSet.has(eq.id);
            const exCount = allExercises.filter((e) => e.equipmentId === eq.id).length;
            return (
              <div
                key={eq.id}
                className="flex flex-col justify-between rounded-2xl border border-[#232736] bg-[#12141c] p-4"
              >
                <div>
                  <div className="flex items-center justify-between gap-2">
                    <span className="rounded-md bg-[#1a1f2e] px-2 py-0.5 text-[10px] font-semibold text-slate-300">
                      {EQUIPMENT_CATEGORY_LABELS[eq.category]}
                    </span>
                    <span className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${
                      avail ? 'bg-emerald-500/15 text-emerald-300' : 'bg-slate-800 text-slate-400'
                    }`}>
                      {avail ? 'Var' : 'Yok'}
                    </span>
                  </div>
                  <h3 className="mt-2.5 flex items-center gap-2 text-sm font-bold text-white">
                    <Dumbbell className="h-4 w-4 text-emerald-400 shrink-0" />
                    {eq.name}
                  </h3>
                  <p className="mt-1.5 text-xs text-slate-400 leading-relaxed">{eq.description}</p>
                  <div className="mt-2.5 rounded-xl border border-[#232736] bg-[#0e1017] p-2.5 text-[11px] text-emerald-300/90">
                    <strong>Hızlı Kurulum:</strong> {eq.setupSummary}
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => {
                    setEqFilter(eq.id);
                    setSubTab('exercises');
                  }}
                  className="mt-3 w-full rounded-xl border border-[#2a3042] bg-[#181b26] py-2 text-xs font-semibold text-slate-200 hover:border-emerald-400/60 hover:text-emerald-300 transition"
                >
                  Bu Aletle Hareketleri Gör ({exCount})
                </button>
              </div>
            );
          })}
        </div>
      )}

      {selectedExercise && renderExerciseModal(selectedExercise)}

      {addModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
          <form
            onSubmit={handleSaveCustomExercise}
            className="w-full max-w-md rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-bold text-white">
                {editingExerciseId ? 'Özel Hareketi Düzenle' : 'Özel Alet / Hareket Ekle'}
              </h3>
              <button
                type="button"
                onClick={() => {
                  setAddModalOpen(false);
                  setEditingExerciseId(null);
                }}
                className="text-slate-400 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <input
              type="text"
              required
              placeholder="Hareket adı (örn. Berlika Abductor Makinesi)"
              value={newName}
              onChange={(e) => setNewName(e.target.value)}
              className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-xs text-white"
            />
            <div className="grid grid-cols-2 gap-2">
              <select value={newEqId} onChange={(e) => setNewEqId(e.target.value)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-2 text-xs text-white">
                {EQUIPMENT.map((eq) => (
                  <option key={eq.id} value={eq.id}>{eq.name.split('(')[0].trim()}</option>
                ))}
              </select>
              <select value={newMuscle} onChange={(e) => setNewMuscle(e.target.value as MuscleId)} className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-2 text-xs text-white">
                {ALL_MUSCLES.map((m) => (
                  <option key={m} value={m}>{MUSCLE_LABELS[m]}</option>
                ))}
              </select>
            </div>
            <textarea
              rows={3}
              placeholder="Koltuk/pim ayarı veya kişisel kurulum notu..."
              value={newSetup}
              onChange={(e) => setNewSetup(e.target.value)}
              className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-xs text-white"
            />
            <button type="submit" className="w-full rounded-xl bg-emerald-400 py-2.5 text-xs font-bold text-[#090a0f]">
              Kaydet ve Aç
            </button>
          </form>
        </div>
      )}
    </div>
  );
};
