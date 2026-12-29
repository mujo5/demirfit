import React, { useEffect, useMemo, useRef, useState } from 'react';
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
  parseTempoTimeline,
  projectPoint3D,
  resolve3DPattern,
  sampleExercisePose3D,
  sampleTempoAtTime,
  sampleTrajectory3D,
  v3,
  type Camera3D,
  type Primitive3D,
  type TempoSample,
  type Vec3,
} from '@/engines/exercise3DEngine';
import { ExerciseAnimationSVG } from '@/components/ExerciseAnimationSVG';

interface Exercise3DViewerProps {
  exercise: Exercise;
  compact?: boolean;
}

const SPEEDS = [0.5, 1, 1.5] as const;

function drawBox3D(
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
  const hx = size.x / 2;
  const hy = size.y / 2;
  const hz = size.z / 2;
  const c = Math.cos(rotX);
  const s = Math.sin(rotX);
  const local: Vec3[] = [
    v3(-hx, -hy, -hz),
    v3(hx, -hy, -hz),
    v3(hx, hy, -hz),
    v3(-hx, hy, -hz),
    v3(-hx, -hy, hz),
    v3(hx, -hy, hz),
    v3(hx, hy, hz),
    v3(-hx, hy, hz),
  ];
  const pts = local.map((p) => {
    const ry = p.y * c - p.z * s;
    const rz = p.y * s + p.z * c;
    return projectPoint3D(v3(center.x + p.x, center.y + ry, center.z + rz), camera, width, height);
  });
  const faces = [
    [0, 1, 2, 3],
    [4, 5, 6, 7],
    [0, 1, 5, 4],
    [2, 3, 7, 6],
    [0, 3, 7, 4],
    [1, 2, 6, 5],
  ];
  const sortedFaces = faces
    .map((f) => ({ f, z: f.reduce((acc, i) => acc + pts[i].depth, 0) / 4 }))
    .sort((a, b) => b.z - a.z);

  ctx.fillStyle = fill;
  ctx.strokeStyle = stroke || 'rgba(148, 163, 184, 0.35)';
  ctx.lineWidth = 1;
  for (const { f } of sortedFaces) {
    ctx.beginPath();
    ctx.moveTo(pts[f[0]].x, pts[f[0]].y);
    for (let i = 1; i < f.length; i++) ctx.lineTo(pts[f[i]].x, pts[f[i]].y);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
  }
}

function render3DCanvas(
  ctx: CanvasRenderingContext2D,
  width: number,
  height: number,
  exercise: Exercise,
  camera: Camera3D,
  phase: number,
  contraction: number,
  showMuscles: boolean,
  trajectory: Vec3[],
) {
  const cfg = resolve3DPattern(exercise);
  ctx.clearRect(0, 0, width, height);

  // Studio background gradient
  const bg = ctx.createRadialGradient(
    width * 0.5,
    height * 0.42,
    Math.min(width, height) * 0.08,
    width * 0.5,
    height * 0.5,
    Math.max(width, height) * 0.78,
  );
  bg.addColorStop(0, '#131b2c');
  bg.addColorStop(0.55, '#0b0f19');
  bg.addColorStop(1, '#06080f');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, width, height);

  // 1) Perspective studio floor grid
  const gridHalf = 1.6;
  const step = 0.4;
  ctx.lineWidth = 1;
  for (let i = -4; i <= 4; i++) {
    const coord = i * step;
    const isCenter = i === 0;
    ctx.strokeStyle = isCenter ? 'rgba(52, 211, 153, 0.28)' : 'rgba(148, 163, 184, 0.12)';
    const a = projectPoint3D(v3(coord, 0, -gridHalf), camera, width, height);
    const b = projectPoint3D(v3(coord, 0, gridHalf), camera, width, height);
    if (a.visible && b.visible) {
      ctx.beginPath();
      ctx.moveTo(a.x, a.y);
      ctx.lineTo(b.x, b.y);
      ctx.stroke();
    }
    const c = projectPoint3D(v3(-gridHalf, 0, coord), camera, width, height);
    const d = projectPoint3D(v3(gridHalf, 0, coord), camera, width, height);
    if (c.visible && d.visible) {
      ctx.beginPath();
      ctx.moveTo(c.x, c.y);
      ctx.lineTo(d.x, d.y);
      ctx.stroke();
    }
  }

  // 2) Floor contact shadow
  const { pose } = sampleExercisePose3D(cfg.pattern, phase);
  const shadowPt = projectPoint3D(v3(pose.pelvis.x, 0.005, pose.pelvis.z), camera, width, height);
  if (shadowPt.visible) {
    const rx = Math.max(18, 0.44 * shadowPt.scale);
    const ry = Math.max(6, rx * Math.max(0.24, Math.sin(camera.pitch) * 0.85));
    const sh = ctx.createRadialGradient(shadowPt.x, shadowPt.y, rx * 0.1, shadowPt.x, shadowPt.y, rx);
    sh.addColorStop(0, 'rgba(0, 0, 0, 0.55)');
    sh.addColorStop(1, 'rgba(0, 0, 0, 0)');
    ctx.save();
    ctx.translate(shadowPt.x, shadowPt.y);
    ctx.scale(1, ry / rx);
    ctx.fillStyle = sh;
    ctx.beginPath();
    ctx.arc(0, 0, rx, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  // 3) Ideal 3D motion trajectory dotted curve
  if (trajectory.length > 1) {
    ctx.save();
    ctx.setLineDash([4, 4]);
    ctx.strokeStyle = 'rgba(52, 211, 153, 0.55)';
    ctx.lineWidth = 2;
    ctx.beginPath();
    let started = false;
    for (const pt of trajectory) {
      const pp = projectPoint3D(pt, camera, width, height);
      if (!pp.visible) continue;
      if (!started) {
        ctx.moveTo(pp.x, pp.y);
        started = true;
      } else {
        ctx.lineTo(pp.x, pp.y);
      }
    }
    ctx.stroke();
    ctx.setLineDash([]);
    // Endpoint markers
    const pStart = projectPoint3D(trajectory[0], camera, width, height);
    const pEnd = projectPoint3D(trajectory[trajectory.length - 1], camera, width, height);
    if (pStart.visible) {
      ctx.fillStyle = '#38bdf8';
      ctx.beginPath();
      ctx.arc(pStart.x, pStart.y, 3.5, 0, Math.PI * 2);
      ctx.fill();
    }
    if (pEnd.visible) {
      ctx.fillStyle = '#fb7185';
      ctx.beginPath();
      ctx.arc(pEnd.x, pEnd.y, 3.5, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  // 4) Depth-sort all 3D primitives (painter's algorithm)
  const primitives = buildScenePrimitives3D(
    pose,
    cfg.prop,
    exercise.primaryMuscles,
    exercise.secondaryMuscles,
    contraction,
    showMuscles,
  );

  const items: { prim: Primitive3D; depth: number }[] = primitives.map((prim) => {
    if (prim.kind === 'sphere') {
      const p = projectPoint3D(prim.center, camera, width, height);
      return { prim, depth: p.depth - (prim.group === 'muscle' ? 0.04 : 0) };
    }
    if (prim.kind === 'box') {
      const p = projectPoint3D(prim.center, camera, width, height);
      return { prim, depth: p.depth + 0.03 };
    }
    const a = projectPoint3D(prim.a, camera, width, height);
    const b = projectPoint3D(prim.b, camera, width, height);
    return { prim, depth: (a.depth + b.depth) / 2 - (prim.group === 'muscle' ? 0.04 : 0) };
  });

  items.sort((a, b) => b.depth - a.depth);

  // 5) Draw sorted primitives with directional + rim shading
  for (const { prim } of items) {
    if (prim.kind === 'box') {
      drawBox3D(ctx, prim.center, prim.size, prim.rotX || 0, camera, width, height, prim.color, prim.strokeColor);
      continue;
    }

    if (prim.kind === 'segment') {
      const pa = projectPoint3D(prim.a, camera, width, height);
      const pb = projectPoint3D(prim.b, camera, width, height);
      if (!pa.visible || !pb.visible) continue;
      const avgScale = (pa.scale + pb.scale) / 2;
      const lineW = Math.max(prim.group === 'cable' ? 1.6 : 2.5, prim.radius * 2 * avgScale);

      ctx.save();
      if (prim.emissive && prim.emissive > 0.2) {
        ctx.shadowColor = prim.color;
        ctx.shadowBlur = prim.group === 'muscle' ? 12 * prim.emissive : 6;
      }
      ctx.lineCap = 'round';
      // Base cylinder
      ctx.strokeStyle = prim.color;
      ctx.lineWidth = lineW;
      ctx.beginPath();
      ctx.moveTo(pa.x, pa.y);
      ctx.lineTo(pb.x, pb.y);
      ctx.stroke();

      // Volumetric rim highlight on body & equipment segments
      if (prim.group === 'body' && lineW >= 6) {
        ctx.shadowBlur = 0;
        ctx.strokeStyle = 'rgba(241, 245, 249, 0.28)';
        ctx.lineWidth = lineW * 0.3;
        ctx.beginPath();
        ctx.moveTo(pa.x - 1.2, pa.y - 1.5);
        ctx.lineTo(pb.x - 1.2, pb.y - 1.5);
        ctx.stroke();
      } else if (prim.group === 'muscle' && lineW >= 5) {
        ctx.shadowBlur = 0;
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.32)';
        ctx.lineWidth = lineW * 0.28;
        ctx.beginPath();
        ctx.moveTo(pa.x, pa.y - 1);
        ctx.lineTo(pb.x, pb.y - 1);
        ctx.stroke();
      }
      ctx.restore();
      continue;
    }

    // Sphere
    const pc = projectPoint3D(prim.center, camera, width, height);
    if (!pc.visible) continue;
    const r = Math.max(2, prim.radius * pc.scale);
    ctx.save();
    if (prim.emissive && prim.emissive > 0.2) {
      ctx.shadowColor = prim.color;
      ctx.shadowBlur = prim.group === 'muscle' ? 14 * prim.emissive : 7;
    }
    const g = ctx.createRadialGradient(pc.x - r * 0.32, pc.y - r * 0.32, r * 0.12, pc.x, pc.y, r);
    g.addColorStop(0, prim.group === 'muscle' ? '#ffffff' : 'rgba(248, 250, 252, 0.85)');
    g.addColorStop(0.35, prim.color);
    g.addColorStop(1, prim.group === 'muscle' ? prim.color : '#0f172a');
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(pc.x, pc.y, r, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }
}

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
  const trajectory = useMemo(() => sampleTrajectory3D(cfg.pattern, 28), [cfg.pattern]);

  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const containerRef = useRef<HTMLDivElement | null>(null);

  const [playing, setPlaying] = useState(true);
  const [speedIdx, setSpeedIdx] = useState(1); // 1x default
  const [autoRotate, setAutoRotate] = useState(false);
  const [showMuscles, setShowMuscles] = useState(true);
  const [mode2D, setMode2D] = useState(false);
  const [manualPhase, setManualPhase] = useState<number | null>(null);
  const [scrubberVal, setScrubberVal] = useState(0);
  const [phaseInfo, setPhaseInfo] = useState<TempoSample>(() => sampleTempoAtTime(0, 1, timeline));

  const cameraRef = useRef<Camera3D>({ ...cfg.defaultCamera });
  const dragRef = useRef<{ active: boolean; x: number; y: number; yaw: number; pitch: number }>({
    active: false,
    x: 0,
    y: 0,
    yaw: cfg.defaultCamera.yaw,
    pitch: cfg.defaultCamera.pitch,
  });
  const animRef = useRef({ elapsed: 0, lastNow: 0, lastUiSync: 0 });
  const playingRef = useRef(playing);
  const speedRef = useRef<number>(SPEEDS[speedIdx]);
  const autoRotateRef = useRef(autoRotate);
  const showMusclesRef = useRef(showMuscles);
  const manualPhaseRef = useRef<number | null>(manualPhase);

  playingRef.current = playing;
  speedRef.current = SPEEDS[speedIdx];
  autoRotateRef.current = autoRotate;
  showMusclesRef.current = showMuscles;
  manualPhaseRef.current = manualPhase;

  useEffect(() => {
    cameraRef.current = { ...cfg.defaultCamera };
    animRef.current.elapsed = 0;
    setManualPhase(null);
    setScrubberVal(0);
    setPhaseInfo(sampleTempoAtTime(0, 1, timeline));
  }, [cfg, timeline]);

  useEffect(() => {
    if (mode2D) return;
    const canvas = canvasRef.current;
    const container = containerRef.current;
    if (!canvas || !container) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    let width = 320;
    let height = 220;
    const resize = () => {
      const rect = container.getBoundingClientRect();
      width = Math.max(180, Math.floor(rect.width));
      height = Math.max(160, Math.floor(rect.height));
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      canvas.width = Math.floor(width * dpr);
      canvas.height = Math.floor(height * dpr);
      canvas.style.width = `${width}px`;
      canvas.style.height = `${height}px`;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    };
    resize();

    const ro = new ResizeObserver(resize);
    ro.observe(container);

    let raf = 0;
    animRef.current.lastNow = performance.now();

    const loop = (now: number) => {
      const dt = Math.min(0.05, Math.max(0, (now - animRef.current.lastNow) / 1000));
      animRef.current.lastNow = now;

      if (autoRotateRef.current && !dragRef.current.active) {
        cameraRef.current.yaw += dt * 0.55;
      }

      let currentPhase = 0;
      let sample: TempoSample;
      if (manualPhaseRef.current !== null) {
        currentPhase = manualPhaseRef.current;
        sample = {
          phase: currentPhase,
          phaseId: currentPhase > 0.85 ? 'top_pause' : currentPhase < 0.15 ? 'bottom_pause' : 'concentric',
          labelTR: `Manuel Kare · %${Math.round(currentPhase * 100)}`,
          cueTR: '360° döndürerek formu incele',
          accentHex: '#38bdf8',
          cycleProgress: currentPhase,
        };
      } else {
        if (playingRef.current) {
          animRef.current.elapsed += dt * speedRef.current;
        }
        sample = sampleTempoAtTime(animRef.current.elapsed, 1, timeline);
        currentPhase = sample.phase;
      }

      const { contraction } = sampleExercisePose3D(cfg.pattern, currentPhase);
      render3DCanvas(ctx, width, height, exercise, cameraRef.current, currentPhase, contraction, showMusclesRef.current, trajectory);

      if (now - animRef.current.lastUiSync > 95) {
        animRef.current.lastUiSync = now;
        setPhaseInfo(sample);
        if (manualPhaseRef.current === null) {
          setScrubberVal(Math.round(currentPhase * 100));
        }
      }

      raf = requestAnimationFrame(loop);
    };

    raf = requestAnimationFrame(loop);
    return () => {
      cancelAnimationFrame(raf);
      ro.disconnect();
    };
  }, [exercise, cfg.pattern, timeline, trajectory, mode2D]);

  const handlePointerDown = (e: React.PointerEvent<HTMLCanvasElement>) => {
    e.currentTarget.setPointerCapture(e.pointerId);
    dragRef.current = {
      active: true,
      x: e.clientX,
      y: e.clientY,
      yaw: cameraRef.current.yaw,
      pitch: cameraRef.current.pitch,
    };
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLCanvasElement>) => {
    if (!dragRef.current.active) return;
    const dx = e.clientX - dragRef.current.x;
    const dy = e.clientY - dragRef.current.y;
    cameraRef.current.yaw = dragRef.current.yaw - dx * 0.012;
    cameraRef.current.pitch = Math.max(-0.22, Math.min(1.15, dragRef.current.pitch + dy * 0.008));
  };

  const handlePointerUp = () => {
    dragRef.current.active = false;
  };

  const handleWheel = (e: React.WheelEvent<HTMLCanvasElement>) => {
    e.preventDefault();
    cameraRef.current.distance = Math.max(2.0, Math.min(5.2, cameraRef.current.distance + e.deltaY * 0.002));
  };

  const applyPreset = (key: '34' | 'side' | 'front' | 'top') => {
    const preset = CAMERA_PRESETS[key];
    cameraRef.current.yaw = preset.yaw;
    cameraRef.current.pitch = preset.pitch;
    setAutoRotate(false);
  };

  return (
    <div className="overflow-hidden rounded-2xl border border-[#232736] bg-[#090c14]">
      {/* Top toolbar */}
      <div className="flex flex-wrap items-center justify-between gap-1.5 border-b border-[#1d2230] px-2.5 py-2">
        <div className="flex items-center gap-1.5">
          <span className="inline-flex items-center gap-1 rounded-md bg-emerald-500/15 px-2 py-0.5 text-[10px] font-bold text-emerald-300">
            <Sparkles className="h-3 w-3" /> 3D Form
          </span>
          <span className="text-[10px] font-mono text-slate-400">Tempo {timeline.displayTempo}</span>
        </div>
        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={() => setShowMuscles((v) => !v)}
            className={`rounded-md border px-2 py-0.5 text-[10px] font-semibold transition ${
              showMuscles
                ? 'border-emerald-500/40 bg-emerald-500/15 text-emerald-300'
                : 'border-[#232736] bg-[#141824] text-slate-400'
            }`}
          >
            Kas
          </button>
          <button
            type="button"
            onClick={() => setMode2D((v) => !v)}
            className={`rounded-md border px-2 py-0.5 text-[10px] font-semibold transition ${
              mode2D
                ? 'border-sky-500/40 bg-sky-500/15 text-sky-300'
                : 'border-[#232736] bg-[#141824] text-slate-400 hover:text-slate-200'
            }`}
          >
            {mode2D ? '3D Model' : '2D Şema'}
          </button>
          {onExpand && (
            <button
              type="button"
              onClick={onExpand}
              className="flex h-6 w-6 items-center justify-center rounded-md border border-[#232736] bg-[#141824] text-slate-300 hover:border-emerald-500/40 hover:text-emerald-300"
              title="Tam Ekran 3D"
            >
              <Maximize2 className="h-3 w-3" />
            </button>
          )}
        </div>
      </div>

      {mode2D ? (
        <div className="p-2">
          <ExerciseAnimationSVG animationType={exercise.animationType} compact={compact} />
        </div>
      ) : (
        <>
          {/* 3D Canvas viewport */}
          <div ref={containerRef} className={`relative w-full select-none ${heightClass}`}>
            <canvas
              ref={canvasRef}
              onPointerDown={handlePointerDown}
              onPointerMove={handlePointerMove}
              onPointerUp={handlePointerUp}
              onPointerCancel={handlePointerUp}
              onWheel={handleWheel}
              className="h-full w-full cursor-grab touch-none active:cursor-grabbing"
            />
            {/* Phase badge overlay */}
            <div className="pointer-events-none absolute left-2.5 top-2.5 flex flex-col gap-1">
              <span
                className="inline-flex w-fit items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-[10px] font-bold backdrop-blur-md"
                style={{
                  borderColor: `${phaseInfo.accentHex}66`,
                  backgroundColor: 'rgba(9, 12, 20, 0.78)',
                  color: phaseInfo.accentHex,
                }}
              >
                <span
                  className="h-1.5 w-1.5 rounded-full"
                  style={{ backgroundColor: phaseInfo.accentHex }}
                />
                {phaseInfo.labelTR}
              </span>
              {!compact && (
                <span className="rounded-md bg-[#090c14]/75 px-2 py-0.5 text-[10px] text-slate-300 backdrop-blur-sm">
                  {phaseInfo.cueTR}
                </span>
              )}
            </div>

            {/* Drag hint */}
            <div className="pointer-events-none absolute bottom-2 right-2.5 rounded-md bg-[#090c14]/70 px-2 py-0.5 text-[9px] text-slate-400">
              Sürükle · 360° Döndür
            </div>
          </div>

          {/* Camera preset row */}
          <div className="flex flex-wrap items-center justify-between gap-1.5 border-t border-[#1d2230] px-2.5 py-1.5">
            <div className="flex items-center gap-1">
              {(['34', 'side', 'front', 'top'] as const).map((k) => (
                <button
                  key={k}
                  type="button"
                  onClick={() => applyPreset(k)}
                  className="rounded-md border border-[#232736] bg-[#141824] px-2 py-0.5 text-[10px] font-medium text-slate-300 hover:border-emerald-500/40 hover:text-emerald-300"
                >
                  {CAMERA_PRESETS[k].label}
                </button>
              ))}
              <button
                type="button"
                onClick={() => setAutoRotate((v) => !v)}
                className={`inline-flex items-center gap-1 rounded-md border px-2 py-0.5 text-[10px] font-medium transition ${
                  autoRotate
                    ? 'border-emerald-500/40 bg-emerald-500/15 text-emerald-300'
                    : 'border-[#232736] bg-[#141824] text-slate-400 hover:text-slate-200'
                }`}
              >
                <RotateCw className="h-2.5 w-2.5" /> Oto
              </button>
            </div>

            <div className="flex items-center gap-1">
              <button
                type="button"
                onClick={() => setSpeedIdx((i) => (i + 1) % SPEEDS.length)}
                className="rounded-md border border-[#232736] bg-[#141824] px-2 py-0.5 font-mono text-[10px] font-semibold text-slate-300 hover:border-emerald-500/40"
              >
                {SPEEDS[speedIdx]}×
              </button>
              <button
                type="button"
                onClick={() => {
                  setManualPhase(null);
                  setPlaying((v) => !v);
                }}
                className="flex h-6 w-6 items-center justify-center rounded-md border border-emerald-500/40 bg-emerald-500/15 text-emerald-300 hover:bg-emerald-500/25"
                title={playing ? 'Duraklat' : 'Oynat'}
              >
                {playing && manualPhase === null ? <Pause className="h-3 w-3" /> : <Play className="h-3 w-3" />}
              </button>
            </div>
          </div>

          {/* Interactive Phase Scrubber */}
          <div className="flex items-center gap-2 border-t border-[#1d2230] px-2.5 py-1.5">
            <span className="text-[9px] font-semibold uppercase tracking-wider text-slate-500">Faz</span>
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
              className="h-1.5 flex-1 cursor-pointer accent-emerald-400"
              aria-label="Hareket fazı"
            />
            <span className="w-8 text-right font-mono text-[10px] text-slate-400">%{scrubberVal}</span>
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
        heightClass={compact ? 'h-[210px]' : 'h-[270px]'}
        onExpand={() => setFullscreen(true)}
      />

      {fullscreen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-3 backdrop-blur-sm"
          onClick={() => setFullscreen(false)}
        >
          <div
            className="w-full max-w-3xl space-y-3 rounded-3xl border border-[#2a3145] bg-[#0b0f19] p-4 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-base font-bold text-white">{exercise.name} — 3D Form İnceleme</h3>
                <p className="text-xs text-slate-400">{exercise.breathing}</p>
              </div>
              <button
                type="button"
                onClick={() => setFullscreen(false)}
                className="rounded-xl border border-[#232736] bg-[#141824] p-2 text-slate-300 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <ViewerSurface exercise={exercise} compact={false} heightClass="h-[420px] sm:h-[500px]" />
            <div className="flex flex-wrap items-center gap-3 text-[11px] text-slate-400">
              <span className="inline-flex items-center gap-1.5">
                <span className="h-2.5 w-2.5 rounded-full bg-emerald-400" /> Birincil Kas (kasılmada mercan kırmızısı)
              </span>
              <span className="inline-flex items-center gap-1.5">
                <span className="h-2.5 w-2.5 rounded-full bg-orange-400" /> İkincil Kas
              </span>
              <span className="inline-flex items-center gap-1.5">
                <span className="h-0.5 w-4 border-t-2 border-dashed border-emerald-400" /> İdeal Hareket Yörüngesi
              </span>
            </div>
          </div>
        </div>
      )}
    </>
  );
};
