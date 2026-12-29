import React, { Suspense, lazy, useEffect, useMemo, useRef, useState } from 'react';
import {
  Maximize2,
  Pause,
  Play,
  RotateCw,
  Sparkles,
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
const LAYER_MODES: { id: LayerMode3D; label: string }[] = [
  { id: 'athletic', label: 'Atletik' },
  { id: 'anatomy', label: 'Anatomi' },
  { id: 'biomechanics', label: 'Biyomekanik' },
];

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
  ctx.strokeStyle = stroke || 'rgba(148,163,184,0.35)';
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
  autoRotate: boolean;
  showMuscles: boolean;
  manualPhase: number | null;
  cameraPreset: { yaw: number; pitch: number; trigger: number } | null;
  onTelemetry: (sample: TempoSample, angles: JointAngles3D, phasePct: number) => void;
}> = ({ exercise, playing, speed, autoRotate, showMuscles, manualPhase, cameraPreset, onTelemetry }) => {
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
  const stateRef = useRef({ playing, speed, autoRotate, showMuscles, manualPhase, onTelemetry });
  stateRef.current = { playing, speed, autoRotate, showMuscles, manualPhase, onTelemetry };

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
      if (st.autoRotate && !dragRef.current.active) camRef.current.yaw += dt * 0.52;
      const sample = st.manualPhase !== null
        ? {
            phase: st.manualPhase,
            phaseId: 'concentric' as const,
            labelTR: `Manuel Kare · %${Math.round(st.manualPhase * 100)}`,
            cueTR: '360° döndürerek incele',
            accentHex: '#38bdf8',
            cycleProgress: st.manualPhase,
          }
        : (() => {
            if (st.playing) elapsed += dt * st.speed;
            return sampleTempoAtTime(elapsed, 1, timeline);
          })();
      const { pose, contraction } = sampleExercisePose3D(cfg.pattern, sample.phase);

      ctx.fillStyle = '#070a12';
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
        ctx.strokeStyle = 'rgba(46,217,150,0.55)';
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
  const [playing, setPlaying] = useState(true);
  const [speedIdx, setSpeedIdx] = useState(1);
  const [autoRotate, setAutoRotate] = useState(false);
  const [showMuscles, setShowMuscles] = useState(true);
  const [mode2D, setMode2D] = useState(false);
  const [webglFallback, setWebglFallback] = useState(false);
  const [manualPhase, setManualPhase] = useState<number | null>(null);
  const [scrubberVal, setScrubberVal] = useState(0);
  const [activePreset, setActivePreset] = useState<'34' | 'side' | 'front' | 'top'>('34');
  const [cameraPreset, setCameraPreset] = useState<{ yaw: number; pitch: number; trigger: number } | null>(null);
  const [phaseInfo, setPhaseInfo] = useState<TempoSample>(() => sampleTempoAtTime(0, 1, timeline));
  const [angles, setAngles] = useState<JointAngles3D>({ elbowDeg: 90, kneeDeg: 170, hipDeg: 170, torsoLeanDeg: 5 });

  useEffect(() => {
    setManualPhase(null);
    setScrubberVal(0);
    setPhaseInfo(sampleTempoAtTime(0, 1, timeline));
  }, [exercise.id, timeline]);

  const applyPreset = (key: '34' | 'side' | 'front' | 'top') => {
    setActivePreset(key);
    setAutoRotate(false);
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
    <div className="overflow-hidden rounded-2xl border border-white/10 bg-[#070a12] shadow-xl">
      {/* Top toolbar */}
      <div className="flex flex-wrap items-center justify-between gap-1.5 border-b border-white/[0.06] bg-[#0b101b]/90 px-2.5 py-2">
        <div className="flex items-center gap-1.5">
          <span className="inline-flex items-center gap-1 rounded-full border border-emerald-500/30 bg-emerald-500/15 px-2.5 py-0.5 text-[10px] font-bold text-emerald-300">
            <Sparkles className="h-3 w-3" /> 3D Stüdyo
          </span>
          <span className="font-mono text-[10px] text-slate-400">Tempo {timeline.displayTempo}</span>
        </div>

        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={() => setShowMuscles((v) => !v)}
            className={`rounded-full border px-2 py-0.5 text-[10px] font-semibold transition ${
              showMuscles
                ? 'border-emerald-500/40 bg-emerald-500/15 text-emerald-300'
                : 'border-white/10 bg-[#141a29] text-slate-400'
            }`}
          >
            Kas
          </button>
          <button
            type="button"
            onClick={() => setMode2D((v) => !v)}
            className={`rounded-full border px-2 py-0.5 text-[10px] font-semibold transition ${
              mode2D
                ? 'border-sky-500/40 bg-sky-500/15 text-sky-300'
                : 'border-white/10 bg-[#141a29] text-slate-400 hover:text-slate-200'
            }`}
          >
            {mode2D ? '3D Model' : '2D'}
          </button>
          {onExpand && (
            <button
              type="button"
              onClick={onExpand}
              className="flex h-6 w-6 items-center justify-center rounded-full border border-white/10 bg-[#141a29] text-slate-300 hover:border-emerald-500/40 hover:text-emerald-300"
              title="Tam Ekran 3D"
            >
              <Maximize2 className="h-3 w-3" />
            </button>
          )}
        </div>
      </div>

      {/* Layer mode segmented switcher */}
      {!mode2D && (
        <div className="grid grid-cols-3 gap-1 border-b border-white/[0.06] bg-[#0a0e18] p-1.5">
          {LAYER_MODES.map((m) => (
            <button
              key={m.id}
              type="button"
              onClick={() => setLayerMode(m.id)}
              className={`rounded-lg py-1 text-[10px] font-bold transition ${
                layerMode === m.id
                  ? 'bg-emerald-500/20 text-emerald-300 shadow-inner ring-1 ring-emerald-400/40'
                  : 'text-slate-400 hover:bg-white/5 hover:text-slate-200'
              }`}
            >
              {m.label}
            </button>
          ))}
        </div>
      )}

      {mode2D ? (
        <div className="p-2">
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
                autoRotate={autoRotate}
                showMuscles={showMuscles}
                manualPhase={manualPhase}
                cameraPreset={cameraPreset}
                onTelemetry={handleTelemetry}
              />
            ) : (
              <Suspense
                fallback={
                  <div className="flex h-full w-full items-center justify-center bg-[#070a12] text-xs text-slate-400">
                    3D model hazırlanıyor...
                  </div>
                }
              >
                <Exercise3DThreeCanvas
                  exercise={exercise}
                  layerMode={layerMode}
                  playing={playing}
                  speed={SPEEDS[speedIdx]}
                  autoRotate={autoRotate}
                  showMuscles={showMuscles}
                  manualPhase={manualPhase}
                  cameraPreset={cameraPreset}
                  onTelemetry={handleTelemetry}
                  onWebGLFailed={() => setWebglFallback(true)}
                />
              </Suspense>
            )}

            {/* Top-left Phase badge */}
            <div className="pointer-events-none absolute left-2.5 top-2.5 flex flex-col gap-1">
              <span
                className="inline-flex w-fit items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-[10px] font-bold backdrop-blur-md"
                style={{
                  borderColor: `${phaseInfo.accentHex}66`,
                  backgroundColor: 'rgba(7, 10, 18, 0.78)',
                  color: phaseInfo.accentHex,
                }}
              >
                <span className="h-1.5 w-1.5 rounded-full" style={{ backgroundColor: phaseInfo.accentHex }} />
                {phaseInfo.labelTR}
              </span>
              {!compact && (
                <span className="rounded-lg bg-[#070a12]/75 px-2 py-0.5 text-[10px] text-slate-200 backdrop-blur-sm">
                  {phaseInfo.cueTR}
                </span>
              )}
            </div>

            {/* Bottom-left Biomechanical Joint Angle HUD */}
            <div className="pointer-events-none absolute bottom-2 left-2.5 flex items-center gap-1.5 rounded-full border border-white/10 bg-[#070a12]/80 px-2.5 py-1 font-mono text-[10px] text-slate-200 backdrop-blur-md">
              <span className="text-sky-300">Dirsek {angles.elbowDeg}°</span>
              <span className="text-white/20">·</span>
              <span className="text-emerald-300">Diz {angles.kneeDeg}°</span>
              <span className="text-white/20">·</span>
              <span className="text-amber-300">Gövde {angles.torsoLeanDeg}°</span>
            </div>

            {/* Bottom-right Drag Hint */}
            {!compact && (
              <div className="pointer-events-none absolute bottom-2 right-2.5 rounded-full bg-[#070a12]/70 px-2 py-0.5 text-[9px] text-slate-400">
                Sürükle · 360°
              </div>
            )}
          </div>

          {/* Camera preset + playback row */}
          <div className="flex flex-wrap items-center justify-between gap-1.5 border-t border-white/[0.06] bg-[#0b101b]/90 px-2.5 py-1.5">
            <div className="flex items-center gap-1">
              {(['34', 'side', 'front', 'top'] as const).map((k) => (
                <button
                  key={k}
                  type="button"
                  onClick={() => applyPreset(k)}
                  className={`rounded-lg border px-2 py-0.5 text-[10px] font-semibold transition ${
                    activePreset === k && !autoRotate
                      ? 'border-emerald-500/40 bg-emerald-500/15 text-emerald-300'
                      : 'border-white/10 bg-[#141a29] text-slate-300 hover:border-emerald-500/30'
                  }`}
                >
                  {CAMERA_PRESETS[k].label}
                </button>
              ))}
              <button
                type="button"
                onClick={() => setAutoRotate((v) => !v)}
                className={`inline-flex items-center gap-1 rounded-lg border px-2 py-0.5 text-[10px] font-semibold transition ${
                  autoRotate
                    ? 'border-emerald-500/40 bg-emerald-500/15 text-emerald-300'
                    : 'border-white/10 bg-[#141a29] text-slate-400 hover:text-slate-200'
                }`}
              >
                <RotateCw className="h-2.5 w-2.5" /> Oto
              </button>
            </div>

            <div className="flex items-center gap-1">
              <button
                type="button"
                onClick={() => setSpeedIdx((i) => (i + 1) % SPEEDS.length)}
                className="rounded-lg border border-white/10 bg-[#141a29] px-2 py-0.5 font-mono text-[10px] font-bold text-slate-200 hover:border-emerald-500/40"
              >
                {SPEEDS[speedIdx]}×
              </button>
              <button
                type="button"
                onClick={() => {
                  setManualPhase(null);
                  setPlaying((v) => !v);
                }}
                className="flex h-6 w-7 items-center justify-center rounded-lg border border-emerald-500/40 bg-emerald-500/20 text-emerald-300 hover:bg-emerald-500/30"
                title={playing ? 'Duraklat' : 'Oynat'}
              >
                {playing && manualPhase === null ? <Pause className="h-3 w-3" /> : <Play className="h-3 w-3" />}
              </button>
            </div>
          </div>

          {/* Interactive Phase Scrubber */}
          <div className="flex items-center gap-2 border-t border-white/[0.06] bg-[#0a0e18] px-2.5 py-2">
            <span className="text-[9px] font-bold uppercase tracking-wider text-slate-500">Faz</span>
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
              className="demir-slider h-1.5 flex-1 cursor-pointer accent-emerald-400"
              aria-label="Hareket fazı"
            />
            <span className="w-9 text-right font-mono text-[10px] text-slate-300">%{scrubberVal}</span>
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
        heightClass={compact ? 'h-[230px]' : 'h-[300px]'}
        onExpand={() => setFullscreen(true)}
      />

      {fullscreen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/85 p-3 backdrop-blur-md"
          onClick={() => setFullscreen(false)}
        >
          <div
            className="w-full max-w-4xl space-y-3 rounded-3xl border border-white/15 bg-[#0a0e18] p-4 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between gap-2">
              <div>
                <h3 className="text-base font-bold text-white">{exercise.name} — 3D Form Stüdyosu</h3>
                <p className="text-xs text-slate-400">{exercise.breathing}</p>
              </div>
              <button
                type="button"
                onClick={() => setFullscreen(false)}
                className="rounded-xl border border-white/10 bg-[#141a29] p-2 text-slate-300 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <ViewerSurface exercise={exercise} compact={false} heightClass="h-[440px] sm:h-[520px]" />
            <div className="flex flex-wrap items-center gap-3 text-[11px] text-slate-400">
              <span className="inline-flex items-center gap-1.5">
                <span className="h-2.5 w-2.5 rounded-full bg-gradient-to-r from-emerald-400 to-rose-500" /> Birincil Kas (kasılma + kabarma)
              </span>
              <span className="inline-flex items-center gap-1.5">
                <span className="h-2.5 w-2.5 rounded-full bg-amber-400" /> İkincil Kas
              </span>
              <span className="inline-flex items-center gap-1.5">
                <span className="h-1 w-4 rounded-full bg-emerald-400" /> İdeal 3D Yörünge Tüpü
              </span>
            </div>
          </div>
        </div>
      )}
    </>
  );
};
