import DemirFitCore
import SwiftUI

struct ActiveWorkoutView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared

    @State private var plateTargetKg: Double?
    @State private var inspecting3DExercise: Exercise?
    @State private var showAddExercise = false
    @State private var addSearch = ""
    @State private var addOnlyAvailable = true
    @State private var showSummary = false
    @State private var addedHydration = false
    @State private var nowDate = Date()

    private let elapsedTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            if let workout = store.activeWorkout {
                ScrollView {
                    VStack(spacing: 12) {
                        // Elevated Sticky-Style Workout HUD
                        DemirCard(padding: 14, cornerRadius: 20, accentGlow: DemirTheme.emerald, useHeroGradient: true) {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(workout.name)
                                        .font(.headline.bold())
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    let sec = max(0, Int(nowDate.timeIntervalSince(workout.startedAt)))
                                    HStack(spacing: 8) {
                                        Label(String(format: "%02d:%02d", sec / 60, sec % 60), systemImage: "stopwatch")
                                            .foregroundStyle(DemirTheme.emerald)
                                        Text("·").foregroundStyle(.white.opacity(0.25))
                                        Text("\(Int(workout.totalTonnageKg)) kg tonaj")
                                            .foregroundStyle(.secondary)
                                    }
                                    .font(.caption.bold().monospacedDigit())
                                }
                                Spacer()
                                Button {
                                    DemirTheme.hapticLight()
                                    store.voiceCoachEnabled.toggle()
                                    store.persist()
                                } label: {
                                    Image(systemName: store.voiceCoachEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                        .font(.subheadline)
                                        .frame(width: 36, height: 36)
                                        .background(store.voiceCoachEnabled ? DemirTheme.cyan.opacity(0.18) : Color.white.opacity(0.08))
                                        .foregroundStyle(store.voiceCoachEnabled ? DemirTheme.cyan : .secondary)
                                        .clipShape(Circle())
                                }
                                if let hr = watch.liveHeartRateBpm {
                                    HStack(spacing: 4) {
                                        Image(systemName: "heart.fill")
                                        Text("\(hr)")
                                    }
                                    .font(.caption.bold().monospacedDigit())
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background(DemirTheme.coral.opacity(0.18))
                                    .foregroundStyle(DemirTheme.coral)
                                    .clipShape(Capsule())
                                }
                                Button {
                                    DemirTheme.hapticSuccess()
                                    addedHydration = false
                                    Task {
                                        await store.finishWorkout()
                                        showSummary = true
                                    }
                                } label: {
                                    Text("Bitir")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .background(DemirTheme.primaryGradient)
                                        .foregroundStyle(.black)
                                        .clipShape(Capsule())
                                }
                            }

                            if store.mesocycle.isDeloadActive {
                                Label("Deload Haftası Aktif: %85 ağırlık · RPE 6–7", systemImage: "leaf.fill")
                                    .font(.caption2.bold())
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                                    .background(DemirTheme.amber.opacity(0.16))
                                    .foregroundStyle(DemirTheme.amber)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }

                            if let bp = store.latestBloodPressure {
                                let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: bp.systolic, diastolic: bp.diastolic)
                                if assessment.avoidValsalva {
                                    Label("Tansiyon (\(bp.systolic)/\(bp.diastolic)): Nefesi kilitleme, kaldırırken ver (RPE ≤ 8).", systemImage: "heart.text.square.fill")
                                        .font(.caption2.bold())
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(8)
                                        .background(DemirTheme.coral.opacity(0.15))
                                        .foregroundStyle(DemirTheme.coral)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                            }

                            // Animated Rest Timer Bar
                            if let restEnd = store.restEndDate, restEnd > nowDate {
                                HStack(spacing: 8) {
                                    Label {
                                        Text(timerInterval: nowDate...restEnd, countsDown: true)
                                            .font(.headline.bold().monospacedDigit())
                                    } icon: {
                                        Image(systemName: "timer")
                                    }
                                    .foregroundStyle(DemirTheme.amber)
                                    Spacer()
                                    Button("-15s") { DemirTheme.hapticLight(); store.adjustRest(deltaSeconds: -15) }
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 5)
                                        .background(Color.white.opacity(0.08)).clipShape(Capsule())
                                    Button("+15s") { DemirTheme.hapticLight(); store.adjustRest(deltaSeconds: 15) }
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 5)
                                        .background(Color.white.opacity(0.08)).clipShape(Capsule())
                                    Button("Atla") { DemirTheme.hapticLight(); store.skipRest() }
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 9).padding(.vertical, 5)
                                        .background(DemirTheme.amber.opacity(0.24)).foregroundStyle(DemirTheme.amber).clipShape(Capsule())
                                }
                                .padding(10)
                                .background(DemirTheme.amber.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }

                        ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { exIdx, exLog in
                            if let ex = store.catalog.exerciseById[exLog.exerciseId] {
                                exerciseCard(exLog: exLog, exercise: ex, index: exIdx, total: workout.exercises.count)
                            }
                        }

                        HStack(spacing: 10) {
                            Button {
                                DemirTheme.hapticLight()
                                showAddExercise = true
                            } label: {
                                Label("Hareket Ekle", systemImage: "plus.circle.fill")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 46)
                                    .background(DemirTheme.emerald.opacity(0.18))
                                    .foregroundStyle(DemirTheme.emerald)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(DemirTheme.emerald.opacity(0.32), lineWidth: 1))
                            }

                            Button("İptal", role: .destructive) {
                                store.discardWorkout()
                            }
                            .font(.subheadline.bold())
                            .padding(.horizontal, 20)
                            .frame(minHeight: 46)
                            .background(DemirTheme.coral.opacity(0.14))
                            .foregroundStyle(DemirTheme.coral)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding()
                }
                .background(DemirTheme.bgCanvas.ignoresSafeArea())
                .navigationTitle("Aktif Antrenman")
                .navigationBarTitleDisplayMode(.inline)
                .onReceive(elapsedTimer) { date in nowDate = date }
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(store.allPrograms) { program in
                            DemirCard {
                                DemirSectionHeader(eyebrow: "Program", title: program.name)
                                ForEach(program.days) { day in
                                    Button {
                                        DemirTheme.hapticMedium()
                                        store.startWorkout(program: program, day: day)
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(day.name)
                                                    .font(.subheadline.bold())
                                                    .foregroundStyle(.white)
                                                Text("\(day.focus) · \(day.exercises.count) hareket")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            Image(systemName: "play.circle.fill")
                                                .font(.title2)
                                                .foregroundStyle(DemirTheme.emerald)
                                        }
                                        .padding(12)
                                        .background(DemirTheme.cardElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 13))
                                    }
                                }
                            }
                        }
                    }
                    .padding()
                }
                .background(DemirTheme.bgCanvas.ignoresSafeArea())
                .navigationTitle("Antrenman Başlat")
            }
        }
        .sheet(isPresented: Binding(
            get: { plateTargetKg != nil },
            set: { if !$0 { plateTargetKg = nil } }
        )) {
            if let kg = plateTargetKg {
                plateSheet(targetKg: kg)
            }
        }
        .sheet(isPresented: $showAddExercise) {
            addExerciseSheet
        }
        .sheet(isPresented: $showSummary) {
            if let finished = store.lastFinishedSession {
                summarySheet(session: finished)
            }
        }
        .sheet(item: $inspecting3DExercise) { ex in
            Exercise3DFullscreenSheet(exercise: ex)
        }
    }

    private func exerciseCard(exLog: ExerciseLog, exercise: Exercise, index: Int, total: Int) -> some View {
        let prevSets = store.previousWorkingSets(for: exercise.id)
        return DemirCard(padding: 14) {
            HStack(alignment: .top) {
                NavigationLink {
                    ExerciseDetailView(exercise: exercise)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                        Text("Hedef: \(exLog.targetReps) · Dinlenme \(exLog.restSeconds) sn")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                HStack(spacing: 6) {
                    if index > 0 {
                        iconAction("arrow.up") { store.moveExercise(exerciseLogId: exLog.id, direction: -1) }
                    }
                    if index < total - 1 {
                        iconAction("arrow.down") { store.moveExercise(exerciseLogId: exLog.id, direction: 1) }
                    }
                    Menu {
                        ForEach(EquipmentMatcherEngine.findAlternatives(for: exercise, profile: store.gymProfile)) { alt in
                            Button("\(alt.exercise.name) (\(alt.isAvailable ? "Mevcut" : "Eksik"))") {
                                store.swapExercise(exerciseLogId: exLog.id, newExerciseId: alt.exercise.id)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.caption2.bold())
                            .frame(width: 28, height: 28)
                            .background(DemirTheme.amber.opacity(0.16))
                            .foregroundStyle(DemirTheme.amber)
                            .clipShape(Circle())
                    }
                    Button(role: .destructive) {
                        store.removeExercise(exerciseLogId: exLog.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption2.bold())
                            .frame(width: 28, height: 28)
                            .background(DemirTheme.coral.opacity(0.14))
                            .foregroundStyle(DemirTheme.coral)
                            .clipShape(Circle())
                    }
                }
            }

            if let suggestion = ProgressiveOverloadEngine.suggestNextTarget(for: exercise, history: store.sessions) {
                Text("Öneri: \(String(format: "%.1f", suggestion.suggestedWeightKg)) kg × \(suggestion.suggestedReps) — \(suggestion.reasonTR)")
                    .font(.caption2.bold())
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(DemirTheme.emerald.opacity(0.12))
                    .foregroundStyle(DemirTheme.emerald)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            HStack(spacing: 8) {
                Button {
                    DemirTheme.hapticLight()
                    inspecting3DExercise = exercise
                } label: {
                    Label("3D Form", systemImage: "cube.transparent.fill")
                        .font(.caption2.bold())
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(DemirTheme.emerald.opacity(0.18))
                        .foregroundStyle(DemirTheme.emerald)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(DemirTheme.emerald.opacity(0.35), lineWidth: 1))
                }
                if !prevSets.isEmpty {
                    Button("Öncekileri Doldur") {
                        DemirTheme.hapticLight()
                        store.fillPreviousSets(exerciseLogId: exLog.id)
                    }
                    .font(.caption2.bold())
                    .foregroundStyle(DemirTheme.cyan)
                }
                Spacer()
                if exercise.equipmentId == "barbell" {
                    Button {
                        plateTargetKg = exLog.sets.last?.weight ?? 60
                    } label: {
                        Label("Plaka", systemImage: "scalemass")
                            .font(.caption2.bold())
                            .foregroundStyle(DemirTheme.cyan)
                    }
                }
            }

            // Set Rows (Gym-floor 44pt friendly)
            ForEach(Array(exLog.sets.enumerated()), id: \.element.id) { idx, st in
                HStack(spacing: 6) {
                    Button {
                        DemirTheme.hapticLight()
                        let types = SetType.allCases
                        let nextIdx = (types.firstIndex(of: st.type) ?? 0) + 1
                        store.updateSet(exerciseLogId: exLog.id, setId: st.id, type: types[nextIdx % types.count])
                    } label: {
                        Text(st.type == .normal ? "\(idx + 1)" : st.type.rawValue)
                            .font(.caption2.bold().monospacedDigit())
                            .frame(width: 28, height: 34)
                            .background(st.type == .warmup ? DemirTheme.amber.opacity(0.24) : DemirTheme.cardElevated)
                            .foregroundStyle(st.type == .warmup ? DemirTheme.amber : .white)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    // Weight +/- stepper
                    HStack(spacing: 2) {
                        stepperBtn("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight - 2.5) }
                        Text(st.weight.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(st.weight))" : String(format: "%.1f", st.weight))
                            .font(.caption.bold().monospacedDigit())
                            .frame(minWidth: 36)
                        stepperBtn("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight + 2.5) }
                    }
                    Text("kg").font(.system(size: 10)).foregroundStyle(.secondary)

                    // Reps +/- stepper
                    HStack(spacing: 2) {
                        stepperBtn("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps - 1) }
                        Text("\(st.reps)")
                            .font(.caption.bold().monospacedDigit())
                            .frame(minWidth: 22)
                        stepperBtn("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps + 1) }
                    }

                    Menu {
                        ForEach([6.0, 6.5, 7.0, 7.5, 8.0, 8.5, 9.0, 9.5, 10.0], id: \.self) { val in
                            Button(String(format: "RPE %.1f", val)) {
                                store.updateSet(exerciseLogId: exLog.id, setId: st.id, rpe: val)
                            }
                        }
                    } label: {
                        Text(st.rpe.map { String(format: "@%.0f", $0) } ?? "RPE")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        DemirTheme.hapticMedium()
                        store.toggleSetCompleted(exerciseLogId: exLog.id, setId: st.id)
                    } label: {
                        Image(systemName: st.completed ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .frame(width: 36, height: 36)
                            .foregroundStyle(st.completed ? DemirTheme.emerald : .secondary)
                    }
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 4)
                .background(st.completed ? DemirTheme.emerald.opacity(0.08) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            HStack(spacing: 8) {
                TextField(
                    "Kişisel makine notu (koltuk 4, pim 55...)",
                    text: Binding(
                        get: { store.exerciseNotes[exercise.id] ?? "" },
                        set: { store.saveExerciseNote($0, for: exercise.id) }
                    )
                )
                .font(.caption2)
                .padding(9)
                .background(DemirTheme.cardElevated)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    DemirTheme.hapticLight()
                    store.addSet(exerciseLogId: exLog.id)
                } label: {
                    Text("+ Set")
                        .font(.caption2.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(DemirTheme.cardElevated)
                        .foregroundStyle(DemirTheme.emerald)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }

    private func stepperBtn(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            Text(symbol)
                .font(.caption.bold())
                .frame(width: 26, height: 32)
                .background(DemirTheme.cardElevated)
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
    }

    private func iconAction(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.caption2.bold())
                .frame(width: 26, height: 26)
                .background(DemirTheme.cardElevated)
                .clipShape(Circle())
        }
    }

    private func plateSheet(targetKg: Double) -> some View {
        let res = ProgressiveOverloadEngine.calculateBarbellPlates(targetKg: targetKg, barKg: 20)
        return NavigationStack {
            VStack(spacing: 16) {
                Text(String(format: "%.1f kg", res.targetKg))
                    .font(.largeTitle.bold().monospacedDigit())
                    .foregroundStyle(DemirTheme.emerald)
                Text("20 kg bar · Her tarafa: \(String(format: "%.1f", res.perSideKg)) kg")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if res.plates.isEmpty {
                    Text("Boş 20 kg bar yeterli.").foregroundStyle(.secondary)
                } else {
                    ForEach(res.plates, id: \.plateKg) { p in
                        DemirCard(padding: 14) {
                            HStack {
                                Text("\(String(format: "%.2g", p.plateKg)) kg plaka")
                                    .font(.headline)
                                Spacer()
                                Text("× \(p.countPerSide) (her taraf)")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(DemirTheme.emerald)
                            }
                        }
                    }
                }
                Spacer()
            }
            .padding()
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Plaka Hesaplayıcı")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { plateTargetKg = nil }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var addExerciseSheet: some View {
        let filtered = store.catalog.exercises.filter { ex in
            if addOnlyAvailable && !EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile) { return false }
            if addSearch.isEmpty { return true }
            return ex.name.localizedCaseInsensitiveContains(addSearch)
        }
        return NavigationStack {
            List {
                Toggle("Sadece salonumdaki aletler", isOn: $addOnlyAvailable)
                ForEach(filtered) { ex in
                    Button(ex.name) {
                        store.addExercise(exerciseId: ex.id)
                        showAddExercise = false
                        addSearch = ""
                    }
                }
            }
            .searchable(text: $addSearch, prompt: "Hareket ara...")
            .navigationTitle("Hareket Ekle")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { showAddExercise = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func summarySheet(session: WorkoutSession) -> some View {
        let mins = max(1, session.durationSeconds / 60)
        let recMl = HealthSafetyEngine.estimateHydrationMl(durationMinutes: mins, avgHrBpm: session.avgHeartRate ?? 134, saunaMinutes: 0)
        return NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(DemirTheme.amber)
                Text("Antrenman Tamamlandı!")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                Text(session.name)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    statBox("Süre", "\(mins) dk")
                    statBox("Tonaj", "\(Int(session.totalTonnageKg)) kg")
                    statBox("Kalori", "\(session.estimatedCalories) kcal")
                }

                Button {
                    if !addedHydration {
                        store.addWater(ml: recMl)
                        addedHydration = true
                        DemirTheme.hapticSuccess()
                    }
                } label: {
                    Label(addedHydration ? "+\(recMl) ml Suya Eklendi ✓" : "Önerilen Su: +\(recMl) ml Ekle", systemImage: "drop.fill")
                        .fontWeight(.bold)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 48)
                        .background(addedHydration ? DemirTheme.cyan.opacity(0.22) : DemirTheme.cyan)
                        .foregroundStyle(addedHydration ? DemirTheme.cyan : .black)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                Spacer()
            }
            .padding()
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Özet")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { showSummary = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func statBox(_ title: String, _ value: String) -> some View {
        DemirCard(padding: 12, cornerRadius: 14) {
            VStack(spacing: 4) {
                Text(title).font(.caption2).foregroundStyle(.secondary)
                Text(value).font(.headline.bold().monospacedDigit()).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
