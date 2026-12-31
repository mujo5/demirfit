import type { Exercise } from '@/types/models';

export type FormAnalysisMode = 'squat' | 'press' | 'hinge' | 'curl';

export const FORM_MODE_OPTIONS: Array<{ id: FormAnalysisMode; labelTR: string; shortTR: string }> = [
  { id: 'squat', labelTR: 'Squat / Bacak', shortTR: 'Squat' },
  { id: 'press', labelTR: 'Bench / İtiş', shortTR: 'İtiş' },
  { id: 'hinge', labelTR: 'RDL / Çekiş', shortTR: 'RDL' },
  { id: 'curl', labelTR: 'Biceps Curl', shortTR: 'Curl' },
];

export interface PosePoint2D {
  x: number;
  y: number;
  confidence?: number;
}

export interface FormFrameMetrics {
  primaryAngleDeg: number;
  repCount: number;
  phaseLabelTR: string;
  formCueTR: string;
  isGoodDepth: boolean;
  wristTrack: PosePoint2D[];
}

export function recommendedFormMode(exercise?: Pick<Exercise, 'animationType' | 'primaryMuscles'> | null): FormAnalysisMode {
  if (!exercise) return 'squat';
  const anim = exercise.animationType.toLowerCase();
  if (anim.includes('curl')) return 'curl';
  if (anim.includes('rdl') || anim.includes('row') || anim.includes('deadlift')) return 'hinge';
  if (anim.includes('press') || anim.includes('dip') || anim.includes('push')) return 'press';
  if (anim.includes('squat') || anim.includes('lunge') || anim.includes('leg_press')) return 'squat';
  if (exercise.primaryMuscles.includes('biceps')) return 'curl';
  if (exercise.primaryMuscles.includes('hamstrings') || exercise.primaryMuscles.includes('lats') || exercise.primaryMuscles.includes('upper_back')) return 'hinge';
  if (exercise.primaryMuscles.includes('chest') || exercise.primaryMuscles.includes('triceps') || exercise.primaryMuscles.includes('front_delts')) return 'press';
  return 'squat';
}

export function angleDegrees(a: PosePoint2D, vertex: PosePoint2D, c: PosePoint2D): number {
  const v1x = a.x - vertex.x;
  const v1y = a.y - vertex.y;
  const v2x = c.x - vertex.x;
  const v2y = c.y - vertex.y;
  const m1 = Math.hypot(v1x, v1y);
  const m2 = Math.hypot(v2x, v2y);
  if (m1 < 1e-6 || m2 < 1e-6) return 0;
  const cos = Math.max(-1, Math.min(1, (v1x * v2x + v1y * v2y) / (m1 * m2)));
  return (Math.acos(cos) * 180) / Math.PI;
}

export class LiveFormRepCounter {
  repCount = 0;
  inBottomPhase = false;
  lowestAngleInRep = 180;
  wristTrack: PosePoint2D[] = [];
  private readonly maxTrack = 45;

  reset(): void {
    this.repCount = 0;
    this.inBottomPhase = false;
    this.lowestAngleInRep = 180;
    this.wristTrack = [];
  }

  process(params: {
    mode: FormAnalysisMode;
    shoulder?: PosePoint2D | null;
    elbow?: PosePoint2D | null;
    wrist?: PosePoint2D | null;
    hip?: PosePoint2D | null;
    knee?: PosePoint2D | null;
    ankle?: PosePoint2D | null;
  }): FormFrameMetrics {
    const { mode, shoulder, elbow, wrist, hip, knee, ankle } = params;
    if (wrist) {
      this.wristTrack.push(wrist);
      if (this.wristTrack.length > this.maxTrack) {
        this.wristTrack.shift();
      }
    }

    let angle = 180;
    let bottomThreshold = 105;
    let topThreshold = 155;
    let goodDepthThreshold = 95;
    let cueLow = 'İyi derinlik, şimdi güçlü kalk!';
    let cueHigh = 'Kontrollü in, karın sıkı.';

    if (mode === 'squat' && hip && knee && ankle) {
      angle = angleDegrees(hip, knee, ankle);
      bottomThreshold = 110;
      topThreshold = 155;
      goodDepthThreshold = 95;
      cueLow = 'Paralel altı harika — topuktan it!';
      cueHigh = 'Dizleri dışa açarak kontrollü in.';
    } else if (mode === 'press' && shoulder && elbow && wrist) {
      angle = angleDegrees(shoulder, elbow, wrist);
      bottomThreshold = 100;
      topThreshold = 155;
      goodDepthThreshold = 90;
      cueLow = 'Göğüste kontrol — dirsekleri kilitlemeden it!';
      cueHigh = 'Dirsekler 45–60°, kontrollü indir.';
    } else if (mode === 'hinge' && shoulder && hip && knee) {
      angle = angleDegrees(shoulder, hip, knee);
      bottomThreshold = 115;
      topThreshold = 160;
      goodDepthThreshold = 105;
      cueLow = 'Kalçayı ileri iterek sırtı düz kaldır!';
      cueHigh = 'Omurga düz, kalçayı geriye menteşele.';
    } else if (mode === 'curl' && shoulder && elbow && wrist) {
      angle = angleDegrees(shoulder, elbow, wrist);
      bottomThreshold = 65;
      topThreshold = 145;
      goodDepthThreshold = 55;
      cueLow = 'Zirvede 1 sn sık, yavaşça indir!';
      cueHigh = 'Dirseği gövdede sabitle, savurma.';
    }

    if (angle < this.lowestAngleInRep) this.lowestAngleInRep = angle;

    let phaseLabelTR = 'HAZIR';
    if (!this.inBottomPhase && angle <= bottomThreshold) {
      this.inBottomPhase = true;
      phaseLabelTR = 'DİP / GERİLİM';
    } else if (this.inBottomPhase && angle >= topThreshold) {
      this.repCount += 1;
      this.inBottomPhase = false;
      this.lowestAngleInRep = 180;
      phaseLabelTR = 'TEKRAR ✓';
    } else if (this.inBottomPhase) {
      phaseLabelTR = 'KALKIŞ';
    } else {
      phaseLabelTR = 'İNİŞ / HAZIR';
    }

    const isGoodDepth = this.lowestAngleInRep <= goodDepthThreshold || angle <= goodDepthThreshold;
    return {
      primaryAngleDeg: Math.round(angle),
      repCount: this.repCount,
      phaseLabelTR,
      formCueTR: this.inBottomPhase ? cueLow : cueHigh,
      isGoodDepth,
      wristTrack: [...this.wristTrack],
    };
  }
}
