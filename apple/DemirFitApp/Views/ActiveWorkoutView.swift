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
    private let emerald = Color(red: 0.20, green: 0.83, blue: 0.60)
    private let cardBg = Color(red: 0.07, green: 0.08, blue: 0.11)

    var body: some View {
        NavigationStack {
            if let workout = store.activeWorkout {
                ScrollView {
                    VStack(spacing: 12) {
                        // Top Control & Rest Strip
                        VStack(spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(workout.name)
                                        .font(.headline)
                                        .lineLimit(1)
                                    let sec = max(0, Int(nowDate.timeIntervalSince(workout.startedAt)))
                                    Text(String(format: "%02d:%02d · %.0f kg tonaj", sec / 60, sec % 60, workout.totalTonnageKg))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    store.voiceCoachEnabled.toggle()
                                    store.persist()
                                } label: {
                                    Image(systemName: store.voiceCoachEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                        .foregroundStyle(store.voiceCoachEnabled ? .cyan : .secondary)
                                }
                                if let hr = watch.liveHeartRateBpm {
                                    Label("\(hr)", systemImage: "heart.fill")
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(.pink)
                                }
                                Button("Bitir") {
                                    addedHydration = false
                                    Task {
                                        await store.finishWorkout()
                                        showSummary = true
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(emerald)
                                .foregroundStyle(.black)
                            }

                            if store.mesocycle.isDeloadActive {
                                Text("Deload Haftası Aktif: %85 ağırlık · RPE 6–7")
                                    .font(.caption2.bold())
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(6)
                                    .background(Color.orange.opacity(0.18))
                                    .foregroundStyle(.orange)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }

                            if let bp = store.latestBloodPressure {
                                let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: bp.systolic, diastolic: bp.diastolic)
                                if assessment.avoidValsalva {
                                    Text("Tansiyon (\(bp.systolic)/\(bp.diastolic)): Nefesi kilitleme, kaldırırken ver (RPE ≤ 8).")
                                        .font(.caption2.bold())
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(6)
                                        .background(Color.pink.opacity(0.16))
                                        .foregroundStyle(.pink)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }

                            if let restEnd = store.restEndDate, restEnd > nowDate {
                                HStack {
                                    Label {
                                        Text(timerInterval: nowDate...restEnd, countsDown: true)
                                            .font(.headline.monospacedDigit())
                                    } icon: {
                                        Image(systemName: "timer")
                                    }
                                    .foregroundStyle(.orange)
                                    Spacer()
                                    Button("-15s") { store.adjustRest(deltaSeconds: -15) }
                                        .font(.caption2.bold())
                                    Button("+15s") { store.adjustRest(deltaSeconds: 15) }
                                        .font(.caption2.bold())
                                    Button("Atla") { store.skipRest() }
                                        .font(.caption2.bold())
                                        .foregroundStyle(.orange)
                                }
                                .padding(8)
                                .background(Color.orange.opacity(0.14))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                        .padding()
                        .background(cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 16))

                        ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { exIdx, exLog in
                            if let ex = store.catalog.exerciseById[exLog.exerciseId] {
                                exerciseCard(exLog: exLog, exercise: ex, index: exIdx, total: workout.exercises.count)
                            }
                        }

                        HStack(spacing: 12) {
                            Button {
                                showAddExercise = true
                            } label: {
                                Label("Hareket Ekle", systemImage: "plus.circle.fill")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(emerald.opacity(0.18))
                                    .foregroundStyle(emerald)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }

                            Button("İptal", role: .destructive) {
                                store.discardWorkout()
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(Color.red.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding()
                }
                .navigationTitle("Aktif Antrenman")
                .navigationBarTitleDisplayMode(.inline)
                .onReceive(elapsedTimer) { date in nowDate = date }
            } else {
                List {
                    ForEach(store.allPrograms) { program in
                        Section(program.name) {
                            ForEach(program.days) { day in
                                Button {
                                    store.startWorkout(program: program, day: day)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(day.name)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(.primary)
                                            Text(day.focus)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "play.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(emerald)
                                    }
                                }
                            }
                        }
                    }
                }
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
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                NavigationLink {
                    ExerciseDetailView(exercise: exercise)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Text("Hedef: \(exLog.targetReps) · Dinlenme \(exLog.restSeconds) sn")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                HStack(spacing: 8) {
                    if index > 0 {
                        Button { store.moveExercise(exerciseLogId: exLog.id, direction: -1) } label: {
                            Image(systemName: "arrow.up").font(.caption)
                        }
                    }
                    if index < total - 1 {
                        Button { store.moveExercise(exerciseLogId: exLog.id, direction: 1) } label: {
                            Image(systemName: "arrow.down").font(.caption)
                        }
                    }
                    Menu {
                        ForEach(EquipmentMatcherEngine.findAlternatives(for: exercise, profile: store.gymProfile)) { alt in
                            Button("\(alt.exercise.name) (\(alt.isAvailable ? "Mevcut" : "Eksik"))") {
                                store.swapExercise(exerciseLogId: exLog.id, newExerciseId: alt.exercise.id)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                    }
                    Button(role: .destructive) {
                        store.removeExercise(exerciseLogId: exLog.id)
                    } label: {
                        Image(systemName: "trash").font(.caption)
                    }
                }
            }

            if let suggestion = ProgressiveOverloadEngine.suggestNextTarget(for: exercise, history: store.sessions) {
                Text("Öneri: \(String(format: "%.1f", suggestion.suggestedWeightKg)) kg × \(suggestion.suggestedReps) — \(suggestion.reasonTR)")
                    .font(.caption2)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(emerald.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Button {
                    inspecting3DExercise = exercise
                } label: {
                    Label("3D Form", systemImage: "cube.transparent.fill")
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(emerald.opacity(0.16))
                        .foregroundStyle(emerald)
                        .clipShape(Capsule())
                }
                if !prevSets.isEmpty {
                    Button("Öncekileri Doldur") {
                        store.fillPreviousSets(exerciseLogId: exLog.id)
                    }
                    .font(.caption2.bold())
                    .foregroundStyle(emerald)
                }
                Spacer()
                if exercise.equipmentId == "barbell" {
                    Button {
                        plateTargetKg = exLog.sets.last?.weight ?? 60
                    } label: {
                        Label("Plaka", systemImage: "scalemass")
                            .font(.caption2.bold())
                            .foregroundStyle(.cyan)
                    }
                }
            }

            ForEach(Array(exLog.sets.enumerated()), id: \.element.id) { idx, st in
                HStack(spacing: 6) {
                    Button {
                        let types = SetType.allCases
                        let nextIdx = (types.firstIndex(of: st.type) ?? 0) + 1
                        store.updateSet(exerciseLogId: exLog.id, setId: st.id, type: types[nextIdx % types.count])
                    } label: {
                        Text(st.type == .normal ? "\(idx + 1)" : st.type.rawValue)
                            .font(.caption2.bold())
                            .frame(width: 26, height: 28)
                            .background(st.type == .warmup ? Color.orange.opacity(0.25) : Color.secondary.opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }

                    // Weight +/- stepper
                    HStack(spacing: 3) {
                        Button("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight - 2.5) }
                            .frame(width: 22, height: 28).background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 6))
                        Text(st.weight.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(st.weight))" : String(format: "%.1f", st.weight))
                            .font(.caption.bold().monospacedDigit())
                            .frame(minWidth: 36)
                        Button("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight + 2.5) }
                            .frame(width: 22, height: 28).background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    Text("kg").font(.caption2).foregroundStyle(.secondary)

                    // Reps +/- stepper
                    HStack(spacing: 3) {
                        Button("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps - 1) }
                            .frame(width: 22, height: 28).background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 6))
                        Text("\(st.reps)")
                            .font(.caption.bold().monospacedDigit())
                            .frame(minWidth: 22)
                        Button("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps + 1) }
                            .frame(width: 22, height: 28).background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 6))
                    }

                    Menu {
                        ForEach([6.0, 6.5, 7.0, 7.5, 8.0, 8.5, 9.0, 9.5, 10.0], id: \.self) { val in
                            Button(String(format: "RPE %.1f", val)) {
                                store.updateSet(exerciseLogId: exLog.id, setId: st.id, rpe: val)
                            }
                        }
                    } label: {
                        Text(st.rpe.map { String(format: "@%.0f", $0) } ?? "RPE")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        store.toggleSetCompleted(exerciseLogId: exLog.id, setId: st.id)
                    } label: {
                        Image(systemName: st.completed ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(st.completed ? emerald : .secondary)
                    }
                }
            }

            HStack {
                TextField(
                    "Kişisel makine notu (koltuk 4, pim 55...)",
                    text: Binding(
                        get: { store.exerciseNotes[exercise.id] ?? "" },
                        set: { store.saveExerciseNote($0, for: exercise.id) }
                    )
                )
                .font(.caption2)
                .padding(8)
                .background(Color.black.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 8))

                Button("+ Set") { store.addSet(exerciseLogId: exLog.id) }
                    .font(.caption2.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding()
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func plateSheet(targetKg: Double) -> some View {
        let res = ProgressiveOverloadEngine.calculateBarbellPlates(targetKg: targetKg, barKg: 20)
        return NavigationStack {
            VStack(spacing: 16) {
                Text(String(format: "%.1f kg", res.targetKg))
                    .font(.largeTitle.bold().monospacedDigit())
                    .foregroundStyle(emerald)
                Text("20 kg bar · Her tarafa: \(String(format: "%.1f", res.perSideKg)) kg")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if res.plates.isEmpty {
                    Text("Boş 20 kg bar yeterli.").foregroundStyle(.secondary)
                } else {
                    ForEach(res.plates, id: \.plateKg) { p in
                        HStack {
                            Text("\(String(format: "%.2g", p.plateKg)) kg plaka")
                                .font(.headline)
                            Spacer()
                            Text("× \(p.countPerSide) (her taraf)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(emerald)
                        }
                        .padding()
                        .background(cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                Spacer()
            }
            .padding()
            .navigationTitle("Plaka Hesaplayıcı")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { plateTargetKg = nil }
                }
            }
        }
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
    }

    private func summarySheet(session: WorkoutSession) -> some View {
        let mins = max(1, session.durationSeconds / 60)
        let recMl = HealthSafetyEngine.estimateHydrationMl(durationMinutes: mins, avgHrBpm: session.avgHeartRate ?? 134, saunaMinutes: 0)
        return NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.yellow)
                Text("Antrenman Tamamlandı!")
                    .font(.title2.bold())
                Text(session.name)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    statBox("Süre", "\(mins) dk")
                    statBox("Tonaj", "\(Int(session.totalTonnageKg)) kg")
                    statBox("Kalori", "\(session.estimatedCalories) kcal")
                }

                Button {
                    if !addedHydration {
                        store.addWater(ml: recMl)
                        addedHydration = true
                        VoiceCoachManager.shared.hapticSuccess()
                    }
                } label: {
                    Label(addedHydration ? "+\(recMl) ml Suya Eklendi ✓" : "Önerilen Su: +\(recMl) ml Ekle", systemImage: "drop.fill")
                        .fontWeight(.bold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(addedHydration ? Color.cyan.opacity(0.25) : Color.cyan)
                        .foregroundStyle(addedHydration ? .cyan : .black)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Özet")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { showSummary = false }
                }
            }
        }
    }

    private func statBox(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
