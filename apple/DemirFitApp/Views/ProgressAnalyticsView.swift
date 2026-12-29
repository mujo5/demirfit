import DemirFitCore
import SwiftUI

struct ProgressAnalyticsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationStack {
            List {
                let recovery = MuscleRecoveryEngine.calculateRecovery(sessions: store.sessions, catalog: store.catalog)
                Section("Canlı Kas Toparlanma (%)") {
                    ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { muscleId in
                        if let rec = recovery[muscleId] {
                            HStack {
                                Text(MuscleCatalog.labelsTR[muscleId] ?? muscleId)
                                Spacer()
                                Text("%\(rec.readinessPercent)")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(rec.readinessPercent >= 80 ? .green : (rec.readinessPercent >= 50 ? .orange : .pink))
                                Text(rec.statusTR)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: store.sessions, catalog: store.catalog)
                let balance = TrainingAnalyticsEngine.muscleBalance(from: volume)
                Section("Kas Dengesi (İtiş / Çekiş)") {
                    HStack {
                        Text("İtiş / Çekiş Oranı")
                        Spacer()
                        Text("\(String(format: "%.1f", balance.pushPullRatio)) (\(balance.pushPullStatusTR))")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(balance.pushPullStatusTR == "Dengeli" ? .green : .orange)
                    }
                    HStack {
                        Text("Ön / Arka Bacak")
                        Spacer()
                        Text("\(String(format: "%.1f", balance.quadPosteriorRatio)) (\(balance.legStatusTR))")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(balance.legStatusTR == "Dengeli" ? .green : .orange)
                    }
                    Text(balance.coachSummaryTR)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                let tonnage = TrainingAnalyticsEngine.tonnageSeries(sessions: store.sessions, limit: 6)
                if !tonnage.isEmpty {
                    Section("Son Seans Tonajları (kg)") {
                        ForEach(tonnage.reversed()) { pt in
                            HStack {
                                Text(pt.name).font(.subheadline)
                                Spacer()
                                Text("\(Int(pt.tonnageKg)) kg · \(pt.workingSets) set")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.cyan)
                            }
                        }
                    }
                }

                Section("Haftalık Kas Hacmi (Son 7 Gün)") {
                    ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { muscleId in
                        if let rec = volume[muscleId] {
                            HStack {
                                Text(MuscleCatalog.labelsTR[muscleId] ?? muscleId)
                                Spacer()
                                Text("\(String(format: "%.1f", rec.sets)) set")
                                    .font(.subheadline.monospacedDigit())
                                Text(rec.status.rawValue)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(rec.status == .optimal ? Color.green.opacity(0.2) : Color.secondary.opacity(0.2))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                let prs = MuscleVolumeEngine.personalRecords(sessions: store.sessions)
                Section("Kişisel Rekorlar (PR)") {
                    if prs.isEmpty {
                        Text("İlk antrenmanını bitirdiğinde PR'ların burada görünecek.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(prs.values.sorted(by: { $0.maxEstimated1RM > $1.maxEstimated1RM })), id: \.exerciseId) { pr in
                            HStack {
                                Text(store.catalog.exerciseById[pr.exerciseId]?.name ?? pr.exerciseId)
                                    .font(.subheadline)
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text("\(String(format: "%.1f", pr.maxEstimated1RM)) kg 1RM")
                                        .font(.caption.bold().monospacedDigit())
                                        .foregroundStyle(.green)
                                    Text("\(String(format: "%.1f", pr.maxWeightKg)) × \(pr.maxWeightReps)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if !store.cardioRecoveryLogs.isEmpty {
                    Section("Havuz, Sauna, Reformer & Tabata") {
                        ForEach(store.cardioRecoveryLogs) { log in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(log.title).font(.subheadline.bold())
                                    Text("\(log.dateKey) · \(log.durationMinutes) dk")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(log.meters.map { "\($0) m" } ?? "\(log.calories) kcal")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.cyan)
                                Button(role: .destructive) {
                                    store.deleteCardioRecoveryLog(id: log.id)
                                } label: {
                                    Image(systemName: "trash").font(.caption2)
                                }
                            }
                        }
                    }
                }

                if !store.sessions.isEmpty {
                    Section("Antrenman Geçmişi (\(store.sessions.count))") {
                        ForEach(store.sessions.sorted(by: { $0.startedAt > $1.startedAt })) { s in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.name).font(.subheadline.bold())
                                    Text("\(s.durationSeconds / 60) dk · \(Int(s.totalTonnageKg)) kg · \(s.estimatedCalories) kcal")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.deleteSession(id: s.id)
                                } label: {
                                    Image(systemName: "trash").font(.caption2)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("İlerleme & PR")
        }
    }
}
