import Combine
import DemirFitCore
import SwiftUI
import UniformTypeIdentifiers

struct DashboardView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared
    let onSwitchTab: (Int) -> Void

    @State private var showWatchSheet = false
    @State private var showSettingsSheet = false
    @State private var showGymWizard = false
    @State private var showQRScanner = false
    @State private var showReadinessEditor = false
    @State private var showPoolSheet = false
    @State private var showTabataSheet = false
    @State private var swimLaps: Double = 12
    @State private var tabataRunning = false
    @State private var tabataSec = 0
    @State private var toastMessage: String?

    @State private var isSyncingHealth = false
    @State private var healthSyncNote: String?

    @State private var showBackupExporter = false
    @State private var showBackupImporter = false
    @State private var backupDocument = DemirFitBackupDocument()
    @State private var backupAlertMessage: String?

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
                    // Active Gym Switcher Strip
                    HStack {
                        Menu {
                            ForEach(store.savedGyms) { gym in
                                Button {
                                    DemirTheme.hapticLight()
                                    store.selectGym(gym.id)
                                } label: {
                                    Label(
                                        "\(gym.name) (\(gym.availableEquipmentIds.count) alet)",
                                        systemImage: gym.id == store.activeGymId ? "checkmark.circle.fill" : "building.2"
                                    )
                                }
                            }
                            Divider()
                            Button {
                                showGymWizard = true
                            } label: {
                                Label("Yeni Salon Kurulum Sihirbazı", systemImage: "plus.circle")
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.caption)
                                    .foregroundStyle(DemirTheme.accent)
                                Text(store.activeGym.name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DemirTheme.neutralText)
                                    .lineLimit(1)
                                Text("\(store.activeGym.availableEquipmentIds.count) alet")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(DemirTheme.secondaryText)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(DemirTheme.secondaryText)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(DemirTheme.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(DemirTheme.hairline, lineWidth: 1))
                        }

                        Spacer()

                        Button {
                            DemirTheme.hapticLight()
                            showQRScanner = true
                        } label: {
                            Label("QR Giriş", systemImage: "qrcode.viewfinder")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(DemirTheme.accent)
                                .foregroundStyle(.black)
                                .clipShape(Capsule())
                        }

                        Button {
                            DemirTheme.hapticLight()
                            showGymWizard = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.caption.weight(.bold))
                                .padding(8)
                                .background(DemirTheme.surfaceElevated)
                                .foregroundStyle(DemirTheme.accent)
                                .clipShape(Circle())
                        }
                    }

                    // Compact Salon Ziyaret & Gelişim Şeridi
                    Button {
                        DemirTheme.hapticLight()
                        showQRScanner = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: store.checkIns.isEmpty ? "qrcode" : "checkmark.seal.fill")
                                .font(.caption)
                                .foregroundStyle(DemirTheme.accent)
                            if let last = store.lastCheckInForActiveGym {
                                Text("Bu ay \(store.monthlyCheckInCount) giriş  ·  Son: \(last.checkedInAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption.weight(.medium).monospacedDigit())
                                    .foregroundStyle(DemirTheme.neutralText)
                                    .lineLimit(1)
                            } else {
                                Text("Salona girişte QR okut → girişini, serini ve gelişimini takip et")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(DemirTheme.secondaryText)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(DemirTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(DemirPressScaleStyle())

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

                    // Module 1: Whoop Readiness Hero Card
                    Button {
                        DemirTheme.hapticLight()
                        hrvText = "\(Int(store.readinessInput.hrvMs))"
                        rhrText = "\(Int(store.readinessInput.restingHrBpm))"
                        sleepText = String(format: "%.1f", store.readinessInput.sleepHours)
                        healthSyncNote = nil
                        showReadinessEditor = true
                    } label: {
                        let ringTint = readiness.score >= 78 ? DemirTheme.accent : (readiness.score >= 55 ? DemirTheme.warning : DemirTheme.danger)
                        DemirCard(padding: 18, cornerRadius: 20) {
                            HStack(spacing: 16) {
                                DemirCircularRing(
                                    progress: Double(readiness.score) / 100.0,
                                    valueText: "\(readiness.score)",
                                    subtitle: "hazırlık",
                                    tint: ringTint,
                                    size: 102,
                                    lineWidth: 9
                                )

                                VStack(alignment: .leading, spacing: 8) {
                                    Text(readiness.tierTR)
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(DemirTheme.neutralText)

                                    HStack(spacing: 6) {
                                        biometricPill("HRV \(Int(store.readinessInput.hrvMs))")
                                        biometricPill("Nabız \(Int(store.readinessInput.restingHrBpm))")
                                        biometricPill(String(format: "%.1fsa", store.readinessInput.sleepHours))
                                    }

                                    Text(readiness.coachNoteTR)
                                        .font(.caption)
                                        .foregroundStyle(DemirTheme.secondaryText)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .buttonStyle(DemirPressScaleStyle())

                    // Module 2: Akıllı Öneri Hero Card
                    let rec = store.recommendedDayForToday
                    DemirCard(padding: 20, cornerRadius: 20) {
                        HStack {
                            Text("AKILLI ÖNERİ · %\(rec.avgReadinessPct) HAZIR")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(DemirTheme.accent)
                            Spacer()
                            Menu {
                                ForEach(store.currentProgram.days) { day in
                                    Button(day.name) {
                                        DemirTheme.hapticMedium()
                                        store.startWorkout(program: store.currentProgram, day: day)
                                        onSwitchTab(1)
                                    }
                                }
                            } label: {
                                Text("Gün Değiştir")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(DemirTheme.surfaceElevated)
                                    .foregroundStyle(DemirTheme.secondaryText)
                                    .clipShape(Capsule())
                            }
                        }

                        Text(rec.day.name)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(DemirTheme.neutralText)

                        Text("\(rec.day.estimatedMinutes) dk  ·  \(rec.day.exercises.count) hareket  ·  \(rec.day.focus)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(DemirTheme.secondaryText)

                        Text(rec.reasonTR)
                            .font(.caption)
                            .foregroundStyle(DemirTheme.neutralText.opacity(0.85))

                        if let autoNote = rec.autoRegulatedNoteTR {
                            HStack(spacing: 8) {
                                Text(autoNote)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(store.bypassReadinessAutoReg ? DemirTheme.secondaryText : DemirTheme.warning)
                                Spacer()
                                Button(store.bypassReadinessAutoReg ? "Koru" : "%100 Yap") {
                                    DemirTheme.hapticLight()
                                    store.bypassReadinessAutoReg.toggle()
                                }
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(DemirTheme.accent)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(DemirTheme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        DemirPrimaryButton(
                            title: store.activeWorkout == nil ? "Antrenmanı Başlat" : "Antrenmana Dön",
                            systemImage: store.activeWorkout == nil ? "play.fill" : "arrow.right"
                        ) {
                            if store.activeWorkout == nil {
                                store.startWorkout(program: store.currentProgram, day: rec.day)
                            }
                            onSwitchTab(1)
                        }
                        .padding(.top, 2)
                    }

                    // Module 2b: Recomposition Daily Target Strip
                    let rx = store.todayNutritionPrescription
                    DemirCard(padding: 13, cornerRadius: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(rx.modeLabelTR)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(rx.isTrainingDay ? DemirTheme.accent : DemirTheme.neutralText)
                                Text("\(rx.calories) kcal  ·  \(rx.proteinG)g P  ·  \(rx.carbsG)g K  ·  \(String(format: "%.1f", Double(rx.waterMl) / 1000.0))L su")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(DemirTheme.secondaryText)
                            }
                            Spacer()
                            Image(systemName: rx.isTrainingDay ? "bolt.fill" : "moon.stars.fill")
                                .font(.subheadline)
                                .foregroundStyle(rx.isTrainingDay ? DemirTheme.accent : DemirTheme.secondaryText)
                        }
                    }

                    // Module 3: 2-Column Quick Metrics
                    HStack(spacing: 10) {
                        Button {
                            DemirTheme.hapticLight()
                            store.addWater(ml: 250)
                            showToast("+250 ml su eklendi")
                        } label: {
                            metricTile(
                                title: "Su (+250 ml)",
                                value: String(format: "%.1f", Double(waterMl) / 1000.0),
                                unit: "L"
                            )
                        }
                        .buttonStyle(DemirPressScaleStyle())

                        Button {
                            showSettingsSheet = true
                        } label: {
                            metricTile(
                                title: "Mezösiklus",
                                value: store.mesocycle.isDeloadActive ? "Deload" : "H\(store.mesocycle.currentWeek)",
                                unit: store.mesocycle.isDeloadActive ? "" : "/\(store.mesocycle.totalWeeks)"
                            )
                        }
                        .buttonStyle(DemirPressScaleStyle())
                    }

                    // Module 3: 7-Day Consistency Strip
                    weeklyConsistencyCard

                    // Module 4: Minimal Quick Log Strip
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
                .padding(.bottom, 20)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("DemirFit")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if store.wearableMode == .appleWatch {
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
            .sheet(isPresented: $showQRScanner) {
                GymQRScannerSheet(onSwitchTab: onSwitchTab)
                    .environmentObject(store)
            }
            .sheet(isPresented: Binding(
                get: { store.pendingCheckInBrief != nil },
                set: { if !$0 { store.pendingCheckInBrief = nil } }
            )) {
                if let brief = store.pendingCheckInBrief {
                    GymQRScannerSheet(onSwitchTab: onSwitchTab, initialBrief: brief)
                        .environmentObject(store)
                }
            }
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
            .sheet(isPresented: $showGymWizard) { GymSetupWizardView() }
            .sheet(isPresented: $showReadinessEditor) { readinessEditorSheet }
            .sheet(isPresented: $showPoolSheet) {
                SwimHubView()
                    .environmentObject(store)
            }
            .sheet(isPresented: $showTabataSheet) { tabataSheet }
            .alert("Yedekleme", isPresented: Binding(get: { backupAlertMessage != nil }, set: { if !$0 { backupAlertMessage = nil } })) {
                Button("Tamam", role: .cancel) { backupAlertMessage = nil }
            } message: {
                Text(backupAlertMessage ?? "")
            }
        }
    }

    private var weeklyConsistencyCard: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let weekday = cal.component(.weekday, from: today) // 1 = Sun, 2 = Mon...
        let offsetToMonday = (weekday + 5) % 7
        let monday = cal.date(byAdding: .day, value: -offsetToMonday, to: today) ?? today

        let keyFmt = DateFormatter()
        keyFmt.dateFormat = "yyyy-MM-dd"
        let labels = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]

        let workoutDays = Set(store.sessions.filter { $0.endedAt != nil }.map { keyFmt.string(from: $0.startedAt) })
        let cardioDays = Set(store.cardioRecoveryLogs.map(\.dateKey))
        let weekKeys = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: monday) }
        let activeCount = weekKeys.filter {
            let k = keyFmt.string(from: $0)
            return workoutDays.contains(k) || cardioDays.contains(k)
        }.count

        return DemirCard(padding: 14) {
            HStack {
                Text("Bu Hafta")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(DemirTheme.secondaryText)
                Spacer()
                Text("\(activeCount) / 7 gün aktif")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(activeCount > 0 ? DemirTheme.accent : DemirTheme.secondaryText)
            }

            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { idx in
                    let dayDate = weekKeys[idx]
                    let key = keyFmt.string(from: dayDate)
                    let isToday = cal.isDate(dayDate, inSameDayAs: today)
                    let hasStrength = workoutDays.contains(key)
                    let hasCardio = cardioDays.contains(key)
                    let isActive = hasStrength || hasCardio

                    VStack(spacing: 6) {
                        Text(labels[idx])
                            .font(.system(size: 10, weight: isToday ? .bold : .medium))
                            .foregroundStyle(isToday ? DemirTheme.neutralText : DemirTheme.secondaryText)

                        Circle()
                            .fill(hasStrength ? DemirTheme.accent : (hasCardio ? DemirTheme.warning : DemirTheme.surfaceElevated))
                            .frame(width: 24, height: 24)
                            .overlay {
                                if isActive {
                                    Image(systemName: hasStrength ? "checkmark" : "drop.fill")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.black)
                                }
                            }
                            .overlay {
                                if isToday {
                                    Circle()
                                        .stroke(isActive ? Color.white.opacity(0.6) : DemirTheme.accent, lineWidth: 1.5)
                                        .frame(width: 30, height: 30)
                                }
                            }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func biometricPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(DemirTheme.neutralText)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(DemirTheme.surfaceElevated)
            .clipShape(Capsule())
    }

    private func metricTile(title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(DemirTheme.secondaryText)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(DemirTheme.metricFont(22, weight: .bold))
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
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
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
                Section("Saat Görünmüyorsa") {
                    Text("1. Saat parolası açık ve kilitli değilse kontrol et.")
                    Text("2. Mac, iPhone ve Watch aynı Wi-Fi ağında olsun (VPN kapalı).")
                    Text("3. Xcode > Devices and Simulators (⌘⇧2) açık bekleyin.")
                    Text("4. Saatte Developer Mode belirdiğinde etkinleştir.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Apple Watch")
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
                Section("Yedekle & Geri Yükle (iCloud Drive / Dosyalar)") {
                    Text("Verilerin telefon içinde otomatik yedeklenir. iCloud Drive'a JSON olarak dışa aktarabilir veya geri yükleyebilirsin.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        if let data = store.exportBackupData() {
                            backupDocument = DemirFitBackupDocument(data: data)
                            showBackupExporter = true
                        } else {
                            backupAlertMessage = "Yedek dosyası oluşturulamadı."
                        }
                    } label: {
                        Label("Yedeği Dışa Aktar", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        showBackupImporter = true
                    } label: {
                        Label("Yedekten Geri Yükle", systemImage: "square.and.arrow.down")
                    }
                }
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { showSettingsSheet = false }
                }
            }
            .fileExporter(
                isPresented: $showBackupExporter,
                document: backupDocument,
                contentType: .json,
                defaultFilename: "demirfit-yedek-\(AppStore.todayKey())"
            ) { result in
                switch result {
                case .success:
                    DemirTheme.hapticSuccess()
                    backupAlertMessage = "Yedek dosyası kaydedildi."
                case .failure(let error):
                    backupAlertMessage = "Dışa aktarma başarısız: \(error.localizedDescription)"
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let accessing = url.startAccessingSecurityScopedResource()
                    defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        try store.importBackupData(data)
                        DemirTheme.hapticSuccess()
                        backupAlertMessage = "Yedek başarıyla geri yüklendi."
                    } catch {
                        backupAlertMessage = "Geri yükleme başarısız: \(error.localizedDescription)"
                    }
                case .failure(let error):
                    backupAlertMessage = "Dosya açılamadı: \(error.localizedDescription)"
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
                Section("Apple Sağlık / Saat Verisi") {
                    Button {
                        guard !isSyncingHealth else { return }
                        isSyncingHealth = true
                        healthSyncNote = nil
                        Task {
                            await store.syncHealthKitBiometrics()
                            hrvText = "\(Int(store.readinessInput.hrvMs))"
                            rhrText = "\(Int(store.readinessInput.restingHrBpm))"
                            sleepText = String(format: "%.1f", store.readinessInput.sleepHours)
                            isSyncingHealth = false
                            let hasAny = HealthKitManager.shared.latestHrvMs != nil
                                || HealthKitManager.shared.latestRestingHrBpm != nil
                                || HealthKitManager.shared.latestSleepHours != nil
                            healthSyncNote = hasAny ? "Apple Sağlık verileri güncellendi." : "Yeni Sağlık verisi bulunamadı."
                            DemirTheme.hapticLight()
                        }
                    } label: {
                        HStack {
                            Label("HealthKit Senkronize Et", systemImage: "heart.text.square")
                            Spacer()
                            if isSyncingHealth {
                                ProgressView()
                            }
                        }
                    }
                    if let note = healthSyncNote {
                        Text(note).font(.caption).foregroundStyle(DemirTheme.secondaryText)
                    }
                }
                Section("Manuel Düzenle") {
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
                        title: "\(store.activeGym.name) Havuz",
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
