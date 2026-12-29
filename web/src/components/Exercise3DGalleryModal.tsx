import React, { useMemo, useState } from 'react';
import { X } from 'lucide-react';
import { ALL_MUSCLES, EQUIPMENT_MAP, MUSCLE_LABELS } from '@/data/catalog';
import { ExerciseAnimationSVG } from '@/components/ExerciseAnimationSVG';
import type { Exercise, MuscleId } from '@/types/models';

interface Exercise3DGalleryModalProps {
  exercises: Exercise[];
  onClose: () => void;
  onSelectExercise: (exerciseId: string) => void;
}

export const Exercise3DGalleryModal: React.FC<Exercise3DGalleryModalProps> = ({
  exercises,
  onClose,
  onSelectExercise,
}) => {
  const [muscleFilter, setMuscleFilter] = useState<MuscleId | 'all'>('all');

  const filtered = useMemo(() => {
    if (muscleFilter === 'all') return exercises;
    return exercises.filter((ex) => ex.primaryMuscles.includes(muscleFilter));
  }, [exercises, muscleFilter]);

  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/85 backdrop-blur-sm sm:items-center sm:p-4">
      <div className="flex max-h-[92vh] w-full max-w-5xl flex-col overflow-hidden rounded-t-2xl border border-white/[0.08] bg-[#141418] sm:rounded-2xl">
        <div className="flex items-center justify-between gap-3 border-b border-white/[0.08] px-5 py-4">
          <div>
            <h2 className="text-base font-semibold text-white">3D Denetim Galerisi</h2>
            <p className="text-xs text-zinc-500">
              {filtered.length} hareket · Önizlemeye tıklayıp interaktif 3D sahneyi aç
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Kapat"
            className="rounded-lg border border-white/[0.08] bg-[#0c0c0f] p-2 text-zinc-400 hover:border-white/20 hover:text-white"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="flex gap-1.5 overflow-x-auto border-b border-white/[0.06] px-5 py-3">
          <button
            type="button"
            onClick={() => setMuscleFilter('all')}
            className={`shrink-0 rounded-full px-3 py-1 text-xs font-medium transition ${
              muscleFilter === 'all'
                ? 'bg-emerald-500 text-black'
                : 'bg-[#0c0c0f] text-zinc-400 hover:text-white'
            }`}
          >
            Tümü ({exercises.length})
          </button>
          {ALL_MUSCLES.map((m) => (
            <button
              key={m}
              type="button"
              onClick={() => setMuscleFilter(m)}
              className={`shrink-0 rounded-full px-3 py-1 text-xs font-medium transition ${
                muscleFilter === m
                  ? 'bg-emerald-500 text-black'
                  : 'bg-[#0c0c0f] text-zinc-400 hover:text-white'
              }`}
            >
              {MUSCLE_LABELS[m]}
            </button>
          ))}
        </div>

        <div className="grid flex-1 grid-cols-1 gap-3 overflow-y-auto p-5 sm:grid-cols-2 lg:grid-cols-3">
          {filtered.map((ex) => {
            const eq = EQUIPMENT_MAP[ex.equipmentId];
            return (
              <button
                key={ex.id}
                type="button"
                onClick={() => {
                  onClose();
                  onSelectExercise(ex.id);
                }}
                className="group flex flex-col overflow-hidden rounded-xl border border-white/[0.08] bg-[#0c0c0f] text-left transition hover:border-emerald-500/50"
              >
                <div className="pointer-events-none bg-[#09090b] p-2">
                  <ExerciseAnimationSVG animationType={ex.animationType} compact />
                </div>
                <div className="flex flex-1 flex-col justify-between p-3">
                  <div>
                    <p className="text-[11px] text-zinc-500">
                      {eq?.name.split('(')[0].trim() ?? ex.equipmentId}
                    </p>
                    <h3 className="mt-0.5 text-sm font-medium text-white group-hover:text-emerald-400 transition">
                      {ex.name}
                    </h3>
                  </div>
                  <div className="mt-2 flex flex-wrap gap-1">
                    {ex.primaryMuscles.map((m) => (
                      <span
                        key={m}
                        className="rounded bg-white/[0.06] px-1.5 py-0.5 text-[10px] text-zinc-300"
                      >
                        {MUSCLE_LABELS[m]}
                      </span>
                    ))}
                  </div>
                </div>
              </button>
            );
          })}
        </div>
      </div>
    </div>
  );
};
