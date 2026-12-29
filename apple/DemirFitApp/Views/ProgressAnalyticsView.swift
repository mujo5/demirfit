import DemirFitCore
import SwiftUI

struct ProgressAnalyticsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var tab = 0 // 0 = Toparlanma, 1 = PR & Denge, 2 = Geçmiş

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Görünüm", selection: $tab) {
                        Text("Toparlanma").tag(0)
                        Text("PR & Denge").tag(1)
                        Text("Geçmiş").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }

                if tab == 0 {
                    let recovery = MuscleRecoveryEngine.calculateRecovery(sessions: store.sessions, catalog: store.catalog)
                    Section("Kas Toparlanma") {
                        ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { muscleId in
                            if let rec = recovery[muscleId] {
                                let barColor = rec.readinessPercent >= 80 ? DemirTheme.accent : (rec.readinessPercent >= 50 ? DemirTheme.warning : DemirTheme.danger)
                                VStack(spacing: 6) {
                                    HStack {
                                        Text(MuscleCatalog.labelsTR[muscleId] ?? muscleId)
                                            .font(.subheadline)
                                        Spacer()
                                        Text("%\(rec.readinessPercent)")
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(barColor)
                                    }
                                    ProgressView(value: Double(rec.readinessPercent), total: 100)
                                        .tint(barColor)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                } else if tab == 1 {
                    let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: store.sessions, catalog: store.catalog)
                    let balance = TrainingAnalyticsEngine.muscleBalance(from: volume)
                    Section("Denge") {
                        LabeledContent("İtiş / Çekiş", value: "\(String(format: "%.1f", balance.pushPullRatio)) (\(balance.pushPullStatusTR))")
                        LabeledContent("Ön / Arka Bacak", value: "\(String(format: "%.1f", balance.quadPosteriorRatio)) (\(balance.legStatusTR))")
                        Text(balance.coachSummaryTR).font(.footnote).foregroundStyle(.secondary)
                    }

                    let prs = MuscleVolumeEngine.personalRecords(sessions: store.sessions)
                    Section("Kişisel Rekorlar") {
                        if prs.isEmpty {
                            Text("İlk antrenmanını bitirdiğinde PR kayıtları burada görünür.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            ForEach(Array(prs.values.sorted(by: { $0.maxEstimated1RM > $1.maxEstimated1RM })), id: \.exerciseId) { pr in
                                LabeledContent(
                                    store.catalog.exerciseById[pr.exerciseId]?.name ?? pr.exerciseId,
                                    value: String(format: "%.1f kg 1RM", pr.maxEstimated1RM)
                                )
                            }
                        }
                    }

                    Section("Haftalık Hacim") {
                        ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { muscleId in
                            if let rec = volume[muscleId] {
                                LabeledContent(MuscleCatalog.labelsTR[muscleId] ?? muscleId, value: String(format: "%.1f set", rec.sets))
                            }
                        }
                    }
                } else {
                    let tonnage = TrainingAnalyticsEngine.tonnageSeries(sessions: store.sessions, limit: 6)
                    if !tonnage.isEmpty {
                        Section("Son Tonajlar") {
                            ForEach(tonnage.reversed()) { pt in
                                LabeledContent(pt.name, value: "\(Int(pt.tonnageKg)) kg")
                            }
                        }
                    }
                    if !store.cardioRecoveryLogs.isEmpty {
                        Section("Havuz, Sauna & Kardiyo") {
                            ForEach(store.cardioRecoveryLogs) { log in
                                LabeledContent(log.title, value: log.meters.map { "\($0) m" } ?? "\(log.durationMinutes) dk")
                                    .swipeActions {
                                        Button("Sil", role: .destructive) { store.deleteCardioRecoveryLog(id: log.id) }
                                    }
                            }
                        }
                    }
                    Section("Antrenmanlar (\(store.sessions.count))") {
                        if store.sessions.isEmpty {
                            Text("Henüz tamamlanan antrenman yok.").font(.footnote).foregroundStyle(.secondary)
                        } else {
                            ForEach(store.sessions.sorted(by: { $0.startedAt > $1.startedAt })) { s in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.name).font(.body.weight(.medium))
                                    Text("\(s.durationSeconds / 60) dk  ·  \(Int(s.totalTonnageKg)) kg  ·  \(s.estimatedCalories) kcal")
                                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                }
                                .swipeActions {
                                    Button("Sil", role: .destructive) { store.deleteSession(id: s.id) }
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("İlerleme")
        }
    }
}
