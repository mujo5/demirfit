import Charts
import Combine
import DemirFitCore
import SwiftUI

struct SwimHubView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore

    @State private var tab = 0 // 0 = Plan & Saat, 1 = Canlı & Kayıt, 2 = CSS & Driller, 3 = Analiz
    @State private var goal: SwimGoal = .fatLossZone2
    @State private var level: SwimLevel = .intermediate
    @State private var poolLength: SwimPoolLength = .m25
    @State private var durationMin: Int = 30
    @State private var watchStatus: String?
    @State private var isSendingToWatch = false

    // Live poolside stopwatch
    @State private var timerRunning = false
    @State private var elapsedSec = 0
    @State private var restSec = 0
    @State private var isResting = false
    @State private var liveLaps = 0
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // Manual log
    @State private var manualStroke: SwimStroke = .freestyle
    @State private var manualDistanceText = "1000"
    @State private var manualMinutesText = "22"
    @State private var manualRestSecText = "120"
    @State private var manualStrokesText = "680"
    @State private var syncStatus: String?
    @State private var isSyncingHK = false

    // CSS inputs
    @State private var css400Text = "460"
    @State private var css200Text = "215"

    private let tabs = ["Plan & Saat", "Canlı & Kayıt", "CSS & Driller", "Analiz"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(0..<tabs.count, id: \.self) { idx in
                                DemirChip(label: tabs[idx], isSelected: tab == idx) {
                                    withAnimation(DemirTheme.crispSpring) {
                                        tab = idx
                                    }
                                }
                            }
                        }
                    }

                    switch tab {
                    case 0: planTab
                    case 1: liveAndLogTab
                    case 2: cssAndDrillsTab
                    default: analyticsTab
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Yüzme Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundStyle(DemirTheme.accent)
                }
            }
            .onAppear {
                poolLength = store.preferredPoolLength
                css400Text = "\(store.css400Sec)"
                css200Text = "\(store.css200Sec)"
            }
            .onReceive(ticker) { _ in
                guard timerRunning else { return }
                if isResting {
                    restSec += 1
                }
                elapsedSec += 1
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Tab 0: Plan & Saat
    @ViewBuilder
    private var planTab: some View {
        let plan = SwimEngine.generatePlan(
            goal: goal,
            level: level,
            poolLength: poolLength,
            durationMinutes: durationMin,
            recentUpperBodyFatigue: store.hasRecentUpperBodyFatigue
        )

        DemirCard(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("ANTRENMAN PARAMETRELERİ")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DemirTheme.secondaryText)

                Picker("Hedef", selection: $goal) {
                    ForEach(SwimGoal.allCases) { g in
                        Text(g.labelTR).tag(g)
                    }
                }
                .pickerStyle(.menu)
                .tint(DemirTheme.accent)

                Picker("Seviye", selection: $level) {
                    ForEach(SwimLevel.allCases) { l in
                        Text(l.labelTR).tag(l)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Havuz Boyu", selection: $poolLength) {
                    ForEach(SwimPoolLength.allCases) { p in
                        Text(p.shortLabel).tag(p)
                    }
                }
                .pickerStyle(.segmented)

                Stepper("Süre: \(durationMin) dk", value: $durationMin, in: 20...60, step: 5)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(DemirTheme.neutralText)
            }
        }

        if let warning = plan.hybridWarningTR {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "shield.lefthalf.filled")
                    .foregroundStyle(DemirTheme.warning)
                Text(warning)
                    .font(.caption)
                    .foregroundStyle(DemirTheme.neutralText)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DemirTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.warning.opacity(0.35), lineWidth: 1))
        }

        DemirCard(padding: 16, cornerRadius: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.titleTR)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(DemirTheme.neutralText)
                    Text("\(plan.poolLength.labelTR)  ·  ~\(plan.estimatedMinutes) dk")
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                }
                Spacer()
                Text("\(plan.totalMeters)m")
                    .font(DemirTheme.metricFont(22, weight: .bold))
                    .foregroundStyle(DemirTheme.accent)
            }

            Divider().background(DemirTheme.hairline)

            ForEach(plan.blocks) { block in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(block.phaseTR.uppercased())
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(DemirTheme.accent)
                        Spacer()
                        Text("\(block.repeats)×\(block.distanceMeters)m · \(block.stroke.labelTR)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(DemirTheme.neutralText)
                    }
                    Text("\(block.cueTR)  (\(block.targetZoneTR)\(block.restSeconds > 0 ? " · \(block.restSeconds)sn dinlenme" : ""))")
                        .font(.caption2)
                        .foregroundStyle(DemirTheme.secondaryText)
                }
                .padding(.vertical, 4)
            }
        }

        DemirPrimaryButton(
            title: isSendingToWatch ? "Gönderiliyor…" : "Apple Watch'a Gönder (WorkoutKit)",
            systemImage: "applewatch.radiowaves.left.and.right"
        ) {
            guard !isSendingToWatch else { return }
            isSendingToWatch = true
            Task {
                let res = await SwimWorkoutKitBridge.sendSwimPlanToWatch(plan)
                watchStatus = res.messageTR
                isSendingToWatch = false
                if res.ok { DemirTheme.hapticSuccess() }
            }
        }

        if let watchStatus {
            Text(watchStatus)
                .font(.caption.weight(.medium))
                .foregroundStyle(DemirTheme.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
        }

        Button {
            withAnimation(DemirTheme.crispSpring) {
                tab = 1
                timerRunning = true
            }
        } label: {
            Label("Canlı Havuz Kronometresini Başlat", systemImage: "stopwatch")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(minHeight: 46)
                .background(DemirTheme.surface)
                .foregroundStyle(DemirTheme.neutralText)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
        }
    }

    // MARK: - Tab 1: Canlı & Kayıt
    @ViewBuilder
    private var liveAndLogTab: some View {
        let lapMeters = poolLength == .openWater ? 50 : Int(poolLength.meters.rounded())
        let liveDist = liveLaps * lapMeters

        DemirCard(padding: 18, cornerRadius: 20) {
            HStack {
                Text("HAVUZ KENARI KRONOMETRE")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DemirTheme.accent)
                Spacer()
                Text(poolLength.shortLabel)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DemirTheme.secondaryText)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(String(format: "%02d:%02d", elapsedSec / 60, elapsedSec % 60))
                    .font(DemirTheme.metricFont(40, weight: .bold))
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(liveDist) m")
                        .font(DemirTheme.metricFont(24, weight: .bold))
                        .foregroundStyle(DemirTheme.accent)
                    Text("\(liveLaps) tur  ·  Dinlenme \(restSec)sn")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(DemirTheme.secondaryText)
                }
            }

            HStack(spacing: 8) {
                Button {
                    DemirTheme.hapticLight()
                    timerRunning.toggle()
                } label: {
                    Text(timerRunning ? "Duraklat" : "Başlat")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(DemirTheme.accent)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Button {
                    DemirTheme.hapticMedium()
                    liveLaps += 1
                    isResting = false
                } label: {
                    Text("+1 Tur")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Button {
                    DemirTheme.hapticLight()
                    isResting.toggle()
                } label: {
                    Text(isResting ? "Yüz" : "Dinlen")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(isResting ? DemirTheme.warning.opacity(0.25) : DemirTheme.surfaceElevated)
                        .foregroundStyle(isResting ? DemirTheme.warning : DemirTheme.neutralText)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }

            if liveDist > 0 {
                Button("Canlı Seansı Kaydet (\(liveDist)m)") {
                    let detail = SwimEngine.analyzeSession(
                        distanceMeters: liveDist,
                        totalSeconds: max(1, elapsedSec),
                        restSeconds: restSec,
                        poolLength: poolLength
                    )
                    store.addSwimLog(SwimSessionLog(
                        poolLength: poolLength,
                        stroke: manualStroke,
                        distanceMeters: liveDist,
                        durationSeconds: max(1, elapsedSec),
                        restSeconds: restSec,
                        calories: Int((Double(liveDist) * 0.22).rounded()),
                        swolfScore: detail.swolfScore,
                        dpsMeters: detail.dpsMeters,
                        pacePer100mSec: detail.movingPacePer100mSec,
                        source: "timer"
                    ))
                    timerRunning = false
                    isResting = false
                    elapsedSec = 0
                    restSec = 0
                    liveLaps = 0
                    syncStatus = "Canlı yüzme seansı kaydedildi ✓"
                    DemirTheme.hapticSuccess()
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(DemirTheme.accent)
                .padding(.top, 4)
            }
        }

        // Apple Health Sync
        DemirCard(padding: 16, cornerRadius: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Sağlık Senkronu")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DemirTheme.neutralText)
                    Text("Apple Watch Antrenman uygulamasıyla yapılan yüzmeleri otomatik aktarır.")
                        .font(.caption2)
                        .foregroundStyle(DemirTheme.secondaryText)
                }
                Spacer()
                Button {
                    guard !isSyncingHK else { return }
                    isSyncingHK = true
                    Task {
                        let added = await store.syncHealthKitSwimWorkouts()
                        syncStatus = added > 0 ? "\(added) yeni yüzme Apple Sağlık'tan aktarıldı ✓" : "Yeni yüzme kaydı bulunamadı."
                        isSyncingHK = false
                        DemirTheme.hapticLight()
                    }
                } label: {
                    if isSyncingHK {
                        ProgressView().tint(DemirTheme.accent)
                    } else {
                        Text("Çek")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(DemirTheme.accent)
                            .foregroundStyle(.black)
                            .clipShape(Capsule())
                    }
                }
            }
            if let syncStatus {
                Text(syncStatus)
                    .font(.caption)
                    .foregroundStyle(DemirTheme.accent)
            }
        }

        manualSwimLogCard
    }

    @ViewBuilder
    private var manualSwimLogCard: some View {
        let dist = Int(manualDistanceText) ?? 0
        let totalSec = max(1, (Int(manualMinutesText) ?? 0) * 60)
        let rest = Int(manualRestSecText) ?? 0
        let strokes = Int(manualStrokesText)
        let preview = SwimEngine.analyzeSession(
            distanceMeters: dist,
            totalSeconds: totalSec,
            restSeconds: rest,
            poolLength: poolLength,
            strokeCount: (strokes ?? 0) > 0 ? strokes : nil
        )

        DemirCard(padding: 16, cornerRadius: 18) {
            Text("MANUEL YÜZME KAYDI")
                .font(.caption2.weight(.bold))
                .foregroundStyle(DemirTheme.secondaryText)

            Picker("Stil", selection: $manualStroke) {
                ForEach(SwimStroke.allCases) { st in
                    Text(st.labelTR).tag(st)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 8) {
                compactInput(title: "Mesafe (m)", text: $manualDistanceText)
                compactInput(title: "Süre (dk)", text: $manualMinutesText)
            }
            HStack(spacing: 8) {
                compactInput(title: "Dinlenme (sn)", text: $manualRestSecText)
                compactInput(title: "Toplam Kulaç", text: $manualStrokesText)
            }

            HStack(spacing: 10) {
                metricBadge("Tempo", SwimEngine.formatPace(preview.movingPacePer100mSec))
                metricBadge("SWOLF", preview.swolfScore.map { "\($0)" } ?? "—")
                metricBadge("DPS", preview.dpsMeters.map { String(format: "%.2fm", $0) } ?? "—")
                metricBadge("SPM", preview.spm.map { "\($0)" } ?? "—")
            }

            DemirPrimaryButton(title: "Yüzmeyi Kaydet", systemImage: "checkmark.circle.fill") {
                guard dist > 0 else { return }
                store.addSwimLog(SwimSessionLog(
                    poolLength: poolLength,
                    stroke: manualStroke,
                    distanceMeters: dist,
                    durationSeconds: totalSec,
                    restSeconds: rest,
                    strokeCount: (strokes ?? 0) > 0 ? strokes : nil,
                    calories: Int((Double(dist) * 0.22).rounded()),
                    swolfScore: preview.swolfScore,
                    dpsMeters: preview.dpsMeters,
                    pacePer100mSec: preview.movingPacePer100mSec,
                    source: "manual"
                ))
                syncStatus = "\(dist)m \(manualStroke.labelTR) kaydedildi ✓"
                DemirTheme.hapticSuccess()
            }
        }
    }

    // MARK: - Tab 2: CSS & Driller
    @ViewBuilder
    private var cssAndDrillsTab: some View {
        let t400 = Int(css400Text) ?? store.css400Sec
        let t200 = Int(css200Text) ?? store.css200Sec
        let zones = SwimEngine.calculateCSS(time400mSec: t400, time200mSec: t200)

        DemirCard(padding: 16, cornerRadius: 18) {
            Text("CSS (KRİTİK YÜZME HIZI) TESTİ")
                .font(.caption2.weight(.bold))
                .foregroundStyle(DemirTheme.accent)
            HStack(spacing: 8) {
                compactInput(title: "400m (saniye)", text: $css400Text)
                compactInput(title: "200m (saniye)", text: $css200Text)
            }
            Button("Tercihleri Kaydet") {
                store.updateSwimPreferences(poolLength: poolLength, css400: t400, css200: t200)
                DemirTheme.hapticSuccess()
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(DemirTheme.accent)

            HStack {
                Text("Eşik Tempon (CSS)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                Text(SwimEngine.formatPace(zones.cssPacePer100mSec))
                    .font(DemirTheme.metricFont(20, weight: .bold))
                    .foregroundStyle(DemirTheme.accent)
            }

            VStack(spacing: 6) {
                zoneRow("Bölge 1 · Toparlanma", SwimEngine.formatPace(zones.z1RecoverySec))
                zoneRow("Bölge 2 · Aerobik", SwimEngine.formatPace(zones.z2AerobicSec))
                zoneRow("Bölge 3 · CSS Eşik", SwimEngine.formatPace(zones.z3ThresholdSec))
                zoneRow("Bölge 4 · Sprint", SwimEngine.formatPace(zones.z4SprintSec))
            }
        }

        ForEach(SwimEngine.drills) { drill in
            DemirCard(padding: 14, cornerRadius: 16) {
                Text(drill.nameTR)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DemirTheme.neutralText)
                Text(drill.focusTR)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(DemirTheme.accent)
                Text("İpucu: \(drill.cueTR)")
                    .font(.caption)
                    .foregroundStyle(DemirTheme.neutralText.opacity(0.9))
                Text("Kaçın: \(drill.commonMistakeTR)")
                    .font(.caption2)
                    .foregroundStyle(DemirTheme.secondaryText)
            }
        }
    }

    // MARK: - Tab 3: Analiz
    @ViewBuilder
    private var analyticsTab: some View {
        let now = Date()
        let cal = Calendar.current
        let monthLogs = store.swimLogs.filter { cal.isDate($0.date, equalTo: now, toGranularity: .month) }
        let monthMeters = monthLogs.reduce(0) { $0 + $1.distanceMeters }
        let swolfVals = store.swimLogs.compactMap(\.swolfScore)
        let avgSwolf = swolfVals.isEmpty ? nil : swolfVals.reduce(0, +) / swolfVals.count
        let dpsVals = store.swimLogs.compactMap(\.dpsMeters)
        let avgDps = dpsVals.isEmpty ? nil : dpsVals.reduce(0, +) / Double(dpsVals.count)

        HStack(spacing: 10) {
            statTile("Bu Ay", String(format: "%.2f km", Double(monthMeters) / 1000.0))
            statTile("Ort. SWOLF", avgSwolf.map { "\($0)" } ?? "—")
            statTile("Ort. DPS", avgDps.map { String(format: "%.2fm", $0) } ?? "—")
        }

        let chartLogs = store.swimLogs.filter { $0.swolfScore != nil }.sorted { $0.date < $1.date }
        if chartLogs.count >= 2 {
            DemirCard(padding: 16, cornerRadius: 18) {
                Text("SWOLF Verim Trendi (düşük = daha verimli)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DemirTheme.secondaryText)
                Chart(chartLogs) { log in
                    LineMark(
                        x: .value("Tarih", log.date),
                        y: .value("SWOLF", log.swolfScore ?? 0)
                    )
                    .foregroundStyle(DemirTheme.accent)
                    PointMark(
                        x: .value("Tarih", log.date),
                        y: .value("SWOLF", log.swolfScore ?? 0)
                    )
                    .foregroundStyle(DemirTheme.accent)
                }
                .frame(height: 160)
            }
        }

        if store.swimLogs.isEmpty {
            DemirCard(padding: 18, cornerRadius: 18) {
                Text("Henüz yüzme kaydı yok. Apple Sağlık'tan yüzmelerini çekebilir veya Canlı & Kayıt sekmesinden ekleyebilirsin.")
                    .font(.caption)
                    .foregroundStyle(DemirTheme.secondaryText)
            }
        } else {
            ForEach(store.swimLogs) { log in
                DemirCard(padding: 14, cornerRadius: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(log.distanceMeters)m · \(log.stroke.labelTR) (\(log.poolLength.shortLabel))")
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
                        Button(role: .destructive) {
                            store.deleteSwimLog(id: log.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(DemirTheme.danger)
                        }
                    }
                }
            }
        }
    }

    private func compactInput(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(DemirTheme.secondaryText)
            TextField(title, text: text)
                .keyboardType(.numberPad)
                .font(.subheadline.monospacedDigit())
                .padding(10)
                .background(Color.black.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .frame(maxWidth: .infinity)
    }

    private func metricBadge(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            Text(value)
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(DemirTheme.accent)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.4))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func zoneRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)
            Spacer()
            Text(value)
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(DemirTheme.neutralText)
        }
        .padding(.vertical, 2)
    }

    private func statTile(_ title: String, _ value: String) -> some View {
        DemirCard(padding: 12, cornerRadius: 14) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(DemirTheme.secondaryText)
            Text(value)
                .font(DemirTheme.metricFont(17, weight: .bold))
                .foregroundStyle(DemirTheme.neutralText)
        }
    }
}
