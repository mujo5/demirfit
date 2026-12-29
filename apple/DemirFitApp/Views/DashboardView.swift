import DemirFitCore
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared
    let onSwitchTab: (Int) -> Void

    @State private var showWatchSheet = false
    @State private var showSettingsSheet = false
    @State private var showReadinessEditor = false
    @State private var showPoolSheet = false
    @State private var showTabataSheet = false
    @State private var swimLaps: Double = 12
    @State private var tabataRunning = false
    @State private var tabataSec = 0
    @State private var toastMessage: String?

    private let tabataTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    @State private var hrvText = ""
    @State private var rhrText = ""
    @State private var sleepText = ""

    var body: some View {
        let todayKey = AppStore.todayKey()
        let waterMl = store.waterByDate[todayKey, default: 0]
        let readiness = SEReadinessEngine.calculateReadiness(input: store.readinessInput)

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if store.isClosedToday {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(DemirTheme.warning)
                            Text("\(store.activeGym.name) bugün kapalı.")
                                .font(.footnote)
                                .foregroundStyle(DemirTheme.neutralText)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(DemirTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    // Module 1: Sıradaki Antrenman
                    DemirCard(padding: 20, cornerRadius: 18) {
                        Text(store.currentProgram.name)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(DemirTheme.secondaryText)

                        Text(store.nextProgramDay.name)
                            .font(.title2.bold())
                            .foregroundStyle(DemirTheme.neutralText)

                        Text("\(store.nextProgramDay.estimatedMinutes) dk  ·  \(store.nextProgramDay.exercises.count) hareket  ·  \(store.nextProgramDay.focus)")
                            .font(.subheadline)
                            .foregroundStyle(DemirTheme.secondaryText)

                        DemirPrimaryButton(
                            title: store.activeWorkout == nil ? "Antrenmanı Başlat" : "Antrenmana Dön",
                            systemImage: store.activeWorkout == nil ? "play.fill" : "arrow.right"
                        ) {
                            if store.activeWorkout == nil {
                                store.startWorkout(program: store.currentProgram, day: store.nextProgramDay)
                            }
                            onSwitchTab(2)
                        }
                        .padding(.top, 4)
                    }

                    // Module 2: 3-Column Compact Daily Metrics
                    HStack(spacing: 10) {
                        Button {
                            hrvText = "\(Int(store.readinessInput.hrvMs))"
                            rhrText = "\(Int(store.readinessInput.restingHrBpm))"
                            sleepText = String(format: "%.1f", store.readinessInput.sleepHours)
                            showReadinessEditor = true
                        } label: {
                            metricTile(title: "Hazırlık", value: "\(readiness.score)", unit: "/100")
                        }

                        Button {
                            showSettingsSheet = true
                        } label: {
                            metricTile(
                                title: "Mezösiklus",
                                value: store.mesocycle.isDeloadActive ? "Deload" : "H\(store.mesocycle.currentWeek)",
                                unit: store.mesocycle.isDeloadActive ? "" : "/\(store.mesocycle.totalWeeks)"
                            )
                        }

                        Button {
                            DemirTheme.hapticLight()
                            store.addWater(ml: 250)
                            showToast("+250 ml su eklendi")
                        } label: {
                            metricTile(
                                title: "Su (+250)",
                                value: String(format: "%.1f", Double(waterMl) / 1000.0),
                                unit: "L"
                            )
                        }
                    }

                    // Module 3: Minimal Quick Log Strip
                    DemirCard(padding: 14) {
                        Text("Hızlı Kayıt")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(DemirTheme.secondaryText)

                        HStack(spacing: 10) {
                            quickAction("Havuz", icon: "figure.pool.swim") {
                                showPoolSheet = true
                            }
                            quickAction("Sauna", icon: "flame") {
                                store.addCardioRecoveryLog(CardioRecoveryEntry(
                                    dateKey: AppStore.todayKey(),
                                    type: "sauna_hamam",
                                    title: "Sauna / Hamam",
                                    durationMinutes: 12,
                                    calories: 35
                                ))
                                showToast("+12 dk sauna kaydedildi")
                            }
                            quickAction("Tabata", icon: "timer") {
                                showTabataSheet = true
                            }
                        }
                    }

                    if let toast = toastMessage {
                        Text(toast)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(DemirTheme.accent)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("DemirFit")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        watch.refreshStatus()
                        showWatchSheet = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "applewatch")
                                .foregroundStyle(DemirTheme.neutralText)
                            Circle()
                                .fill(watch.isReachable ? DemirTheme.accent : DemirTheme.secondaryText)
                                .frame(width: 7, height: 7)
                                .offset(x: 2, y: -2)
                        }
                    }
                    Button {
                        showSettingsSheet = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(DemirTheme.neutralText)
                    }
                }
            }
            .onAppear { watch.refreshStatus() }
            .onReceive(tabataTimer) { _ in
                guard tabataRunning else { return }
                let prev = (tabataSec % 30) < 20
                tabataSec += 1
                let cur = (tabataSec % 30) < 20
                if tabataSec >= 240 {
                    tabataRunning = false
                    DemirTheme.hapticSuccess()
                    store.addCardioRecoveryLog(CardioRecoveryEntry(
                        dateKey: AppStore.todayKey(),
                        type: "cardio",
                        title: "HIIT Tabata (4 dk)",
                        durationMinutes: 4,
                        calories: 52
                    ))
                    showToast("HIIT Tabata tamamlandı")
                } else if cur != prev {
                    DemirTheme.hapticLight()
                }
            }
            .sheet(isPresented: $showWatchSheet) { watchDiagnosticsSheet }
            .sheet(isPresented: $showSettingsSheet) { settingsSheet }
            .sheet(isPresented: $showReadinessEditor) { readinessEditorSheet }
            .sheet(isPresented: $showPoolSheet) { poolSheet }
            .sheet(isPresented: $showTabataSheet) { tabataSheet }
        }
    }

    private func metricTile(title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(DemirTheme.neutralText)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(DemirTheme.secondaryText)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DemirTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
    }

    private func quickAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(DemirTheme.neutralText)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(DemirTheme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(DemirTheme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func showToast(_ text: String) {
        withAnimation { toastMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if toastMessage == text { withAnimation { toastMessage = nil } }
        }
    }

    // MARK: - Clean Sheets
    private var watchDiagnosticsSheet: some View {
        NavigationStack {
            List {
                Section("Durum") {
                    LabeledContent("Özet", value: watch.statusTextTR)
                    LabeledContent("Eşleşme (isPaired)", value: watch.isPaired ? "Evet" : "Hayır")
                    LabeledContent("Watch Uygulaması", value: watch.isWatchAppInstalled ? "Yüklü" : "Bekliyor")
                    LabeledContent("Canlı Erişim", value: watch.isReachable ? "Bağlı" : "Kapalı")
                    if let hr = watch.liveHeartRateBpm {
                        LabeledContent("Canlı Nabız", value: "\(hr) bpm")
                    }
                }
                Section("Watch SE Görünmüyorsa") {
                    Text("1. Saat parolası açık ve kilitli değilse kontrol et.")
                    Text("2. Mac, iPhone ve Watch aynı Wi-Fi ağında olsun (VPN kapalı).")
                    Text("3. Xcode > Devices and Simulators (⌘⇧2) açık bekleyin.")
                    Text("4. Saatte Developer Mode belirdiğinde etkinleştir.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Apple Watch SE")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { showWatchSheet = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var settingsSheet: some View {
        let mesoRx = MesocycleEngine.prescription(for: store.mesocycle)
        return NavigationStack {
            List {
                Section("Salon Profili") {
                    NavigationLink {
                        GymProfileView()
                    } label: {
                        LabeledContent(store.activeGym.name, value: "\(store.activeGym.availableEquipmentIds.count)/\(store.catalog.equipment.count) alet")
                    }
                }
                Section("Mezösiklus") {
                    LabeledContent("Hafta", value: "\(store.mesocycle.currentWeek) / \(store.mesocycle.totalWeeks)")
                    LabeledContent("Aşama", value: mesoRx.phaseLabelTR)
                    Text(mesoRx.noteTR).font(.footnote).foregroundStyle(.secondary)
                    Button("Haftayı İlerlet") { store.advanceMesocycleWeek() }
                    Button(store.mesocycle.isDeloadActive ? "Deload Kapat" : "Deload Başlat") { store.toggleDeload() }
                }
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { showSettingsSheet = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var readinessEditorSheet: some View {
        let readiness = SEReadinessEngine.calculateReadiness(input: store.readinessInput)
        let stress = HealthSafetyEngine.detectStressSignal(input: store.readinessInput)
        return NavigationStack {
            Form {
                Section {
                    HStack {
                        DemirCircularRing(
                            progress: Double(readiness.score) / 100.0,
                            valueText: "\(readiness.score)",
                            tint: readiness.score >= 78 ? DemirTheme.accent : DemirTheme.warning,
                            size: 62
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            Text(readiness.tierTR).font(.headline)
                            Text(readiness.coachNoteTR).font(.footnote).foregroundStyle(.secondary)
                        }
                        .padding(.leading, 8)
                    }
                    if stress.level != "normal" {
                        Text("\(stress.titleTR): \(stress.adviceTR)")
                            .font(.footnote)
                            .foregroundStyle(stress.level == "alert" ? DemirTheme.danger : DemirTheme.warning)
                    }
                }
                Section("Watch SE Verileri") {
                    TextField("HRV (ms)", text: $hrvText).keyboardType(.numberPad)
                    TextField("Dinlenme Nabzı (BPM)", text: $rhrText).keyboardType(.numberPad)
                    TextField("Uyku Süresi (saat)", text: $sleepText).keyboardType(.decimalPad)
                }
                Button("Kaydet") {
                    store.updateReadinessInput(SEReadinessInput(
                        hrvMs: Double(hrvText) ?? store.readinessInput.hrvMs,
                        restingHrBpm: Double(rhrText) ?? store.readinessInput.restingHrBpm,
                        sleepHours: Double(sleepText.replacingOccurrences(of: ",", with: ".")) ?? store.readinessInput.sleepHours,
                        baselineHrvMs: store.readinessInput.baselineHrvMs,
                        baselineRhrBpm: store.readinessInput.baselineRhrBpm
                    ))
                    showReadinessEditor = false
                }
                .fontWeight(.semibold)
            }
            .navigationTitle("Sabah Hazırlık")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { showReadinessEditor = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var poolSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("\(Int(swimLaps) * 25) m")
                    .font(.largeTitle.bold().monospacedDigit())
                    .foregroundStyle(DemirTheme.neutralText)
                Text("25m × \(Int(swimLaps)) tur")
                    .font(.subheadline)
                    .foregroundStyle(DemirTheme.secondaryText)
                Slider(value: $swimLaps, in: 4...40, step: 2).tint(DemirTheme.accent)
                DemirPrimaryButton(title: "Havuz Kaydet") {
                    let laps = Int(swimLaps)
                    let meters = laps * 25
                    store.addCardioRecoveryLog(CardioRecoveryEntry(
                        dateKey: AppStore.todayKey(),
                        type: "swim_25m",
                        title: "Berlika Havuz",
                        durationMinutes: Int(Double(laps) * 1.4),
                        laps: laps,
                        meters: meters,
                        calories: Int(Double(meters) * 0.48)
                    ))
                    showPoolSheet = false
                    showToast("+\(meters) m havuz kaydedildi")
                }
                Button("Reformer Pilates (+45 dk) Kaydet") {
                    store.addCardioRecoveryLog(CardioRecoveryEntry(
                        dateKey: AppStore.todayKey(),
                        type: "reformer",
                        title: "Reformer Pilates",
                        durationMinutes: 45,
                        calories: 190
                    ))
                    showPoolSheet = false
                    showToast("+45 dk Reformer kaydedildi")
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(DemirTheme.secondaryText)
                Spacer()
            }
            .padding(20)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Havuz & Reformer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { showPoolSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
        .preferredColorScheme(.dark)
    }

    private var tabataSheet: some View {
        let round = min(8, (tabataSec / 30) + 1)
        let pos = tabataSec % 30
        let isDone = tabataSec >= 240
        let isWork = !isDone && pos < 20
        let rem = isDone ? 0 : (isWork ? 20 - pos : 30 - pos)
        return NavigationStack {
            VStack(spacing: 18) {
                Text("Tur \(round) / 8")
                    .font(.subheadline)
                    .foregroundStyle(DemirTheme.secondaryText)
                Text("\(rem)s")
                    .font(.system(size: 64, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isDone ? DemirTheme.accent : (isWork ? DemirTheme.accent : DemirTheme.warning))
                Text(isDone ? "Tamamlandı" : (isWork ? "Efor" : "Dinlen"))
                    .font(.headline)
                    .foregroundStyle(DemirTheme.neutralText)
                DemirPrimaryButton(title: tabataRunning ? "Duraklat" : (isDone ? "Yeniden Başlat" : "Başlat")) {
                    if isDone { tabataSec = 0 }
                    tabataRunning.toggle()
                }
                Spacer()
            }
            .padding(24)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("HIIT Tabata (4 dk)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { showTabataSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
        .preferredColorScheme(.dark)
    }
}
