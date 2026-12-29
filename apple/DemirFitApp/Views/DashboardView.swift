import DemirFitCore
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared
    let onSwitchTab: (Int) -> Void

    @State private var showWatchDiagnostics = false
    @State private var showReadinessEditor = false
    @State private var swimLaps: Double = 12
    @State private var quickNotice: String?

    @State private var tabataOpen = false
    @State private var tabataRunning = false
    @State private var tabataSec = 0
    private let tabataTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    @State private var hrvText = ""
    @State private var rhrText = ""
    @State private var sleepText = ""

    private let emerald = Color(red: 0.20, green: 0.83, blue: 0.60)
    private let cardBg = Color(red: 0.07, green: 0.08, blue: 0.11)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if store.isClosedToday {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar.badge.exclamationmark")
                                .foregroundStyle(.pink)
                            Text("Bugün \(store.activeGym.name) kapalı (\(store.activeGym.hours)). Ev profilini veya dinlenme gününü seçebilirsin.")
                                .font(.caption)
                                .foregroundStyle(.pink)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.pink.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    // Hero Next Workout Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(store.currentProgram.name)
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(emerald.opacity(0.18))
                                .foregroundStyle(emerald)
                                .clipShape(Capsule())
                            Spacer()
                            Label("~\(store.nextProgramDay.estimatedMinutes) dk", systemImage: "clock")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text(store.nextProgramDay.name)
                            .font(.title2.bold())
                        Text("Hedef: \(store.nextProgramDay.focus) · \(store.nextProgramDay.exercises.count) hareket")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Button {
                            if store.activeWorkout == nil {
                                store.startWorkout(program: store.currentProgram, day: store.nextProgramDay)
                            }
                            onSwitchTab(2)
                        } label: {
                            HStack {
                                Image(systemName: store.activeWorkout == nil ? "play.fill" : "bolt.fill")
                                Text(store.activeWorkout == nil ? "Antrenmanı Başlat" : "Aktif Antrenmana Dön")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(emerald)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding()
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 20))

                    // Watch SE Morning Readiness + Stress Early Warning
                    let readiness = SEReadinessEngine.calculateReadiness(input: store.readinessInput)
                    let stress = HealthSafetyEngine.detectStressSignal(input: store.readinessInput)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("\(readiness.score)")
                                .font(.title2.bold().monospacedDigit())
                                .foregroundStyle(readiness.score >= 78 ? emerald : (readiness.score >= 55 ? .orange : .pink))
                                .frame(width: 48, height: 48)
                                .background(Color.cyan.opacity(0.14))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Watch SE Sabah Hazırlık · \(readiness.tierTR)")
                                    .font(.subheadline.bold())
                                Text("HRV \(Int(store.readinessInput.hrvMs))ms · Nabız \(Int(store.readinessInput.restingHrBpm)) · Uyku \(String(format: "%.1f", store.readinessInput.sleepHours))s")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Düzenle") {
                                hrvText = "\(Int(store.readinessInput.hrvMs))"
                                rhrText = "\(Int(store.readinessInput.restingHrBpm))"
                                sleepText = String(format: "%.1f", store.readinessInput.sleepHours)
                                showReadinessEditor = true
                            }
                            .font(.caption.bold())
                            .foregroundStyle(.cyan)
                        }
                        Text(readiness.coachNoteTR)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if stress.level != "normal" {
                            Label("\(stress.titleTR): \(stress.adviceTR)", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption2.bold())
                                .foregroundStyle(stress.level == "alert" ? .pink : .orange)
                        }
                    }
                    .padding()
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Mesocycle & Deload Card
                    let mesoRx = MesocycleEngine.prescription(for: store.mesocycle)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Mezösiklus · Hafta \(store.mesocycle.currentWeek)/\(store.mesocycle.totalWeeks)")
                                .font(.subheadline.bold())
                            Spacer()
                            Text(mesoRx.phaseLabelTR)
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background((store.mesocycle.isDeloadActive ? Color.orange : emerald).opacity(0.18))
                                .foregroundStyle(store.mesocycle.isDeloadActive ? .orange : emerald)
                                .clipShape(Capsule())
                        }
                        Text(mesoRx.noteTR)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Button("Haftayı İlerlet →") { store.advanceMesocycleWeek() }
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            Button(store.mesocycle.isDeloadActive ? "Deload Açık" : "Deload") { store.toggleDeload() }
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(store.mesocycle.isDeloadActive ? Color.orange.opacity(0.25) : Color.white.opacity(0.08))
                                .foregroundStyle(store.mesocycle.isDeloadActive ? .orange : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .padding()
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Apple Watch SE Status & Diagnostics
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "applewatch")
                                .font(.title2)
                                .foregroundStyle(watch.isReachable ? emerald : (watch.isPaired ? .cyan : .secondary))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Apple Watch SE Bağlantısı")
                                    .font(.subheadline.bold())
                                Text(watch.statusTextTR)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let hr = watch.liveHeartRateBpm {
                                Label("\(hr)", systemImage: "heart.fill")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.pink)
                            } else {
                                Button(showWatchDiagnostics ? "Gizle" : "Teşhis") {
                                    watch.refreshStatus()
                                    showWatchDiagnostics.toggle()
                                }
                                .font(.caption.bold())
                                .foregroundStyle(.cyan)
                            }
                        }

                        if showWatchDiagnostics {
                            Divider()
                            VStack(alignment: .leading, spacing: 4) {
                                Text("• Eşleşme (isPaired): \(watch.isPaired ? "EVET ✓" : "HAYIR")")
                                Text("• Watch Uygulaması: \(watch.isWatchAppInstalled ? "Yüklü ✓" : "Bekliyor")")
                                Text("• Canlı Erişim: \(watch.isReachable ? "Bağlı ✓" : "Kapalı")")
                                Text("Xcode'da Watch SE görünmüyorsa:").font(.caption2.bold()).padding(.top, 4)
                                Text("1) Watch SE'de 4 haneli Şifre (Passcode) açık ve kilidi açılmış olsun.")
                                Text("2) Mac Studio, iPhone ve Watch SE aynı Wi-Fi'da olsun (VPN kapalı).")
                                Text("3) Xcode > Window > Devices and Simulators (⌘⇧2) açık bekleyin.")
                                Text("4) Saatte Developer Mode belirdiğinde açıp yeniden başlatın.")
                            }
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Quick Pool / Sauna / Reformer / HIIT Tabata
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Berlika Hızlı Havuz & Kardiyo", systemImage: "figure.pool.swim")
                                .font(.subheadline.bold())
                            Spacer()
                            Text("25m × \(Int(swimLaps)) = \(Int(swimLaps) * 25)m")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.cyan)
                        }
                        Slider(value: $swimLaps, in: 4...40, step: 2)
                            .tint(.cyan)

                        if let quickNotice {
                            Text(quickNotice)
                                .font(.caption2.bold())
                                .foregroundStyle(emerald)
                        }

                        HStack(spacing: 6) {
                            Button("+ Havuz") {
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
                                flash("+\(meters)m havuz kaydedildi ✓")
                            }
                            .font(.caption2.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.cyan)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                            Button("+12d Sauna") {
                                store.addCardioRecoveryLog(CardioRecoveryEntry(
                                    dateKey: AppStore.todayKey(),
                                    type: "sauna_hamam",
                                    title: "Sauna / Hamam",
                                    durationMinutes: 12,
                                    calories: 35
                                ))
                                flash("+12 dk sauna kaydedildi ✓")
                            }
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color.orange.opacity(0.22))
                            .foregroundStyle(.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                            Button("+45d Ref.") {
                                store.addCardioRecoveryLog(CardioRecoveryEntry(
                                    dateKey: AppStore.todayKey(),
                                    type: "reformer",
                                    title: "Reformer Pilates",
                                    durationMinutes: 45,
                                    calories: 190
                                ))
                                flash("+45 dk Reformer kaydedildi ✓")
                            }
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color.purple.opacity(0.25))
                            .foregroundStyle(.purple)
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                            Button("Tabata") { tabataOpen.toggle() }
                                .font(.caption2.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(emerald.opacity(0.22))
                                .foregroundStyle(emerald)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        if tabataOpen {
                            let round = min(8, (tabataSec / 30) + 1)
                            let pos = tabataSec % 30
                            let isDone = tabataSec >= 240
                            let isWork = !isDone && pos < 20
                            let rem = isDone ? 0 : (isWork ? 20 - pos : 30 - pos)
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("HIIT Tabata · Tur \(round)/8")
                                        .font(.caption.bold())
                                    Text(isDone ? "Tamamlandı!" : (isWork ? "Efor (Maksimum)" : "Dinlen"))
                                        .font(.caption2.bold())
                                        .foregroundStyle(isWork ? emerald : .orange)
                                }
                                Spacer()
                                Text("\(rem)s")
                                    .font(.title3.bold().monospacedDigit())
                                Button(tabataRunning ? "Duraklat" : "Başlat") {
                                    if isDone { tabataSec = 0 }
                                    tabataRunning.toggle()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(emerald)
                                .foregroundStyle(.black)
                                .font(.caption2)
                            }
                            .padding(10)
                            .background(Color.black.opacity(0.35))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding()
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Gym Profile Shortcut
                    NavigationLink {
                        GymProfileView()
                    } label: {
                        HStack {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading) {
                                Text(store.activeGym.name)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                Text("\(store.activeGym.availableEquipmentIds.count) / \(store.catalog.equipment.count) alet aktif · Program Üret")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding()
            }
            .navigationTitle("DemirFit")
            .background(Color(red: 0.035, green: 0.04, blue: 0.06))
            .onAppear { watch.refreshStatus() }
            .onReceive(tabataTimer) { _ in
                guard tabataRunning else { return }
                let prevPhase = (tabataSec % 30) < 20
                tabataSec += 1
                let newPhase = (tabataSec % 30) < 20
                if tabataSec >= 240 {
                    tabataRunning = false
                    VoiceCoachManager.shared.hapticSuccess()
                    store.addCardioRecoveryLog(CardioRecoveryEntry(
                        dateKey: AppStore.todayKey(),
                        type: "cardio",
                        title: "HIIT Tabata (4 dk)",
                        durationMinutes: 4,
                        calories: 52
                    ))
                    flash("+4 dk HIIT Tabata kaydedildi ✓")
                } else if newPhase != prevPhase {
                    VoiceCoachManager.shared.hapticLight()
                }
            }
            .sheet(isPresented: $showReadinessEditor) {
                NavigationStack {
                    Form {
                        Section("Watch SE Sağlık Verilerini Gir") {
                            TextField("HRV (ms)", text: $hrvText).keyboardType(.numberPad)
                            TextField("Dinlenme Nabzı (BPM)", text: $rhrText).keyboardType(.numberPad)
                            TextField("Uyku Süresi (saat)", text: $sleepText).keyboardType(.decimalPad)
                        }
                        Button("Kaydet") {
                            let hrv = Double(hrvText) ?? store.readinessInput.hrvMs
                            let rhr = Double(rhrText) ?? store.readinessInput.restingHrBpm
                            let slp = Double(sleepText.replacingOccurrences(of: ",", with: ".")) ?? store.readinessInput.sleepHours
                            store.updateReadinessInput(SEReadinessInput(
                                hrvMs: hrv,
                                restingHrBpm: rhr,
                                sleepHours: slp,
                                baselineHrvMs: store.readinessInput.baselineHrvMs,
                                baselineRhrBpm: store.readinessInput.baselineRhrBpm
                            ))
                            showReadinessEditor = false
                        }
                        .fontWeight(.bold)
                    }
                    .navigationTitle("Sabah Hazırlık")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Kapat") { showReadinessEditor = false }
                        }
                    }
                }
            }
        }
    }

    private func flash(_ msg: String) {
        quickNotice = msg
        VoiceCoachManager.shared.hapticLight()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if quickNotice == msg { quickNotice = nil }
        }
    }
}
