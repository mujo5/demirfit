import DemirFitCore
import SwiftUI

struct ActiveWorkoutView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared

    @State private var plateTargetKg: Double?
    @State private var inspecting3DExercise: Exercise?
    @State private var editingNoteExercise: Exercise?
    @State private var noteDraft = ""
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
                    VStack(spacing: 14) {
                        // Slim Session Status Strip
                        HStack {
                            let sec = max(0, Int(nowDate.timeIntervalSince(workout.startedAt)))
                            Text(String(format: "%02d:%02d", sec / 60, sec % 60))
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(DemirTheme.neutralText)
                            Text("·").foregroundStyle(DemirTheme.secondaryText)
                            Text("\(Int(workout.totalTonnageKg)) kg")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(DemirTheme.secondaryText)
                            if let hr = watch.liveHeartRateBpm {
                                Text("·").foregroundStyle(DemirTheme.secondaryText)
                                Text("\(hr) bpm")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(DemirTheme.danger)
                            }
                            Spacer()
                            Button("Bitir") {
                                DemirTheme.hapticSuccess()
                                addedHydration = false
                                Task {
                                    await store.finishWorkout()
                                    showSummary = true
                                }
                            }
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(DemirTheme.accent)
                            .foregroundStyle(.black)
                            .clipShape(Capsule())
                        }
                        .padding(.horizontal, 4)

                        // Contextual single-line warnings only when active
                        if store.mesocycle.isDeloadActive {
                            Text("Deload aktif: %85 ağırlık, RPE 6–7")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(DemirTheme.warning)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(DemirTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        if let bp = store.latestBloodPressure,
                           HealthSafetyEngine.evaluateBloodPressure(systolic: bp.systolic, diastolic: bp.diastolic).avoidValsalva {
                            Text("Tansiyon \(bp.systolic)/\(bp.diastolic): Nefesi kilitleme, RPE ≤ 8.")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(DemirTheme.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(DemirTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        // Slim Rest Timer Bar (only when running)
                        if let restEnd = store.restEndDate, restEnd > nowDate {
                            HStack(spacing: 10) {
                                Image(systemName: "timer").foregroundStyle(DemirTheme.accent)
                                Text(timerInterval: nowDate...restEnd, countsDown: true)
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(DemirTheme.neutralText)
                                Spacer()
                                Button("-15s") { DemirTheme.hapticLight(); store.adjustRest(deltaSeconds: -15) }
                                    .font(.caption.weight(.semibold)).foregroundStyle(DemirTheme.secondaryText)
                                Button("+15s") { DemirTheme.hapticLight(); store.adjustRest(deltaSeconds: 15) }
                                    .font(.caption.weight(.semibold)).foregroundStyle(DemirTheme.secondaryText)
                                Button("Atla") { DemirTheme.hapticLight(); store.skipRest() }
                                    .font(.caption.weight(.semibold)).foregroundStyle(DemirTheme.accent)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(DemirTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(DemirTheme.accent.opacity(0.35), lineWidth: 1))
                        }

                        ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { exIdx, exLog in
                            if let ex = store.catalog.exerciseById[exLog.exerciseId] {
                                exerciseCard(exLog: exLog, exercise: ex, index: exIdx, total: workout.exercises.count)
                            }
                        }

                        Button {
                            showAddExercise = true
                        } label: {
                            Label("Hareket Ekle", systemImage: "plus")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 46)
                                .background(DemirTheme.surface)
                                .foregroundStyle(DemirTheme.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(DemirTheme.hairline, lineWidth: 1))
                        }
                    }
                    .padding(16)
                }
                .background(DemirTheme.bgCanvas.ignoresSafeArea())
                .navigationTitle(workout.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button {
                                store.voiceCoachEnabled.toggle()
                                store.persist()
                            } label: {
                                Label(store.voiceCoachEnabled ? "Sesli Koçu Kapat" : "Sesli Koçu Aç", systemImage: store.voiceCoachEnabled ? "speaker.wave.2" : "speaker.slash")
                            }
                            Button {
                                showAddExercise = true
                            } label: {
                                Label("Hareket Ekle", systemImage: "plus")
                            }
                            Divider()
                            Button(role: .destructive) {
                                store.discardWorkout()
                            } label: {
                                Label("Antrenmanı İptal Et", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(DemirTheme.neutralText)
                        }
                    }
                }
                .onReceive(elapsedTimer) { date in nowDate = date }
            } else {
                List {
                    ForEach(store.allPrograms) { program in
                        Section(program.name) {
                            ForEach(program.days) { day in
                                Button {
                                    DemirTheme.hapticMedium()
                                    store.startWorkout(program: program, day: day)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(day.name)
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(DemirTheme.neutralText)
                                            Text("\(day.focus)  ·  \(day.exercises.count) hareket")
                                                .font(.caption)
                                                .foregroundStyle(DemirTheme.secondaryText)
                                        }
                                        Spacer()
                                        Image(systemName: "play.fill")
                                            .font(.caption)
                                            .foregroundStyle(DemirTheme.accent)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(DemirTheme.bgCanvas.ignoresSafeArea())
                .navigationTitle("Antrenman")
            }
        }
        .sheet(isPresented: Binding(get: { plateTargetKg != nil }, set: { if !$0 { plateTargetKg = nil } })) {
            if let kg = plateTargetKg { plateSheet(targetKg: kg) }
        }
        .sheet(isPresented: $showAddExercise) { addExerciseSheet }
        .sheet(isPresented: $showSummary) {
            if let finished = store.lastFinishedSession { summarySheet(session: finished) }
        }
        .sheet(item: $inspecting3DExercise) { ex in
            Exercise3DFullscreenSheet(exercise: ex)
        }
        .sheet(item: $editingNoteExercise) { ex in
            NavigationStack {
                Form {
                    TextField("Örn. Koltuk 4, pim 55 kg", text: $noteDraft)
                    Button("Kaydet") {
                        store.saveExerciseNote(noteDraft, for: ex.id)
                        editingNoteExercise = nil
                    }
                    .fontWeight(.semibold)
                }
                .navigationTitle("Makine Notu")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Kapat") { editingNoteExercise = nil }
                    }
                }
            }
            .presentationDetents([.height(220)])
            .preferredColorScheme(.dark)
        }
    }

    private func exerciseCard(exLog: ExerciseLog, exercise: Exercise, index: Int, total: Int) -> some View {
        let prevSets = store.previousWorkingSets(for: exercise.id)
        return DemirCard(padding: 14) {
            HStack(spacing: 8) {
                NavigationLink {
                    ExerciseDetailView(exercise: exercise)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(DemirTheme.neutralText)
                            .multilineTextAlignment(.leading)
                        if let suggestion = ProgressiveOverloadEngine.suggestNextTarget(for: exercise, history: store.sessions) {
                            Text("Hedef: \(String(format: "%.1f", suggestion.suggestedWeightKg)) kg × \(suggestion.suggestedReps)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(DemirTheme.secondaryText)
                        } else {
                            Text("\(exLog.targetReps) tekrar  ·  \(exLog.restSeconds) sn")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                    }
                }
                Spacer()
                Button {
                    DemirTheme.hapticLight()
                    inspecting3DExercise = exercise
                } label: {
                    Image(systemName: "cube")
                        .font(.subheadline.weight(.medium))
                        .frame(width: 32, height: 32)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.neutralText)
                        .clipShape(Circle())
                }
                Menu {
                    if !prevSets.isEmpty {
                        Button("Öncekileri Doldur") { store.fillPreviousSets(exerciseLogId: exLog.id) }
                    }
                    if exercise.equipmentId == "barbell" {
                        Button("Plaka Hesapla") { plateTargetKg = exLog.sets.last?.weight ?? 60 }
                    }
                    Button("Makine Notu Düzenle") {
                        noteDraft = store.exerciseNotes[exercise.id] ?? ""
                        editingNoteExercise = exercise
                    }
                    Menu("Alternatif Değiştir") {
                        ForEach(EquipmentMatcherEngine.findAlternatives(for: exercise, profile: store.gymProfile)) { alt in
                            Button("\(alt.exercise.name) (\(alt.isAvailable ? "Var" : "Yok"))") {
                                store.swapExercise(exerciseLogId: exLog.id, newExerciseId: alt.exercise.id)
                            }
                        }
                    }
                    if index > 0 {
                        Button("Yukarı Taşı") { store.moveExercise(exerciseLogId: exLog.id, direction: -1) }
                    }
                    if index < total - 1 {
                        Button("Aşağı Taşı") { store.moveExercise(exerciseLogId: exLog.id, direction: 1) }
                    }
                    Divider()
                    Button("Hareketi Kaldır", role: .destructive) { store.removeExercise(exerciseLogId: exLog.id) }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline)
                        .frame(width: 32, height: 32)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.secondaryText)
                        .clipShape(Circle())
                }
            }

            // Column headers
            HStack {
                Text("SET").frame(width: 32, alignment: .center)
                Spacer()
                Text("KG").frame(width: 96, alignment: .center)
                Spacer()
                Text("TEKRAR").frame(width: 82, alignment: .center)
                Spacer()
                Text("").frame(width: 36)
            }
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(DemirTheme.secondaryText)

            ForEach(Array(exLog.sets.enumerated()), id: \.element.id) { idx, st in
                HStack(spacing: 4) {
                    Button {
                        DemirTheme.hapticLight()
                        let types = SetType.allCases
                        let nextIdx = (types.firstIndex(of: st.type) ?? 0) + 1
                        store.updateSet(exerciseLogId: exLog.id, setId: st.id, type: types[nextIdx % types.count])
                    } label: {
                        Text(st.type == .normal ? "\(idx + 1)" : st.type.rawValue)
                            .font(.caption.bold().monospacedDigit())
                            .frame(width: 32, height: 36)
                            .background(st.type == .warmup ? DemirTheme.warning.opacity(0.2) : DemirTheme.surfaceElevated)
                            .foregroundStyle(st.type == .warmup ? DemirTheme.warning : DemirTheme.neutralText)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    Spacer()

                    HStack(spacing: 2) {
                        stepBtn("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight - 2.5) }
                        Text(st.weight.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(st.weight))" : String(format: "%.1f", st.weight))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(DemirTheme.neutralText)
                            .frame(minWidth: 40)
                        stepBtn("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight + 2.5) }
                    }

                    Spacer()

                    HStack(spacing: 2) {
                        stepBtn("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps - 1) }
                        Text("\(st.reps)")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(DemirTheme.neutralText)
                            .frame(minWidth: 26)
                        stepBtn("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps + 1) }
                    }

                    Spacer()

                    Button {
                        DemirTheme.hapticMedium()
                        store.toggleSetCompleted(exerciseLogId: exLog.id, setId: st.id)
                    } label: {
                        Image(systemName: st.completed ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .frame(width: 36, height: 36)
                            .foregroundStyle(st.completed ? DemirTheme.accent : DemirTheme.secondaryText.opacity(0.5))
                    }
                }
                .padding(.vertical, 2)
                .background(st.completed ? DemirTheme.accent.opacity(0.06) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            Button {
                DemirTheme.hapticLight()
                store.addSet(exerciseLogId: exLog.id)
            } label: {
                Text("+ Set Ekle")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(DemirTheme.surfaceElevated)
                    .foregroundStyle(DemirTheme.secondaryText)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private func stepBtn(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            Text(symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
                .frame(width: 26, height: 34)
                .background(DemirTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
    }

    private func plateSheet(targetKg: Double) -> some View {
        let res = ProgressiveOverloadEngine.calculateBarbellPlates(targetKg: targetKg, barKg: 20)
        return NavigationStack {
            List {
                Section {
                    LabeledContent("Hedef Ağırlık", value: String(format: "%.1f kg", res.targetKg))
                    LabeledContent("Her Tarafa", value: String(format: "%.1f kg", res.perSideKg))
                }
                Section("20 kg Bar İçin Plakalar") {
                    if res.plates.isEmpty {
                        Text("Boş 20 kg bar yeterli.").foregroundStyle(.secondary)
                    } else {
                        ForEach(res.plates, id: \.plateKg) { p in
                            LabeledContent("\(String(format: "%.2g", p.plateKg)) kg", value: "× \(p.countPerSide) her taraf")
                        }
                    }
                }
            }
            .navigationTitle("Plaka Hesaplayıcı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { plateTargetKg = nil }
                }
            }
        }
        .presentationDetents([.medium])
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
            .searchable(text: $addSearch, prompt: "Hareket ara")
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
            VStack(spacing: 20) {
                Text(session.name).font(.title3.bold()).foregroundStyle(DemirTheme.neutralText)
                HStack(spacing: 12) {
                    summaryStat("Süre", "\(mins) dk")
                    summaryStat("Tonaj", "\(Int(session.totalTonnageKg)) kg")
                    summaryStat("Kalori", "\(session.estimatedCalories)")
                }
                DemirPrimaryButton(title: addedHydration ? "+\(recMl) ml Suya Eklendi" : "Önerilen Su: +\(recMl) ml Ekle") {
                    if !addedHydration {
                        store.addWater(ml: recMl)
                        addedHydration = true
                        DemirTheme.hapticSuccess()
                    }
                }
                Spacer()
            }
            .padding(24)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Özet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { showSummary = false }
                }
            }
        }
        .presentationDetents([.medium])
        .preferredColorScheme(.dark)
    }

    private func summaryStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(DemirTheme.secondaryText)
            Text(value).font(.headline.monospacedDigit()).foregroundStyle(DemirTheme.neutralText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(DemirTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
