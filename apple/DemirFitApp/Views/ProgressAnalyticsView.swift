import Charts
import DemirFitCore
import SwiftUI

private struct BalanceBarDatum: Identifiable {
    let id = UUID()
    let group: String
    let side: String
    let sets: Double
}

private struct MuscleVolumeChartItem: Identifiable {
    let id: String
    let label: String
    let sets: Double
    let isOptimal: Bool
}

struct ProgressAnalyticsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var tab = 0 // 0 = Toparlanma, 1 = PR & Denge, 2 = Geçmiş

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Görünüm", selection: $tab) {
                        Text("Toparlanma").tag(0)
                        Text("PR & Denge").tag(1)
                        Text("Geçmiş").tag(2)
                    }
                    .pickerStyle(.segmented)

                    if tab == 0 {
                        recoverySection
                    } else if tab == 1 {
                        prBalanceSection
                    } else {
                        historySection
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("İlerleme")
        }
    }

    @ViewBuilder
    private var recoverySection: some View {
        let recovery = MuscleRecoveryEngine.calculateRecovery(sessions: store.sessions, catalog: store.catalog)
        let sortedIds = MuscleCatalog.labelsTR.keys.sorted()
        let records = sortedIds.compactMap { recovery[$0] }
        let avgPct = records.isEmpty ? 100 : Int((Double(records.reduce(0) { $0 + $1.readinessPercent }) / Double(records.count)).rounded())
        let freshestDay = computeFreshestDay(recovery: recovery)

        DemirCard(padding: 18) {
            HStack(alignment: .center, spacing: 14) {
                DemirCircularRing(
                    progress: Double(avgPct) / 100.0,
                    valueText: "%\(avgPct)",
                    subtitle: "ort.",
                    tint: avgPct >= 80 ? DemirTheme.accent : (avgPct >= 55 ? DemirTheme.warning : DemirTheme.danger),
                    size: 72
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text("Genel Hazırlık")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(DemirTheme.secondaryText)
                    Text(freshestDay.map { $0.name } ?? store.nextProgramDay.name)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(DemirTheme.neutralText)
                    Text(freshestDay.map { "En taze gün (%\($0.score) hazır)" } ?? "Tüm kas grupları antrenmana hazır")
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                }
                Spacer()
            }
        }

        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(sortedIds, id: \.self) { muscleId in
                if let rec = recovery[muscleId] {
                    let barColor = rec.readinessPercent >= 80 ? DemirTheme.accent : (rec.readinessPercent >= 50 ? DemirTheme.warning : DemirTheme.danger)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(MuscleCatalog.labelsTR[muscleId] ?? muscleId)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(DemirTheme.neutralText)
                                .lineLimit(1)
                            Spacer()
                            Text("%\(rec.readinessPercent)")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(barColor)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.08))
                                Capsule()
                                    .fill(barColor)
                                    .frame(width: max(4, geo.size.width * CGFloat(rec.readinessPercent) / 100.0))
                            }
                        }
                        .frame(height: 5)
                    }
                    .padding(12)
                    .background(DemirTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
                }
            }
        }
    }

    private func computeFreshestDay(recovery: [String: MuscleRecoveryRecord]) -> (name: String, score: Int)? {
        var best: (name: String, score: Int)?
        for day in store.currentProgram.days {
            var scores: [Int] = []
            for pe in day.exercises {
                guard let ex = store.catalog.exerciseById[pe.exerciseId] else { continue }
                for m in ex.primaryMuscles {
                    if let r = recovery[m] { scores.append(r.readinessPercent) }
                }
            }
            guard !scores.isEmpty else { continue }
            let avg = Int((Double(scores.reduce(0, +)) / Double(scores.count)).rounded())
            if best == nil || avg > (best?.score ?? 0) {
                best = (day.name, avg)
            }
        }
        return best
    }

    @ViewBuilder
    private var prBalanceSection: some View {
        let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: store.sessions, catalog: store.catalog)
        let balance = TrainingAnalyticsEngine.muscleBalance(from: volume)
        let balanceData: [BalanceBarDatum] = [
            BalanceBarDatum(group: "İtiş / Çekiş", side: "İtiş", sets: balance.pushSets),
            BalanceBarDatum(group: "İtiş / Çekiş", side: "Çekiş", sets: balance.pullSets),
            BalanceBarDatum(group: "Ön / Arka", side: "Ön Bacak", sets: balance.quadSets),
            BalanceBarDatum(group: "Ön / Arka", side: "Arka Zincir", sets: balance.posteriorSets)
        ]

        DemirCard {
            HStack {
                Text("Kas Dengesi (7 Gün)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                Text(balance.pushPullStatusTR)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(DemirTheme.accent)
            }

            Chart(balanceData) { item in
                BarMark(
                    x: .value("Set", item.sets),
                    y: .value("Grup", item.group)
                )
                .foregroundStyle(by: .value("Yön", item.side))
                .position(by: .value("Yön", item.side))
                .cornerRadius(4)
            }
            .chartLegend(position: .bottom, spacing: 10)
            .chartForegroundStyleScale([
                "İtiş": DemirTheme.accent,
                "Çekiş": Color.white.opacity(0.65),
                "Ön Bacak": DemirTheme.warning,
                "Arka Zincir": Color.white.opacity(0.45)
            ])
            .chartXAxis {
                AxisMarks(position: .bottom) {
                    AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                    AxisValueLabel().foregroundStyle(DemirTheme.secondaryText)
                }
            }
            .chartYAxis {
                AxisMarks {
                    AxisValueLabel().foregroundStyle(DemirTheme.secondaryText)
                }
            }
            .frame(height: 150)

            Text(balance.coachSummaryTR)
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)
        }

        let volumeItems: [MuscleVolumeChartItem] = MuscleCatalog.labelsTR.keys
            .compactMap { id -> MuscleVolumeChartItem? in
                guard let rec = volume[id], rec.sets > 0 else { return nil }
                return MuscleVolumeChartItem(
                    id: id,
                    label: MuscleCatalog.labelsTR[id] ?? id,
                    sets: rec.sets,
                    isOptimal: rec.sets >= 8
                )
            }
            .sorted { $0.sets > $1.sets }
            .prefix(8)
            .map { $0 }

        DemirCard {
            Text("Haftalık Hacim (Set)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.neutralText)

            if volumeItems.isEmpty {
                Text("Bu hafta tamamlanan set kaydı yok.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                Chart(volumeItems) { item in
                    BarMark(
                        x: .value("Kas", item.label),
                        y: .value("Set", item.sets)
                    )
                    .foregroundStyle(item.isOptimal ? DemirTheme.accent : DemirTheme.warning)
                    .cornerRadius(5)
                }
                .chartXAxis {
                    AxisMarks {
                        AxisValueLabel()
                            .font(.system(size: 9))
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                }
                .chartYAxis {
                    AxisMarks {
                        AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                        AxisValueLabel().foregroundStyle(DemirTheme.secondaryText)
                    }
                }
                .frame(height: 170)
            }
        }

        let prs = MuscleVolumeEngine.personalRecords(sessions: store.sessions)
        DemirCard {
            Text("Kişisel Rekorlar (Tahmini 1RM)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.neutralText)
            if prs.isEmpty {
                Text("İlk antrenmanını bitirdiğinde PR kayıtları burada görünür.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                ForEach(Array(prs.values.sorted(by: { $0.maxEstimated1RM > $1.maxEstimated1RM })), id: \.exerciseId) { pr in
                    HStack {
                        Text(store.catalog.exerciseById[pr.exerciseId]?.name ?? pr.exerciseId)
                            .font(.subheadline)
                            .foregroundStyle(DemirTheme.neutralText)
                        Spacer()
                        Text(String(format: "%.1f kg", pr.maxEstimated1RM))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(DemirTheme.accent)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    @ViewBuilder
    private var historySection: some View {
        let tonnage = TrainingAnalyticsEngine.tonnageSeries(sessions: store.sessions, limit: 10)
        DemirCard {
            Text("Tonaj Trendi")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.neutralText)
            if tonnage.isEmpty {
                Text("Grafik için en az 1 tamamlanmış antrenman gerekli.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                Chart(tonnage) { pt in
                    AreaMark(
                        x: .value("Tarih", pt.date),
                        y: .value("Tonaj", pt.tonnageKg)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [DemirTheme.accent.opacity(0.28), DemirTheme.accent.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("Tarih", pt.date),
                        y: .value("Tonaj", pt.tonnageKg)
                    )
                    .foregroundStyle(DemirTheme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Tarih", pt.date),
                        y: .value("Tonaj", pt.tonnageKg)
                    )
                    .foregroundStyle(DemirTheme.accent)
                    .symbolSize(28)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) {
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                }
                .chartYAxis {
                    AxisMarks {
                        AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                        AxisValueLabel().foregroundStyle(DemirTheme.secondaryText)
                    }
                }
                .frame(height: 180)
            }
        }

        if !store.cardioRecoveryLogs.isEmpty {
            DemirCard {
                Text("Havuz, Sauna & Kardiyo")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DemirTheme.neutralText)
                ForEach(store.cardioRecoveryLogs) { log in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(log.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(DemirTheme.neutralText)
                            Text(log.dateKey)
                                .font(.caption)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                        Spacer()
                        Text(log.meters.map { "\($0) m" } ?? "\(log.durationMinutes) dk")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(DemirTheme.secondaryText)
                        Menu {
                            Button("Sil", role: .destructive) {
                                store.deleteCardioRecoveryLog(id: log.id)
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .foregroundStyle(DemirTheme.secondaryText)
                                .frame(width: 28, height: 28)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }

        DemirCard {
            Text("Antrenmanlar (\(store.sessions.count))")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.neutralText)
            if store.sessions.isEmpty {
                Text("Henüz tamamlanan antrenman yok.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                ForEach(store.sessions.sorted(by: { $0.startedAt > $1.startedAt })) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(s.name)
                                .font(.body.weight(.medium))
                                .foregroundStyle(DemirTheme.neutralText)
                            Text("\(s.startedAt.formatted(date: .abbreviated, time: .omitted))  ·  \(s.durationSeconds / 60) dk  ·  \(Int(s.totalTonnageKg)) kg  ·  \(s.estimatedCalories) kcal")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                        Spacer()
                        Menu {
                            Button("Sil", role: .destructive) {
                                store.deleteSession(id: s.id)
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .foregroundStyle(DemirTheme.secondaryText)
                                .frame(width: 28, height: 28)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}
