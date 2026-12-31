import type { AppState, Exercise, GymFacility, GymCheckIn, BloodPressureLog, WorkoutSession, BodyMeasurement } from '@/types/models';
import type { SwimSessionLog } from '@/engines/swimEngine';

export type JointGuard = 'shoulder' | 'lower_back' | 'knee' | 'wrist_elbow';

export const JOINT_GUARD_OPTIONS: Array<{ id: JointGuard; labelTR: string; shortTR: string }> = [
  { id: 'shoulder', labelTR: 'Omuz Koruma', shortTR: 'Omuz' },
  { id: 'lower_back', labelTR: 'Bel Koruma', shortTR: 'Bel' },
  { id: 'knee', labelTR: 'Diz Koruma', shortTR: 'Diz' },
  { id: 'wrist_elbow', labelTR: 'Bilek / Dirsek', shortTR: 'Bilek/Dirsek' },
];

export function getFlaggedJoints(exercise: Pick<Exercise, 'id'>): JointGuard[] {
  const id = exercise.id.toLowerCase();
  const flags: JointGuard[] = [];

  const isShoulderRehab =
    id.includes('face-pull') || id.includes('external-rotation') || id.includes('dead-bug');
  if (
    !isShoulderRehab &&
    (id.includes('overhead') ||
      id.includes('shoulder-press') ||
      id.includes('dip') ||
      id.includes('bench-press') ||
      id.includes('incline-') ||
      id.includes('upright') ||
      id.includes('lateral-raise'))
  ) {
    flags.push('shoulder');
  }

  if (
    id.includes('deadlift') ||
    id.includes('back-squat') ||
    id.includes('bent-over') ||
    id.includes('good-morning') ||
    id.includes('back-extension') ||
    id.includes('hyperextension') ||
    id.includes('barbell-row')
  ) {
    flags.push('lower_back');
  }

  if (
    id.includes('squat') ||
    id.includes('lunge') ||
    id.includes('split-squat') ||
    id.includes('leg-extension') ||
    id.includes('leg-press') ||
    id.includes('step-up') ||
    id.includes('jump')
  ) {
    flags.push('knee');
  }

  if (
    id.includes('skullcrusher') ||
    id.includes('ez-bar-curl') ||
    id.includes('barbell-curl') ||
    id.includes('overhead-extension') ||
    id.includes('push-up') ||
    id.includes('dip') ||
    id.includes('barbell-bench')
  ) {
    flags.push('wrist_elbow');
  }

  return flags;
}

export function isExerciseJointSafe(
  exercise: Pick<Exercise, 'id'>,
  activeGuards?: JointGuard[],
): boolean {
  if (!activeGuards || activeGuards.length === 0) return true;
  const set = new Set(activeGuards);
  return getFlaggedJoints(exercise).every((f) => !set.has(f));
}

export function getJointCautionTR(
  exercise: Pick<Exercise, 'id'>,
  activeGuards?: JointGuard[],
): string | null {
  if (!activeGuards || activeGuards.length === 0) return null;
  const set = new Set(activeGuards);
  const hits = getFlaggedJoints(exercise).filter((f) => set.has(f));
  if (hits.length === 0) return null;
  const labels = hits
    .map((h) => JOINT_GUARD_OPTIONS.find((o) => o.id === h)?.labelTR ?? h)
    .join(', ');
  return `${labels} aktif: bu hareket hassas ekleme yüksek yük bindirir.`;
}

// BLE GATT 0x2A37 Heart Rate Measurement Parser
export function parseBleHeartRateMeasurement(bytes: Uint8Array): number | null {
  if (bytes.length < 2) return null;
  const is16Bit = (bytes[0] & 0x01) !== 0;
  let bpm: number;
  if (is16Bit) {
    if (bytes.length < 3) return null;
    bpm = bytes[1] | (bytes[2] << 8);
  } else {
    bpm = bytes[1];
  }
  if (bpm < 30 || bpm > 240) return null;
  return bpm;
}

export function isWebBluetoothSupported(): boolean {
  return typeof navigator !== 'undefined' && 'bluetooth' in navigator;
}

export interface BleHrConnection {
  deviceName: string;
  disconnect: () => void;
}

export async function connectBleHeartRateMonitor(
  onBpm: (bpm: number) => void,
  onDisconnect?: () => void,
): Promise<BleHrConnection> {
  const nav = navigator as unknown as {
    bluetooth?: {
      requestDevice: (opts: unknown) => Promise<{
        name?: string;
        addEventListener: (ev: string, cb: () => void) => void;
        gatt?: {
          connected?: boolean;
          disconnect: () => void;
          connect: () => Promise<{
            getPrimaryService: (uuid: string | number) => Promise<{
              getCharacteristic: (uuid: string | number) => Promise<{
                startNotifications: () => Promise<unknown>;
                addEventListener: (ev: string, cb: (e: { target?: { value?: DataView } }) => void) => void;
              }>;
            }>;
          }>;
        };
      }>;
    };
  };
  if (!nav.bluetooth) {
    throw new Error('Bu tarayıcı Web Bluetooth desteklemiyor (Chrome/Edge/Android kullan).');
  }
  const device = await nav.bluetooth.requestDevice({
    filters: [{ services: [0x180d] }],
    optionalServices: [0x180f],
  });
  const server = await device.gatt?.connect();
  if (!server) throw new Error('Sensör bağlantısı kurulamadı.');
  const service = await server.getPrimaryService(0x180d);
  const char = await service.getCharacteristic(0x2a37);
  await char.startNotifications();
  char.addEventListener('characteristicvaluechanged', (ev) => {
    const view = ev.target?.value;
    if (!view) return;
    const arr = new Uint8Array(view.buffer, view.byteOffset, view.byteLength);
    const bpm = parseBleHeartRateMeasurement(arr);
    if (bpm !== null) onBpm(bpm);
  });
  device.addEventListener('gattserverdisconnected', () => {
    onDisconnect?.();
  });
  return {
    deviceName: device.name || 'BLE Nabız Sensörü',
    disconnect: () => {
      try {
        if (device.gatt?.connected) device.gatt.disconnect();
      } catch {
        // ignore
      }
    },
  };
}

// Universal iOS ↔ Web ↔ Android JSON Backup (demirfit-universal-v1)
export interface DemirFitUniversalBackupPayload {
  schemaVersion: 'demirfit-universal-v1';
  exportedAt: string;
  platform: 'web' | 'ios' | 'android';
  activeGymId: string;
  savedGyms: GymFacility[];
  sessions: WorkoutSession[];
  measurements: BodyMeasurement[];
  waterByDate: Record<string, number>;
  exerciseNotes: Record<string, string>;
  bloodPressureLogs: BloodPressureLog[];
  swimLogs: SwimSessionLog[];
  checkIns: GymCheckIn[];
  jointGuards: JointGuard[];
}

export function exportUniversalBackup(state: AppState): string {
  const payload: DemirFitUniversalBackupPayload = {
    schemaVersion: 'demirfit-universal-v1',
    exportedAt: new Date().toISOString(),
    platform: 'web',
    activeGymId: state.activeGymId,
    savedGyms: state.savedGyms,
    sessions: state.sessions,
    measurements: state.measurements,
    waterByDate: state.waterByDate,
    exerciseNotes: state.exerciseNotes,
    bloodPressureLogs: state.bloodPressureLogs,
    swimLogs: state.swimLogs ?? [],
    checkIns: state.checkIns ?? [],
    jointGuards: state.jointGuards ?? [],
  };
  return JSON.stringify(payload, null, 2);
}

export function parseUniversalOrLegacyBackup(rawJson: string, current: AppState): AppState | null {
  try {
    const parsed = JSON.parse(rawJson) as Record<string, unknown>;
    if (!parsed || typeof parsed !== 'object') return null;

    if (parsed.schemaVersion === 'demirfit-universal-v1') {
      const gyms = Array.isArray(parsed.savedGyms) && parsed.savedGyms.length > 0
        ? (parsed.savedGyms as GymFacility[])
        : current.savedGyms;
      const activeId = typeof parsed.activeGymId === 'string' && gyms.some((g) => g.id === parsed.activeGymId)
        ? parsed.activeGymId
        : gyms[0].id;
      const activeGym = gyms.find((g) => g.id === activeId) ?? gyms[0];
      return {
        ...current,
        activeGymId: activeGym.id,
        savedGyms: gyms,
        gymProfile: {
          preset: 'custom',
          name: activeGym.name,
          availableEquipmentIds: [...activeGym.availableEquipmentIds],
        },
        sessions: Array.isArray(parsed.sessions) ? (parsed.sessions as WorkoutSession[]) : current.sessions,
        measurements: Array.isArray(parsed.measurements) ? (parsed.measurements as BodyMeasurement[]) : current.measurements,
        waterByDate: (parsed.waterByDate && typeof parsed.waterByDate === 'object')
          ? (parsed.waterByDate as Record<string, number>)
          : current.waterByDate,
        exerciseNotes: (parsed.exerciseNotes && typeof parsed.exerciseNotes === 'object')
          ? (parsed.exerciseNotes as Record<string, string>)
          : current.exerciseNotes,
        bloodPressureLogs: Array.isArray(parsed.bloodPressureLogs)
          ? (parsed.bloodPressureLogs as BloodPressureLog[])
          : current.bloodPressureLogs,
        swimLogs: Array.isArray(parsed.swimLogs) ? (parsed.swimLogs as SwimSessionLog[]) : (current.swimLogs ?? []),
        checkIns: Array.isArray(parsed.checkIns) ? (parsed.checkIns as GymCheckIn[]) : (current.checkIns ?? []),
        jointGuards: Array.isArray(parsed.jointGuards) ? (parsed.jointGuards as JointGuard[]) : (current.jointGuards ?? []),
      };
    }

    if (Array.isArray(parsed.sessions)) {
      return {
        ...current,
        ...(parsed as Partial<AppState>),
      };
    }
    return null;
  } catch {
    return null;
  }
}

// Universal BarcodeDetector (Native Chrome/Android + MIT barcode-detector/ponyfill ZXing WASM for Safari/Firefox)
export interface UniversalBarcodeDetector {
  detect: (source: HTMLVideoElement | HTMLCanvasElement) => Promise<Array<{ rawValue?: string }>>;
}

export async function createUniversalBarcodeDetector(
  formats: string[] = ['qr_code'],
): Promise<UniversalBarcodeDetector> {
  const win = window as unknown as {
    BarcodeDetector?: new (opts?: { formats: string[] }) => UniversalBarcodeDetector;
  };
  if (typeof win.BarcodeDetector === 'function') {
    try {
      return new win.BarcodeDetector({ formats });
    } catch {
      // Fallback to ponyfill if requested format isn't supported natively
    }
  }
  const mod = await import('barcode-detector/ponyfill');
  return new mod.BarcodeDetector({ formats: formats as never }) as unknown as UniversalBarcodeDetector;
}
