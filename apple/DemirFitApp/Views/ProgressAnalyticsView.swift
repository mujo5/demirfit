import DemirFitCore
import SwiftUI

struct ProgressAnalyticsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Live Muscle Recovery Bars
                    let recovery = MuscleRecoveryEngine.calculateRecovery(sessions: store.sessions, catalog: store.catalog)
                    DemirCard(accentGlow: DemirTheme.emerald) {
                        DemirSectionHeader(eyebrow: "Hazırlık Haritası", title: "Canlı Kas Toparlanma (%)")
                        VStack(spacing: 8) {
                            ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { muscleId in
                                if let rec = recovery[muscleId] {
                                    let barColor = rec.readinessPercent >= 80 ? DemirTheme.emerald : (rec.readinessPercent >= 50 ? DemirTheme.amber : DemirTheme.coral)
                                    VStack(spacing: 4) {
                                        HStack {
                                            Text(MuscleCatalog.labelsTR[muscleId] ?? muscleId)
                                                .font(.caption.bold())
                                                .foregroundStyle(.white)
                                            Spacer()
                                            Text("%\(rec.readinessPercent) · \(rec.statusTR)")
                                                .font(.caption2.monospacedDigit())
                                                .foregroundStyle(barColor)
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                RoundedRectangle(cornerRadius: 4)
                                                    .fill(Color.white.opacity(0.08))
                                                RoundedRectangle(cornerRadius: 4)
                                                    .fill(barColor)
                                                    .frame(width: geo.size.width * CGFloat(rec.readinessPercent) / 100.0)
                                            }
                                        }
                                        .frame(height: 6)
                                    }
                                }
                            }
                        }
                    }

                    // Muscle Balance
                    let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: store.sessions, catalog: store.catalog)
                    let balance = TrainingAnalyticsEngine.muscleBalance(from: volume)
                    DemirCard {
                        DemirSectionHeader(eyebrow: "Denge Analizi", title: "İtiş / Çekiş & Bacak Oranı")
                        HStack(spacing: 10) {
                            balanceTile("İtiş / Çekiş", String(format: "%.1f", balance.pushPullRatio), balance.pushPullStatusTR)
                            balanceTile("Ön / Arka Bacak", String(format: "%.1f", balance.quadPosteriorRatio), balance.legStatusTR)
                        }
                        Text(balance.coachSummaryTR)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // Tonnage Series
                    let tonnage = TrainingAnalyticsEngine.tonnageSeries(sessions: store.sessions, limit: 6)
                    if !tonnage.isEmpty {
                        DemirCard {
                            DemirSectionHeader(eyebrow: "Kuvvet Trendi", title: "Son Seans Tonajları (kg)")
                            ForEach(tonnage.reversed()) { pt in
                                HStack {
                                    Text(pt.name).font(.subheadline).foregroundStyle(.white)
                                    Spacer()
                                    Text("\(Int(pt.tonnageKg)) kg · \(pt.workingSets) set")
                                        .font(.caption.bold().monospacedDigit())
                                        .foregroundStyle(DemirTheme.cyan)
                                }
                                .padding(10)
                                .background(DemirTheme.cardElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }

                    // Weekly Volume
                    DemirCard {
                        DemirSectionHeader(eyebrow: "Son 7 Gün", title: "Haftalık Kas Hacmi")
                        ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { muscleId in
                            if let rec = volume[muscleId] {
                                HStack {
                                    Text(MuscleCatalog.labelsTR[muscleId] ?? muscleId).font(.caption).foregroundStyle(.white)
                                    Spacer()
                                    Text("\(String(format: "%.1f", rec.sets)) set")
                                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                    Text(rec.status.rawValue)
                                        .font(.system(size: 10, weight: .bold))
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background((rec.status == .optimal ? DemirTheme.emerald : Color.white).opacity(0.14))
                                        .foregroundStyle(rec.status == .optimal ? DemirTheme.emerald : .secondary)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    // Personal Records
                    let prs = MuscleVolumeEngine.personalRecords(sessions: store.sessions)
                    DemirCard(accentGlow: DemirTheme.amber) {
                        DemirSectionHeader(eyebrow: "Rekorlar", title: "Kişisel Rekorlar (PR)")
                        if prs.isEmpty {
                            Text("İlk antrenmanını bitirdiğinde PR'ların burada görünecek.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(Array(prs.values.sorted(by: { $0.maxEstimated1RM > $1.maxEstimated1RM })), id: \.exerciseId) { pr in
                                HStack {
                                    Text(store.catalog.exerciseById[pr.exerciseId]?.name ?? pr.exerciseId)
                                        .font(.subheadline.bold()).foregroundStyle(.white)
                                    Spacer()
                                    VStack(alignment: .trailing) {
                                        Text("\(String(format: "%.1f", pr.maxEstimated1RM)) kg 1RM")
                                            .font(.caption.bold().monospacedDigit())
                                            .foregroundStyle(DemirTheme.emerald)
                                        Text("\(String(format: "%.1f", pr.maxWeightKg)) × \(pr.maxWeightReps)")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(10)
                                .background(DemirTheme.cardElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }

                    // Cardio / Recovery Logs
                    if !store.cardioRecoveryLogs.isEmpty {
                        DemirCard {
                            DemirSectionHeader(eyebrow: "Toparlanma", title: "Havuz, Sauna, Reformer & Tabata")
                            ForEach(store.cardioRecoveryLogs) { log in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(log.title).font(.subheadline.bold()).foregroundStyle(.white)
                                        Text("\(log.dateKey) · \(log.durationMinutes) dk")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(log.meters.map { "\($0) m" } ?? "\(log.calories) kcal")
                                        .font(.caption.bold().monospacedDigit()).foregroundStyle(DemirTheme.cyan)
                                    Button(role: .destructive) {
                                        store.deleteCardioRecoveryLog(id: log.id)
                                    } label: {
                                        Image(systemName: "trash").font(.caption2).foregroundStyle(DemirTheme.coral)
                                    }
                                }
                                .padding(10)
                                .background(DemirTheme.cardElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }

                    // History
                    if !store.sessions.isEmpty {
                        DemirCard {
                            DemirSectionHeader(eyebrow: "Kayıtlar", title: "Antrenman Geçmişi (\(store.sessions.count))")
                            ForEach(store.sessions.sorted(by: { $0.startedAt > $1.startedAt })) { s in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.name).font(.subheadline.bold()).foregroundStyle(.white)
                                        Text("\(s.durationSeconds / 60) dk · \(Int(s.totalTonnageKg)) kg · \(s.estimatedCalories) kcal")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteSession(id: s.id)
                                    } label: {
                                        Image(systemName: "trash").font(.caption2).foregroundStyle(DemirTheme.coral)
                                    }
                                }
                                .padding(10)
                                .background(DemirTheme.cardElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                }
                .padding()
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("İlerleme & PR")
        }
    }

    private func balanceTile(_ label: String, _ ratio: String, _ status: String) -> some View {
        let ok = status == "Dengeli"
        return VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Text(ratio).font(.title3.bold().monospacedDigit()).foregroundStyle(.white)
            Text(status)
                .font(.caption2.bold())
                .foregroundStyle(ok ? DemirTheme.emerald : DemirTheme.amber)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DemirTheme.cardElevated)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
