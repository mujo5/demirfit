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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Gym + Watch Status Strip
                    HStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(store.isClosedToday ? DemirTheme.coral : DemirTheme.emerald)
                                .frame(width: 8, height: 8)
                            Text(store.activeGym.name)
                                .font(.caption.bold())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                        Spacer()
                        HStack(spacing: 5) {
                            Image(systemName: "applewatch")
                                .font(.caption2)
                            Text(watch.isReachable ? "Bağlı" : (watch.isPaired ? "Eşli" : "Bekliyor"))
                                .font(.caption2.bold())
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background((watch.isReachable ? DemirTheme.emerald : DemirTheme.cyan).opacity(0.14))
                        .foregroundStyle(watch.isReachable ? DemirTheme.emerald : DemirTheme.cyan)
                        .clipShape(Capsule())
                    }

                    if store.isClosedToday {
                        DemirCard(padding: 12, cornerRadius: 14, accentGlow: DemirTheme.coral) {
                            HStack(spacing: 10) {
                                Image(systemName: "calendar.badge.exclamationmark")
                                    .foregroundStyle(DemirTheme.coral)
                                Text("Bugün \(store.activeGym.name) kapalı (\(store.activeGym.hours)). Ev profilini veya dinlenme gününü seçebilirsin.")
                                    .font(.caption)
                                    .foregroundStyle(DemirTheme.coral)
                            }
                        }
                    }

                    // Hero Next Workout Card
                    DemirCard(padding: 18, cornerRadius: 22, accentGlow: DemirTheme.emerald, useHeroGradient: true) {
                        HStack {
                            Text(store.currentProgram.name.uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.8)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(DemirTheme.emerald.opacity(0.18))
                                .foregroundStyle(DemirTheme.emerald)
                                .clipShape(Capsule())
                            Spacer()
                            Label("~\(store.nextProgramDay.estimatedMinutes) dk", systemImage: "clock")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Text(store.nextProgramDay.name)
                            .font(.title2.bold())
                            .foregroundStyle(.white)

                        HStack(spacing: 8) {
                            DemirChip(label: store.nextProgramDay.focus, isSelected: true, color: DemirTheme.cyan)
                            DemirChip(label: "\(store.nextProgramDay.exercises.count) hareket", isSelected: false)
                            DemirChip(label: "3D Rehberli", isSelected: true, color: DemirTheme.emerald)
                        }

                        DemirPrimaryButton(
                            title: store.activeWorkout == nil ? "Antrenmanı Başlat" : "Aktif Antrenmana Dön",
                            systemImage: store.activeWorkout == nil ? "play.fill" : "bolt.fill"
                        ) {
                            if store.activeWorkout == nil {
                                store.startWorkout(program: store.currentProgram, day: store.nextProgramDay)
                            }
                            onSwitchTab(2)
                        }
                        .padding(.top, 4)
                    }

                    // WHOOP-style Morning Readiness Card
                    let readiness = SEReadinessEngine.calculateReadiness(input: store.readinessInput)
                    let stress = HealthSafetyEngine.detectStressSignal(input: store.readinessInput)
                    let readyColor = readiness.score >= 78 ? DemirTheme.emerald : (readiness.score >= 55 ? DemirTheme.amber : DemirTheme.coral)

                    DemirCard(padding: 16, accentGlow: readyColor) {
                        DemirSectionHeader(
                            eyebrow: "Apple Watch SE",
                            title: "Sabah Hazırlık · \(readiness.tierTR)",
                            trailingText: "Düzenle",
                            trailingColor: DemirTheme.cyan
                        )
                        .onTapGesture {
                            hrvText = "\(Int(store.readinessInput.hrvMs))"
                            rhrText = "\(Int(store.readinessInput.restingHrBpm))"
                            sleepText = String(format: "%.1f", store.readinessInput.sleepHours)
                            showReadinessEditor = true
                        }

                        HStack(spacing: 16) {
                            DemirCircularRing(
                                progress: Double(readiness.score) / 100.0,
                                valueText: "\(readiness.score)",
                                subtitle: "/100",
                                tint: readyColor,
                                size: 78,
                                lineWidth: 7
                            )

                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    metricPill("HRV", "\(Int(store.readinessInput.hrvMs))ms", DemirTheme.cyan)
                                    metricPill("Nabız", "\(Int(store.readinessInput.restingHrBpm))", DemirTheme.coral)
                                    metricPill("Uyku", String(format: "%.1fs", store.readinessInput.sleepHours), DemirTheme.emerald)
                                }
                                Text(readiness.coachNoteTR)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if stress.level != "normal" {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                Text("\(stress.titleTR): \(stress.adviceTR)")
                            }
                            .font(.caption2.bold())
                            .foregroundStyle(stress.level == "alert" ? DemirTheme.coral : DemirTheme.amber)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background((stress.level == "alert" ? DemirTheme.coral : DemirTheme.amber).opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }

                    // Visual Mesocycle Timeline
                    let mesoRx = MesocycleEngine.prescription(for: store.mesocycle)
                    DemirCard {
                        DemirSectionHeader(
                            eyebrow: "Mezösiklus Planı",
                            title: "Hafta \(store.mesocycle.currentWeek) / \(store.mesocycle.totalWeeks)",
                            trailingText: mesoRx.phaseLabelTR,
                            trailingColor: store.mesocycle.isDeloadActive ? DemirTheme.amber : DemirTheme.emerald
                        )

                        HStack(spacing: 6) {
                            ForEach(1...store.mesocycle.totalWeeks, id: \.self) { wk in
                                let isCurrent = wk == store.mesocycle.currentWeek
                                let isDone = wk < store.mesocycle.currentWeek
                                let isDeloadWk = wk == store.mesocycle.totalWeeks
                                VStack(spacing: 4) {
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill(
                                            isCurrent
                                                ? (isDeloadWk || store.mesocycle.isDeloadActive ? DemirTheme.amber : DemirTheme.emerald)
                                                : (isDone ? DemirTheme.emerald.opacity(0.45) : Color.white.opacity(0.10))
                                        )
                                        .frame(height: 8)
                                    Text(isDeloadWk ? "DL" : "H\(wk)")
                                        .font(.system(size: 10, weight: isCurrent ? .bold : .medium, design: .monospaced))
                                        .foregroundStyle(isCurrent ? .white : .secondary)
                                }
                            }
                        }

                        Text(mesoRx.noteTR)
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            Button {
                                DemirTheme.hapticLight()
                                store.advanceMesocycleWeek()
                            } label: {
                                Text("Haftayı İlerlet →")
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(DemirTheme.cardElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 11))
                            }
                            Button {
                                DemirTheme.hapticLight()
                                store.toggleDeload()
                            } label: {
                                Text(store.mesocycle.isDeloadActive ? "Deload Açık" : "Deload")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(store.mesocycle.isDeloadActive ? DemirTheme.amber.opacity(0.24) : DemirTheme.cardElevated)
                                    .foregroundStyle(store.mesocycle.isDeloadActive ? DemirTheme.amber : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 11))
                            }
                        }
                    }

                    // Apple Watch SE Status & Diagnostics
                    DemirCard {
                        HStack {
                            Image(systemName: "applewatch")
                                .font(.title2)
                                .foregroundStyle(watch.isReachable ? DemirTheme.emerald : (watch.isPaired ? DemirTheme.cyan : .secondary))
                                .frame(width: 42, height: 42)
                                .background(DemirTheme.cardElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Apple Watch SE Bağlantısı")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                Text(watch.statusTextTR)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let hr = watch.liveHeartRateBpm {
                                Label("\(hr)", systemImage: "heart.fill")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(DemirTheme.coral)
                            } else {
                                Button(showWatchDiagnostics ? "Gizle" : "Teşhis") {
                                    watch.refreshStatus()
                                    withAnimation(.easeInOut(duration: 0.2)) { showWatchDiagnostics.toggle() }
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(DemirTheme.cyan.opacity(0.14))
                                .foregroundStyle(DemirTheme.cyan)
                                .clipShape(Capsule())
                            }
                        }

                        if showWatchDiagnostics {
                            Divider().overlay(Color.white.opacity(0.08))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("• Eşleşme (isPaired): \(watch.isPaired ? "EVET ✓" : "HAYIR")")
                                Text("• Watch Uygulaması: \(watch.isWatchAppInstalled ? "Yüklü ✓" : "Bekliyor")")
                                Text("• Canlı Erişim: \(watch.isReachable ? "Bağlı ✓" : "Kapalı")")
                                Text("Xcode'da Watch SE görünmüyorsa:").font(.caption2.bold()).foregroundStyle(.white).padding(.top, 4)
                                Text("1) Watch SE'de 4 haneli Şifre (Passcode) açık ve kilidi açılmış olsun.")
                                Text("2) Mac Studio, iPhone ve Watch SE aynı Wi-Fi'da olsun (VPN kapalı).")
                                Text("3) Xcode > Window > Devices and Simulators (⌘⇧2) açık bekleyin.")
                                Text("4) Saatte Developer Mode belirdiğinde açıp yeniden başlatın.")
                            }
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        }
                    }

                    // Berlika Recovery & Cardio Actions
                    DemirCard {
                        DemirSectionHeader(
                            eyebrow: "Berlika Spor Tesisi",
                            title: "Havuz, Toparlanma & HIIT",
                            trailingText: "25m × \(Int(swimLaps)) = \(Int(swimLaps) * 25)m",
                            trailingColor: DemirTheme.cyan
                        )

                        Slider(value: $swimLaps, in: 4...40, step: 2)
                            .tint(DemirTheme.cyan)

                        if let quickNotice {
                            Text(quickNotice)
                                .font(.caption2.bold())
                                .foregroundStyle(DemirTheme.emerald)
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            recoveryTile("+ Havuz", "figure.pool.swim", DemirTheme.cyan) {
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
                            recoveryTile("+12d Sauna", "flame.fill", DemirTheme.amber) {
                                store.addCardioRecoveryLog(CardioRecoveryEntry(
                                    dateKey: AppStore.todayKey(),
                                    type: "sauna_hamam",
                                    title: "Sauna / Hamam",
                                    durationMinutes: 12,
                                    calories: 35
                                ))
                                flash("+12 dk sauna kaydedildi ✓")
                            }
                            recoveryTile("+45d Reformer", "figure.pilates", .purple) {
                                store.addCardioRecoveryLog(CardioRecoveryEntry(
                                    dateKey: AppStore.todayKey(),
                                    type: "reformer",
                                    title: "Reformer Pilates",
                                    durationMinutes: 45,
                                    calories: 190
                                ))
                                flash("+45 dk Reformer kaydedildi ✓")
                            }
                            recoveryTile("4 dk Tabata", "bolt.heart.fill", DemirTheme.emerald) {
                                withAnimation { tabataOpen.toggle() }
                            }
                        }

                        if tabataOpen {
                            let round = min(8, (tabataSec / 30) + 1)
                            let pos = tabataSec % 30
                            let isDone = tabataSec >= 240
                            let isWork = !isDone && pos < 20
                            let rem = isDone ? 0 : (isWork ? 20 - pos : 30 - pos)
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("HIIT Tabata · Tur \(round)/8")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                    Text(isDone ? "Tamamlandı!" : (isWork ? "Efor (Maksimum)" : "Dinlen"))
                                        .font(.caption2.bold())
                                        .foregroundStyle(isWork ? DemirTheme.emerald : DemirTheme.amber)
                                }
                                Spacer()
                                Text("\(rem)s")
                                    .font(.title2.bold().monospacedDigit())
                                    .foregroundStyle(isWork ? DemirTheme.emerald : DemirTheme.amber)
                                Button(tabataRunning ? "Duraklat" : "Başlat") {
                                    if isDone { tabataSec = 0 }
                                    tabataRunning.toggle()
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(DemirTheme.emerald)
                                .foregroundStyle(.black)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .padding(12)
                            .background(DemirTheme.cardElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                        }
                    }

                    // Gym Profile Shortcut
                    NavigationLink {
                        GymProfileView()
                    } label: {
                        DemirCard {
                            HStack {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.title3)
                                    .foregroundStyle(DemirTheme.amber)
                                    .frame(width: 40, height: 40)
                                    .background(DemirTheme.amber.opacity(0.14))
                                    .clipShape(RoundedRectangle(cornerRadius: 11))
                                VStack(alignment: .leading, spacing: 2) {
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
                        }
                    }
                }
                .padding()
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("DemirFit")
            .onAppear { watch.refreshStatus() }
            .onReceive(tabataTimer) { _ in
                guard tabataRunning else { return }
                let prevPhase = (tabataSec % 30) < 20
                tabataSec += 1
                let newPhase = (tabataSec % 30) < 20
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
                    flash("+4 dk HIIT Tabata kaydedildi ✓")
                } else if newPhase != prevPhase {
                    DemirTheme.hapticLight()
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
                .preferredColorScheme(.dark)
            }
        }
    }

    private func metricPill(_ label: String, _ val: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.secondary)
            Text(val)
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DemirTheme.cardElevated)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func recoveryTile(_ title: String, _ icon: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.caption.bold())
                Text(title).font(.caption.bold()).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 42)
            .background(color.opacity(0.16))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.28), lineWidth: 1))
        }
    }

    private func flash(_ msg: String) {
        quickNotice = msg
        DemirTheme.hapticSuccess()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if quickNotice == msg { quickNotice = nil }
        }
    }
}
