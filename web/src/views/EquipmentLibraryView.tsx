import React, { useEffect, useMemo, useState } from 'react';
import {
  AlertTriangle,
  ArrowLeftRight,
  CheckCircle2,
  Dumbbell,
  LayoutGrid,
  Lightbulb,
  Pencil,
  Plus,
  Search,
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
import { Exercise3DViewer } from '@/components/Exercise3DViewer';
import { Exercise3DGalleryModal } from '@/components/Exercise3DGalleryModal';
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
  const [detailTab, setDetailTab] = useState<'setup' | 'technique' | 'mistakes'>('setup');
  const [search, setSearch] = useState('');
  const [muscleFilter, setMuscleFilter] = useState<MuscleId | 'all'>('all');
  const [eqFilter, setEqFilter] = useState<string>('all');
  const [onlyAvailable, setOnlyAvailable] = useState(false);
  const [galleryOpen, setGalleryOpen] = useState(false);
  const [addModalOpen, setAddModalOpen] = useState(false);
  const [editingExerciseId, setEditingExerciseId] = useState<string | null>(null);
  const [newName, setNewName] = useState('');
  const [newEqId, setNewEqId] = useState('dumbbell');
  const [newMuscle, setNewMuscle] = useState<MuscleId>('chest');
  const [newSetup, setNewSetup] = useState('');

  useEffect(() => {
    setDetailTab('setup');
  }, [selectedExerciseId]);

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
      <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/85 backdrop-blur-sm sm:items-center sm:p-4">
        <div className="max-h-[92vh] w-full max-w-3xl overflow-y-auto rounded-t-2xl border border-white/[0.08] bg-[#141418] shadow-2xl sm:rounded-2xl">
          {/* Sticky Header */}
          <div className="sticky top-0 z-10 flex items-start justify-between gap-3 border-b border-white/[0.08] bg-[#141418]/95 px-5 py-4 backdrop-blur">
            <div className="min-w-0">
              <div className="flex items-center gap-2">
                <span
                  className={`h-2 w-2 shrink-0 rounded-full ${available ? 'bg-emerald-400' : 'bg-amber-400'}`}
                  title={available ? 'Salonunda mevcut' : 'Profilde eksik ekipman'}
                />
                <h2 className="truncate text-lg font-semibold text-white">{ex.name}</h2>
                {isCustom && (
                  <span className="shrink-0 rounded border border-white/[0.12] px-1.5 py-0.5 text-[10px] font-medium text-zinc-300">
                    Özel
                  </span>
                )}
              </div>
              <p className="mt-1 text-xs text-zinc-400">
                {eq?.name} · {ex.defaultSets}×{ex.defaultRepRange} · Dinlenme {ex.defaultRestSeconds} sn · Tempo {ex.tempo}
              </p>
            </div>
            <div className="flex shrink-0 items-center gap-1.5">
              {isCustom && onUpdateCustomExercise && (
                <button
                  type="button"
                  onClick={() => handleOpenEditCustom(ex)}
                  title="Özel hareketi düzenle"
                  className="rounded-lg border border-white/[0.08] bg-[#0c0c0f] p-2 text-zinc-300 hover:border-white/20 hover:text-white"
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
                  className="rounded-lg border border-rose-500/30 bg-[#0c0c0f] p-2 text-rose-400 hover:bg-rose-500/10"
                >
                  <Trash2 className="h-4 w-4" />
                </button>
              )}
              <button
                type="button"
                onClick={() => onSelectExercise(null)}
                className="rounded-lg border border-white/[0.08] bg-[#0c0c0f] p-2 text-zinc-400 hover:border-white/20 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
          </div>

          <div className="space-y-4 p-5">
            {savedPersonalNote && (
              <div className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] px-4 py-2.5 text-xs text-zinc-300">
                <strong className="font-medium text-white">Kayıtlı Ayarın:</strong> {savedPersonalNote}
              </div>
            )}

            {/* Primary 3D Stage */}
            <Exercise3DViewer exercise={ex} />

            {/* 3-Tab Segmented Switcher */}
            <div className="grid grid-cols-3 rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-1">
              {[
                { id: 'setup' as const, label: 'Kurulum' },
                { id: 'technique' as const, label: 'Teknik' },
                { id: 'mistakes' as const, label: 'Hatalar' },
              ].map((t) => (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => setDetailTab(t.id)}
                  className={`rounded-lg py-1.5 text-xs font-medium transition ${
                    detailTab === t.id
                      ? 'bg-[#1f1f26] text-white'
                      : 'text-zinc-500 hover:text-zinc-300'
                  }`}
                >
                  {t.label}
                </button>
              ))}
            </div>

            {detailTab === 'setup' && (
              <div className="space-y-4">
                <div className="grid gap-3 md:grid-cols-[200px_1fr]">
                  <div className="flex flex-col justify-center rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-3">
                    <MuscleMapSVG
                      mode="highlight"
                      primaryMuscles={ex.primaryMuscles}
                      secondaryMuscles={ex.secondaryMuscles}
                      compact
                    />
                    <div className="mt-2 flex flex-wrap justify-center gap-1">
                      {ex.primaryMuscles.map((m) => (
                        <span key={m} className="rounded bg-emerald-500/15 px-1.5 py-0.5 text-[10px] font-medium text-emerald-300">
                          {MUSCLE_LABELS[m]}
                        </span>
                      ))}
                      {ex.secondaryMuscles.map((m) => (
                        <span key={m} className="rounded bg-white/[0.06] px-1.5 py-0.5 text-[10px] text-zinc-400">
                          {MUSCLE_LABELS[m]}
                        </span>
                      ))}
                    </div>
                  </div>

                  <div className="grid gap-2 sm:grid-cols-2">
                    {[
                      { label: 'Koltuk / Sehpa', val: ex.machineSetup.seatHeight },
                      { label: 'Pim / Ağırlık', val: ex.machineSetup.pinAndWeight },
                      { label: 'Tutuş / Duruş', val: ex.machineSetup.gripAndStance },
                      { label: 'Vücut Pozisyonu', val: ex.machineSetup.bodyPosition },
                    ].map((item) => (
                      <div key={item.label} className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-3">
                        <div className="text-[10px] font-medium uppercase tracking-wider text-zinc-500">
                          {item.label}
                        </div>
                        <p className="mt-1 text-xs leading-relaxed text-zinc-200">{item.val}</p>
                      </div>
                    ))}
                  </div>
                </div>

                <div className="flex items-start gap-2.5 rounded-xl border border-amber-500/25 bg-[#0c0c0f] p-3 text-xs text-zinc-300">
                  <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-amber-400" />
                  <span><strong className="font-medium text-amber-300">Güvenlik:</strong> {ex.machineSetup.safetyCheck}</span>
                </div>

                {alternatives.length > 0 && (
                  <div className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-4">
                    <h3 className="mb-3 flex items-center gap-2 text-xs font-semibold text-white">
                      <ArrowLeftRight className="h-3.5 w-3.5 text-zinc-400" />
                      Alternatifler
                    </h3>
                    <div className="grid gap-2 sm:grid-cols-2">
                      {alternatives.map((alt) => (
                        <button
                          key={alt.exercise.id}
                          type="button"
                          onClick={() => onSelectExercise(alt.exercise.id)}
                          className="flex flex-col items-start rounded-lg border border-white/[0.08] bg-[#141418] p-3 text-left hover:border-white/20 transition"
                        >
                          <div className="flex w-full items-center justify-between gap-2">
                            <span className="text-xs font-medium text-white">
                              {alt.exercise.name.split('(')[0].trim()}
                            </span>
                            <span
                              className={`h-1.5 w-1.5 shrink-0 rounded-full ${alt.available ? 'bg-emerald-400' : 'bg-amber-400'}`}
                              title={alt.available ? 'Mevcut' : 'Eksik'}
                            />
                          </div>
                          <p className="mt-1 text-[11px] text-zinc-500">{alt.reason}</p>
                        </button>
                      ))}
                    </div>
                  </div>
                )}
              </div>
            )}

            {detailTab === 'technique' && (
              <div className="space-y-3">
                <div className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-4">
                  <h3 className="mb-3 flex items-center gap-2 text-xs font-semibold text-white">
                    <CheckCircle2 className="h-3.5 w-3.5 text-emerald-400" />
                    Adım Adım Yapılış
                  </h3>
                  <ol className="space-y-2.5">
                    {ex.executionSteps.map((step, i) => (
                      <li key={i} className="flex items-start gap-3 text-xs leading-relaxed text-zinc-200">
                        <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-white/[0.06] font-mono text-[10px] font-medium text-zinc-300">
                          {i + 1}
                        </span>
                        <span>{step}</span>
                      </li>
                    ))}
                  </ol>
                </div>

                <div className="flex items-start gap-2.5 rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-3.5 text-xs text-zinc-300">
                  <Wind className="mt-0.5 h-4 w-4 shrink-0 text-zinc-400" />
                  <div>
                    <strong className="font-medium text-white">Nefes & Tempo ({ex.tempo}):</strong> {ex.breathing}{' '}
                    <span className="text-zinc-500">{ex.tempoNote}</span>
                  </div>
                </div>

                {ex.proTips.length > 0 && (
                  <div className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-4">
                    <h3 className="mb-2.5 flex items-center gap-2 text-xs font-semibold text-white">
                      <Lightbulb className="h-3.5 w-3.5 text-zinc-400" />
                      İpuçları
                    </h3>
                    <ul className="space-y-1.5 text-xs text-zinc-300">
                      {ex.proTips.map((tip, i) => (
                        <li key={i} className="flex items-start gap-2">
                          <span className="text-zinc-600">•</span>
                          <span>{tip}</span>
                        </li>
                      ))}
                    </ul>
                  </div>
                )}
              </div>
            )}

            {detailTab === 'mistakes' && (
              <div className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] p-4">
                <h3 className="mb-3 flex items-center gap-2 text-xs font-semibold text-white">
                  <AlertTriangle className="h-3.5 w-3.5 text-amber-400" />
                  Sık Yapılan Hatalar ve Çözümleri
                </h3>
                <div className="space-y-2">
                  {ex.commonMistakes.map((m, i) => (
                    <div key={i} className="rounded-lg border border-white/[0.06] bg-[#141418] p-3 text-xs">
                      <p className="font-medium text-rose-300">✕ {m.mistake}</p>
                      <p className="mt-1 text-emerald-400">✓ {m.fix}</p>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        </div>
      </div>
    );
  };

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-white">Hareketler</h1>
          <p className="text-xs text-zinc-500">Kurulum ayarları, 3D form ve kas haritası</p>
        </div>

        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={() => setGalleryOpen(true)}
            className="flex items-center gap-1.5 rounded-lg border border-white/[0.08] bg-[#141418] px-3 py-1.5 text-xs font-medium text-zinc-200 hover:border-white/20 transition"
          >
            <LayoutGrid className="h-3.5 w-3.5 text-zinc-400" /> 3D Galeri
          </button>
          {onAddCustomExercise && (
            <button
              type="button"
              onClick={() => setAddModalOpen(true)}
              className="flex items-center gap-1 rounded-lg bg-emerald-500 px-3 py-1.5 text-xs font-semibold text-black hover:bg-emerald-400 transition"
            >
              <Plus className="h-3.5 w-3.5" /> Özel Hareket
            </button>
          )}
          <div className="flex rounded-lg border border-white/[0.08] bg-[#141418] p-0.5">
            <button
              type="button"
              onClick={() => setSubTab('exercises')}
              className={`rounded-md px-3 py-1 text-xs font-medium transition ${
                subTab === 'exercises' ? 'bg-[#22222a] text-white' : 'text-zinc-500 hover:text-zinc-300'
              }`}
            >
              Hareketler ({allExercises.length})
            </button>
            <button
              type="button"
              onClick={() => setSubTab('equipment')}
              className={`rounded-md px-3 py-1 text-xs font-medium transition ${
                subTab === 'equipment' ? 'bg-[#22222a] text-white' : 'text-zinc-500 hover:text-zinc-300'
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
          <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-zinc-500" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={subTab === 'exercises' ? 'Hareket veya alet ara...' : 'Makine veya ekipman ara...'}
            className="w-full rounded-xl border border-white/[0.08] bg-[#141418] py-2 pl-9 pr-3 text-sm text-white placeholder:text-zinc-500 focus:border-emerald-500/60 focus:outline-none"
          />
        </div>

        {subTab === 'exercises' && (
          <select
            value={muscleFilter}
            onChange={(e) => setMuscleFilter(e.target.value as MuscleId | 'all')}
            className="rounded-xl border border-white/[0.08] bg-[#141418] px-3 py-2 text-xs text-zinc-200 focus:border-emerald-500/60 focus:outline-none"
          >
            <option value="all">Tüm Kas Grupları</option>
            {ALL_MUSCLES.map((m) => (
              <option key={m} value={m}>{MUSCLE_LABELS[m]}</option>
            ))}
          </select>
        )}

        <label className="flex cursor-pointer items-center gap-2 rounded-xl border border-white/[0.08] bg-[#141418] px-3 py-2 text-xs text-zinc-300 select-none">
          <input
            type="checkbox"
            checked={onlyAvailable}
            onChange={(e) => setOnlyAvailable(e.target.checked)}
            className="accent-emerald-500"
          />
          Salonumda Var
        </label>
      </div>

      {eqFilter !== 'all' && subTab === 'exercises' && (
        <div className="flex items-center gap-2 text-xs text-zinc-300">
          <span>Alet: <strong className="text-white">{EQUIPMENT_MAP[eqFilter]?.name}</strong></span>
          <button type="button" onClick={() => setEqFilter('all')} className="text-zinc-500 underline hover:text-white">
            Temizle
          </button>
        </div>
      )}

      {/* Grid */}
      {subTab === 'exercises' ? (
        <div className="grid gap-2.5 sm:grid-cols-2 lg:grid-cols-3">
          {filteredExercises.map((ex) => {
            const eq = EQUIPMENT_MAP[ex.equipmentId];
            const avail = isExerciseAvailable(ex, availableSet);
            return (
              <button
                key={ex.id}
                type="button"
                onClick={() => onSelectExercise(ex.id)}
                className="group flex flex-col justify-between rounded-xl border border-white/[0.08] bg-[#141418] p-4 text-left hover:border-white/20 transition"
              >
                <div>
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-1.5">
                      <span className="text-[11px] text-zinc-500">
                        {eq?.name.split('(')[0].trim()}
                      </span>
                      {customExercises.some((c) => c.id === ex.id) && (
                        <span className="rounded border border-white/[0.1] px-1 py-0.5 text-[9px] text-zinc-400">
                          Özel
                        </span>
                      )}
                    </div>
                    <span className={`h-1.5 w-1.5 rounded-full ${avail ? 'bg-emerald-400' : 'bg-amber-400'}`} title={avail ? 'Salonunda mevcut' : 'Profilde eksik'} />
                  </div>
                  <h3 className="mt-2 text-sm font-medium text-white group-hover:text-emerald-400 transition">
                    {ex.name}
                  </h3>
                  <p className="mt-1 line-clamp-2 text-[11px] text-zinc-500">
                    {ex.machineSetup.seatHeight}
                  </p>
                </div>

                <div className="mt-3 flex flex-wrap items-center gap-1.5 border-t border-white/[0.06] pt-2.5">
                  {ex.primaryMuscles.map((m) => (
                    <span key={m} className="rounded bg-white/[0.06] px-1.5 py-0.5 text-[10px] text-zinc-300">
                      {MUSCLE_LABELS[m]}
                    </span>
                  ))}
                  <span className="ml-auto font-mono text-[10px] tabular-nums text-zinc-500">
                    {ex.defaultSets}×{ex.defaultRepRange}
                  </span>
                </div>
              </button>
            );
          })}
        </div>
      ) : (
        <div className="grid gap-2.5 sm:grid-cols-2 lg:grid-cols-3">
          {filteredEquipment.map((eq) => {
            const avail = availableSet.has(eq.id);
            const exCount = allExercises.filter((e) => e.equipmentId === eq.id).length;
            return (
              <div
                key={eq.id}
                className="flex flex-col justify-between rounded-xl border border-white/[0.08] bg-[#141418] p-4"
              >
                <div>
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[11px] text-zinc-500">
                      {EQUIPMENT_CATEGORY_LABELS[eq.category]}
                    </span>
                    <span className={`text-[10px] font-medium ${avail ? 'text-emerald-400' : 'text-zinc-500'}`}>
                      {avail ? 'Var' : 'Yok'}
                    </span>
                  </div>
                  <h3 className="mt-2 flex items-center gap-2 text-sm font-medium text-white">
                    <Dumbbell className="h-4 w-4 shrink-0 text-zinc-500" />
                    {eq.name}
                  </h3>
                  <p className="mt-1.5 text-xs leading-relaxed text-zinc-400">{eq.description}</p>
                  <div className="mt-2.5 rounded-lg border border-white/[0.06] bg-[#0c0c0f] p-2.5 text-[11px] text-zinc-300">
                    <strong className="font-medium text-zinc-200">Kurulum:</strong> {eq.setupSummary}
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => {
                    setEqFilter(eq.id);
                    setSubTab('exercises');
                  }}
                  className="mt-3 w-full rounded-lg border border-white/[0.08] bg-[#0c0c0f] py-2 text-xs font-medium text-zinc-200 hover:border-white/20 transition"
                >
                  Hareketleri Gör ({exCount})
                </button>
              </div>
            );
          })}
        </div>
      )}

      {selectedExercise && renderExerciseModal(selectedExercise)}

      {galleryOpen && (
        <Exercise3DGalleryModal
          exercises={allExercises}
          onClose={() => setGalleryOpen(false)}
          onSelectExercise={(id) => onSelectExercise(id)}
        />
      )}

      {addModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4 backdrop-blur-sm">
          <form
            onSubmit={handleSaveCustomExercise}
            className="w-full max-w-md space-y-3 rounded-2xl border border-white/[0.08] bg-[#141418] p-5"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-semibold text-white">
                {editingExerciseId ? 'Özel Hareketi Düzenle' : 'Özel Alet / Hareket Ekle'}
              </h3>
              <button
                type="button"
                onClick={() => {
                  setAddModalOpen(false);
                  setEditingExerciseId(null);
                }}
                className="text-zinc-400 hover:text-white"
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
              className="w-full rounded-xl border border-white/[0.08] bg-[#0c0c0f] px-3 py-2.5 text-xs text-white focus:border-emerald-500/60 focus:outline-none"
            />
            <div className="grid grid-cols-2 gap-2">
              <select value={newEqId} onChange={(e) => setNewEqId(e.target.value)} className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] px-2.5 py-2 text-xs text-white">
                {EQUIPMENT.map((eq) => (
                  <option key={eq.id} value={eq.id}>{eq.name.split('(')[0].trim()}</option>
                ))}
              </select>
              <select value={newMuscle} onChange={(e) => setNewMuscle(e.target.value as MuscleId)} className="rounded-xl border border-white/[0.08] bg-[#0c0c0f] px-2.5 py-2 text-xs text-white">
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
              className="w-full rounded-xl border border-white/[0.08] bg-[#0c0c0f] px-3 py-2 text-xs text-white focus:border-emerald-500/60 focus:outline-none"
            />
            <button type="submit" className="w-full rounded-xl bg-emerald-500 py-2.5 text-xs font-semibold text-black hover:bg-emerald-400">
              Kaydet ve Aç
            </button>
          </form>
        </div>
      )}
    </div>
  );
};
