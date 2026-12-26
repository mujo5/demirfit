import React, { useRef, useState } from 'react';
import {
  Building2,
  Check,
  Download,
  Home,
  RotateCcw,
  Trash2,
  Upload,
  Watch,
  Warehouse,
} from 'lucide-react';
import { EQUIPMENT, EQUIPMENT_CATEGORY_LABELS } from '@/data/catalog';
import { buildPresetProfile } from '@/engines/equipment';
import type { AppState, GymProfile, GymProfilePreset } from '@/types/models';

interface GymProfileViewProps {
  state: AppState;
  onUpdateProfile: (profile: GymProfile) => void;
  onLoadDemoData: () => void;
  onClearData: () => void;
  onImportState: (next: AppState) => void;
}

export const GymProfileView: React.FC<GymProfileViewProps> = ({
  state,
  onUpdateProfile,
  onLoadDemoData,
  onClearData,
  onImportState,
}) => {
  const fileRef = useRef<HTMLInputElement>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const availableSet = new Set(state.gymProfile.availableEquipmentIds);

  const toggleEquipment = (id: string) => {
    const next = new Set(availableSet);
    if (next.has(id)) next.delete(id);
    else next.add(id);
    onUpdateProfile({
      preset: 'custom',
      name: 'Özel Ekipman Profili',
      availableEquipmentIds: Array.from(next),
    });
  };

  const applyPreset = (preset: Exclude<GymProfilePreset, 'custom'>) => {
    onUpdateProfile(buildPresetProfile(preset));
    setNotice('Salon ekipman profili güncellendi.');
    setTimeout(() => setNotice(null), 2500);
  };

  const handleExport = () => {
    const blob = new Blob([JSON.stringify(state, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `demirfit-yedek-${new Date().toISOString().slice(0, 10)}.json`;
    a.click();
    URL.revokeObjectURL(url);
    setNotice('JSON yedek dosyası indirildi.');
    setTimeout(() => setNotice(null), 2500);
  };

  const handleImport = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const parsed = JSON.parse(String(reader.result)) as AppState;
        if (parsed && parsed.gymProfile && Array.isArray(parsed.sessions)) {
          onImportState(parsed);
          setNotice('Yedek başarıyla geri yüklendi.');
        } else {
          setNotice('Geçersiz yedek dosyası.');
        }
      } catch {
        setNotice('Dosya okunamadı.');
      }
      setTimeout(() => setNotice(null), 3000);
    };
    reader.readAsText(file);
  };

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-2xl font-bold text-white">Salon Ekipman Profili & Ayarlar</h1>
        <p className="text-xs text-slate-400">
          Kullandığın salondaki veya evindeki aletleri seç; programlar ve alternatif önerileri anında uyum sağlar.
        </p>
      </div>

      {notice && (
        <div className="rounded-xl border border-emerald-500/40 bg-emerald-500/15 px-4 py-2.5 text-xs font-medium text-emerald-200">
          {notice}
        </div>
      )}

      {/* Presets */}
      <div className="grid gap-3 md:grid-cols-3">
        {[
          {
            id: 'commercial' as const,
            title: 'Tam Donanımlı Salon',
            desc: 'Tüm makineler, kablolar, rack ve serbest ağırlıklar.',
            icon: Building2,
          },
          {
            id: 'medium' as const,
            title: 'Orta Boy / Site Salonu',
            desc: 'Temel makineler, kablolar, halter ve dambıl seti.',
            icon: Warehouse,
          },
          {
            id: 'home' as const,
            title: 'Ev & Minimal Ekipman',
            desc: 'Sadece dambıl, barfiks barı, direnç bandı ve mat.',
            icon: Home,
          },
        ].map((p) => {
          const Icon = p.icon;
          const active = state.gymProfile.preset === p.id;
          return (
            <button
              key={p.id}
              type="button"
              onClick={() => applyPreset(p.id)}
              className={`rounded-2xl border p-4 text-left transition ${
                active
                  ? 'border-emerald-400 bg-emerald-500/10'
                  : 'border-[#232736] bg-[#12141c] hover:border-[#343b52]'
              }`}
            >
              <div className="flex items-center justify-between">
                <Icon className={`h-5 w-5 ${active ? 'text-emerald-400' : 'text-slate-400'}`} />
                {active && (
                  <span className="flex items-center gap-1 rounded-full bg-emerald-500/20 px-2 py-0.5 text-[10px] font-bold text-emerald-300">
                    <Check className="h-3 w-3" /> Aktif
                  </span>
                )}
              </div>
              <h3 className="mt-3 text-sm font-bold text-white">{p.title}</h3>
              <p className="mt-1 text-xs text-slate-400">{p.desc}</p>
            </button>
          );
        })}
      </div>

      {/* Individual equipment toggles */}
      <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5">
        <div className="mb-4 flex items-center justify-between">
          <h2 className="text-sm font-bold text-white">
            Tek Tek Alet Seçimi ({state.gymProfile.availableEquipmentIds.length} / {EQUIPMENT.length})
          </h2>
          <span className="text-[11px] text-slate-400">{state.gymProfile.name}</span>
        </div>

        <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
          {EQUIPMENT.map((eq) => {
            const on = availableSet.has(eq.id);
            return (
              <button
                key={eq.id}
                type="button"
                onClick={() => toggleEquipment(eq.id)}
                className={`flex items-center justify-between rounded-xl border px-3 py-2.5 text-left transition ${
                  on
                    ? 'border-emerald-500/40 bg-emerald-500/10 text-white'
                    : 'border-[#232736] bg-[#0e1017] text-slate-400 hover:text-slate-200'
                }`}
              >
                <div>
                  <div className="text-xs font-semibold">{eq.name.split('(')[0].trim()}</div>
                  <div className="text-[10px] text-slate-500">{EQUIPMENT_CATEGORY_LABELS[eq.category]}</div>
                </div>
                <div className={`flex h-5 w-9 items-center rounded-full p-0.5 transition ${on ? 'bg-emerald-400 justify-end' : 'bg-[#252a3b] justify-start'}`}>
                  <div className="h-4 w-4 rounded-full bg-[#090a0f]" />
                </div>
              </button>
            );
          })}
        </div>
      </div>

      {/* Native Apple Watch setup info */}
      <div className="rounded-3xl border border-[#232736] bg-gradient-to-br from-[#121622] to-[#12141c] p-5">
        <div className="flex items-start gap-3">
          <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-2xl bg-emerald-500/15 text-emerald-400">
            <Watch className="h-5 w-5" />
          </div>
          <div className="space-y-1.5">
            <h3 className="text-sm font-bold text-white">Gerçek Apple Watch & iPhone Uygulaması (Native SwiftUI)</h3>
            <p className="text-xs leading-relaxed text-slate-400">
              Bu projenin <code className="rounded bg-[#1a1f2e] px-1.5 py-0.5 text-emerald-300">apple/</code> klasöründe
              tam native <strong className="text-slate-200">iOS 17 + watchOS 10 + HealthKit + Dynamic Island</strong> Xcode
              projesi hazırlandı. Mac&apos;ine ücretsiz Xcode kurup <code className="rounded bg-[#1a1f2e] px-1.5 py-0.5 text-emerald-300">xcodegen generate</code>{' '}
              çalıştırarak kendi iPhone ve Apple Watch&apos;una doğrudan yükleyebilirsin. Ayrıntılı Türkçe adımlar{' '}
              <code className="rounded bg-[#1a1f2e] px-1.5 py-0.5 text-slate-200">apple/README_XCODE.md</code> dosyasında.
            </p>
          </div>
        </div>
      </div>

      {/* Data Backup & Reset */}
      <div className="rounded-3xl border border-[#232736] bg-[#12141c] p-5">
        <h3 className="mb-3 text-sm font-bold text-white">Veri Yedekleme & Yönetim</h3>
        <div className="flex flex-wrap gap-2.5">
          <button
            type="button"
            onClick={handleExport}
            className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-3.5 py-2 text-xs font-semibold text-slate-200 hover:border-emerald-400/50 transition"
          >
            <Download className="h-3.5 w-3.5 text-emerald-400" />
            JSON Dışa Aktar
          </button>
          <button
            type="button"
            onClick={() => fileRef.current?.click()}
            className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-3.5 py-2 text-xs font-semibold text-slate-200 hover:border-emerald-400/50 transition"
          >
            <Upload className="h-3.5 w-3.5 text-sky-400" />
            JSON İçe Aktar
          </button>
          <input ref={fileRef} type="file" accept="application/json" onChange={handleImport} className="hidden" />
          <button
            type="button"
            onClick={() => {
              onLoadDemoData();
              setNotice('3 haftalık demo verileri yeniden yüklendi.');
              setTimeout(() => setNotice(null), 2500);
            }}
            className="flex items-center gap-1.5 rounded-xl border border-[#2a3042] bg-[#181b26] px-3.5 py-2 text-xs font-semibold text-slate-200 hover:border-amber-400/50 transition"
          >
            <RotateCcw className="h-3.5 w-3.5 text-amber-400" />
            Demo Verilerini Yükle
          </button>
          <button
            type="button"
            onClick={() => {
              onClearData();
              setNotice('Tüm antrenman ve beslenme kayıtları sıfırlandı.');
              setTimeout(() => setNotice(null), 2500);
            }}
            className="flex items-center gap-1.5 rounded-xl border border-rose-500/30 bg-rose-500/10 px-3.5 py-2 text-xs font-semibold text-rose-300 hover:bg-rose-500/20 transition"
          >
            <Trash2 className="h-3.5 w-3.5" />
            Tüm Verileri Temizle
          </button>
        </div>
      </div>
    </div>
  );
};
