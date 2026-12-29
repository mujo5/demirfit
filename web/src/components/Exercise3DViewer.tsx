import React, { Suspense, lazy, useEffect, useMemo, useRef, useState } from 'react';
import {
  Camera,
  Maximize2,
  Pause,
  Play,
  X,
} from 'lucide-react';
import type { Exercise } from '@/types/models';
import {
  CAMERA_PRESETS,
  buildScenePrimitives3D,
  computeJointAngles3D,
  parseTempoTimeline,
  projectPoint3D,
  resolve3DPattern,
  sampleExercisePose3D,
  sampleTempoAtTime,
  sampleTrajectory3D,
  v3,
  type Camera3D,
  type JointAngles3D,
  type LayerMode3D,
  type Primitive3D,
  type TempoSample,
  type Vec3,
} from '@/engines/exercise3DEngine';
import { ExerciseAnimationSVG } from '@/components/ExerciseAnimationSVG';

const Exercise3DThreeCanvas = lazy(() =>
  import('@/components/Exercise3DThreeCanvas').then((m) => ({ default: m.Exercise3DThreeCanvas })),
);

interface Exercise3DViewerProps {
  exercise: Exercise;
  compact?: boolean;
}

const SPEEDS = [0.5, 1, 1.5] as const;
const CAM_ORDER = ['34', 'side', 'front', 'top'] as const;
const LAYER_OPTIONS: { id: LayerMode3D; label: string }[] = [
  { id: 'athletic', label: 'Atletik' },
  { id: 'anatomy', label: 'Anatomi' },
  { id: 'biomechanics', label: 'Biyomekanik' },
];

function shortPhaseTR(id: TempoSample['phaseId']): string {
  switch (id) {
    case 'eccentric': return 'İndir';
    case 'bottom_pause': return 'Bekle';
    case 'concentric': return 'İt / Çek';
    case 'top_pause': return 'Tepe';
    case 'isometric': return 'Sabit';
    case 'cardio': return 'Akış';
  }
}

function drawFallbackBox(
  ctx: CanvasRenderingContext2D,
  center: Vec3,
  size: Vec3,
  rotX: number,
  camera: Camera3D,
  width: number,
  height: number,
  fill: string,
  stroke?: string,
) {
  const hx = size.x / 2, hy = size.y / 2, hz = size.z / 2;
  const c = Math.cos(rotX), s = Math.sin(rotX);
  const local: Vec3[] = [
    v3(-hx, -hy, -hz), v3(hx, -hy, -hz), v3(hx, hy, -hz), v3(-hx, hy, -hz),
    v3(-hx, -hy, hz), v3(hx, -hy, hz), v3(hx, hy, hz), v3(-hx, hy, hz),
  ];
  const pts = local.map((p) => {
    const ry = p.y * c - p.z * s;
    const rz = p.y * s + p.z * c;
    return projectPoint3D(v3(center.x + p.x, center.y + ry, center.z + rz), camera, width, height);
  });
  const faces = [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [0, 3, 7, 4], [1, 2, 6, 5]];
  ctx.fillStyle = fill;
  ctx.strokeStyle = stroke || 'rgba(255,255,255,0.12)';
  ctx.lineWidth = 1;
  for (const f of faces) {
    ctx.beginPath();
    ctx.moveTo(pts[f[0]].x, pts[f[0]].y);
    for (let i = 1; i < f.length; i++) ctx.lineTo(pts[f[i]].x, pts[f[i]].y);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
  }
}

const FallbackCanvas3D: React.FC<{
  exercise: Exercise;
  playing: boolean;
  speed: number;
  showMuscles: boolean;
  manualPhase: number | null;
  cameraPreset: { yaw: number; pitch: number; trigger: number } | null;
  onTelemetry: (sample: TempoSample, angles: JointAngles3D, phasePct: number) => void;
}> = ({ exercise, playing, speed, showMuscles, manualPhase, cameraPreset, onTelemetry }) => {
  const cfg = useMemo(() => resolve3DPattern(exercise), [exercise.id, exercise.equipmentId, exercise.animationType]);
  const timeline = useMemo(
    () => parseTempoTimeline(exercise.tempo, cfg.isIsometric, cfg.isCardio),
    [exercise.tempo, cfg.isIsometric, cfg.isCardio],
  );
  const trajectory = useMemo(() => sampleTrajectory3D(cfg.pattern, 24), [cfg.pattern]);
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const containerRef = useRef<HTMLDivElement | null>(null);
  const camRef = useRef<Camera3D>({ ...cfg.defaultCamera });
  const dragRef = useRef({ active: false, x: 0, y: 0, yaw: cfg.defaultCamera.yaw, pitch: cfg.defaultCamera.pitch });
  const stateRef = useRef({ playing, speed, showMuscles, manualPhase, onTelemetry });
  stateRef.current = { playing, speed, showMuscles, manualPhase, onTelemetry };

  useEffect(() => {
    if (!cameraPreset) return;
    camRef.current.yaw = cameraPreset.yaw;
    camRef.current.pitch = cameraPreset.pitch;
  }, [cameraPreset?.trigger, cameraPreset?.yaw, cameraPreset?.pitch]);

  useEffect(() => {
    const canvas = canvasRef.current;
    const container = containerRef.current;
    if (!canvas || !container) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    let width = 320, height = 220;
    const resize = () => {
      const r = container.getBoundingClientRect();
      width = Math.max(180, Math.floor(r.width));
      height = Math.max(160, Math.floor(r.height));
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      canvas.width = width * dpr;
      canvas.height = height * dpr;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    };
    resize();
    const ro = new ResizeObserver(resize);
    ro.observe(container);
    let raf = 0, lastNow = performance.now(), elapsed = 0, lastUi = 0;
    const loop = (now: number) => {
      const dt = Math.min(0.05, Math.max(0, (now - lastNow) / 1000));
      lastNow = now;
      const st = stateRef.current;
      const sample = st.manualPhase !== null
        ? {
            phase: st.manualPhase,
            phaseId: 'concentric' as const,
            labelTR: `Manuel %${Math.round(st.manualPhase * 100)}`,
            cueTR: '',
            accentHex: '#ffffff',
            cycleProgress: st.manualPhase,
          }
        : (() => {
            if (st.playing) elapsed += dt * st.speed;
            return sampleTempoAtTime(elapsed, 1, timeline);
          })();
      const { pose, contraction } = sampleExercisePose3D(cfg.pattern, sample.phase);

      ctx.fillStyle = '#111216';
      ctx.fillRect(0, 0, width, height);
      const prims = buildScenePrimitives3D(pose, cfg.prop, exercise.primaryMuscles, exercise.secondaryMuscles, contraction, st.showMuscles);
      const sorted = prims
        .map((prim) => {
          if (prim.kind === 'sphere') return { prim, d: projectPoint3D(prim.center, camRef.current, width, height).depth };
          if (prim.kind === 'box') return { prim, d: projectPoint3D(prim.center, camRef.current, width, height).depth + 0.03 };
          return {
            prim,
            d: (projectPoint3D(prim.a, camRef.current, width, height).depth + projectPoint3D(prim.b, camRef.current, width, height).depth) / 2,
          };
        })
        .sort((a, b) => b.d - a.d);

      for (const { prim } of sorted as { prim: Primitive3D; d: number }[]) {
        if (prim.kind === 'box') {
          drawFallbackBox(ctx, prim.center, prim.size, prim.rotX || 0, camRef.current, width, height, prim.color, prim.strokeColor);
        } else if (prim.kind === 'segment') {
          const pa = projectPoint3D(prim.a, camRef.current, width, height);
          const pb = projectPoint3D(prim.b, camRef.current, width, height);
          if (!pa.visible || !pb.visible) continue;
          ctx.strokeStyle = prim.color;
          ctx.lineCap = 'round';
          ctx.lineWidth = Math.max(2, prim.radius * (pa.scale + pb.scale));
          ctx.beginPath();
          ctx.moveTo(pa.x, pa.y);
          ctx.lineTo(pb.x, pb.y);
          ctx.stroke();
        } else {
          const pc = projectPoint3D(prim.center, camRef.current, width, height);
          if (!pc.visible) continue;
          ctx.fillStyle = prim.color;
          ctx.beginPath();
          ctx.arc(pc.x, pc.y, Math.max(2, prim.radius * pc.scale), 0, Math.PI * 2);
          ctx.fill();
        }
      }

      if (trajectory.length > 1) {
        ctx.strokeStyle = 'rgba(16,185,129,0.5)';
        ctx.setLineDash([4, 4]);
        ctx.beginPath();
        trajectory.forEach((pt, idx) => {
          const p = projectPoint3D(pt, camRef.current, width, height);
          if (idx === 0) ctx.moveTo(p.x, p.y);
          else ctx.lineTo(p.x, p.y);
        });
        ctx.stroke();
        ctx.setLineDash([]);
      }

      if (now - lastUi > 100) {
        lastUi = now;
        st.onTelemetry(sample, computeJointAngles3D(pose), Math.round(sample.phase * 100));
      }
      raf = requestAnimationFrame(loop);
    };
    raf = requestAnimationFrame(loop);
    return () => {
      cancelAnimationFrame(raf);
      ro.disconnect();
    };
  }, [exercise, cfg, timeline, trajectory]);

  return (
    <div ref={containerRef} className="h-full w-full">
      <canvas
        ref={canvasRef}
        className="h-full w-full cursor-grab touch-none"
        onPointerDown={(e) => {
          e.currentTarget.setPointerCapture(e.pointerId);
          dragRef.current = { active: true, x: e.clientX, y: e.clientY, yaw: camRef.current.yaw, pitch: camRef.current.pitch };
        }}
        onPointerMove={(e) => {
          if (!dragRef.current.active) return;
          camRef.current.yaw = dragRef.current.yaw - (e.clientX - dragRef.current.x) * 0.012;
          camRef.current.pitch = Math.max(-0.18, Math.min(1.15, dragRef.current.pitch + (e.clientY - dragRef.current.y) * 0.008));
        }}
        onPointerUp={() => { dragRef.current.active = false; }}
      />
    </div>
  );
};

const ViewerSurface: React.FC<{
  exercise: Exercise;
  compact: boolean;
  heightClass: string;
  onExpand?: () => void;
}> = ({ exercise, compact, heightClass, onExpand }) => {
  const cfg = useMemo(() => resolve3DPattern(exercise), [exercise.id, exercise.equipmentId, exercise.animationType]);
  const timeline = useMemo(
    () => parseTempoTimeline(exercise.tempo, cfg.isIsometric, cfg.isCardio),
    [exercise.tempo, cfg.isIsometric, cfg.isCardio],
  );

  const [layerMode, setLayerMode] = useState<LayerMode3D>('athletic');
  const [menuOpen, setMenuOpen] = useState(false);
  const [playing, setPlaying] = useState(true);
  const [speedIdx, setSpeedIdx] = useState(1);
  const [showMuscles, setShowMuscles] = useState(true);
  const [mode2D, setMode2D] = useState(false);
  const [webglFallback, setWebglFallback] = useState(false);
  const [manualPhase, setManualPhase] = useState<number | null>(null);
  const [scrubberVal, setScrubberVal] = useState(0);
  const [camIdx, setCamIdx] = useState(0);
  const [cameraPreset, setCameraPreset] = useState<{ yaw: number; pitch: number; trigger: number } | null>(null);
  const [phaseInfo, setPhaseInfo] = useState<TempoSample>(() => sampleTempoAtTime(0, 1, timeline));
  const [angles, setAngles] = useState<JointAngles3D>({ elbowDeg: 90, kneeDeg: 170, hipDeg: 170, torsoLeanDeg: 5 });

  useEffect(() => {
    setManualPhase(null);
    setScrubberVal(0);
    setPhaseInfo(sampleTempoAtTime(0, 1, timeline));
  }, [exercise.id, timeline]);

  const cycleCamera = () => {
    const next = (camIdx + 1) % CAM_ORDER.length;
    setCamIdx(next);
    const key = CAM_ORDER[next];
    setCameraPreset((prev) => ({
      yaw: CAMERA_PRESETS[key].yaw,
      pitch: CAMERA_PRESETS[key].pitch,
      trigger: (prev?.trigger ?? 0) + 1,
    }));
  };

  const handleTelemetry = (sample: TempoSample, nextAngles: JointAngles3D, pct: number) => {
    setPhaseInfo(sample);
    setAngles(nextAngles);
    if (manualPhase === null) setScrubberVal(pct);
  };

  return (
    <div className="overflow-hidden rounded-2xl border border-white/[0.08] bg-[#111216]">
      {mode2D ? (
        <div className="relative p-2">
          <button
            type="button"
            onClick={() => setMode2D(false)}
            className="absolute right-3 top-3 z-10 rounded-full bg-black/70 px-2.5 py-1 text-[11px] font-medium text-white"
          >
            3D Model
          </button>
          <ExerciseAnimationSVG animationType={exercise.animationType} compact={compact} />
        </div>
      ) : (
        <>
          <div className={`relative w-full select-none ${heightClass}`}>
            {webglFallback ? (
              <FallbackCanvas3D
                exercise={exercise}
                playing={playing}
                speed={SPEEDS[speedIdx]}
                showMuscles={showMuscles}
                manualPhase={manualPhase}
                cameraPreset={cameraPreset}
                onTelemetry={handleTelemetry}
              />
            ) : (
              <Suspense
                fallback={
                  <div className="flex h-full w-full items-center justify-center bg-[#111216] text-xs text-zinc-500">
                    Yükleniyor...
                  </div>
                }
              >
                <Exercise3DThreeCanvas
                  exercise={exercise}
                  layerMode={layerMode}
                  playing={playing}
                  speed={SPEEDS[speedIdx]}
                  autoRotate={false}
                  showMuscles={showMuscles}
                  manualPhase={manualPhase}
                  cameraPreset={cameraPreset}
                  onTelemetry={handleTelemetry}
                  onWebGLFailed={() => setWebglFallback(true)}
                />
              </Suspense>
            )}

            {/* Top-left: single 1-word phase pill */}
            <div className="pointer-events-none absolute left-3 top-3">
              <span className="rounded-full bg-black/55 px-2.5 py-1 text-[11px] font-semibold text-white backdrop-blur-sm">
                {manualPhase !== null ? `%${scrubberVal}` : shortPhaseTR(phaseInfo.phaseId)}
              </span>
            </div>

            {/* Top-right: compact layer selector + fullscreen */}
            <div className="absolute right-3 top-3 flex items-center gap-1.5">
              <div className="relative">
                <button
                  type="button"
                  onClick={() => setMenuOpen((v) => !v)}
                  className="rounded-full bg-black/55 px-2.5 py-1 text-[11px] font-semibold text-white backdrop-blur-sm hover:bg-black/75"
                >
                  {LAYER_OPTIONS.find((l) => l.id === layerMode)?.label}
                </button>
                {menuOpen && (
                  <div className="absolute right-0 top-8 z-20 w-36 overflow-hidden rounded-xl border border-white/10 bg-[#18181c] py-1 shadow-xl">
                    {LAYER_OPTIONS.map((opt) => (
                      <button
                        key={opt.id}
                        type="button"
                        onClick={() => { setLayerMode(opt.id); setMenuOpen(false); }}
                        className={`flex w-full items-center justify-between px-3 py-1.5 text-left text-xs ${
                          layerMode === opt.id ? 'font-semibold text-emerald-400' : 'text-zinc-200 hover:bg-white/5'
                        }`}
                      >
                        {opt.label}
                      </button>
                    ))}
                    <div className="my-1 border-t border-white/[0.08]" />
                    <button
                      type="button"
                      onClick={() => { setShowMuscles((v) => !v); setMenuOpen(false); }}
                      className="flex w-full px-3 py-1.5 text-left text-xs text-zinc-200 hover:bg-white/5"
                    >
                      {showMuscles ? 'Kasları Gizle' : 'Kasları Göster'}
                    </button>
                    <button
                      type="button"
                      onClick={() => { setMode2D(true); setMenuOpen(false); }}
                      className="flex w-full px-3 py-1.5 text-left text-xs text-zinc-200 hover:bg-white/5"
                    >
                      2D Şema
                    </button>
                  </div>
                )}
              </div>
              {onExpand && (
                <button
                  type="button"
                  onClick={onExpand}
                  className="flex h-7 w-7 items-center justify-center rounded-full bg-black/55 text-white backdrop-blur-sm hover:bg-black/75"
                  title="Tam Ekran"
                >
                  <Maximize2 className="h-3.5 w-3.5" />
                </button>
              )}
            </div>

            {/* Joint angle HUD shown ONLY in Biyomekanik mode */}
            {layerMode === 'biomechanics' && (
              <div className="pointer-events-none absolute bottom-3 left-3 rounded-full bg-black/65 px-3 py-1 font-mono text-[10px] font-medium text-white backdrop-blur-sm">
                Dirsek {angles.elbowDeg}° · Diz {angles.kneeDeg}° · Gövde {angles.torsoLeanDeg}°
              </div>
            )}
          </div>

          {/* Single sleek control strip */}
          <div className="flex items-center gap-2.5 border-t border-white/[0.06] bg-[#141418] px-3 py-2.5">
            <button
              type="button"
              onClick={() => { setManualPhase(null); setPlaying((v) => !v); }}
              className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-[#202025] text-white hover:bg-[#2a2a31]"
              title={playing ? 'Duraklat' : 'Oynat'}
            >
              {playing && manualPhase === null ? <Pause className="h-3.5 w-3.5" /> : <Play className="h-3.5 w-3.5" />}
            </button>
            <input
              type="range"
              min={0}
              max={100}
              value={scrubberVal}
              onChange={(e) => {
                const v = Number(e.target.value);
                setPlaying(false);
                setManualPhase(v / 100);
                setScrubberVal(v);
              }}
              className="demir-slider h-1 flex-1 cursor-pointer accent-emerald-500"
              aria-label="Hareket fazı"
            />
            <button
              type="button"
              onClick={() => setSpeedIdx((i) => (i + 1) % SPEEDS.length)}
              className="w-9 shrink-0 text-center font-mono text-[11px] font-semibold text-zinc-400 hover:text-white"
            >
              {SPEEDS[speedIdx]}×
            </button>
            <button
              type="button"
              onClick={cycleCamera}
              className="flex h-7 items-center gap-1 rounded-full bg-[#202025] px-2 text-[10px] font-medium text-zinc-300 hover:text-white"
              title="Kamera açısını değiştir"
            >
              <Camera className="h-3 w-3" />
              {CAMERA_PRESETS[CAM_ORDER[camIdx]].label}
            </button>
          </div>
        </>
      )}
    </div>
  );
};

export const Exercise3DViewer: React.FC<Exercise3DViewerProps> = ({ exercise, compact = false }) => {
  const [fullscreen, setFullscreen] = useState(false);

  return (
    <>
      <ViewerSurface
        exercise={exercise}
        compact={compact}
        heightClass={compact ? 'h-[230px]' : 'h-[310px]'}
        onExpand={() => setFullscreen(true)}
      />

      {fullscreen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/85 p-3 backdrop-blur-sm"
          onClick={() => setFullscreen(false)}
        >
          <div
            className="w-full max-w-4xl space-y-3 rounded-2xl border border-white/10 bg-[#141418] p-4 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between gap-2">
              <div>
                <h3 className="text-base font-semibold text-white">{exercise.name}</h3>
                <p className="text-xs text-zinc-400">{exercise.breathing}</p>
              </div>
              <button
                type="button"
                onClick={() => setFullscreen(false)}
                className="rounded-full bg-[#202025] p-2 text-zinc-300 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <ViewerSurface exercise={exercise} compact={false} heightClass="h-[460px] sm:h-[540px]" />
          </div>
        </div>
      )}
    </>
  );
};
