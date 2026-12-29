import Charts
import Combine
import DemirFitCore
import SwiftUI

private struct HubBalanceDatum: Identifiable {
    let id = UUID()
    let group: String
    let side: String
    let sets: Double
}

private struct HubVolumeItem: Identifiable {
    let id: String
    let label: String
    let sets: Double
    let isOptimal: Bool
}

struct AnalyticsHubView: View {
    @EnvironmentObject private var store: AppStore
    @State private var section = 0 // 0 = Toparlanma, 1 = Performans, 2 = Beslenme, 3 = Sağlık

    @State private var weightText = ""
    @State private var waistText = ""
    @State private var bpSysText = ""
    @State private var bpDiaText = ""
    @State private var mealName = ""
    @State private var mealCal = ""
    @State private var mealPro = ""

    @State private var bioAge = "29"
    @State private var bioHeight = "178"
    @State private var bioWeight = "80"
    @State private var bioGoal: NutritionGoal = .cut

    @State private var breathActive = false
    @State private var breathSec = 0
    @State private var showBarcodeScanner = false
    @State private var showSwimHub = false
    private let breathTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private let sectionTitles = ["Toparlanma", "Performans", "Yüzme", "Beslenme", "Sağlık"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(0..<sectionTitles.count, id: \.self) { idx in
                                DemirChip(label: sectionTitles[idx], isSelected: section == idx) {
                                    withAnimation(DemirTheme.crispSpring) {
                                        section = idx
                                    }
                                }
                            }
                        }
                    }

                    switch section {
                    case 0: recoverySection
                    case 1: performanceSection
                    case 2: swimSummarySection
                    case 3: nutritionSection
                    default: healthSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 90)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Analiz")
            .sheet(isPresented: $showBarcodeScanner) {
                BarcodeScannerSheet()
            }
            .sheet(isPresented: $showSwimHub) {
                SwimHubView()
                    .environmentObject(store)
            }
            .onReceive(breathTimer) { _ in
                guard breathActive else { return }
                let prevLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                breathSec += 1
                let curLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                if breathSec >= 120 {
                    breathActive = false
                    breathSec = 0
                    DemirTheme.hapticSuccess()
                    VoiceCoachManager.shared.speak("Soğuma nefesi tamamlandı.", enabled: store.voiceCoachEnabled)
                } else if curLabel != prevLabel {
                    DemirTheme.hapticLight()
                }
            }
        }
    }

    // MARK: - 0. Toparlanma
    @ViewBuilder
    private var recoverySection: some View {
        let recovery = MuscleRecoveryEngine.calculateRecovery(sessions: store.sessions, catalog: store.catalog)
        let sortedIds = MuscleCatalog.labelsTR.keys.sorted()
        let records = sortedIds.compactMap { recovery[$0] }
        let avgPct = records.isEmpty ? 100 : Int((Double(records.reduce(0) { $0 + $1.readinessPercent }) / Double(records.count)).rounded())
        let freshestDay = computeFreshestDay(recovery: recovery)

        DemirCard(padding: 18, cornerRadius: 20) {
            HStack(spacing: 16) {
                DemirCircularRing(
                    progress: Double(avgPct) / 100.0,
                    valueText: "%\(avgPct)",
                    subtitle: "ort.",
                    tint: avgPct >= 80 ? DemirTheme.accent : (avgPct >= 55 ? DemirTheme.warning : DemirTheme.danger),
                    size: 86,
                    lineWidth: 8
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kas Hazırlığı")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DemirTheme.accent)
                    Text(freshestDay?.name ?? store.nextProgramDay.name)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(DemirTheme.neutralText)
                    Text(freshestDay.map { "En taze gün (%\($0.score) hazır)" } ?? "Tüm kaslar antrenmana hazır")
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
                                .font(DemirTheme.metricFont(13, weight: .bold))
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

    // MARK: - 1. Performans
    @ViewBuilder
    private var performanceSection: some View {
        let report = store.weeklyCoachReport
        DemirCard(padding: 16, cornerRadius: 18) {
            HStack {
                Text("HAFTALIK KOÇ ÖZETİ")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DemirTheme.accent)
                Spacer()
                Text("\(report.activeDays7d) gün · \(report.workingSets7d) set")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(DemirTheme.secondaryText)
            }
            Text(report.headlineTR)
                .font(.headline.weight(.bold))
                .foregroundStyle(DemirTheme.neutralText)
            Text(report.actionNoteTR)
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)
            if report.calorieAdjustmentKcal != 0 {
                Text("Önerilen kalori ayarı: \(report.calorieAdjustmentKcal > 0 ? "+" : "")\(report.calorieAdjustmentKcal) kcal/gün")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(DemirTheme.accentSoft)
                    .foregroundStyle(DemirTheme.accent)
                    .clipShape(Capsule())
            }
        }

        let tonnage = TrainingAnalyticsEngine.tonnageSeries(sessions: store.sessions, limit: 10)
        DemirCard {
            Text("Tonaj Trendi")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(DemirTheme.neutralText)
            if tonnage.isEmpty {
                Text("Grafik için en az 1 tamamlanmış antrenman gerekli.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                Chart(tonnage) { pt in
                    AreaMark(x: .value("Tarih", pt.date), y: .value("Tonaj", pt.tonnageKg))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [DemirTheme.accent.opacity(0.32), DemirTheme.accent.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Tarih", pt.date), y: .value("Tonaj", pt.tonnageKg))
                        .foregroundStyle(DemirTheme.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2.2))
                        .interpolationMethod(.catmullRom)
                    PointMark(x: .value("Tarih", pt.date), y: .value("Tonaj", pt.tonnageKg))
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

        let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: store.sessions, catalog: store.catalog)
        let balance = TrainingAnalyticsEngine.muscleBalance(from: volume)
        let balanceData: [HubBalanceDatum] = [
            HubBalanceDatum(group: "İtiş / Çekiş", side: "İtiş", sets: balance.pushSets),
            HubBalanceDatum(group: "İtiş / Çekiş", side: "Çekiş", sets: balance.pullSets),
            HubBalanceDatum(group: "Ön / Arka", side: "Ön Bacak", sets: balance.quadSets),
            HubBalanceDatum(group: "Ön / Arka", side: "Arka Zincir", sets: balance.posteriorSets)
        ]

        DemirCard {
            HStack {
                Text("Kas Dengesi (7 Gün)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                Text(balance.pushPullStatusTR)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DemirTheme.accent)
            }
            Chart(balanceData) { item in
                BarMark(x: .value("Set", item.sets), y: .value("Grup", item.group))
                    .foregroundStyle(by: .value("Yön", item.side))
                    .position(by: .value("Yön", item.side))
                    .cornerRadius(4)
            }
            .chartLegend(position: .bottom, spacing: 10)
            .chartForegroundStyleScale([
                "İtiş": DemirTheme.accent,
                "Çekiş": Color.white.opacity(0.65),
                "Ön Bacak": DemirTheme.warning,
                "Arka Zincir": Color.white.opacity(0.42)
            ])
            .chartXAxis {
                AxisMarks {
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

        let volumeItems: [HubVolumeItem] = MuscleCatalog.labelsTR.keys
            .compactMap { id -> HubVolumeItem? in
                guard let rec = volume[id], rec.sets > 0 else { return nil }
                return HubVolumeItem(id: id, label: MuscleCatalog.labelsTR[id] ?? id, sets: rec.sets, isOptimal: rec.sets >= 8)
            }
            .sorted { $0.sets > $1.sets }
            .prefix(8)
            .map { $0 }

        DemirCard {
            Text("Haftalık Hacim (Set)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(DemirTheme.neutralText)
            if volumeItems.isEmpty {
                Text("Bu hafta tamamlanan set kaydı yok.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                Chart(volumeItems) { item in
                    BarMark(x: .value("Kas", item.label), y: .value("Set", item.sets))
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
                .frame(height: 165)
            }
        }

        let prs = MuscleVolumeEngine.personalRecords(sessions: store.sessions)
        DemirCard {
            Text("Kişisel Rekorlar (1RM)")
                .font(.subheadline.weight(.bold))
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
                            .font(DemirTheme.metricFont(14, weight: .bold))
                            .foregroundStyle(DemirTheme.accent)
                    }
                    .padding(.vertical, 3)
                }
            }
        }

        if !store.cardioRecoveryLogs.isEmpty {
            DemirCard {
                Text("Havuz, Sauna & Kardiyo")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DemirTheme.neutralText)
                ForEach(store.cardioRecoveryLogs) { log in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(log.title).font(.subheadline.weight(.medium)).foregroundStyle(DemirTheme.neutralText)
                            Text(log.dateKey).font(.caption).foregroundStyle(DemirTheme.secondaryText)
                        }
                        Spacer()
                        Text(log.meters.map { "\($0) m" } ?? "\(log.durationMinutes) dk")
                            .font(DemirTheme.metricFont(13, weight: .semibold))
                            .foregroundStyle(DemirTheme.secondaryText)
                        Menu {
                            Button("Sil", role: .destructive) { store.deleteCardioRecoveryLog(id: log.id) }
                        } label: {
                            Image(systemName: "ellipsis").foregroundStyle(DemirTheme.secondaryText).frame(width: 28, height: 28)
                        }
                    }
                }
            }
        }

        DemirCard {
            Text("Geçmiş (\(store.sessions.count))")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(DemirTheme.neutralText)
            if store.sessions.isEmpty {
                Text("Henüz tamamlanan antrenman yok.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                ForEach(store.sessions.sorted(by: { $0.startedAt > $1.startedAt })) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(s.name).font(.body.weight(.medium)).foregroundStyle(DemirTheme.neutralText)
                            Text("\(s.startedAt.formatted(date: .abbreviated, time: .omitted))  ·  \(s.durationSeconds / 60) dk  ·  \(Int(s.totalTonnageKg)) kg  ·  \(s.estimatedCalories) kcal")
                                .font(.caption.monospacedDigit()).foregroundStyle(DemirTheme.secondaryText)
                        }
                        Spacer()
                        Menu {
                            Button("Sil", role: .destructive) { store.deleteSession(id: s.id) }
                        } label: {
                            Image(systemName: "ellipsis").foregroundStyle(DemirTheme.secondaryText).frame(width: 28, height: 28)
                        }
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    // MARK: - 2. Yüzme Özeti
    @ViewBuilder
    private var swimSummarySection: some View {
        let cal = Calendar.current
        let monthMeters = store.swimLogs
            .filter { cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.distanceMeters }
        let swolfVals = store.swimLogs.compactMap(\.swolfScore)
        let avgSwolf = swolfVals.isEmpty ? nil : swolfVals.reduce(0, +) / swolfVals.count
        let dpsVals = store.swimLogs.compactMap(\.dpsMeters)
        let avgDps = dpsVals.isEmpty ? nil : dpsVals.reduce(0, +) / Double(dpsVals.count)
        let zones = SwimEngine.calculateCSS(time400mSec: store.css400Sec, time200mSec: store.css200Sec)

        DemirCard(padding: 18, cornerRadius: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("YÜZME PRO")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(DemirTheme.accent)
                    Text(String(format: "%.2f km bu ay", Double(monthMeters) / 1000.0))
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(DemirTheme.neutralText)
                    Text("CSS Tempo: \(SwimEngine.formatPace(zones.cssPacePer100mSec))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(DemirTheme.secondaryText)
                }
                Spacer()
                Image(systemName: "figure.pool.swim")
                    .font(.largeTitle)
                    .foregroundStyle(DemirTheme.accent)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ort. SWOLF").font(.caption2).foregroundStyle(DemirTheme.secondaryText)
                    Text(avgSwolf.map { "\($0)" } ?? "—").font(.headline.monospacedDigit()).foregroundStyle(DemirTheme.neutralText)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ort. DPS").font(.caption2).foregroundStyle(DemirTheme.secondaryText)
                    Text(avgDps.map { String(format: "%.2fm", $0) } ?? "—").font(.headline.monospacedDigit()).foregroundStyle(DemirTheme.neutralText)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Havuz").font(.caption2).foregroundStyle(DemirTheme.secondaryText)
                    Text(store.preferredPoolLength.shortLabel).font(.headline).foregroundStyle(DemirTheme.accent)
                }
            }

            DemirPrimaryButton(title: "Yüzme Pro Merkezini Aç", systemImage: "figure.pool.swim") {
                showSwimHub = true
            }
        }

        ForEach(Array(store.swimLogs.prefix(5))) { log in
            DemirCard(padding: 14, cornerRadius: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(log.distanceMeters)m · \(log.stroke.labelTR)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(DemirTheme.neutralText)
                        Text("\(log.date.formatted(date: .abbreviated, time: .shortened))  ·  \(SwimEngine.formatPace(log.pacePer100mSec))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                    Spacer()
                    if let sw = log.swolfScore {
                        Text("SWOLF \(sw)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(DemirTheme.accent)
                    }
                }
            }
        }
    }

    // MARK: - 2. Beslenme
    @ViewBuilder
    private var nutritionSection: some View {
        let todayKey = AppStore.todayKey()
        let water = store.waterByDate[todayKey, default: 0]
        let todayMeals = store.nutritionEntries.filter { $0.dateKey == todayKey }
        let cal = todayMeals.reduce(0) { $0 + $1.calories }
        let pro = todayMeals.reduce(0) { $0 + $1.proteinG }
        let rx = store.todayNutritionPrescription

        DemirCard(padding: 18, cornerRadius: 20) {
            HStack {
                Text(rx.modeLabelTR)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(rx.isTrainingDay ? DemirTheme.accent : DemirTheme.neutralText)
                Spacer()
                Text("\(rx.calories) kcal · \(rx.proteinG)g P")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(DemirTheme.secondaryText)
            }
            HStack {
                Spacer()
                DemirCircularRing(progress: Double(cal) / Double(max(1, rx.calories)), valueText: "\(cal)", subtitle: "kcal", tint: DemirTheme.accent, size: 84, lineWidth: 8)
                Spacer()
                DemirCircularRing(progress: Double(pro) / Double(max(1, rx.proteinG)), valueText: "\(pro)g", subtitle: "protein", tint: DemirTheme.warning, size: 84, lineWidth: 8)
                Spacer()
                DemirCircularRing(progress: Double(water) / Double(max(1, rx.waterMl)), valueText: String(format: "%.1fL", Double(water) / 1000.0), subtitle: "su", tint: DemirTheme.neutralText, size: 84, lineWidth: 8)
                Spacer()
            }
            .padding(.vertical, 6)
            Text(rx.coachNoteTR)
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)

            HStack(spacing: 10) {
                Button("+250 ml Su") {
                    DemirTheme.hapticLight()
                    store.addWater(ml: 250)
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(DemirTheme.surfaceElevated)
                .foregroundStyle(DemirTheme.neutralText)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button("+500 ml Su") {
                    DemirTheme.hapticLight()
                    store.addWater(ml: 500)
                }
                .font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(DemirTheme.accent)
                .foregroundStyle(.black)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }

        DemirCard {
            HStack {
                Text("Hızlı Öğün")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DemirTheme.secondaryText)
                Spacer()
                Button {
                    DemirTheme.hapticLight()
                    showBarcodeScanner = true
                } label: {
                    Label("Barkod Tara", systemImage: "barcode.viewfinder")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(DemirTheme.accent)
                        .foregroundStyle(.black)
                        .clipShape(Capsule())
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    quickMealChip("Tavuk + Pirinç", detail: "54g P · 580 kcal") {
                        store.addMeal(name: "Tavuk + Pirinç", calories: 580, protein: 54, carbs: 64, fat: 9)
                    }
                    quickMealChip("Whey Shake", detail: "24g P · 120 kcal") {
                        store.addMeal(name: "Whey Shake", calories: 120, protein: 24, carbs: 3, fat: 2)
                    }
                    quickMealChip("3 Yumurta", detail: "21g P · 310 kcal") {
                        store.addMeal(name: "3 Yumurta", calories: 310, protein: 21, carbs: 18, fat: 16)
                    }
                }
            }
        }

        DemirCard {
            Text("Özel Öğün")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            TextField("Öğün adı", text: $mealName)
                .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            HStack(spacing: 10) {
                TextField("Kalori", text: $mealCal).keyboardType(.numberPad)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Protein (g)", text: $mealPro).keyboardType(.numberPad)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            DemirPrimaryButton(title: "Öğün Ekle", minHeight: 48) {
                if !mealName.isEmpty {
                    store.addMeal(name: mealName, calories: Int(mealCal) ?? 0, protein: Int(mealPro) ?? 0, carbs: 0, fat: 0)
                    mealName = ""; mealCal = ""; mealPro = ""
                    DemirTheme.hapticLight()
                }
            }
        }
    }

    private func quickMealChip(_ title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(DemirTheme.neutralText)
                Text(detail).font(.caption2.monospacedDigit()).foregroundStyle(DemirTheme.secondaryText)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(DemirTheme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - 3. Sağlık
    @ViewBuilder
    private var healthSection: some View {
        let rolling = TrainingAnalyticsEngine.rollingWeightAverage(measurements: store.measurements, window: 7)
        DemirCard {
            HStack {
                Text("Kilo Trendi (7g Ort.)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                if let last = rolling.last {
                    Text(String(format: "%.1f kg", last.rollingAvgKg))
                        .font(DemirTheme.metricFont(15, weight: .bold))
                        .foregroundStyle(DemirTheme.accent)
                }
            }
            if rolling.count < 2 {
                Text("Trend grafiği için en az 2 kilo ölçümü kaydet.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                Chart(rolling) { pt in
                    PointMark(x: .value("Tarih", pt.date), y: .value("Kilo", pt.weightKg))
                        .foregroundStyle(Color.white.opacity(0.45)).symbolSize(24)
                    LineMark(x: .value("Tarih", pt.date), y: .value("Ort", pt.rollingAvgKg))
                        .foregroundStyle(DemirTheme.accent).lineStyle(StrokeStyle(lineWidth: 2.2))
                        .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) {
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated)).foregroundStyle(DemirTheme.secondaryText)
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

            HStack(spacing: 10) {
                TextField("Kilo (kg)", text: $weightText).keyboardType(.decimalPad)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Bel (cm)", text: $waistText).keyboardType(.decimalPad)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            DemirPrimaryButton(title: "Ölçüm Kaydet", minHeight: 46) {
                if let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) {
                    let waist = Double(waistText.replacingOccurrences(of: ",", with: "."))
                    store.addMeasurement(BodyMeasurement(weightKg: w, waistCm: waist))
                    weightText = ""; waistText = ""
                    DemirTheme.hapticSuccess()
                }
            }
        }

        DemirCard {
            Text("Tansiyon (Manşonlu Alet)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(DemirTheme.neutralText)
            Text("Akıllı saatler doğrudan tansiyon ölçmez. Üst kol manşonlu alet ölçümlerini kaydedebilirsin.")
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)
            if let latest = store.latestBloodPressure {
                let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: latest.systolic, diastolic: latest.diastolic)
                HStack {
                    Text("\(latest.systolic)/\(latest.diastolic)")
                        .font(DemirTheme.metricFont(24, weight: .bold))
                        .foregroundStyle(DemirTheme.neutralText)
                    Text("mmHg").font(.caption).foregroundStyle(DemirTheme.secondaryText)
                    Spacer()
                    Text(assessment.categoryTR)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background((assessment.severity == "normal" ? DemirTheme.accent : DemirTheme.warning).opacity(0.18))
                        .foregroundStyle(assessment.severity == "normal" ? DemirTheme.accent : DemirTheme.warning)
                        .clipShape(Capsule())
                }
                Text(assessment.guidanceTR).font(.caption).foregroundStyle(DemirTheme.secondaryText)
            }
            HStack(spacing: 10) {
                TextField("Sistolik (120)", text: $bpSysText).keyboardType(.numberPad)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Diyastolik (80)", text: $bpDiaText).keyboardType(.numberPad)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            DemirPrimaryButton(title: "Tansiyon Kaydet", minHeight: 46) {
                if let s = Int(bpSysText), let d = Int(bpDiaText), s > 60, d > 30 {
                    store.addBloodPressure(systolic: s, diastolic: d)
                    bpSysText = ""; bpDiaText = ""
                    DemirTheme.hapticSuccess()
                }
            }
            if !store.bloodPressureLogs.isEmpty {
                Divider().overlay(DemirTheme.hairline)
                ForEach(Array(store.bloodPressureLogs.prefix(5))) { log in
                    HStack {
                        Text("\(log.systolic)/\(log.diastolic) mmHg").font(DemirTheme.metricFont(13, weight: .semibold)).foregroundStyle(DemirTheme.neutralText)
                        Spacer()
                        Text(log.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(DemirTheme.secondaryText)
                        Button(role: .destructive) { store.deleteBloodPressure(id: log.id) } label: {
                            Image(systemName: "trash").font(.caption).foregroundStyle(DemirTheme.secondaryText)
                        }
                    }
                }
            }
        }

        if let vo2 = HealthKitManager.shared.latestVO2Max {
            DemirCard(padding: 14) {
                HStack {
                    Text("VO₂max (Apple Sağlık)").font(.subheadline).foregroundStyle(DemirTheme.secondaryText)
                    Spacer()
                    Text(String(format: "%.1f ml/kg/dk", vo2)).font(DemirTheme.metricFont(16, weight: .bold)).foregroundStyle(DemirTheme.accent)
                }
            }
        }

        DemirCard {
            let phase = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec)
            Text("2 Dk 4-4-6 Soğuma Nefesi").font(.subheadline.weight(.bold)).foregroundStyle(DemirTheme.neutralText)
            HStack(spacing: 16) {
                DemirCircularRing(
                    progress: breathActive ? Double(breathSec) / 120.0 : 0.0,
                    valueText: breathActive ? "\(phase.remainingInPhase)s" : "2:00",
                    subtitle: breathActive ? phase.labelTR : "hazır",
                    tint: DemirTheme.accent,
                    size: 78,
                    lineWidth: 7
                )
                VStack(alignment: .leading, spacing: 6) {
                    Text(breathActive ? "\(phase.labelTR) · \(120 - breathSec)s kaldı" : "Nabız düşüşü ve toparlanma için")
                        .font(.subheadline).foregroundStyle(DemirTheme.neutralText)
                    Button(breathActive ? "Durdur" : "Başlat") {
                        if breathActive {
                            breathActive = false; breathSec = 0
                        } else {
                            breathSec = 0; breathActive = true
                            DemirTheme.hapticLight()
                        }
                    }
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 18).padding(.vertical, 8)
                    .background(breathActive ? DemirTheme.danger.opacity(0.2) : DemirTheme.accent)
                    .foregroundStyle(breathActive ? DemirTheme.danger : .black)
                    .clipShape(Capsule())
                }
                Spacer()
            }
        }

        DemirCard {
            Text("TDEE & Makro Hedefi").font(.caption.weight(.semibold)).foregroundStyle(DemirTheme.secondaryText)
            HStack(spacing: 8) {
                TextField("Yaş", text: $bioAge).keyboardType(.numberPad)
                    .padding(10).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Boy (cm)", text: $bioHeight).keyboardType(.decimalPad)
                    .padding(10).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Kilo", text: $bioWeight).keyboardType(.decimalPad)
                    .padding(10).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            Picker("Hedef", selection: $bioGoal) {
                Text("Yağ Yakımı").tag(NutritionGoal.cut)
                Text("Koruma").tag(NutritionGoal.maintain)
                Text("Kas Kazanımı").tag(NutritionGoal.bulk)
            }
            .pickerStyle(.segmented)
            Button("Hedeflere Uygula") {
                let bio = UserBiometrics(
                    sex: store.userBiometrics.sex,
                    age: Int(bioAge) ?? 29,
                    heightCm: Double(bioHeight) ?? 178,
                    weightKg: Double(bioWeight.replacingOccurrences(of: ",", with: ".")) ?? 80,
                    activity: .moderate,
                    goal: bioGoal
                )
                store.applyBiometricsTargets(bio)
                DemirTheme.hapticSuccess()
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(DemirTheme.surfaceElevated)
            .foregroundStyle(DemirTheme.accent)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}
