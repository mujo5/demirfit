import React, { useEffect, useMemo, useRef, useState } from 'react';
import QRCode from 'qrcode';
import {
  Camera,
  CheckCircle2,
  Copy,
  Download,
  Dumbbell,
  Link2,
  Play,
  QrCode,
  TrendingUp,
  X,
} from 'lucide-react';
import { EQUIPMENT, EQUIPMENT_MAP, EXERCISES } from '@/data/catalog';
import {
  encodeGymToShareUrl,
  encodeMachineShareUrl,
  parseScannedQR,
  type GymCheckInBrief,
} from '@/engines/gymSetup';
import type { AppState, EquipmentItem, GymFacility } from '@/types/models';

interface GymQRModalProps {
  open: boolean;
  initialMode?: 'scan' | 'poster';
  state: AppState;
  onClose: () => void;
  onGymCheckIn: (gym: GymFacility, isNewlyImported: boolean, source: 'qr' | 'turnstile_qr' | 'manual') => GymCheckInBrief;
  onBindTurnstileQr: (fingerprint: string, gymId: string) => GymCheckInBrief | null;
  onOpenMachineExercise: (exerciseId: string) => void;
  onStartRecommendedDay: (dayId: string) => void;
  onOpenAnalytics: () => void;
  onOpenWizard: () => void;
}

export const GymQRModal: React.FC<GymQRModalProps> = ({
  open,
  initialMode = 'scan',
  state,
  onClose,
  onGymCheckIn,
  onBindTurnstileQr,
  onOpenMachineExercise,
  onStartRecommendedDay,
  onOpenAnalytics,
  onOpenWizard,
}) => {
  const [mode, setMode] = useState<'scan' | 'poster'>(initialMode);
  const [posterTab, setPosterTab] = useState<'gym' | 'machine'>('gym');
  const activeGym = useMemo(
    () => state.savedGyms.find((g) => g.id === state.activeGymId) ?? state.savedGyms[0],
    [state.savedGyms, state.activeGymId],
  );
  const [selectedEqId, setSelectedEqId] = useState<string>(activeGym.availableEquipmentIds[0] ?? EQUIPMENT[0].id);
  const [qrDataUrl, setQrDataUrl] = useState<string>('');
  const [manualInput, setManualInput] = useState('');
  const [brief, setBrief] = useState<GymCheckInBrief | null>(null);
  const [scannedEquipment, setScannedEquipment] = useState<EquipmentItem | null>(null);
  const [pendingTurnstile, setPendingTurnstile] = useState<{ fingerprint: string; rawLabel: string } | null>(null);
  const [bindGymId, setBindGymId] = useState<string>(activeGym.id);
  const [cameraError, setCameraError] = useState<string | null>(null);
  const [cameraActive, setCameraActive] = useState(false);
  const [copied, setCopied] = useState(false);

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const scanTimerRef = useRef<number | null>(null);

  useEffect(() => {
    if (!open) return;
    setMode(initialMode);
    setBrief(null);
    setScannedEquipment(null);
    setPendingTurnstile(null);
    setBindGymId(activeGym.id);
    if (!activeGym.availableEquipmentIds.includes(selectedEqId)) {
      setSelectedEqId(activeGym.availableEquipmentIds[0] ?? EQUIPMENT[0].id);
    }
  }, [open, initialMode, activeGym.id]);

  const stopCamera = () => {
    if (scanTimerRef.current !== null) {
      window.clearInterval(scanTimerRef.current);
      scanTimerRef.current = null;
    }
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
    setCameraActive(false);
  };

  useEffect(() => () => stopCamera(), []);
  useEffect(() => {
    if (!open || mode !== 'scan' || brief || scannedEquipment || pendingTurnstile) stopCamera();
  }, [open, mode, brief, scannedEquipment, pendingTurnstile]);

  const posterUrl = useMemo(() => {
    if (posterTab === 'gym') return encodeGymToShareUrl(activeGym);
    return encodeMachineShareUrl(selectedEqId, activeGym.id);
  }, [posterTab, activeGym, selectedEqId]);

  useEffect(() => {
    if (!open || mode !== 'poster') return;
    let cancelled = false;
    QRCode.toDataURL(posterUrl, {
      width: 512,
      margin: 2,
      errorCorrectionLevel: 'M',
      color: { dark: '#000000', light: '#ffffff' },
    })
      .then((url) => {
        if (!cancelled) setQrDataUrl(url);
      })
      .catch(() => {
        if (!cancelled) setQrDataUrl('');
      });
    return () => {
      cancelled = true;
    };
  }, [open, mode, posterUrl]);

  const handleRawQR = (raw: string) => {
    const parsed = parseScannedQR(raw);
    if (!parsed) return;
    stopCamera();
    if (parsed.kind === 'gymShare') {
      setBrief(onGymCheckIn(parsed.gym, true, 'qr'));
      return;
    }
    if (parsed.kind === 'machine') {
      setScannedEquipment(EQUIPMENT_MAP[parsed.equipmentId] ?? null);
      return;
    }
    const boundGymId = state.gymQrBindings?.[parsed.fingerprint];
    if (boundGymId) {
      const gym = state.savedGyms.find((g) => g.id === boundGymId);
      if (gym) {
        setBrief(onGymCheckIn(gym, false, 'turnstile_qr'));
        return;
      }
    }
    setPendingTurnstile({ fingerprint: parsed.fingerprint, rawLabel: parsed.rawLabel });
  };

  const startCamera = async () => {
    setCameraError(null);
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment' },
      });
      streamRef.current = stream;
      if (videoRef.current) {
        videoRef.current.srcObject = stream;
        await videoRef.current.play();
      }
      setCameraActive(true);

      const BarcodeDetectorCtor = (window as unknown as {
        BarcodeDetector?: new (opts?: { formats: string[] }) => {
          detect: (src: HTMLVideoElement) => Promise<Array<{ rawValue?: string }>>;
        };
      }).BarcodeDetector;

      if (BarcodeDetectorCtor) {
        const detector = new BarcodeDetectorCtor({ formats: ['qr_code'] });
        scanTimerRef.current = window.setInterval(async () => {
          if (!videoRef.current || videoRef.current.readyState < 2) return;
          try {
            const hits = await detector.detect(videoRef.current);
            const value = hits[0]?.rawValue;
            if (value) handleRawQR(value);
          } catch {
            // ignore transient frame error
          }
        }, 450);
      } else {
        setCameraError('Tarayıcın otomatik QR taramayı desteklemiyor; telefon kameranla okutup linki aşağıya yapıştırabilir veya hızlı giriş yapabilirsin.');
      }
    } catch {
      setCameraError('Kamera erişimi açılamadı. Aşağıdaki alana QR bağlantısını yapıştır veya hızlı giriş yap.');
    }
  };

  const copyPosterLink = async () => {
    try {
      await navigator.clipboard.writeText(posterUrl);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2000);
    } catch {
      // ignore
    }
  };

  if (!open) return null;

  const machineExercises = scannedEquipment
    ? EXERCISES.filter((e) => e.equipmentId === scannedEquipment.id).slice(0, 5)
    : [];

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4 backdrop-blur-sm">
      <div className="max-h-[90vh] w-full max-w-lg overflow-y-auto rounded-3xl border border-white/10 bg-[#121215] p-5 text-white shadow-2xl">
        <div className="mb-4 flex items-center justify-between">
          <div className="flex items-center gap-2">
            <QrCode className="h-5 w-5 text-[#A6FF00]" />
            <h2 className="text-lg font-bold">Salon QR Giriş & Kartı</h2>
          </div>
          <button
            onClick={() => {
              stopCamera();
              onClose();
            }}
            className="rounded-full bg-white/10 p-2 text-zinc-300 hover:bg-white/20"
            aria-label="Kapat"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {!brief && !scannedEquipment && !pendingTurnstile && (
          <div className="mb-4 grid grid-cols-2 gap-1 rounded-xl bg-black/60 p-1">
            <button
              onClick={() => setMode('scan')}
              className={`rounded-lg py-2 text-xs font-bold transition ${
                mode === 'scan' ? 'bg-[#A6FF00] text-black' : 'text-zinc-400 hover:text-white'
              }`}
            >
              QR Okut · Giriş Yap
            </button>
            <button
              onClick={() => {
                stopCamera();
                setMode('poster');
              }}
              className={`rounded-lg py-2 text-xs font-bold transition ${
                mode === 'poster' ? 'bg-[#A6FF00] text-black' : 'text-zinc-400 hover:text-white'
              }`}
            >
              Salon & Makine QR
            </button>
          </div>
        )}

        {brief ? (
          <div className="space-y-3">
            <div className="rounded-2xl border border-[#A6FF00]/30 bg-[#18181c] p-4">
              <div className="flex items-center gap-3">
                <div className="flex h-12 w-12 items-center justify-center rounded-full bg-[#A6FF00]/15 text-[#A6FF00]">
                  <CheckCircle2 className="h-7 w-7" />
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#A6FF00]">Hoş Geldin</span>
                    {brief.isNewlyImported && (
                      <span className="rounded-full bg-[#A6FF00]/20 px-2 py-0.5 text-[10px] font-bold text-[#A6FF00]">
                        Yeni Salon Eklendi
                      </span>
                    )}
                  </div>
                  <div className="text-lg font-bold">{brief.gym.name}</div>
                  <div className="text-xs text-zinc-400">
                    {brief.gym.availableEquipmentIds.length} alet · {brief.gym.hours}
                  </div>
                </div>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <div className="rounded-xl border border-white/10 bg-black/40 p-3">
                <div className="text-[11px] text-zinc-400">Bu Salonda</div>
                <div className="font-mono text-xl font-bold">{brief.totalVisitsAtGym}. Giriş</div>
              </div>
              <div className="rounded-xl border border-white/10 bg-black/40 p-3">
                <div className="text-[11px] text-zinc-400">Bu Ay</div>
                <div className="font-mono text-xl font-bold">{brief.monthlyVisits} Ziyaret</div>
              </div>
              <div className="rounded-xl border border-white/10 bg-black/40 p-3">
                <div className="text-[11px] text-zinc-400">Aktif Seri</div>
                <div className="font-mono text-xl font-bold">{brief.weeklyStreak} Hafta</div>
              </div>
              <div className="rounded-xl border border-white/10 bg-black/40 p-3">
                <div className="text-[11px] text-zinc-400">Son 30 Gün</div>
                <div className="font-mono text-xl font-bold">{brief.recentPrCount30d} PR</div>
              </div>
            </div>

            <div className="flex items-center justify-between rounded-2xl border border-white/10 bg-black/40 p-4">
              <div>
                <div className="text-[10px] font-bold uppercase text-zinc-400">Hazırlık Skoru</div>
                <div className="font-mono text-2xl font-bold text-[#A6FF00]">{brief.readinessScore}/100</div>
              </div>
              <div className="text-right">
                <div className="text-[10px] font-bold uppercase text-zinc-400">Son Antrenman</div>
                {brief.lastSessionName ? (
                  <>
                    <div className="text-sm font-bold">{brief.lastSessionName}</div>
                    <div className="font-mono text-xs text-[#A6FF00]">{Math.round(brief.lastSessionTonnageKg)} kg tonaj</div>
                  </>
                ) : (
                  <div className="text-xs text-zinc-400">İlk antrenmana hazır</div>
                )}
              </div>
            </div>

            <button
              onClick={() => {
                onStartRecommendedDay(brief.recommendedDayId);
                onClose();
              }}
              className="flex w-full items-center justify-center gap-2 rounded-2xl bg-[#A6FF00] py-3.5 text-sm font-bold text-black"
            >
              <Play className="h-4 w-4 fill-black" /> Antrenmanı Başlat · {brief.recommendedDayName}
            </button>
            <button
              onClick={() => {
                onOpenAnalytics();
                onClose();
              }}
              className="flex w-full items-center justify-center gap-2 rounded-2xl border border-white/10 bg-white/5 py-3 text-sm font-semibold text-white"
            >
              <TrendingUp className="h-4 w-4" /> Gelişim & Analizi Gör
            </button>
          </div>
        ) : pendingTurnstile ? (
          <div className="space-y-3">
            <div className="rounded-2xl border border-[#A6FF00]/30 bg-black/40 p-4">
              <div className="text-sm font-bold text-[#A6FF00]">Turnike / Üyelik QR&apos;ı Algılandı</div>
              <div className="mt-1 truncate font-mono text-xs text-zinc-400">{pendingTurnstile.rawLabel}</div>
              <p className="mt-2 text-xs text-zinc-300">
                Bu QR&apos;ı bir kez spor salonuna bağla; bundan sonraki her girişte otomatik tanınır ve gelişim özetin açılır.
              </p>
              <select
                value={bindGymId}
                onChange={(e) => setBindGymId(e.target.value)}
                className="mt-3 w-full rounded-xl border border-white/15 bg-[#1a1a1f] px-3 py-2.5 text-sm text-white"
              >
                {state.savedGyms.map((g) => (
                  <option key={g.id} value={g.id}>
                    {g.name} ({g.availableEquipmentIds.length} alet)
                  </option>
                ))}
              </select>
            </div>
            <button
              onClick={() => {
                const res = onBindTurnstileQr(pendingTurnstile.fingerprint, bindGymId);
                if (res) {
                  setBrief(res);
                  setPendingTurnstile(null);
                }
              }}
              className="w-full rounded-2xl bg-[#A6FF00] py-3 text-sm font-bold text-black"
            >
              Bu Salona Bağla ve Giriş Yap
            </button>
            <button
              onClick={() => {
                onClose();
                onOpenWizard();
              }}
              className="w-full rounded-2xl border border-white/10 py-2.5 text-xs font-semibold text-[#A6FF00]"
            >
              + Yeni Salon Kurulum Sihirbazı Aç
            </button>
          </div>
        ) : scannedEquipment ? (
          <div className="space-y-3">
            <div className="rounded-2xl border border-[#A6FF00]/30 bg-black/40 p-4">
              <div className="text-[11px] font-bold uppercase text-[#A6FF00]">Makine QR</div>
              <div className="mt-0.5 flex items-center gap-2 text-lg font-bold">
                <Dumbbell className="h-5 w-5 text-[#A6FF00]" />
                {scannedEquipment.name}
              </div>
              <p className="mt-1 text-xs text-zinc-400">{scannedEquipment.setupSummary}</p>
            </div>
            <div className="space-y-2">
              {machineExercises.map((ex) => (
                <button
                  key={ex.id}
                  onClick={() => {
                    onOpenMachineExercise(ex.id);
                    onClose();
                  }}
                  className="flex w-full items-center justify-between rounded-xl border border-white/10 bg-black/30 px-3 py-2.5 text-left hover:border-[#A6FF00]/40"
                >
                  <div>
                    <div className="text-sm font-semibold">{ex.name}</div>
                    <div className="text-[11px] text-zinc-400">{ex.defaultSets} set · {ex.defaultRepRange}</div>
                  </div>
                  <span className="rounded-full bg-[#A6FF00] px-2.5 py-1 text-[11px] font-bold text-black">Aç</span>
                </button>
              ))}
            </div>
            <button
              onClick={() => setScannedEquipment(null)}
              className="w-full py-2 text-xs text-zinc-400 hover:text-white"
            >
              Farklı QR Okut
            </button>
          </div>
        ) : mode === 'scan' ? (
          <div className="space-y-3">
            <div className="relative overflow-hidden rounded-2xl border border-white/10 bg-black">
              <video ref={videoRef} playsInline muted className={`h-56 w-full object-cover ${cameraActive ? '' : 'hidden'}`} />
              {!cameraActive && (
                <div className="flex h-48 flex-col items-center justify-center gap-3 p-4 text-center">
                  <Camera className="h-9 w-9 text-zinc-500" />
                  <p className="text-xs text-zinc-400">
                    Salon giriş QR&apos;ını, turnike kodunu veya makine etiketini okut.
                  </p>
                  <button
                    onClick={startCamera}
                    className="rounded-xl bg-white/10 px-4 py-2 text-xs font-bold text-white hover:bg-white/20"
                  >
                    Kamerayı Aç
                  </button>
                </div>
              )}
              {cameraActive && (
                <div className="pointer-events-none absolute inset-0 flex items-center justify-center">
                  <div className="h-40 w-40 rounded-2xl border-2 border-[#A6FF00]" />
                </div>
              )}
            </div>
            {cameraError && <p className="text-xs text-amber-400">{cameraError}</p>}

            <button
              onClick={() => setBrief(onGymCheckIn(activeGym, false, 'manual'))}
              className="flex w-full items-center justify-center gap-2 rounded-2xl bg-[#A6FF00] py-3 text-sm font-bold text-black"
            >
              <CheckCircle2 className="h-4 w-4" /> Hızlı Giriş Yap · {activeGym.name}
            </button>

            <div className="flex gap-2">
              <input
                value={manualInput}
                onChange={(e) => setManualInput(e.target.value)}
                placeholder="QR kodu veya link yapıştır..."
                className="flex-1 rounded-xl border border-white/10 bg-black/50 px-3 py-2.5 text-xs text-white placeholder-zinc-500"
              />
              <button
                onClick={() => handleRawQR(manualInput)}
                className="rounded-xl bg-white/10 px-4 py-2.5 text-xs font-bold text-[#A6FF00] hover:bg-white/20"
              >
                Oku
              </button>
            </div>
          </div>
        ) : (
          <div className="space-y-3">
            <div className="grid grid-cols-2 gap-1 rounded-xl bg-black/40 p-1">
              <button
                onClick={() => setPosterTab('gym')}
                className={`rounded-lg py-1.5 text-xs font-semibold ${posterTab === 'gym' ? 'bg-white/15 text-white' : 'text-zinc-400'}`}
              >
                Salon Giriş QR
              </button>
              <button
                onClick={() => setPosterTab('machine')}
                className={`rounded-lg py-1.5 text-xs font-semibold ${posterTab === 'machine' ? 'bg-white/15 text-white' : 'text-zinc-400'}`}
              >
                Makine Etiketi
              </button>
            </div>

            {posterTab === 'machine' && (
              <select
                value={selectedEqId}
                onChange={(e) => setSelectedEqId(e.target.value)}
                className="w-full rounded-xl border border-white/10 bg-black/50 px-3 py-2 text-xs text-white"
              >
                {activeGym.availableEquipmentIds.map((id) => (
                  <option key={id} value={id}>
                    {EQUIPMENT_MAP[id]?.name ?? id}
                  </option>
                ))}
              </select>
            )}

            <div className="flex flex-col items-center rounded-2xl bg-white p-5 text-center text-black">
              <span className="rounded-full bg-[#A6FF00] px-3 py-1 text-[10px] font-bold">
                {posterTab === 'gym' ? 'SALON GİRİŞ QR' : 'MAKİNE QR ETİKETİ'}
              </span>
              <h3 className="mt-2 text-lg font-bold">
                {posterTab === 'gym' ? activeGym.name : (EQUIPMENT_MAP[selectedEqId]?.name ?? selectedEqId)}
              </h3>
              {qrDataUrl ? (
                <img src={qrDataUrl} alt="DemirFit QR" className="my-3 h-52 w-52 rounded-lg" />
              ) : (
                <div className="my-3 h-52 w-52 animate-pulse rounded-lg bg-zinc-200" />
              )}
              <p className="text-[11px] text-zinc-600">
                {posterTab === 'gym'
                  ? `${activeGym.availableEquipmentIds.length} alet · ${activeGym.hours} · Okut → giriş yap & gelişimini gör`
                  : `${activeGym.name} · Okut → 3D form & hızlı set`}
              </p>
            </div>

            <div className="grid grid-cols-2 gap-2">
              {qrDataUrl && (
                <a
                  href={qrDataUrl}
                  download={`demirfit-${posterTab === 'gym' ? activeGym.id : selectedEqId}-qr.png`}
                  className="flex items-center justify-center gap-1.5 rounded-xl bg-[#A6FF00] py-2.5 text-xs font-bold text-black"
                >
                  <Download className="h-3.5 w-3.5" /> PNG İndir
                </a>
              )}
              <button
                onClick={copyPosterLink}
                className="flex items-center justify-center gap-1.5 rounded-xl border border-white/10 bg-white/5 py-2.5 text-xs font-semibold text-white"
              >
                {copied ? <CheckCircle2 className="h-3.5 w-3.5 text-[#A6FF00]" /> : <Link2 className="h-3.5 w-3.5" />}
                {copied ? 'Kopyalandı' : 'Linki Kopyala'}
              </button>
            </div>
            <button
              onClick={copyPosterLink}
              className="hidden"
              aria-hidden="true"
            >
              <Copy className="h-3 w-3" />
            </button>
          </div>
        )}
      </div>
    </div>
  );
};
