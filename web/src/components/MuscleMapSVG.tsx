import React from 'react';
import { MUSCLE_LABELS } from '@/data/catalog';
import type { MuscleId } from '@/types/models';
import type { MuscleRecoveryInfo } from '@/engines/recovery';
import type { MuscleVolumeInfo } from '@/engines/volume';

interface MuscleMapSVGProps {
  mode: 'highlight' | 'heatmap' | 'recovery';
  primaryMuscles?: MuscleId[];
  secondaryMuscles?: MuscleId[];
  volumeMap?: Record<MuscleId, MuscleVolumeInfo>;
  recoveryMap?: Record<MuscleId, MuscleRecoveryInfo>;
  selectedMuscle?: MuscleId | null;
  onSelectMuscle?: (muscle: MuscleId) => void;
  compact?: boolean;
}

function getHeatmapColor(sets: number): string {
  if (sets === 0) return '#232838';
  if (sets < 4) return '#1e3a5f'; // Eksik
  if (sets < 8) return '#0f766e'; // Bakım
  if (sets <= 18) return '#34d399'; // Optimal
  return '#fb923c'; // Yüksek
}

function getRecoveryColor(pct: number): string {
  if (pct >= 85) return '#34d399'; // Hazır
  if (pct >= 65) return '#0d9488'; // İyi
  if (pct >= 45) return '#fbbf24'; // Toparlanıyor
  return '#f43f5e'; // Yorgun
}

export const MuscleMapSVG: React.FC<MuscleMapSVGProps> = ({
  mode,
  primaryMuscles = [],
  secondaryMuscles = [],
  volumeMap,
  recoveryMap,
  selectedMuscle,
  onSelectMuscle,
  compact = false,
}) => {
  const primarySet = new Set(primaryMuscles);
  const secondarySet = new Set(secondaryMuscles);

  const fillFor = (m: MuscleId): string => {
    if (mode === 'highlight') {
      if (primarySet.has(m)) return '#34d399';
      if (secondarySet.has(m)) return '#fb923c';
      return '#232838';
    }
    if (mode === 'recovery') {
      const pct = recoveryMap?.[m]?.readinessPercent ?? 100;
      return getRecoveryColor(pct);
    }
    const sets = volumeMap?.[m]?.sets ?? 0;
    return getHeatmapColor(sets);
  };

  const strokeFor = (m: MuscleId): string =>
    selectedMuscle === m ? '#ffffff' : 'rgba(9,10,15,0.65)';

  const strokeWidthFor = (m: MuscleId): number => (selectedMuscle === m ? 2.2 : 1);

  const interactiveProps = (m: MuscleId) => ({
    fill: fillFor(m),
    stroke: strokeFor(m),
    strokeWidth: strokeWidthFor(m),
    className: onSelectMuscle ? 'cursor-pointer transition-all duration-200 hover:brightness-125' : 'transition-colors duration-200',
    onClick: onSelectMuscle ? () => onSelectMuscle(m) : undefined,
    'aria-label': MUSCLE_LABELS[m],
  });

  return (
    <div className={`flex flex-col items-center ${compact ? 'gap-2' : 'gap-3'}`}>
      <div className={`grid w-full grid-cols-2 ${compact ? 'gap-2 max-w-[260px]' : 'gap-4 max-w-[380px]'}`}>
        {/* FRONT VIEW */}
        <div className="flex flex-col items-center">
          <span className="mb-1 text-[10px] font-semibold uppercase tracking-widest text-slate-500">
            Ön
          </span>
          <svg viewBox="0 0 140 270" className="w-full h-auto drop-shadow">
            {/* Silhouette Head & Neck */}
            <circle cx="70" cy="24" r="15" fill="#1a1e2b" stroke="#2d3448" strokeWidth="1" />
            <rect x="62" y="38" width="16" height="12" rx="4" fill="#1a1e2b" />
            {/* Front & Side Delts */}
            <ellipse cx="38" cy="60" rx="11" ry="12" {...interactiveProps('side_delts')}>
              <title>{MUSCLE_LABELS.side_delts}</title>
            </ellipse>
            <ellipse cx="102" cy="60" rx="11" ry="12" {...interactiveProps('side_delts')}>
              <title>{MUSCLE_LABELS.side_delts}</title>
            </ellipse>
            <path d="M44 50 Q52 46 57 54 L50 67 Q42 63 44 50Z" {...interactiveProps('front_delts')}>
              <title>{MUSCLE_LABELS.front_delts}</title>
            </path>
            <path d="M96 50 Q88 46 83 54 L90 67 Q98 63 96 50Z" {...interactiveProps('front_delts')}>
              <title>{MUSCLE_LABELS.front_delts}</title>
            </path>

            {/* Upper Chest */}
            <path d="M51 54 Q70 50 89 54 L87 65 Q70 62 53 65Z" {...interactiveProps('upper_chest')}>
              <title>{MUSCLE_LABELS.upper_chest}</title>
            </path>
            {/* Chest */}
            <path d="M47 64 Q59 62 69 65 L68 86 Q55 88 46 79Z" {...interactiveProps('chest')}>
              <title>{MUSCLE_LABELS.chest}</title>
            </path>
            <path d="M93 64 Q81 62 71 65 L72 86 Q85 88 94 79Z" {...interactiveProps('chest')}>
              <title>{MUSCLE_LABELS.chest}</title>
            </path>

            {/* Biceps */}
            <ellipse cx="33" cy="86" rx="8.5" ry="18" transform="rotate(8 33 86)" {...interactiveProps('biceps')}>
              <title>{MUSCLE_LABELS.biceps}</title>
            </ellipse>
            <ellipse cx="107" cy="86" rx="8.5" ry="18" transform="rotate(-8 107 86)" {...interactiveProps('biceps')}>
              <title>{MUSCLE_LABELS.biceps}</title>
            </ellipse>

            {/* Forearms */}
            <path d="M23 105 L36 105 L31 142 L20 140Z" {...interactiveProps('forearms')}>
              <title>{MUSCLE_LABELS.forearms}</title>
            </path>
            <path d="M104 105 L117 105 L120 140 L109 142Z" {...interactiveProps('forearms')}>
              <title>{MUSCLE_LABELS.forearms}</title>
            </path>

            {/* Hands silhouette */}
            <ellipse cx="24" cy="149" rx="5.5" ry="7" fill="#1a1e2b" />
            <ellipse cx="116" cy="149" rx="5.5" ry="7" fill="#1a1e2b" />

            {/* Abs */}
            <rect x="59" y="88" width="22" height="14" rx="4" {...interactiveProps('abs')}>
              <title>{MUSCLE_LABELS.abs}</title>
            </rect>
            <rect x="59" y="103" width="22" height="14" rx="4" {...interactiveProps('abs')}>
              <title>{MUSCLE_LABELS.abs}</title>
            </rect>
            <rect x="60" y="118" width="20" height="15" rx="5" {...interactiveProps('abs')}>
              <title>{MUSCLE_LABELS.abs}</title>
            </rect>

            {/* Obliques */}
            <path d="M47 85 L58 88 L58 128 L49 124Z" {...interactiveProps('obliques')}>
              <title>{MUSCLE_LABELS.obliques}</title>
            </path>
            <path d="M93 85 L82 88 L82 128 L91 124Z" {...interactiveProps('obliques')}>
              <title>{MUSCLE_LABELS.obliques}</title>
            </path>

            {/* Pelvis base */}
            <path d="M49 129 Q70 143 91 129 L88 148 Q70 156 52 148Z" fill="#1a1e2b" stroke="#2d3448" strokeWidth="1" />

            {/* Quads */}
            <path d="M47 142 L68 152 L65 202 L50 200 Q43 172 47 142Z" {...interactiveProps('quads')}>
              <title>{MUSCLE_LABELS.quads}</title>
            </path>
            <path d="M93 142 L72 152 L75 202 L90 200 Q97 172 93 142Z" {...interactiveProps('quads')}>
              <title>{MUSCLE_LABELS.quads}</title>
            </path>

            {/* Knees */}
            <ellipse cx="57" cy="206" rx="7" ry="6" fill="#1a1e2b" />
            <ellipse cx="83" cy="206" rx="7" ry="6" fill="#1a1e2b" />

            {/* Calves (front lower leg) */}
            <path d="M50 212 L64 212 L61 250 L53 250Z" {...interactiveProps('calves')}>
              <title>{MUSCLE_LABELS.calves}</title>
            </path>
            <path d="M76 212 L90 212 L87 250 L79 250Z" {...interactiveProps('calves')}>
              <title>{MUSCLE_LABELS.calves}</title>
            </path>
            {/* Feet */}
            <ellipse cx="55" cy="256" rx="9" ry="5" fill="#1a1e2b" />
            <ellipse cx="85" cy="256" rx="9" ry="5" fill="#1a1e2b" />
          </svg>
        </div>

        {/* BACK VIEW */}
        <div className="flex flex-col items-center">
          <span className="mb-1 text-[10px] font-semibold uppercase tracking-widest text-slate-500">
            Arka
          </span>
          <svg viewBox="0 0 140 270" className="w-full h-auto drop-shadow">
            {/* Head & Neck */}
            <circle cx="70" cy="24" r="15" fill="#1a1e2b" stroke="#2d3448" strokeWidth="1" />
            <rect x="62" y="38" width="16" height="12" rx="4" fill="#1a1e2b" />

            {/* Upper Back & Traps */}
            <path d="M54 47 L86 47 L92 78 L70 92 L48 78Z" {...interactiveProps('upper_back')}>
              <title>{MUSCLE_LABELS.upper_back}</title>
            </path>

            {/* Rear Delts */}
            <ellipse cx="40" cy="60" rx="10" ry="11" {...interactiveProps('rear_delts')}>
              <title>{MUSCLE_LABELS.rear_delts}</title>
            </ellipse>
            <ellipse cx="100" cy="60" rx="10" ry="11" {...interactiveProps('rear_delts')}>
              <title>{MUSCLE_LABELS.rear_delts}</title>
            </ellipse>

            {/* Lats */}
            <path d="M46 74 L68 90 L66 116 L51 112 L43 89Z" {...interactiveProps('lats')}>
              <title>{MUSCLE_LABELS.lats}</title>
            </path>
            <path d="M94 74 L72 90 L74 116 L89 112 L97 89Z" {...interactiveProps('lats')}>
              <title>{MUSCLE_LABELS.lats}</title>
            </path>

            {/* Lower Back */}
            <path d="M55 112 L70 116 L85 112 L84 134 L56 134Z" {...interactiveProps('lower_back')}>
              <title>{MUSCLE_LABELS.lower_back}</title>
            </path>

            {/* Triceps */}
            <ellipse cx="33" cy="87" rx="8.5" ry="18" transform="rotate(8 33 87)" {...interactiveProps('triceps')}>
              <title>{MUSCLE_LABELS.triceps}</title>
            </ellipse>
            <ellipse cx="107" cy="87" rx="8.5" ry="18" transform="rotate(-8 107 87)" {...interactiveProps('triceps')}>
              <title>{MUSCLE_LABELS.triceps}</title>
            </ellipse>

            {/* Forearms */}
            <path d="M23 105 L36 105 L31 142 L20 140Z" {...interactiveProps('forearms')}>
              <title>{MUSCLE_LABELS.forearms}</title>
            </path>
            <path d="M104 105 L117 105 L120 140 L109 142Z" {...interactiveProps('forearms')}>
              <title>{MUSCLE_LABELS.forearms}</title>
            </path>
            <ellipse cx="24" cy="149" rx="5.5" ry="7" fill="#1a1e2b" />
            <ellipse cx="116" cy="149" rx="5.5" ry="7" fill="#1a1e2b" />

            {/* Glutes */}
            <path d="M48 134 Q60 130 69 136 L69 162 Q52 167 46 150Z" {...interactiveProps('glutes')}>
              <title>{MUSCLE_LABELS.glutes}</title>
            </path>
            <path d="M92 134 Q80 130 71 136 L71 162 Q88 167 94 150Z" {...interactiveProps('glutes')}>
              <title>{MUSCLE_LABELS.glutes}</title>
            </path>

            {/* Hamstrings */}
            <path d="M48 160 L67 163 L65 204 L51 203Z" {...interactiveProps('hamstrings')}>
              <title>{MUSCLE_LABELS.hamstrings}</title>
            </path>
            <path d="M92 160 L73 163 L75 204 L89 203Z" {...interactiveProps('hamstrings')}>
              <title>{MUSCLE_LABELS.hamstrings}</title>
            </path>

            {/* Calves */}
            <path d="M49 209 Q57 206 65 209 L62 248 L52 248Z" {...interactiveProps('calves')}>
              <title>{MUSCLE_LABELS.calves}</title>
            </path>
            <path d="M75 209 Q83 206 91 209 L88 248 L78 248Z" {...interactiveProps('calves')}>
              <title>{MUSCLE_LABELS.calves}</title>
            </path>
            <ellipse cx="55" cy="256" rx="9" ry="5" fill="#1a1e2b" />
            <ellipse cx="85" cy="256" rx="9" ry="5" fill="#1a1e2b" />
          </svg>
        </div>
      </div>

      {/* Legend */}
      {mode === 'highlight' ? (
        <div className="flex flex-wrap items-center justify-center gap-3 text-[11px] text-slate-400">
          <span className="flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-full bg-emerald-400" />
            Ana Hedef
          </span>
          <span className="flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-full bg-orange-400" />
            Yardımcı Kas
          </span>
        </div>
      ) : mode === 'recovery' ? (
        <div className="flex flex-wrap items-center justify-center gap-2.5 text-[10px] text-slate-400">
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#34d399]" />Hazır (%85+)</span>
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#0d9488]" />İyi (%65–84)</span>
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#fbbf24]" />Toparlanıyor (%45–64)</span>
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#f43f5e]" />Yorgun (&lt;%45)</span>
        </div>
      ) : (
        <div className="flex flex-wrap items-center justify-center gap-2.5 text-[10px] text-slate-400">
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#232838]" />0 set</span>
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#1e3a5f]" />Eksik (&lt;4)</span>
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#0f766e]" />Bakım (4–7)</span>
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#34d399]" />Optimal (8–18)</span>
          <span className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-sm bg-[#fb923c]" />Yüksek (18+)</span>
        </div>
      )}
    </div>
  );
};
