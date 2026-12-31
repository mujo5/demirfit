import React, { useRef, useState } from 'react';
import {
  ArrowDown,
  ArrowUp,
  Building2,
  Calendar,
  CalendarOff,
  Camera,
  Check,
  CheckCircle2,
  Clock,
  Copy,
  Download,
  ExternalLink,
  Link2,
  MapPin,
  Phone,
  QrCode,
  RotateCcw,
  Search,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Trash2,
  Upload,
  Wand2,
  Watch,
  Waves,
} from 'lucide-react';
import { EQUIPMENT, EQUIPMENT_CATEGORY_LABELS, EXERCISE_MAP } from '@/data/catalog';
import { downloadTextFile, generateProgramICS } from '@/engines/exportIntegrations';
import { encodeGymToShareUrl } from '@/engines/gymSetup';
import {
  JOINT_GUARD_OPTIONS,
  connectBleHeartRateMonitor,
  exportUniversalBackup,
  isWebBluetoothSupported,
  parseUniversalOrLegacyBackup,
  type BleHrConnection,
  type JointGuard,
} from '@/engines/jointGuardAndBle';
import { analyzeGymInput } from '@/engines/gymAnalyzer';
import { generateProgramForGym } from '@/engines/programGenerator';
import { encodeProgramToShareUrl } from '@/engines/shareProgram';
import {
  analyzeMachinePhotoWithGemini,
  getStoredGeminiKey,
  setStoredGeminiKey,
  type VisionMachineResult,
} from '@/engines/visionAnalyzer';
import type {
  AppState,
  GymFacility,
  Program,
  ProgramFocus,
  ProgramGeneratorConfig,
  ProgramGoal,
} from '@/types/models';

interface GymAnalyzerViewProps {
  state: AppState;
  initialSubTab?: 'gym' | 'analyze' | 'generator';
  onSelectGym: (gymId: string) => void;
  onSaveGym: (gym: GymFacility, makeActive?: boolean) => void;
  onUpdateGym: (gym: GymFacility) => void;
  onSaveProgram: (program: Program, activateNow: boolean) => void;
  onDeleteProgram: (programId: string) => void;
  onLoadDemoData: () => void;
  onClearData: () => void;
  onImportState: (next: AppState) => void;
  onOpenQrPoster?: () => void;
  onOpenQrScanner?: () => void;
  onToggleJointGuard?: (guard: JointGuard) => void;
  bleHrBpm?: number | null;
  bleDeviceName?: string | null;
  onBleConnected?: (conn: BleHrConnection) => void;
  onBleDisconnected?: () => void;
  onBleBpmUpdate?: (bpm: number) => void;
}

export const GymAnalyzerView: React.FC<GymAnalyzerViewProps> = ({
  state,
  initialSubTab = 'gym',
  onSelectGym,
  onSaveGym,
  onUpdateGym,
  onSaveProgram,
  onDeleteProgram,
  onLoadDemoData,
  onClearData,
  onImportState,
  onOpenQrPoster,
  onOpenQrScanner,
  onToggleJointGuard,
  bleHrBpm,
  bleDeviceName,
  onBleConnected,
  onBleDisconnected,
  onBleBpmUpdate,
}) => {
  const [subTab, setSubTab] = useState<'gym' | 'analyze' | 'generator'>(initialSubTab);
  const [notice, setNotice] = useState<string | null>(null);
  const fileRef = useRef<HTMLInputElement>(null);
  const photoRef = useRef<HTMLInputElement>(null);

  // Camera / AI vision machine scanner state
  const [geminiKey, setGeminiKey] = useState(() => getStoredGeminiKey());
  const [photoPreviewUrl, setPhotoPreviewUrl] = useState<string | null>(null);
  const [visionLoading, setVisionLoading] = useState(false);
  const [visionResult, setVisionResult] = useState<VisionMachineResult | null>(null);
  const [visionError, setVisionError] = useState<string | null>(null);
  const [manualEqPick, setManualEqPick] = useState('leg_press_machine');
  const [calendarStartHour, setCalendarStartHour] = useState(18);

  // Analyzer form state
  const [gymName, setGymName] = useState('');
  const [gymCity, setGymCity] = useState('');
  const [gymUrl, setGymUrl] = useState('');
  const [gymBrand, setGymBrand] = useState('');
  const [gymDesc, setGymDesc] = useState('');
  const [draftGym, setDraftGym] = useState<GymFacility | null>(null);

  // Program generator config
  const [genConfig, setGenConfig] = useState<ProgramGeneratorConfig>({
    goal: 'hypertrophy',
    daysPerWeek: 4,
    level: 'Orta',
    durationMinutes: 55,
    focus: 'balanced',
    includeCardio: true,
    respectClosedDays: true,
  });
  const [previewProgram, setPreviewProgram] = useState<Program | null>(null);

  const activeGym =
    state.savedGyms.find((g) => g.id === state.activeGymId) ?? state.savedGyms[0];
  const availSet = new Set(activeGym.availableEquipmentIds);

  const flash = (msg: string) => {
    setNotice(msg);
    setTimeout(() => setNotice(null), 3200);
  };

  const toggleEquipmentOnActive = (eqId: string, markVerified = false) => {
    const nextAvail = new Set(activeGym.availableEquipmentIds);
    if (nextAvail.has(eqId)) nextAvail.delete(eqId);
    else nextAvail.add(eqId);

    const nextVerified = new Set(activeGym.verifiedEquipmentIds);
    const nextUnverified = new Set(activeGym.unverifiedEquipmentIds);
    if (markVerified) {
      nextUnverified.delete(eqId);
      if (nextAvail.has(eqId)) nextVerified.add(eqId);
      else nextVerified.delete(eqId);
    }

    onUpdateGym({
      ...activeGym,
      availableEquipmentIds: Array.from(nextAvail),
      verifiedEquipmentIds: Array.from(nextVerified),
      unverifiedEquipmentIds: Array.from(nextUnverified),
    });
  };

  const setUnverifiedAnswer = (eqId: string, exists: boolean) => {
    const nextAvail = new Set(activeGym.availableEquipmentIds);
    const nextVerified = new Set(activeGym.verifiedEquipmentIds);
    const nextUnverified = new Set(activeGym.unverifiedEquipmentIds);

    nextUnverified.delete(eqId);
    if (exists) {
      nextAvail.add(eqId);
      nextVerified.add(eqId);
    } else {
      nextAvail.delete(eqId);
      nextVerified.delete(eqId);
    }

    onUpdateGym({
      ...activeGym,
      availableEquipmentIds: Array.from(nextAvail),
      verifiedEquipmentIds: Array.from(nextVerified),
      unverifiedEquipmentIds: Array.from(nextUnverified),
    });
    flash(exists ? 'Alet onaylandı ve aktif listeye eklendi.' : 'Alet yok olarak işaretlendi — programlarda kullanılmayacak.');
  };

  const handleAnalyze = (e: React.FormEvent) => {
    e.preventDefault();
    const result = analyzeGymInput({
      name: gymName,
      city: gymCity,
      url: gymUrl,
      brandHint: gymBrand,
      descriptionText: gymDesc,
    });
    setDraftGym(result);
    flash(`${result.name} analiz edildi: ${result.availableEquipmentIds.length} ekipman eşleştirildi.`);
  };

  const toggleDraftEq = (eqId: string) => {
    if (!draftGym) return;
    const next = new Set(draftGym.availableEquipmentIds);
    if (next.has(eqId)) next.delete(eqId);
    else next.add(eqId);
    setDraftGym({ ...draftGym, availableEquipmentIds: Array.from(next) });
  };

  const handleGenerate = () => {
    const prog = generateProgramForGym(activeGym, {
      ...genConfig,
      jointGuards: state.jointGuards,
    });
    setPreviewProgram(prog);
    flash(`${activeGym.name} aletlerine %100 uyumlu ${genConfig.daysPerWeek} günlük plan üretildi.`);
  };

  const handlePhotoSelected = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    if (photoPreviewUrl) URL.revokeObjectURL(photoPreviewUrl);
    setPhotoPreviewUrl(URL.createObjectURL(file));
    setVisionResult(null);
    setVisionError(null);

    if (!geminiKey.trim()) {
      setVisionError('API anahtarı girilmediği için fotoğraf önizleme modunda açıldı. İstersen aşağıdan aleti manuel ekle veya kendi Gemini API anahtarını gir.');
      return;
    }

    setVisionLoading(true);
    try {
      const result = await analyzeMachinePhotoWithGemini(file, geminiKey);
      setVisionResult(result);
      flash(`Alet tanındı: ${result.detectedNameTR}`);
    } catch (err) {
      setVisionError(err instanceof Error ? err.message : 'Fotoğraf analiz edilemedi.');
    } finally {
      setVisionLoading(false);
    }
  };

  const moveExerciseInPreview = (dayId: string, idx: number, dir: -1 | 1) => {
    if (!previewProgram) return;
    setPreviewProgram({
      ...previewProgram,
      days: previewProgram.days.map((d) => {
        if (d.id !== dayId) return d;
        const target = idx + dir;
        if (target < 0 || target >= d.exercises.length) return d;
        const next = [...d.exercises];
        [next[idx], next[target]] = [next[target], next[idx]];
        return { ...d, exercises: next };
      }),
    });
  };

  const removeExerciseInPreview = (dayId: string, idx: number) => {
    if (!previewProgram) return;
    setPreviewProgram({
      ...previewProgram,
      days: previewProgram.days.map((d) =>
        d.id === dayId ? { ...d, exercises: d.exercises.filter((_, i) => i !== idx) } : d,
      ),
    });
  };

  const exportProgramToCalendar = (program: Program) => {
    const ics = generateProgramICS(program, activeGym, calendarStartHour);
    downloadTextFile(
      `demirfit-${activeGym.id}-${program.daysPerWeek}gun.ics`,
      ics,
      'text/calendar;charset=utf-8',
    );
    flash('Takvim (.ics) dosyası indirildi — iPhone/Mac Takvim uygulamasına ekle!');
  };

  const handleExport = () => {
    const json = exportUniversalBackup(state);
    const blob = new Blob([json], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `demirfit-universal-${new Date().toISOString().slice(0, 10)}.json`;
    a.click();
    URL.revokeObjectURL(url);
    flash('Evrensel JSON yedek (iOS ↔ Web ↔ Android) indirildi.');
  };

  const handleImport = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      const next = parseUniversalOrLegacyBackup(String(reader.result), state);
      if (next) {
        onImportState(next);
        flash('Evrensel / eski yedek başarıyla geri yüklendi.');
      } else {
        flash('Geçersiz yedek dosyası.');
      }
    };
    reader.readAsText(file);
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold text-white">Salon Analizi & Program Üretici</h1>
          <p className="text-xs text-zinc-400">
            Aktif salon: <strong className="text-[#A6FF00]">{activeGym.name}</strong> ·{' '}
            {activeGym.availableEquipmentIds.length} aktif alet
          </p>
          <div className="mt-2 flex flex-wrap gap-2">
            <button
              type="button"
              onClick={() => {
                const link = encodeGymToShareUrl(activeGym);
                navigator.clipboard?.writeText(link).catch(() => {});
                flash('Paylaşılabilir salon linki panoya kopyalandı!');
              }}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[#A6FF00]/40 bg-[#A6FF00]/10 px-3 py-1.5 text-[11px] font-bold text-[#A6FF00] hover:bg-[#A6FF00]/20"
            >
              <Link2 className="h-3.5 w-3.5" /> Salonu Link Olarak Paylaş
            </button>
            {onOpenQrPoster && (
              <button
                type="button"
                onClick={onOpenQrPoster}
                className="inline-flex items-center gap-1.5 rounded-lg bg-[#A6FF00] px-3 py-1.5 text-[11px] font-bold text-black hover:bg-[#b8ff33]"
              >
                <QrCode className="h-3.5 w-3.5" /> Salon & Makine QR Kartı
              </button>
            )}
            {onOpenQrScanner && (
              <button
                type="button"
                onClick={onOpenQrScanner}
                className="inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/5 px-3 py-1.5 text-[11px] font-semibold text-zinc-200 hover:bg-white/10"
              >
                <Camera className="h-3.5 w-3.5" /> QR Okut & Gir
              </button>
            )}
          </div>
        </div>

        {/* Sub-tabs */}
        <div className="flex rounded-xl border border-[#232736] bg-[#12141c] p-1">
          {[
            { id: 'gym' as const, label: 'Aktif Salon' },
            { id: 'analyze' as const, label: 'Salon Analiz Et' },
            { id: 'generator' as const, label: 'Program Üret' },
          ].map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setSubTab(t.id)}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                subTab === t.id
                  ? 'bg-emerald-400 text-[#090a0f]'
                  : 'text-slate-400 hover:text-white'
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>
      </div>

      {notice && (
        <div className="rounded-xl border border-emerald-500/40 bg-emerald-500/15 px-4 py-2.5 text-xs font-medium text-emerald-200">
          {notice}
        </div>
      )}

      {/* Universal BLE 0x180D Heart Rate + Joint Guard Strip */}
      <div className="grid gap-3 md:grid-cols-2">
        <div className="rounded-2xl border border-white/[0.08] bg-[#121215] p-4 space-y-2.5">
          <div className="flex items-center justify-between">
            <div>
              <div className="text-xs font-bold text-white">Bluetooth Nabız Sensörü (BLE 0x180D)</div>
              <div className="text-[11px] text-zinc-400">
                {bleDeviceName ? `Bağlı: ${bleDeviceName}` : 'Garmin, Polar, Wahoo, Coros, göğüs bandı'}
              </div>
            </div>
            {typeof bleHrBpm === 'number' && (
              <span className="font-mono text-lg font-bold text-rose-400">{bleHrBpm} BPM</span>
            )}
          </div>
          {bleDeviceName ? (
            <button
              type="button"
              onClick={() => onBleDisconnected?.()}
              className="w-full rounded-xl border border-rose-500/30 bg-rose-500/10 py-2 text-xs font-bold text-rose-300"
            >
              Bağlantıyı Kes
            </button>
          ) : (
            <button
              type="button"
              onClick={async () => {
                if (!isWebBluetoothSupported()) {
                  flash('Bu tarayıcı Web Bluetooth desteklemiyor (Chrome/Edge/Android kullan).');
                  return;
                }
                try {
                  const conn = await connectBleHeartRateMonitor(
                    (bpm) => onBleBpmUpdate?.(bpm),
                    () => onBleDisconnected?.(),
                  );
                  onBleConnected?.(conn);
                  flash(`Bağlandı: ${conn.deviceName}`);
                } catch (err) {
                  flash(err instanceof Error ? err.message : 'Sensör bağlantısı iptal edildi.');
                }
              }}
              className="w-full rounded-xl bg-[#A6FF00] py-2 text-xs font-bold text-black hover:bg-[#b8ff33]"
            >
              BLE Sensör Bağla
            </button>
          )}
        </div>

        <div className="rounded-2xl border border-white/[0.08] bg-[#121215] p-4 space-y-2.5">
          <div>
            <div className="text-xs font-bold text-white">Eklem / Sakatlık Koruma Filtresi</div>
            <div className="text-[11px] text-zinc-400">
              Seçili bölgeler için program üretici güvenli alternatifi öne alır ve sette uyarır.
            </div>
          </div>
          <div className="grid grid-cols-2 gap-1.5">
            {JOINT_GUARD_OPTIONS.map((opt) => {
              const active = (state.jointGuards ?? []).includes(opt.id);
              return (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => onToggleJointGuard?.(opt.id)}
                  className={`rounded-xl py-2 text-xs font-bold transition ${
                    active ? 'bg-[#A6FF00] text-black' : 'bg-white/[0.06] text-zinc-300 hover:bg-white/10'
                  }`}
                >
                  {opt.labelTR}
                </button>
              );
            })}
          </div>
        </div>
      </div>

      {/* SUBTAB 1: ACTIVE GYM & FIELD VERIFICATION */}
      {subTab === 'gym' && (
        <div className="space-y-4">
          {/* Saved Gyms Switcher */}
          <div className="flex flex-wrap gap-2">
            {state.savedGyms.map((g) => {
              const active = g.id === activeGym.id;
              return (
                <button
                  key={g.id}
                  type="button"
                  onClick={() => {
                    onSelectGym(g.id);
                    setPreviewProgram(null);
                  }}
                  className={`flex items-center gap-2 rounded-xl border px-3 py-2 text-xs font-semibold transition ${
                    active
                      ? 'border-emerald-400 bg-emerald-500/15 text-emerald-300'
                      : 'border-[#232736] bg-[#12141c] text-slate-400 hover:text-white'
                  }`}
                >
                  <Building2 className="h-3.5 w-3.5" />
                  <span>{g.name.split('(')[0].trim()}</span>
                  <span className="rounded bg-black/30 px-1.5 py-0.5 font-mono text-[10px]">
                    {g.availableEquipmentIds.length}
                  </span>
                </button>
              );
            })}
          </div>

          {/* Active Gym Card */}
          <div className="rounded-3xl border border-emerald-500/30 bg-gradient-to-br from-[#131a24] via-[#12141c] to-[#0d1512] p-5 space-y-4">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div>
                <div className="flex flex-wrap items-center gap-2">
                  <span className="rounded-full bg-emerald-500/20 border border-emerald-500/40 px-2.5 py-0.5 text-[10px] font-bold text-emerald-300">
                    Aktif Salon Profili
                  </span>
                  {activeGym.closedDays.map((day) => (
                    <span
                      key={day}
                      className="flex items-center gap-1 rounded-full bg-rose-500/15 border border-rose-500/30 px-2.5 py-0.5 text-[10px] font-semibold text-rose-300"
                    >
                      <CalendarOff className="h-3 w-3" /> {day} Kapalı
                    </span>
                  ))}
                </div>
                <h2 className="mt-2 text-xl font-bold text-white">{activeGym.name}</h2>
                <p className="mt-1 text-xs leading-relaxed text-slate-300 max-w-2xl">
                  {activeGym.analysisSummary}
                </p>
              </div>

              <button
                type="button"
                onClick={() => setSubTab('generator')}
                className="flex items-center gap-1.5 rounded-xl bg-emerald-400 px-4 py-2.5 text-xs font-bold text-[#090a0f] hover:bg-emerald-300"
              >
                <Wand2 className="h-4 w-4" />
                Bu Salona Program Üret
              </button>
            </div>

            <div className="grid gap-2.5 text-xs text-slate-300 sm:grid-cols-2 lg:grid-cols-4">
              <div className="flex items-start gap-2 rounded-xl border border-[#232736] bg-[#0e1017] p-3">
                <MapPin className="mt-0.5 h-4 w-4 shrink-0 text-emerald-400" />
                <div>
                  <div className="text-[10px] text-slate-500">Konum</div>
                  <div>{activeGym.address}</div>
                </div>
              </div>
              <div className="flex items-start gap-2 rounded-xl border border-[#232736] bg-[#0e1017] p-3">
                <Clock className="mt-0.5 h-4 w-4 shrink-0 text-orange-400" />
                <div>
                  <div className="text-[10px] text-slate-500">Çalışma Saatleri</div>
                  <div>{activeGym.hours}</div>
                </div>
              </div>
              <div className="flex items-start gap-2 rounded-xl border border-[#232736] bg-[#0e1017] p-3">
                <Sparkles className="mt-0.5 h-4 w-4 shrink-0 text-sky-400" />
                <div>
                  <div className="text-[10px] text-slate-500">Ekipman Hattı</div>
                  <div>{activeGym.equipmentBrand}</div>
                </div>
              </div>
              <div className="flex items-start gap-2 rounded-xl border border-[#232736] bg-[#0e1017] p-3">
                <Phone className="mt-0.5 h-4 w-4 shrink-0 text-emerald-400" />
                <div>
                  <div className="text-[10px] text-slate-500">İletişim & Kaynak</div>
                  <div className="flex flex-wrap items-center gap-2">
                    <span>{activeGym.phone || '—'}</span>
                    {activeGym.sourceUrl && (
                      <a
                        href={activeGym.sourceUrl}
                        target="_blank"
                        rel="noreferrer"
                        className="inline-flex items-center gap-0.5 text-emerald-400 hover:underline"
                      >
                        Sayfa <ExternalLink className="h-3 w-3" />
                      </a>
                    )}
                  </div>
                </div>
              </div>
            </div>

            {activeGym.recoveryAmenities.length > 0 && (
              <div className="flex flex-wrap items-center gap-2">
                <span className="flex items-center gap-1 text-[11px] font-semibold text-sky-300">
                  <Waves className="h-3.5 w-3.5" /> Toparlanma İmkanları:
                </span>
                {activeGym.recoveryAmenities.map((am) => (
                  <span
                    key={am}
                    className="rounded-lg border border-sky-500/30 bg-sky-500/10 px-2.5 py-1 text-[11px] text-sky-200"
                  >
                    {am}
                  </span>
                ))}
              </div>
            )}
          </div>

          {/* Field Verification: Unverified Equipment */}
          {activeGym.unverifiedEquipmentIds.length > 0 && (
            <div className="rounded-3xl border border-amber-500/30 bg-amber-500/5 p-5 space-y-3">
              <div>
                <h3 className="text-sm font-bold text-amber-300">
                  Salondayım — 30 Saniyede Teyit Et ({activeGym.unverifiedEquipmentIds.length} alet)
                </h3>
                <p className="text-xs text-slate-400">
                  Fotoğraflarda net görünmeyen aletler: ilk ziyaretinde &quot;Var&quot; veya &quot;Yok&quot; diyerek profili %100 kesinleştir.
                </p>
              </div>
              <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
                {activeGym.unverifiedEquipmentIds.map((eqId) => {
                  const eq = EQUIPMENT.find((e) => e.id === eqId);
                  if (!eq) return null;
                  return (
                    <div
                      key={eqId}
                      className="flex items-center justify-between gap-2 rounded-xl border border-amber-500/25 bg-[#12141c] p-3"
                    >
                      <span className="text-xs font-semibold text-white">{eq.name.split('(')[0].trim()}</span>
                      <div className="flex items-center gap-1">
                        <button
                          type="button"
                          onClick={() => setUnverifiedAnswer(eqId, true)}
                          className="rounded-lg bg-emerald-500/20 border border-emerald-500/40 px-2.5 py-1 text-[10px] font-bold text-emerald-300 hover:bg-emerald-500/30"
                        >
                          Var ✓
                        </button>
                        <button
                          type="button"
                          onClick={() => setUnverifiedAnswer(eqId, false)}
                          className="rounded-lg bg-rose-500/15 border border-rose-500/30 px-2.5 py-1 text-[10px] font-bold text-rose-300 hover:bg-rose-500/25"
                        >
                          Yok
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          )}

          {/* Camera / Photo Machine Scanner */}
          <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <h3 className="flex items-center gap-2 text-sm font-bold text-white">
                  <Camera className="h-4 w-4 text-sky-400" />
                  Kamerayla / Fotoğrafla Alet Tanı
                </h3>
                <p className="text-[11px] text-slate-400">
                  Salondaki herhangi bir makinenin fotoğrafını çek; opsiyonel Gemini API anahtarınla otomatik tanınsın ve doğrulanmış listeye eklensin.
                </p>
              </div>
              <button
                type="button"
                onClick={() => photoRef.current?.click()}
                className="flex items-center gap-1.5 rounded-xl bg-sky-400 px-3.5 py-2 text-xs font-bold text-[#090a0f] hover:bg-sky-300"
              >
                <Camera className="h-3.5 w-3.5" /> Fotoğraf Çek / Seç
              </button>
              <input ref={photoRef} type="file" accept="image/*" capture="environment" onChange={handlePhotoSelected} className="hidden" />
            </div>

            <div className="flex flex-wrap gap-2">
              <input
                type="password"
                value={geminiKey}
                onChange={(e) => {
                  setGeminiKey(e.target.value);
                  setStoredGeminiKey(e.target.value);
                }}
                placeholder="Opsiyonel Gemini API anahtarı (sadece cihazında saklanır)"
                className="flex-1 min-w-[220px] rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-[11px] text-white"
              />
              <div className="flex items-center gap-1.5">
                <select
                  value={manualEqPick}
                  onChange={(e) => setManualEqPick(e.target.value)}
                  className="rounded-xl border border-[#232736] bg-[#0e1017] px-2.5 py-2 text-[11px] text-slate-200"
                >
                  {EQUIPMENT.map((e) => (
                    <option key={e.id} value={e.id}>{e.name.split('(')[0].trim()}</option>
                  ))}
                </select>
                <button
                  type="button"
                  onClick={() => setUnverifiedAnswer(manualEqPick, true)}
                  className="rounded-xl border border-emerald-500/40 bg-emerald-500/15 px-3 py-2 text-[11px] font-bold text-emerald-300"
                >
                  Ekle ✓
                </button>
              </div>
            </div>

            {(photoPreviewUrl || visionLoading || visionResult || visionError) && (
              <div className="grid gap-3 rounded-2xl border border-[#232736] bg-[#0e1017] p-3 sm:grid-cols-[120px_1fr]">
                {photoPreviewUrl && (
                  <img src={photoPreviewUrl} alt="Çekilen makine" className="h-24 w-full rounded-xl object-cover" />
                )}
                <div className="text-xs space-y-1.5">
                  {visionLoading && <p className="text-sky-300">Görsel analiz ediliyor...</p>}
                  {visionError && <p className="text-amber-300">{visionError}</p>}
                  {visionResult && (
                    <>
                      <div className="font-bold text-white">
                        {visionResult.detectedNameTR}{' '}
                        <span className="text-[10px] font-mono text-emerald-400">(%{Math.round(visionResult.confidence * 100)})</span>
                      </div>
                      <p className="text-[11px] text-slate-400">Marka tahmini: {visionResult.brandGuess}</p>
                      <p className="text-[11px] text-emerald-300">⚙ {visionResult.setupTipTR}</p>
                      <button
                        type="button"
                        onClick={() => setUnverifiedAnswer(visionResult.equipmentId, true)}
                        className="rounded-lg bg-emerald-400 px-3 py-1 text-[11px] font-bold text-[#090a0f]"
                      >
                        Doğrulanmış Olarak Salona Ekle ✓
                      </button>
                    </>
                  )}
                </div>
              </div>
            )}
          </div>

          {/* Full Equipment Checklist */}
          <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-bold text-white">
                Tüm Ekipman Listesi ({activeGym.availableEquipmentIds.length} / {EQUIPMENT.length} aktif)
              </h3>
              <span className="text-[11px] text-emerald-400 flex items-center gap-1">
                <CheckCircle2 className="h-3.5 w-3.5" /> Yeşil rozet: doğrulanmış
              </span>
            </div>

            <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
              {EQUIPMENT.map((eq) => {
                const on = availSet.has(eq.id);
                const verified = activeGym.verifiedEquipmentIds.includes(eq.id);
                return (
                  <button
                    key={eq.id}
                    type="button"
                    onClick={() => toggleEquipmentOnActive(eq.id, true)}
                    className={`flex items-center justify-between rounded-xl border px-3 py-2.5 text-left transition ${
                      on
                        ? 'border-emerald-500/40 bg-emerald-500/10 text-white'
                        : 'border-[#232736] bg-[#0e1017] text-slate-400 hover:text-slate-200'
                    }`}
                  >
                    <div>
                      <div className="flex items-center gap-1.5 text-xs font-semibold">
                        <span>{eq.name.split('(')[0].trim()}</span>
                        {verified && on && <Check className="h-3 w-3 text-emerald-400" />}
                      </div>
                      <div className="text-[10px] text-slate-500">{EQUIPMENT_CATEGORY_LABELS[eq.category]}</div>
                    </div>
                    <div
                      className={`flex h-5 w-9 items-center rounded-full p-0.5 transition ${
                        on ? 'bg-emerald-400 justify-end' : 'bg-[#252a3b] justify-start'
                      }`}
                    >
                      <div className="h-4 w-4 rounded-full bg-[#090a0f]" />
                    </div>
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      )}

      {/* SUBTAB 2: UNIVERSAL GYM ANALYZER */}
      {subTab === 'analyze' && (
        <div className="grid gap-4 lg:grid-cols-2">
          <form
            onSubmit={handleAnalyze}
            className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3"
          >
            <div>
              <h2 className="flex items-center gap-2 text-base font-bold text-white">
                <Search className="h-4 w-4 text-emerald-400" />
                Yeni Bir Spor Salonu Analiz Et
              </h2>
              <p className="mt-1 text-xs text-slate-400">
                Herhangi bir salonun web linkini, tanıtım yazısını veya gördüğün aletleri yapıştır; sistem ekipmanları, kapalı günleri ve havuz/sauna imkanlarını otomatik çıkarır.
              </p>
            </div>

            <div className="grid gap-2.5 sm:grid-cols-2">
              <input
                type="text"
                placeholder="Salon adı (örn. X Spor Tesisi)"
                value={gymName}
                onChange={(e) => setGymName(e.target.value)}
                className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-xs text-white focus:border-emerald-400 focus:outline-none"
              />
              <input
                type="text"
                placeholder="İlçe / Şehir"
                value={gymCity}
                onChange={(e) => setGymCity(e.target.value)}
                className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-xs text-white focus:border-emerald-400 focus:outline-none"
              />
            </div>

            <div className="grid gap-2.5 sm:grid-cols-2">
              <input
                type="text"
                placeholder="Web sitesi linki (opsiyonel)"
                value={gymUrl}
                onChange={(e) => setGymUrl(e.target.value)}
                className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-xs text-white focus:border-emerald-400 focus:outline-none"
              />
              <input
                type="text"
                placeholder="Alet markası (örn. Diesel Fitness, Technogym)"
                value={gymBrand}
                onChange={(e) => setGymBrand(e.target.value)}
                className="rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-xs text-white focus:border-emerald-400 focus:outline-none"
              />
            </div>

            <textarea
              rows={6}
              placeholder="Örn: Haftanın 6 günü 08:00-22:00 açık, Pazartesi kapalı. 6 koşu bandı, yatay bisiklet, eliptik, lat pulldown, leg extension, leg curl, chest press, pec deck, kablo istasyonu, dambıl seti, 45 derece hyperextension, mekik sehpası, sauna, hamam ve yüzme havuzu var."
              value={gymDesc}
              onChange={(e) => setGymDesc(e.target.value)}
              className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-xs text-white focus:border-emerald-400 focus:outline-none"
            />

            <div className="flex flex-wrap gap-2">
              <button
                type="submit"
                className="flex items-center gap-1.5 rounded-xl bg-emerald-400 px-4 py-2.5 text-xs font-bold text-[#090a0f] hover:bg-emerald-300"
              >
                <Sparkles className="h-4 w-4" />
                Salonu Analiz Et & Aletleri Çıkar
              </button>
              <button
                type="button"
                onClick={() => {
                  setGymName('Berlika Spor Tesisi (Örnek)');
                  setGymCity('Meram / Konya');
                  setGymUrl('https://www.meram.bel.tr/tesis/berlika-spor-tesisi-2076');
                  setGymBrand('Diesel Fitness');
                  setGymDesc('Salı-Pazar 08:00-22:30 açık, Pazartesi kapalı. Koşu bandı, yatay bisiklet, eliptik, hyperextension, mekik sehpası, chest press, pec deck, lat pulldown, cable row, kablo istasyonu, leg extension, leg curl, omuz pres, dambıl, havuz, hamam, sauna, buhar odası.');
                }}
                className="rounded-xl border border-[#2a3042] bg-[#181b26] px-3 py-2.5 text-xs font-medium text-slate-300 hover:text-white"
              >
                Berlika Örneğini Doldur
              </button>
            </div>
          </form>

          {/* Draft Analysis Output */}
          <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
            <h3 className="text-base font-bold text-white">Analiz Çıktısı & İnce Ayar</h3>
            {!draftGym ? (
              <div className="flex h-60 flex-col items-center justify-center rounded-2xl border border-dashed border-[#2a3042] text-center p-4 text-xs text-slate-500">
                <Building2 className="mb-2 h-8 w-8 text-slate-600" />
                Soldan bir salonun bilgisini girip &quot;Salonu Analiz Et&quot; butonuna bas. Tespit edilen aletler ve toparlanma imkanları burada listelenir.
              </div>
            ) : (
              <>
                <div className="rounded-2xl border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs space-y-1">
                  <div className="font-bold text-white text-sm">{draftGym.name}</div>
                  <div className="text-emerald-200">{draftGym.analysisSummary}</div>
                  <div className="flex flex-wrap gap-2 pt-1 text-[10px] text-slate-300">
                    <span>Marka: {draftGym.equipmentBrand}</span>
                    <span>· Saat: {draftGym.hours}</span>
                    {draftGym.closedDays.length > 0 && (
                      <span className="text-rose-300">· Kapalı: {draftGym.closedDays.join(', ')}</span>
                    )}
                  </div>
                </div>

                <div className="max-h-[240px] grid gap-1.5 overflow-y-auto pr-1 sm:grid-cols-2">
                  {EQUIPMENT.map((eq) => {
                    const selected = draftGym.availableEquipmentIds.includes(eq.id);
                    return (
                      <button
                        key={eq.id}
                        type="button"
                        onClick={() => toggleDraftEq(eq.id)}
                        className={`flex items-center justify-between rounded-lg border px-2.5 py-2 text-[11px] text-left ${
                          selected
                            ? 'border-emerald-500/40 bg-emerald-500/10 text-white'
                            : 'border-[#232736] bg-[#0e1017] text-slate-500'
                        }`}
                      >
                        <span className="truncate">{eq.name.split('(')[0].trim()}</span>
                        {selected && <Check className="h-3.5 w-3.5 text-emerald-400 shrink-0" />}
                      </button>
                    );
                  })}
                </div>

                <button
                  type="button"
                  onClick={() => {
                    onSaveGym(draftGym, true);
                    setDraftGym(null);
                    setSubTab('generator');
                    flash(`${draftGym.name} kaydedildi ve aktif salon yapıldı!`);
                  }}
                  className="w-full rounded-xl bg-emerald-400 py-3 text-xs font-bold text-[#090a0f] hover:bg-emerald-300"
                >
                  Salonu Kaydet, Aktif Yap ve Program Üret →
                </button>
              </>
            )}
          </div>
        </div>
      )}

      {/* SUBTAB 3: SMART PROGRAM GENERATOR */}
      {subTab === 'generator' && (
        <div className="space-y-4">
          <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <h2 className="flex items-center gap-2 text-base font-bold text-white">
                  <Wand2 className="h-4 w-4 text-emerald-400" />
                  {activeGym.name} İçin %100 Uyumlu Program Üret
                </h2>
                <p className="text-xs text-slate-400">
                  Sadece bu salonda aktif olan {activeGym.availableEquipmentIds.length} alet kullanılır; eksik makine asla programa eklenmez.
                </p>
              </div>
              {activeGym.closedDays.length > 0 && (
                <span className="rounded-full bg-rose-500/15 border border-rose-500/30 px-3 py-1 text-[11px] font-semibold text-rose-300">
                  Kapalı gün atlanacak: {activeGym.closedDays.join(', ')}
                </span>
              )}
            </div>

            <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <label className="space-y-1 text-xs">
                <span className="text-slate-400">Hedef</span>
                <select
                  value={genConfig.goal}
                  onChange={(e) => setGenConfig({ ...genConfig, goal: e.target.value as ProgramGoal })}
                  className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-white"
                >
                  <option value="hypertrophy">Kas Gelişimi (Hipertrofi)</option>
                  <option value="fat_loss">Yağ Yakımı & Sıkılaşma</option>
                  <option value="strength">Güç & Kuvvet</option>
                  <option value="conditioning">Kondisyon & Sağlık</option>
                </select>
              </label>

              <label className="space-y-1 text-xs">
                <span className="text-slate-400">Haftalık Gün</span>
                <select
                  value={genConfig.daysPerWeek}
                  onChange={(e) => setGenConfig({ ...genConfig, daysPerWeek: Number(e.target.value) as 2|3|4|5|6 })}
                  className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-white"
                >
                  {[2, 3, 4, 5, 6].map((d) => (
                    <option key={d} value={d}>{d} Gün / Hafta</option>
                  ))}
                </select>
              </label>

              <label className="space-y-1 text-xs">
                <span className="text-slate-400">Seviye</span>
                <select
                  value={genConfig.level}
                  onChange={(e) => setGenConfig({ ...genConfig, level: e.target.value as 'Başlangıç'|'Orta'|'İleri' })}
                  className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-white"
                >
                  <option value="Başlangıç">Başlangıç</option>
                  <option value="Orta">Orta</option>
                  <option value="İleri">İleri</option>
                </select>
              </label>

              <label className="space-y-1 text-xs">
                <span className="text-slate-400">Seans Süresi</span>
                <select
                  value={genConfig.durationMinutes}
                  onChange={(e) => setGenConfig({ ...genConfig, durationMinutes: Number(e.target.value) as 40|55|75 })}
                  className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2.5 text-white"
                >
                  <option value={40}>40 dk (Hızlı)</option>
                  <option value={55}>55 dk (Dengeli)</option>
                  <option value={75}>75 dk (Kapsamlı)</option>
                </select>
              </label>
            </div>

            <div className="flex flex-wrap items-center gap-4">
              <label className="space-y-1 text-xs min-w-[210px]">
                <span className="text-slate-400">Odak Bölge</span>
                <select
                  value={genConfig.focus}
                  onChange={(e) => setGenConfig({ ...genConfig, focus: e.target.value as ProgramFocus })}
                  className="w-full rounded-xl border border-[#232736] bg-[#0e1017] px-3 py-2 text-white"
                >
                  <option value="balanced">Dengeli Tüm Vücut</option>
                  <option value="upper_push">Göğüs & İtiş Odaklı</option>
                  <option value="back_shoulders">Sırt, Omuz & Postür</option>
                  <option value="legs_glutes">Bacak & Kalça</option>
                  <option value="core_posture">Core & Bel Sağlığı</option>
                </select>
              </label>

              <label className="flex items-center gap-2 text-xs text-slate-200 cursor-pointer pt-4">
                <input
                  type="checkbox"
                  checked={genConfig.includeCardio}
                  onChange={(e) => setGenConfig({ ...genConfig, includeCardio: e.target.checked })}
                  className="accent-emerald-400"
                />
                Gün sonuna kardiyo (Koşu bandı / Bisiklet) ekle
              </label>

              <label className="flex items-center gap-2 text-xs text-slate-200 cursor-pointer pt-4">
                <input
                  type="checkbox"
                  checked={genConfig.respectClosedDays}
                  onChange={(e) => setGenConfig({ ...genConfig, respectClosedDays: e.target.checked })}
                  className="accent-emerald-400"
                />
                Kapalı günleri ({activeGym.closedDays.join(', ') || 'yok'}) otomatik atla
              </label>
            </div>

            <button
              type="button"
              onClick={handleGenerate}
              className="flex items-center gap-2 rounded-xl bg-emerald-400 px-5 py-3 text-xs font-bold text-[#090a0f] hover:bg-emerald-300"
            >
              <Sparkles className="h-4 w-4" />
              Salona Özel Program Üret
            </button>
          </div>

          {previewProgram && (
            <div className="rounded-3xl border border-emerald-500/35 bg-[#12141c] p-5 space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div>
                  <h3 className="text-lg font-bold text-white">{previewProgram.name}</h3>
                  <p className="text-xs text-slate-400">{previewProgram.subtitle}</p>
                </div>
                <div className="flex flex-wrap items-center gap-2">
                  <select
                    value={calendarStartHour}
                    onChange={(e) => setCalendarStartHour(Number(e.target.value))}
                    className="rounded-xl border border-[#2a3042] bg-[#181b26] px-2.5 py-2 text-[11px] text-slate-200"
                    title="Antrenman başlangıç saati"
                  >
                    {[7, 9, 12, 16, 17, 18, 19, 20].map((h) => (
                      <option key={h} value={h}>{String(h).padStart(2, '0')}:00</option>
                    ))}
                  </select>
                  <button
                    type="button"
                    onClick={() => exportProgramToCalendar(previewProgram)}
                    className="flex items-center gap-1.5 rounded-xl border border-sky-500/40 bg-sky-500/15 px-3.5 py-2.5 text-xs font-bold text-sky-200 hover:bg-sky-500/25"
                  >
                    <Calendar className="h-3.5 w-3.5" />
                    Apple Takvim (.ics)
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      const shareUrl = encodeProgramToShareUrl(previewProgram);
                      navigator.clipboard?.writeText(shareUrl).catch(() => {});
                      flash('Paylaşım linki panoya kopyalandı! Arkadaşına veya iPhone\'una gönder.');
                    }}
                    className="flex items-center gap-1.5 rounded-xl border border-violet-500/40 bg-violet-500/15 px-3.5 py-2.5 text-xs font-bold text-violet-200 hover:bg-violet-500/25"
                  >
                    <Link2 className="h-3.5 w-3.5" />
                    Paylaşım Linki
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      onSaveProgram(previewProgram, true);
                      flash('Program kaydedildi ve Bugün ekranında aktif edildi!');
                    }}
                    className="rounded-xl bg-emerald-400 px-5 py-2.5 text-xs font-bold text-[#090a0f] hover:bg-emerald-300"
                  >
                    Kaydet ve Bugüne Uygula ✓
                  </button>
                </div>
              </div>

              <div className="grid gap-3 md:grid-cols-2">
                {previewProgram.days.map((day) => (
                  <div key={day.id} className="rounded-2xl border border-[#232736] bg-[#0e1017] p-4 space-y-2">
                    <div className="flex items-center justify-between">
                      <span className="text-sm font-bold text-white">{day.name}</span>
                      <span className="text-[11px] text-slate-400">~{day.estimatedMinutes} dk</span>
                    </div>
                    <p className="text-[11px] text-emerald-400">{day.focus}</p>
                    <ul className="space-y-1.5 pt-1">
                      {day.exercises.map((pe, idx) => {
                        const ex = EXERCISE_MAP[pe.exerciseId];
                        return (
                          <li key={`${pe.exerciseId}-${idx}`} className="flex items-center justify-between gap-2 text-xs text-slate-200">
                            <span className="truncate">• {ex ? ex.name.split('(')[0].trim() : pe.exerciseId}</span>
                            <div className="flex items-center gap-1 shrink-0">
                              <span className="font-mono text-[10px] text-slate-400 mr-1">
                                {pe.targetSets}×{pe.targetReps}
                              </span>
                              <button type="button" onClick={() => moveExerciseInPreview(day.id, idx, -1)} className="rounded bg-[#1a1f2e] p-0.5 text-slate-400 hover:text-white"><ArrowUp className="h-3 w-3" /></button>
                              <button type="button" onClick={() => moveExerciseInPreview(day.id, idx, 1)} className="rounded bg-[#1a1f2e] p-0.5 text-slate-400 hover:text-white"><ArrowDown className="h-3 w-3" /></button>
                              <button type="button" onClick={() => removeExerciseInPreview(day.id, idx)} className="rounded bg-[#1a1f2e] p-0.5 text-slate-500 hover:text-rose-400"><Trash2 className="h-3 w-3" /></button>
                            </div>
                          </li>
                        );
                      })}
                    </ul>
                    {day.recoveryTip && (
                      <div className="mt-2 rounded-lg bg-sky-500/10 border border-sky-500/20 px-2.5 py-1.5 text-[10px] text-sky-200">
                        {day.recoveryTip}
                      </div>
                    )}
                  </div>
                ))}
              </div>
            </div>
          )}

          {/* Saved Custom Programs */}
          {state.customPrograms.length > 0 && (
            <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 space-y-3">
              <h3 className="text-sm font-bold text-white">Kayıtlı Özel Programların ({state.customPrograms.length})</h3>
              <div className="grid gap-2.5 sm:grid-cols-2">
                {state.customPrograms.map((prog) => (
                  <div key={prog.id} className="flex items-center justify-between gap-2 rounded-2xl border border-[#232736] bg-[#0e1017] p-3">
                    <div className="min-w-0">
                      <div className="truncate text-xs font-bold text-white">{prog.name}</div>
                      <div className="truncate text-[10px] text-slate-400">{prog.daysPerWeek} gün · {prog.equipmentHint}</div>
                    </div>
                    <div className="flex items-center gap-1 shrink-0">
                      <button
                        type="button"
                        onClick={() => {
                          const shareUrl = encodeProgramToShareUrl(prog);
                          navigator.clipboard?.writeText(shareUrl).catch(() => {});
                          flash(`${prog.name} paylaşım linki kopyalandı!`);
                        }}
                        title="Paylaşım linki kopyala"
                        className="rounded-lg border border-violet-500/30 bg-violet-500/10 px-2 py-1 text-[10px] font-semibold text-violet-200"
                      >
                        Link
                      </button>
                      <button
                        type="button"
                        onClick={() => exportProgramToCalendar(prog)}
                        className="rounded-lg border border-sky-500/30 bg-sky-500/10 px-2 py-1 text-[10px] font-semibold text-sky-300"
                      >
                        .ics
                      </button>
                      <button
                        type="button"
                        onClick={() => {
                          onSaveProgram(prog, true);
                          flash(`${prog.name} aktif edildi.`);
                        }}
                        className="rounded-lg bg-emerald-500/20 px-2 py-1 text-[10px] font-semibold text-emerald-300"
                      >
                        Kullan
                      </button>
                      <button
                        type="button"
                        onClick={() => onDeleteProgram(prog.id)}
                        className="rounded-lg p-1 text-slate-500 hover:text-rose-400"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      )}

      {/* Cihaz & Uygulama Seçenekleri (Web · iOS · Watch) */}
      <div className="rounded-3xl border border-white/[0.08] bg-[#121215] p-5 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <Smartphone className="h-5 w-5 text-[#A6FF00]" />
            <div>
              <h3 className="text-sm font-bold text-white">Cihaz & Uygulama Seçenekleri (Web · iOS · Watch)</h3>
              <p className="text-[11px] text-zinc-400">
                DemirFit tüm telefonlarda tarayıcı/PWA olarak çalışır; iPhone + Apple Watch kullanıcıları isterse native sürümü kurabilir.
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => {
              const cmd = 'bash /Users/muhsin/.gemini/antigravity/scratch/demirfit/scripts/deploy_to_iphone.sh';
              navigator.clipboard?.writeText(cmd).catch(() => {});
              flash('iOS kurulum komutu panoya kopyalandı.');
            }}
            className="flex items-center gap-1.5 rounded-xl bg-[#A6FF00]/15 border border-[#A6FF00]/35 px-3 py-2 text-[11px] font-bold text-[#A6FF00] hover:bg-[#A6FF00]/25"
          >
            <Copy className="h-3.5 w-3.5" /> iOS Komutu
          </button>
        </div>
        <div className="grid gap-2 text-[11px] sm:grid-cols-2 lg:grid-cols-4">
          {[
            'Web PWA: iPhone & Android',
            'Sadece Telefon Modu (Saat Gerekmez)',
            'Apple Watch / Diğer Saat Desteği',
            'Paylaşılabilir Salon Linkleri',
          ].map((item) => (
            <div key={item} className="flex items-center gap-1.5 rounded-xl border border-white/[0.08] bg-[#09090b] px-3 py-2 text-zinc-300">
              <ShieldCheck className="h-3.5 w-3.5 shrink-0 text-[#A6FF00]" />
              <span>{item}</span>
            </div>
          ))}
        </div>
      </div>

      {/* Native Apple Watch Info + Backup */}
      <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5 flex flex-col gap-4 md:flex-row md:items-center md:justify-between">
        <div className="flex items-start gap-3">
          <Watch className="mt-0.5 h-5 w-5 shrink-0 text-emerald-400" />
          <div className="text-xs text-slate-400">
            <strong className="text-white">Native Apple Watch & Yedekleme:</strong> Verilerin cihazında çevrimdışı saklanır. İstediğin an JSON yedeği alabilir, <code className="rounded bg-[#1a1f2e] px-1 text-emerald-300">apple/</code> klasöründeki SwiftUI projesiyle gerçek Apple Watch&apos;a yükleyebilirsin.
          </div>
        </div>
        <div className="flex flex-wrap gap-2 shrink-0">
          <button type="button" onClick={handleExport} className="flex items-center gap-1 rounded-xl border border-[#2a3042] bg-[#181b26] px-3 py-2 text-xs font-semibold text-slate-200">
            <Download className="h-3.5 w-3.5 text-emerald-400" /> Dışa Aktar
          </button>
          <button type="button" onClick={() => fileRef.current?.click()} className="flex items-center gap-1 rounded-xl border border-[#2a3042] bg-[#181b26] px-3 py-2 text-xs font-semibold text-slate-200">
            <Upload className="h-3.5 w-3.5 text-sky-400" /> İçe Aktar
          </button>
          <input ref={fileRef} type="file" accept="application/json" onChange={handleImport} className="hidden" />
          <button type="button" onClick={() => { onLoadDemoData(); flash('Demo verileri yüklendi.'); }} className="flex items-center gap-1 rounded-xl border border-[#2a3042] bg-[#181b26] px-3 py-2 text-xs font-semibold text-slate-200">
            <RotateCcw className="h-3.5 w-3.5 text-amber-400" /> Demo
          </button>
          <button type="button" onClick={() => { onClearData(); flash('Veriler sıfırlandı.'); }} className="flex items-center gap-1 rounded-xl border border-rose-500/30 bg-rose-500/10 px-3 py-2 text-xs font-semibold text-rose-300">
            <Trash2 className="h-3.5 w-3.5" /> Sıfırla
          </button>
        </div>
      </div>
    </div>
  );
};
