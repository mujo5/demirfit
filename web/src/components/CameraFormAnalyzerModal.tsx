import React, { useEffect, useRef, useState } from 'react';
import { Camera, RefreshCw, RotateCcw, X } from 'lucide-react';
import { speakTurkish } from '@/engines/coach';
import {
  FORM_MODE_OPTIONS,
  LiveFormRepCounter,
  type FormAnalysisMode,
  type FormFrameMetrics,
  type PosePoint2D,
} from '@/engines/formPoseAnalyzer';

interface CameraFormAnalyzerModalProps {
  open: boolean;
  initialMode?: FormAnalysisMode;
  exerciseName?: string;
  onClose: () => void;
}

const SKELETON_EDGES: Array<[number, number]> = [
  [11, 12], [11, 13], [13, 15], [12, 14], [14, 16],
  [11, 23], [12, 24], [23, 24],
  [23, 25], [25, 27], [24, 26], [26, 28],
];

export const CameraFormAnalyzerModal: React.FC<CameraFormAnalyzerModalProps> = ({
  open,
  initialMode = 'squat',
  exerciseName = 'Canlı Form Analizi',
  onClose,
}) => {
  const [mode, setMode] = useState<FormAnalysisMode>(initialMode);
  const [facing, setFacing] = useState<'environment' | 'user'>('environment');
  const [status, setStatus] = useState('MediaPipe yükleniyor…');
  const [metrics, setMetrics] = useState<FormFrameMetrics>({
    primaryAngleDeg: 180,
    repCount: 0,
    phaseLabelTR: 'HAZIR',
    formCueTR: 'Vücudun tamamen kadrajda olsun.',
    isGoodDepth: false,
    wristTrack: [],
  });

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const counterRef = useRef(new LiveFormRepCounter());
  const modeRef = useRef<FormAnalysisMode>(mode);
  const lastRepRef = useRef(0);
  const rafRef = useRef<number | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

  useEffect(() => {
    modeRef.current = mode;
    counterRef.current.reset();
    lastRepRef.current = 0;
  }, [mode]);

  useEffect(() => {
    if (!open) return;
    setMode(initialMode);
    let cancelled = false;
    let landmarker: { detectForVideo: (v: HTMLVideoElement, ts: number) => { landmarks?: Array<Array<{ x: number; y: number; visibility?: number }>> }; close?: () => void } | null = null;

    const cleanup = () => {
      if (rafRef.current !== null) {
        cancelAnimationFrame(rafRef.current);
        rafRef.current = null;
      }
      if (streamRef.current) {
        streamRef.current.getTracks().forEach((t) => t.stop());
        streamRef.current = null;
      }
      try {
        landmarker?.close?.();
      } catch {
        // ignore
      }
    };

    const start = async () => {
      try {
        setStatus('Kamera açılıyor…');
        const stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: facing, width: { ideal: 640 }, height: { ideal: 480 } },
        });
        if (cancelled) {
          stream.getTracks().forEach((t) => t.stop());
          return;
        }
        streamRef.current = stream;
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          await videoRef.current.play();
        }

        setStatus('MediaPipe Pose Landmarker başlatılıyor…');
        const vision = await import('@mediapipe/tasks-vision');
        const resolver = await vision.FilesetResolver.forVisionTasks(
          'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.22/wasm',
        );
        landmarker = await vision.PoseLandmarker.createFromOptions(resolver, {
          baseOptions: {
            modelAssetPath:
              'https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task',
          },
          runningMode: 'VIDEO',
          numPoses: 1,
        });
        if (cancelled) {
          cleanup();
          return;
        }
        setStatus('Canlı analiz aktif (MediaPipe)');

        let lastTime = -1;
        const loop = () => {
          if (cancelled || !videoRef.current || !canvasRef.current || !landmarker) return;
          const v = videoRef.current;
          const c = canvasRef.current;
          if (v.readyState >= 2 && v.currentTime !== lastTime) {
            lastTime = v.currentTime;
            if (c.width !== v.videoWidth || c.height !== v.videoHeight) {
              c.width = v.videoWidth;
              c.height = v.videoHeight;
            }
            const ctx = c.getContext('2d');
            if (ctx) {
              ctx.clearRect(0, 0, c.width, c.height);
              const res = landmarker.detectForVideo(v, performance.now());
              const lm = res.landmarks?.[0];
              if (lm) {
                const pt = (i: number): PosePoint2D | null => {
                  const p = lm[i];
                  return p ? { x: p.x, y: p.y, confidence: p.visibility ?? 1 } : null;
                };
                const m = counterRef.current.process({
                  mode: modeRef.current,
                  shoulder: pt(12),
                  elbow: pt(14),
                  wrist: pt(16),
                  hip: pt(24),
                  knee: pt(26),
                  ankle: pt(28),
                });
                setMetrics(m);
                if (m.repCount > lastRepRef.current) {
                  lastRepRef.current = m.repCount;
                  speakTurkish(String(m.repCount));
                }

                // Draw Volt skeleton
                ctx.strokeStyle = '#A6FF00';
                ctx.lineWidth = 3;
                for (const [a, b] of SKELETON_EDGES) {
                  const pa = lm[a];
                  const pb = lm[b];
                  if (!pa || !pb) continue;
                  ctx.beginPath();
                  ctx.moveTo(pa.x * c.width, pa.y * c.height);
                  ctx.lineTo(pb.x * c.width, pb.y * c.height);
                  ctx.stroke();
                }

                // Draw wrist bar-path trail
                if (m.wristTrack.length > 1) {
                  ctx.strokeStyle = 'rgba(0, 240, 255, 0.85)';
                  ctx.lineWidth = 2.5;
                  ctx.beginPath();
                  ctx.moveTo(m.wristTrack[0].x * c.width, m.wristTrack[0].y * c.height);
                  for (let i = 1; i < m.wristTrack.length; i++) {
                    ctx.lineTo(m.wristTrack[i].x * c.width, m.wristTrack[i].y * c.height);
                  }
                  ctx.stroke();
                }
              }
            }
          }
          rafRef.current = requestAnimationFrame(loop);
        };
        rafRef.current = requestAnimationFrame(loop);
      } catch {
        setStatus('Kamera veya MediaPipe modeli yüklenemedi (internet bağlantısını ve kamera iznini kontrol et).');
      }
    };

    void start();
    return () => {
      cancelled = true;
      cleanup();
    };
  }, [open, facing]);

  if (!open) return null;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/90 p-3 backdrop-blur-sm">
      <div className="w-full max-w-xl rounded-3xl border border-white/10 bg-[#121215] p-4 text-white space-y-3">
        <div className="flex items-center justify-between">
          <div>
            <div className="flex items-center gap-1.5 text-[11px] font-bold text-[#A6FF00]">
              <Camera className="h-3.5 w-3.5" /> MediaPipe Canlı Form
            </div>
            <div className="text-sm font-bold">{exerciseName}</div>
          </div>
          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => setFacing((f) => (f === 'environment' ? 'user' : 'environment'))}
              className="rounded-full bg-white/10 p-2 text-zinc-200"
              aria-label="Kamerayı Çevir"
            >
              <RefreshCw className="h-4 w-4" />
            </button>
            <button
              type="button"
              onClick={() => {
                counterRef.current.reset();
                lastRepRef.current = 0;
              }}
              className="rounded-full bg-white/10 p-2 text-zinc-200"
              aria-label="Sayacı Sıfırla"
            >
              <RotateCcw className="h-4 w-4" />
            </button>
            <button
              type="button"
              onClick={onClose}
              className="rounded-full bg-white/10 p-2 text-zinc-200"
              aria-label="Kapat"
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        </div>

        <div className="grid grid-cols-4 gap-1 rounded-xl bg-black/50 p-1">
          {FORM_MODE_OPTIONS.map((opt) => (
            <button
              key={opt.id}
              type="button"
              onClick={() => setMode(opt.id)}
              className={`rounded-lg py-1.5 text-xs font-bold ${mode === opt.id ? 'bg-[#A6FF00] text-black' : 'text-zinc-400'}`}
            >
              {opt.shortTR}
            </button>
          ))}
        </div>

        <div className="relative overflow-hidden rounded-2xl border border-white/10 bg-black">
          <video ref={videoRef} playsInline muted className="h-72 w-full object-cover" />
          <canvas ref={canvasRef} className="pointer-events-none absolute inset-0 h-full w-full object-cover" />
          <div className="absolute left-3 top-3 rounded-xl bg-black/70 px-3 py-1.5 backdrop-blur">
            <div className="text-[10px] font-bold text-[#A6FF00]">{metrics.phaseLabelTR}</div>
            <div className="font-mono text-2xl font-bold">{metrics.repCount} <span className="text-xs text-zinc-400">tekrar</span></div>
          </div>
          <div className="absolute right-3 top-3 rounded-xl bg-black/70 px-3 py-1.5 font-mono text-lg font-bold backdrop-blur">
            {metrics.primaryAngleDeg}°
          </div>
        </div>

        <div className="flex items-center justify-between rounded-xl bg-white/[0.04] px-3 py-2 text-xs">
          <span className="text-zinc-200">{metrics.formCueTR}</span>
          <span className="text-[10px] text-zinc-400">{status}</span>
        </div>
      </div>
    </div>
  );
};
