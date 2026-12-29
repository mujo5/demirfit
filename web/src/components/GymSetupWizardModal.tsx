import React, { useMemo, useState } from 'react';
import { Check, ChevronLeft, ChevronRight, X } from 'lucide-react';
import { EQUIPMENT, EQUIPMENT_CATEGORY_LABELS } from '@/data/catalog';
import { analyzeGymInput } from '@/engines/gymAnalyzer';
import { GYM_TEMPLATES, type WearableMode } from '@/engines/gymSetup';
import { generateProgramForGym } from '@/engines/programGenerator';
import { calculateTDEEAndTargets } from '@/engines/tdee';
import type { EquipmentCategory, GymFacility, NutritionTargets, Program, ProgramGoal, UserBiometrics } from '@/types/models';

interface GymSetupWizardModalProps {
  initialBiometrics?: UserBiometrics;
  onClose: () => void;
  onComplete: (payload: {
    gym: GymFacility;
    program: Program;
    biometrics: UserBiometrics;
    targets: NutritionTargets;
    wearable: WearableMode;
  }) => void;
}

const WEEKDAYS = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
const SHORT_DAYS = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
const AMENITIES = ['Havuz', 'Sauna / Hamam', 'Reformer Pilates'];
const CATEGORIES: EquipmentCategory[] = ['free_weight', 'bench_rack', 'machine', 'cable', 'bodyweight'];

const WEARABLE_OPTIONS: Array<{ id: WearableMode; title: string; subtitle: string }> = [
  { id: 'phone_only', title: 'Sadece Telefon', subtitle: 'Web veya iPhone tek başına tam özellikli, saat gerekmez.' },
  { id: 'apple_watch', title: 'Apple Watch', subtitle: 'Canlı nabız, bilekten set & Apple Sağlık senkronu.' },
  { id: 'other_wearable', title: 'Diğer Saat', subtitle: 'Garmin / Galaxy Watch vb. manuel HRV ve nabız girişi.' },
];

export const GymSetupWizardModal: React.FC<GymSetupWizardModalProps> = ({
  initialBiometrics,
  onClose,
  onComplete,
}) => {
  const [step, setStep] = useState(0);
  const [gymName, setGymName] = useState('');
  const [gymCity, setGymCity] = useState('');
  const [gymHours, setGymHours] = useState('08:00 – 22:00');
  const [selectedTemplateId, setSelectedTemplateId] = useState<string>('municipal_mid');
  const [selectedEq, setSelectedEq] = useState<string[]>(GYM_TEMPLATES[1].equipmentIds);
  const [closedDays, setClosedDays] = useState<string[]>([]);
  const [amenities, setAmenities] = useState<string[]>([]);
  const [pasteText, setPasteText] = useState('');
  const [scanMsg, setScanMsg] = useState<string | null>(null);

  const [wearable, setWearable] = useState<WearableMode>('phone_only');
  const [goal, setGoal] = useState<ProgramGoal>('hypertrophy');
  const [daysPerWeek, setDaysPerWeek] = useState<2 | 3 | 4 | 5 | 6>(4);
  const [age, setAge] = useState(initialBiometrics?.age ?? 29);
  const [heightCm, setHeightCm] = useState(initialBiometrics?.heightCm ?? 178);
  const [weightKg, setWeightKg] = useState(initialBiometrics?.weightKg ?? 80);

  const bio: UserBiometrics = useMemo(
    () => ({
      gender: initialBiometrics?.gender ?? 'male',
      age: Math.max(14, Math.min(95, Number(age) || 29)),
      heightCm: Math.max(120, Math.min(230, Number(heightCm) || 178)),
      weightKg: Math.max(35, Math.min(220, Number(weightKg) || 80)),
      activity: 'moderate',
      goal: goal === 'strength' ? 'maintain' : goal === 'hypertrophy' ? 'bulk' : 'cut',
    }),
    [initialBiometrics?.gender, age, heightCm, weightKg, goal],
  );
  const tdee = useMemo(() => calculateTDEEAndTargets(bio), [bio]);

  const selectedTemplate = GYM_TEMPLATES.find((t) => t.id === selectedTemplateId) ?? GYM_TEMPLATES[1];
  const eqSet = new Set(selectedEq);

  const toggleEq = (id: string) => {
    setSelectedEq((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]));
  };

  const handleAutoExtract = () => {
    if (!pasteText.trim()) return;
    const analysis = analyzeGymInput({ name: gymName || 'Salon', city: gymCity, descriptionText: pasteText });
    if (analysis.availableEquipmentIds.length > 0) {
      setSelectedEq(analysis.availableEquipmentIds);
    }
    if (analysis.closedDays.length > 0) {
      setClosedDays(analysis.closedDays);
    }
    if (analysis.recoveryAmenities.length > 0) {
      setAmenities(analysis.recoveryAmenities);
    }
    setScanMsg(
      `${analysis.availableEquipmentIds.length} alet, ${analysis.closedDays.length} kapalı gün bulundu.`,
    );
  };

  const handleFinish = () => {
    const finalName = gymName.trim() || selectedTemplate.titleTR;
    const finalEq = selectedEq.length > 0 ? [...new Set(selectedEq)] : ['exercise_mat'];
    const gym: GymFacility = {
      id: `custom-gym-${Date.now()}`,
      name: finalName,
      city: gymCity.trim(),
      address: '',
      phone: '',
      sourceUrl: '',
      hours: gymHours.trim() || '08:00 – 22:00',
      closedDays,
      equipmentBrand: selectedTemplate.titleTR,
      analysisSummary: `Kurulum sihirbazı ile oluşturuldu (${finalEq.length} alet).`,
      recoveryAmenities: amenities,
      verifiedEquipmentIds: finalEq,
      unverifiedEquipmentIds: [],
      availableEquipmentIds: finalEq,
      isCustom: true,
    };
    const program = generateProgramForGym(gym, {
      goal,
      daysPerWeek,
      level: 'Orta',
      durationMinutes: 55,
      focus: 'balanced',
      includeCardio: true,
      respectClosedDays: true,
    });
    onComplete({
      gym,
      program,
      biometrics: bio,
      targets: tdee.targets,
      wearable,
    });
  };

  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/85 backdrop-blur-sm sm:items-center sm:p-4">
      <div className="flex max-h-[92vh] w-full max-w-2xl flex-col overflow-hidden rounded-t-2xl border border-white/[0.1] bg-[#121215] sm:rounded-2xl">
        {/* Header */}
        <div className="border-b border-white/[0.08] px-5 py-4">
          <div className="flex items-center justify-between">
            <div>
              <p className="font-mono text-[11px] font-bold text-[#A6FF00]">ADIM {step + 1} / 4</p>
              <h2 className="text-base font-bold text-white">Salon Kurulum Sihirbazı</h2>
            </div>
            <button
              type="button"
              onClick={onClose}
              aria-label="Kapat"
              className="rounded-lg border border-white/[0.08] bg-[#1e1e22] p-2 text-zinc-400 hover:text-white"
            >
              <X className="h-4 w-4" />
            </button>
          </div>
          <div className="mt-3 h-1 w-full overflow-hidden rounded-full bg-white/[0.08]">
            <div
              className="h-full rounded-full bg-[#A6FF00] transition-all"
              style={{ width: `${((step + 1) / 4) * 100}%` }}
            />
          </div>
        </div>

        {/* Body */}
        <div className="flex-1 space-y-4 overflow-y-auto p-5 text-xs">
          {step === 0 && (
            <>
              <div className="space-y-2.5">
                <input
                  type="text"
                  placeholder="Salon adı (örn. Merkez Fitness, Site Salonu, Ev)"
                  value={gymName}
                  onChange={(e) => setGymName(e.target.value)}
                  className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2.5 text-sm text-white"
                />
                <div className="grid grid-cols-2 gap-2">
                  <input
                    type="text"
                    placeholder="Şehir (opsiyonel)"
                    value={gymCity}
                    onChange={(e) => setGymCity(e.target.value)}
                    className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white"
                  />
                  <input
                    type="text"
                    placeholder="Çalışma saatleri"
                    value={gymHours}
                    onChange={(e) => setGymHours(e.target.value)}
                    className="rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-xs text-white"
                  />
                </div>
                <div>
                  <p className="mb-1.5 text-[11px] font-semibold text-zinc-400">Kapalı Olduğu Günler (Varsa)</p>
                  <div className="grid grid-cols-7 gap-1.5">
                    {WEEKDAYS.map((d, i) => {
                      const active = closedDays.includes(d);
                      return (
                        <button
                          key={d}
                          type="button"
                          onClick={() =>
                            setClosedDays((prev) =>
                              prev.includes(d) ? prev.filter((x) => x !== d) : [...prev, d],
                            )
                          }
                          className={`rounded-lg py-1.5 font-bold transition ${
                            active ? 'bg-amber-400 text-black' : 'bg-[#1e1e22] text-zinc-300 hover:text-white'
                          }`}
                        >
                          {SHORT_DAYS[i]}
                        </button>
                      );
                    })}
                  </div>
                </div>
              </div>

              <div className="space-y-2">
                <p className="text-[11px] font-semibold text-zinc-400">Hızlı Salon Şablonu</p>
                {GYM_TEMPLATES.map((tpl) => {
                  const active = selectedTemplateId === tpl.id;
                  return (
                    <button
                      key={tpl.id}
                      type="button"
                      onClick={() => {
                        setSelectedTemplateId(tpl.id);
                        setSelectedEq(tpl.equipmentIds);
                        setGymHours(tpl.defaultHours);
                      }}
                      className={`flex w-full items-center justify-between rounded-xl border p-3 text-left transition ${
                        active ? 'border-[#A6FF00] bg-[#A6FF00]/10' : 'border-white/[0.08] bg-[#09090b]'
                      }`}
                    >
                      <div>
                        <div className="text-sm font-bold text-white">{tpl.titleTR}</div>
                        <div className="text-[11px] text-zinc-400">{tpl.subtitleTR}</div>
                      </div>
                      <span
                        className={`rounded-full px-2.5 py-0.5 font-mono text-[11px] font-bold ${
                          active ? 'bg-[#A6FF00] text-black' : 'bg-[#1e1e22] text-zinc-300'
                        }`}
                      >
                        {tpl.equipmentIds.length}
                      </span>
                    </button>
                  );
                })}
              </div>

              <div className="space-y-2 rounded-xl border border-white/[0.08] bg-[#09090b] p-3">
                <p className="font-semibold text-[#A6FF00]">Metinden / Web Sitesinden Otomatik Çıkar</p>
                <textarea
                  rows={2}
                  placeholder="Salon tanıtım yazısını yapıştır (aletler, havuz, sauna, kapalı gün...)"
                  value={pasteText}
                  onChange={(e) => setPasteText(e.target.value)}
                  className="w-full rounded-lg border border-white/[0.08] bg-[#121215] px-2.5 py-2 text-xs text-white"
                />
                <div className="flex items-center justify-between gap-2">
                  <button
                    type="button"
                    onClick={handleAutoExtract}
                    className="rounded-lg bg-[#A6FF00] px-3 py-1.5 font-bold text-black"
                  >
                    Aletleri Çıkar
                  </button>
                  {scanMsg && <span className="text-[11px] text-[#A6FF00]">{scanMsg}</span>}
                </div>
              </div>
            </>
          )}

          {step === 1 && (
            <div className="space-y-3">
              <div className="flex items-center justify-between rounded-xl border border-white/[0.08] bg-[#09090b] px-3.5 py-2.5">
                <span className="font-semibold text-white">Seçili Ekipman</span>
                <span className="font-mono text-sm font-bold text-[#A6FF00]">
                  {selectedEq.length} / {EQUIPMENT.length}
                </span>
              </div>

              <div className="flex flex-wrap gap-1.5">
                {AMENITIES.map((am) => {
                  const active = amenities.includes(am);
                  return (
                    <button
                      key={am}
                      type="button"
                      onClick={() =>
                        setAmenities((prev) =>
                          prev.includes(am) ? prev.filter((x) => x !== am) : [...prev, am],
                        )
                      }
                      className={`rounded-full px-3 py-1 font-semibold transition ${
                        active ? 'bg-[#A6FF00] text-black' : 'bg-[#1e1e22] text-zinc-300'
                      }`}
                    >
                      {am}
                    </button>
                  );
                })}
              </div>

              {CATEGORIES.map((cat) => {
                const items = EQUIPMENT.filter((e) => e.category === cat);
                const allOn = items.every((i) => eqSet.has(i.id));
                return (
                  <div key={cat} className="space-y-2 rounded-xl border border-white/[0.08] bg-[#09090b] p-3">
                    <div className="flex items-center justify-between">
                      <span className="font-bold text-white">{EQUIPMENT_CATEGORY_LABELS[cat]}</span>
                      <button
                        type="button"
                        onClick={() => {
                          if (allOn) {
                            const rem = new Set(items.map((i) => i.id));
                            setSelectedEq((prev) => prev.filter((id) => !rem.has(id)));
                          } else {
                            setSelectedEq((prev) => [...new Set([...prev, ...items.map((i) => i.id)])]);
                          }
                        }}
                        className="text-[11px] font-bold text-[#A6FF00]"
                      >
                        {allOn ? 'Tümünü Kaldır' : 'Tümünü Seç'}
                      </button>
                    </div>
                    <div className="flex flex-wrap gap-1.5">
                      {items.map((eq) => {
                        const on = eqSet.has(eq.id);
                        return (
                          <button
                            key={eq.id}
                            type="button"
                            onClick={() => toggleEq(eq.id)}
                            className={`flex items-center gap-1 rounded-lg border px-2.5 py-1.5 text-[11px] font-medium transition ${
                              on
                                ? 'border-[#A6FF00]/60 bg-[#A6FF00]/15 text-white'
                                : 'border-white/[0.08] bg-[#121215] text-zinc-400'
                            }`}
                          >
                            {on && <Check className="h-3 w-3 text-[#A6FF00]" />}
                            {eq.name.split('(')[0].trim()}
                          </button>
                        );
                      })}
                    </div>
                  </div>
                );
              })}
            </div>
          )}

          {step === 2 && (
            <div className="space-y-4">
              <div className="space-y-2">
                <p className="font-semibold text-zinc-400">Hangi Cihazla Kullanıyorsun?</p>
                {WEARABLE_OPTIONS.map((opt) => {
                  const active = wearable === opt.id;
                  return (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => setWearable(opt.id)}
                      className={`flex w-full items-center justify-between rounded-xl border p-3 text-left ${
                        active ? 'border-[#A6FF00] bg-[#A6FF00]/10' : 'border-white/[0.08] bg-[#09090b]'
                      }`}
                    >
                      <div>
                        <div className="text-sm font-bold text-white">{opt.title}</div>
                        <div className="text-[11px] text-zinc-400">{opt.subtitle}</div>
                      </div>
                      <span className={`h-3 w-3 rounded-full ${active ? 'bg-[#A6FF00]' : 'bg-white/15'}`} />
                    </button>
                  );
                })}
              </div>

              <div className="grid grid-cols-2 gap-2">
                <label className="space-y-1 text-zinc-400">
                  <span>Hedef</span>
                  <select
                    value={goal}
                    onChange={(e) => setGoal(e.target.value as ProgramGoal)}
                    className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-white"
                  >
                    <option value="hypertrophy">Hipertrofi / Kas</option>
                    <option value="strength">Kuvvet</option>
                    <option value="fat_loss">Rekompozisyon / Yağ Yakımı</option>
                    <option value="conditioning">Kondisyon</option>
                  </select>
                </label>
                <label className="space-y-1 text-zinc-400">
                  <span>Haftalık Gün</span>
                  <select
                    value={daysPerWeek}
                    onChange={(e) => setDaysPerWeek(Number(e.target.value) as 2 | 3 | 4 | 5 | 6)}
                    className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-white"
                  >
                    {[2, 3, 4, 5, 6].map((d) => (
                      <option key={d} value={d}>{d} Gün / Hafta</option>
                    ))}
                  </select>
                </label>
              </div>

              <div className="grid grid-cols-3 gap-2">
                <label className="space-y-1 text-zinc-400">
                  <span>Yaş</span>
                  <input type="number" value={age} onChange={(e) => setAge(Number(e.target.value))} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-white" />
                </label>
                <label className="space-y-1 text-zinc-400">
                  <span>Boy (cm)</span>
                  <input type="number" value={heightCm} onChange={(e) => setHeightCm(Number(e.target.value))} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-white" />
                </label>
                <label className="space-y-1 text-zinc-400">
                  <span>Kilo (kg)</span>
                  <input type="number" value={weightKg} onChange={(e) => setWeightKg(Number(e.target.value))} className="w-full rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-white" />
                </label>
              </div>
            </div>
          )}

          {step === 3 && (
            <div className="space-y-3 rounded-2xl border border-white/[0.08] bg-[#09090b] p-5">
              <p className="font-mono text-[11px] font-bold text-[#A6FF00]">KURULUM HAZIR</p>
              <h3 className="text-xl font-bold text-white">{gymName.trim() || selectedTemplate.titleTR}</h3>
              <div className="space-y-2 pt-2 text-xs">
                <div className="flex justify-between">
                  <span className="text-zinc-400">Ekipman</span>
                  <span className="font-mono font-bold text-white">{selectedEq.length} / {EQUIPMENT.length} alet</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-400">Saatler</span>
                  <span className="font-mono text-white">{gymHours}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-400">Cihaz Modu</span>
                  <span className="font-semibold text-white">{WEARABLE_OPTIONS.find((w) => w.id === wearable)?.title}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-400">Program</span>
                  <span className="font-semibold text-white">{daysPerWeek} gün</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-400">Tahmini Hedef</span>
                  <span className="font-mono font-bold text-[#A6FF00]">
                    {tdee.targets.calories} kcal · {tdee.targets.proteinG}g P
                  </span>
                </div>
              </div>
            </div>
          )}
        </div>

        {/* Footer */}
        <div className="flex items-center gap-2 border-t border-white/[0.08] bg-black/80 px-5 py-3.5">
          {step > 0 && (
            <button
              type="button"
              onClick={() => setStep((s) => s - 1)}
              className="flex items-center gap-1 rounded-xl border border-white/[0.08] bg-[#1e1e22] px-4 py-2.5 text-xs font-semibold text-white"
            >
              <ChevronLeft className="h-4 w-4" /> Geri
            </button>
          )}
          <button
            type="button"
            onClick={() => (step < 3 ? setStep((s) => s + 1) : handleFinish())}
            className="flex flex-1 items-center justify-center gap-1.5 rounded-xl bg-[#A6FF00] py-2.5 text-xs font-bold text-black hover:bg-[#b8ff33]"
          >
            {step < 3 ? (
              <>
                Devam Et <ChevronRight className="h-4 w-4" />
              </>
            ) : (
              'Salonu Kaydet & Programı Oluştur'
            )}
          </button>
        </div>
      </div>
    </div>
  );
};
