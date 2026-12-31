import Combine
import DemirFitCore
import SwiftUI

private struct SetValueEditTarget: Identifiable {
    let id = UUID()
    let exerciseLogId: String
    let setId: String
    let isWeight: Bool
    let initialValue: Double
    let title: String
}

struct ActiveWorkoutView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared
    @ObservedObject private var ble = BLEHeartRateManager.shared
    @ObservedObject private var voiceListener = HandsFreeVoiceListener.shared
    @ObservedObject private var photoStore = MachinePhotoStore.shared
    @State private var voiceToast: String?

    @State private var plateTargetKg: Double?
    @State private var inspecting3DExercise: Exercise?
    @State private var previewingPhotoExercise: Exercise?
    @State private var editingNoteExercise: Exercise?
    @State private var noteDraft = ""
    @State private var editTarget: SetValueEditTarget?
    @State private var editInputText = ""
    @State private var showAddExercise = false
    @State private var addSearch = ""
    @State private var addOnlyAvailable = true
    @State private var showSummary = false
    @State private var addedHydration = false
    @State private var focusMode = false
    @State private var focusExerciseIndex = 0
    @State private var showFormCamera = false
    @State private var swapTargetExerciseLog: ExerciseLog?
    @State private var nowDate = Date()

    private let elapsedTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            if let workout = store.activeWorkout {
                ScrollView {
                    VStack(spacing: 14) {
                        sessionStatusHeader(workout: workout)

                        if voiceListener.isListening || voiceToast != nil {
                            HStack(spacing: 8) {
                                Image(systemName: voiceListener.isListening ? "waveform" : "checkmark.circle.fill")
                                    .foregroundStyle(DemirTheme.accent)
                                Text(voiceToast ?? (voiceListener.lastTranscript.isEmpty ? voiceListener.statusTR : "\"\(voiceListener.lastTranscript)\""))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DemirTheme.neutralText)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(DemirTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(DemirTheme.accent.opacity(0.4), lineWidth: 1))
                        }

                        if let prBanner = store.recentPrBanner {
                            HStack(spacing: 8) {
                                Image(systemName: "trophy.fill")
                                    .foregroundStyle(.black)
                                Text(prBanner)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.black)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(DemirTheme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        if store.mesocycle.isDeloadActive {
                            inlineAlert("Deload aktif: %85 ağırlık, RPE 6–7", color: DemirTheme.warning)
                        }
                        if let bp = store.latestBloodPressure,
                           HealthSafetyEngine.evaluateBloodPressure(systolic: bp.systolic, diastolic: bp.diastolic).avoidValsalva {
                            inlineAlert("Tansiyon \(bp.systolic)/\(bp.diastolic): Nefesi kilitleme, RPE ≤ 8.", color: DemirTheme.danger)
                        }

                        if focusMode, !workout.exercises.isEmpty {
                            let safeIdx = min(focusExerciseIndex, workout.exercises.count - 1)
                            focusModeView(workout: workout, index: safeIdx)
                        } else {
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
                                    .frame(minHeight: 48)
                                    .background(DemirTheme.surface)
                                    .foregroundStyle(DemirTheme.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
                            }
                        }
                    }
                    .padding(16)
                }
                .safeAreaInset(edge: .bottom) {
                    if let restEnd = store.restEndDate, restEnd > nowDate {
                        floatingRestHUD(restEnd: restEnd)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 8)
                    }
                }
                .background(DemirTheme.bgCanvas.ignoresSafeArea())
                .navigationTitle(workout.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button {
                            DemirTheme.hapticLight()
                            voiceListener.onCommand = { cmd in
                                if cmd == .swapBusyMachine {
                                    if let cur = workout.exercises.first(where: { $0.sets.contains { !$0.completed } }) ?? workout.exercises.first {
                                        swapTargetExerciseLog = cur
                                        voiceToast = "Alternatifler açıldı"
                                    }
                                } else {
                                    let msg = store.executeVoiceCommand(cmd)
                                    voiceToast = msg
                                }
                                Task { @MainActor in
                                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                                    voiceToast = nil
                                }
                            }
                            voiceListener.toggleListening()
                        } label: {
                            Image(systemName: voiceListener.isListening ? "mic.fill" : "mic")
                                .foregroundStyle(voiceListener.isListening ? DemirTheme.accent : DemirTheme.neutralText)
                        }
                        Button {
                            DemirTheme.hapticLight()
                            showFormCamera = true
                        } label: {
                            Image(systemName: "camera.viewfinder")
                                .foregroundStyle(DemirTheme.neutralText)
                        }
                        Button {
                            DemirTheme.hapticLight()
                            store.voiceCoachEnabled.toggle()
                            store.persist()
                        } label: {
                            Image(systemName: store.voiceCoachEnabled ? "speaker.wave.2.fill" : "speaker.slash")
                                .foregroundStyle(store.voiceCoachEnabled ? DemirTheme.accent : DemirTheme.secondaryText)
                        }
                        Button {
                            DemirTheme.hapticLight()
                            withAnimation(DemirTheme.crispSpring) {
                                focusMode.toggle()
                            }
                        } label: {
                            Image(systemName: focusMode ? "list.bullet" : "viewfinder")
                                .foregroundStyle(focusMode ? DemirTheme.accent : DemirTheme.neutralText)
                        }
                        Menu {
                            Button {
                                store.voiceCoachEnabled.toggle()
                                store.persist()
                            } label: {
                                Label(
                                    store.voiceCoachEnabled ? "Sesli Koçu Kapat" : "Sesli Koçu Aç",
                                    systemImage: store.voiceCoachEnabled ? "speaker.wave.2" : "speaker.slash"
                                )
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
                emptyProgramPicker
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
        .fullScreenCover(isPresented: $showFormCamera) {
            let currentEx: Exercise? = store.activeWorkout.flatMap { w in
                guard !w.exercises.isEmpty else { return nil }
                let safeIdx = min(focusExerciseIndex, w.exercises.count - 1)
                return store.catalog.exerciseById[w.exercises[safeIdx].exerciseId]
            }
            CameraFormAnalyzerView(
                initialMode: currentEx.map { FormAnalysisMode.recommended(for: $0) } ?? .squat,
                exerciseName: currentEx?.name ?? "Canlı Form Analizi"
            )
        }
        .sheet(item: $previewingPhotoExercise) { ex in
            machinePhotoPreviewSheet(exercise: ex)
        }
        .sheet(item: $editingNoteExercise) { ex in
            noteEditorSheet(exercise: ex)
        }
        .sheet(item: $editTarget) { target in
            numericEditSheet(target: target)
        }
        .sheet(item: $swapTargetExerciseLog) { exLog in
            swapExerciseSheet(exLog: exLog)
        }
    }

    private func sessionStatusHeader(workout: WorkoutSession) -> some View {
        let sec = max(0, Int(nowDate.timeIntervalSince(workout.startedAt)))
        return HStack {
            Text(String(format: "%02d:%02d", sec / 60, sec % 60))
                .font(.headline.monospacedDigit())
                .foregroundStyle(DemirTheme.neutralText)
            Text("·").foregroundStyle(DemirTheme.secondaryText)
            Text("\(Int(workout.totalTonnageKg)) kg")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(DemirTheme.secondaryText)
            if let hr = watch.liveHeartRateBpm ?? ble.liveHeartRateBpm {
                Text("·").foregroundStyle(DemirTheme.secondaryText)
                Text(watch.liveHeartRateBpm != nil ? "\(hr) bpm" : "\(hr) bpm BLE")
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
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(DemirTheme.accent)
            .foregroundStyle(.black)
            .clipShape(Capsule())
        }
        .padding(.horizontal, 4)
    }

    private func inlineAlert(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(DemirTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(color.opacity(0.28), lineWidth: 1))
    }

    private func floatingRestHUD(restEnd: Date) -> some View {
        let remaining = max(0, restEnd.timeIntervalSince(nowDate))
        let total = max(30.0, Double(store.activeWorkout?.exercises.first?.restSeconds ?? 90))
        let progress = min(1.0, remaining / total)

        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.1), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(DemirTheme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 0) {
                Text("DİNLENME")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(DemirTheme.secondaryText)
                Text(timerInterval: nowDate...restEnd, countsDown: true)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(DemirTheme.neutralText)
            }

            Spacer()

            Button("-15s") {
                DemirTheme.hapticLight()
                store.adjustRest(deltaSeconds: -15)
            }
            .font(.caption.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(DemirTheme.surface)
            .foregroundStyle(DemirTheme.neutralText)
            .clipShape(Capsule())

            Button("+15s") {
                DemirTheme.hapticLight()
                store.adjustRest(deltaSeconds: 15)
            }
            .font(.caption.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(DemirTheme.surface)
            .foregroundStyle(DemirTheme.neutralText)
            .clipShape(Capsule())

            Button("Atla") {
                DemirTheme.hapticLight()
                store.skipRest()
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(DemirTheme.accent)
            .foregroundStyle(.black)
            .clipShape(Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(DemirTheme.accent.opacity(0.45), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func focusModeView(workout: WorkoutSession, index: Int) -> some View {
        let exLog = workout.exercises[index]
        if let exercise = store.catalog.exerciseById[exLog.exerciseId] {
            let activeSetIdx = exLog.sets.firstIndex(where: { !$0.completed }) ?? max(0, exLog.sets.count - 1)
            let activeSet = exLog.sets[activeSetIdx]
            let prevSets = store.previousWorkingSets(for: exercise.id)
            let prevSet = prevSets.indices.contains(activeSetIdx) ? prevSets[activeSetIdx] : nil

            VStack(spacing: 14) {
                HStack {
                    Button {
                        DemirTheme.hapticLight()
                        withAnimation(DemirTheme.crispSpring) {
                            focusExerciseIndex = max(0, index - 1)
                        }
                    } label: {
                        Label("Önceki", systemImage: "chevron.left")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(index == 0 ? DemirTheme.secondaryText.opacity(0.4) : DemirTheme.neutralText)
                    }
                    .disabled(index == 0)

                    Spacer()

                    Text("\(index + 1) / \(workout.exercises.count)")
                        .font(DemirTheme.metricFont(13, weight: .bold))
                        .foregroundStyle(DemirTheme.accent)

                    Spacer()

                    Button {
                        DemirTheme.hapticLight()
                        withAnimation(DemirTheme.crispSpring) {
                            focusExerciseIndex = min(workout.exercises.count - 1, index + 1)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("Sonraki")
                            Image(systemName: "chevron.right")
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(index >= workout.exercises.count - 1 ? DemirTheme.secondaryText.opacity(0.4) : DemirTheme.neutralText)
                    }
                    .disabled(index >= workout.exercises.count - 1)
                }
                .padding(.horizontal, 4)

                HStack(alignment: .center, spacing: 10) {
                    Text(exercise.name)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(DemirTheme.neutralText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        DemirTheme.hapticLight()
                        swapTargetExerciseLog = exLog
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.bold))
                            .padding(8)
                            .background(DemirTheme.surfaceElevated)
                            .foregroundStyle(DemirTheme.neutralText)
                            .clipShape(Circle())
                    }
                    Button {
                        DemirTheme.hapticLight()
                        store.speakCurrentExerciseCue(exerciseLogId: exLog.id)
                    } label: {
                        Image(systemName: "speaker.wave.2")
                            .font(.caption.weight(.bold))
                            .padding(8)
                            .background(DemirTheme.surfaceElevated)
                            .foregroundStyle(DemirTheme.accent)
                            .clipShape(Circle())
                    }
                }

                ExerciseStageView(exercise: exercise, height: 240)

                DemirCard(padding: 18, cornerRadius: 20) {
                    HStack {
                        Text("SET \(activeSetIdx + 1) / \(exLog.sets.count)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(DemirTheme.accent)
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(Array(exLog.sets.enumerated()), id: \.element.id) { sIdx, st in
                                Circle()
                                    .fill(st.completed ? DemirTheme.accent : (sIdx == activeSetIdx ? Color.white : Color.white.opacity(0.18)))
                                    .frame(width: sIdx == activeSetIdx ? 10 : 7, height: sIdx == activeSetIdx ? 10 : 7)
                            }
                        }
                    }

                    if let prev = prevSet, !activeSet.completed {
                        Button {
                            store.copyPreviousSet(exerciseLogId: exLog.id, setIndex: activeSetIdx)
                        } label: {
                            Text("Önceki: \(formatKg(prev.weight)) kg × \(prev.reps)  (Uygula)")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(DemirTheme.secondaryText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(DemirTheme.surfaceElevated)
                                .clipShape(Capsule())
                        }
                    }

                    HStack(spacing: 12) {
                        focusStepperBox(
                            title: "AĞIRLIK (KG)",
                            value: formatKg(activeSet.weight),
                            onMinus: { store.updateSet(exerciseLogId: exLog.id, setId: activeSet.id, weight: activeSet.weight - 2.5) },
                            onPlus: { store.updateSet(exerciseLogId: exLog.id, setId: activeSet.id, weight: activeSet.weight + 2.5) },
                            onTapValue: {
                                editInputText = formatKg(activeSet.weight)
                                editTarget = SetValueEditTarget(exerciseLogId: exLog.id, setId: activeSet.id, isWeight: true, initialValue: activeSet.weight, title: "Ağırlık (kg)")
                            }
                        )
                        focusStepperBox(
                            title: "TEKRAR",
                            value: "\(activeSet.reps)",
                            onMinus: { store.updateSet(exerciseLogId: exLog.id, setId: activeSet.id, reps: activeSet.reps - 1) },
                            onPlus: { store.updateSet(exerciseLogId: exLog.id, setId: activeSet.id, reps: activeSet.reps + 1) },
                            onTapValue: {
                                editInputText = "\(activeSet.reps)"
                                editTarget = SetValueEditTarget(exerciseLogId: exLog.id, setId: activeSet.id, isWeight: false, initialValue: Double(activeSet.reps), title: "Tekrar")
                            }
                        )
                    }

                    DemirPrimaryButton(
                        title: activeSet.completed ? "Set Tamamlandı ✓" : "Seti Tamamla",
                        systemImage: activeSet.completed ? "checkmark.circle.fill" : "checkmark",
                        minHeight: 56
                    ) {
                        store.toggleSetCompleted(exerciseLogId: exLog.id, setId: activeSet.id)
                    }
                }
            }
        }
    }

    private func focusStepperBox(
        title: String,
        value: String,
        onMinus: @escaping () -> Void,
        onPlus: @escaping () -> Void,
        onTapValue: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(DemirTheme.secondaryText)
            Button(action: onTapValue) {
                Text(value)
                    .font(DemirTheme.metricFont(32, weight: .bold))
                    .foregroundStyle(DemirTheme.neutralText)
            }
            HStack(spacing: 8) {
                Button {
                    DemirTheme.hapticLight(); onMinus()
                } label: {
                    Image(systemName: "minus")
                        .font(.body.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.neutralText)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                Button {
                    DemirTheme.hapticLight(); onPlus()
                } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.neutralText)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.35))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var emptyProgramPicker: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(store.allPrograms) { program in
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(program.name)
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(DemirTheme.neutralText)
                            Text(program.subtitle)
                                .font(.caption)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                        .padding(.horizontal, 2)

                        ForEach(program.days) { day in
                            Button {
                                DemirTheme.hapticMedium()
                                store.startWorkout(program: program, day: day)
                            } label: {
                                DemirCard(padding: 16, cornerRadius: 16) {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(day.name)
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(DemirTheme.neutralText)
                                                .multilineTextAlignment(.leading)
                                            Text("\(day.focus)  ·  \(day.exercises.count) hareket  ·  ~\(day.estimatedMinutes) dk")
                                                .font(.caption.monospacedDigit())
                                                .foregroundStyle(DemirTheme.secondaryText)
                                        }
                                        Spacer()
                                        Image(systemName: "play.fill")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.black)
                                            .frame(width: 34, height: 34)
                                            .background(DemirTheme.accent)
                                            .clipShape(Circle())
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(DemirTheme.bgCanvas.ignoresSafeArea())
        .navigationTitle("Antrenman")
    }

    private func exerciseCard(exLog: ExerciseLog, exercise: Exercise, index: Int, total: Int) -> some View {
        let prevSets = store.previousWorkingSets(for: exercise.id)
        let savedNote = store.exerciseNotes[exercise.id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let hasPhoto = photoStore.hasPhoto(for: exercise.id)

        return DemirCard(padding: 14) {
            HStack(alignment: .top, spacing: 8) {
                NavigationLink {
                    ExerciseDetailView(exercise: exercise)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise.name)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(DemirTheme.neutralText)
                            .multilineTextAlignment(.leading)
                        let readinessScore = SEReadinessEngine.calculateReadiness(input: store.readinessInput).score
                        if let suggestion = SmartCoachEngine.suggestAdjustedTarget(
                            for: exercise,
                            history: store.sessions,
                            readinessScore: readinessScore,
                            bypassAutoReg: store.bypassReadinessAutoReg
                        ) {
                            Text("Hedef: \(formatKg(suggestion.suggestedWeightKg)) kg × \(suggestion.suggestedReps)")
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
                    swapTargetExerciseLog = exLog
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.subheadline.weight(.medium))
                        .frame(width: 34, height: 34)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.accent)
                        .clipShape(Circle())
                }
                Button {
                    DemirTheme.hapticLight()
                    inspecting3DExercise = exercise
                } label: {
                    Image(systemName: "cube")
                        .font(.subheadline.weight(.medium))
                        .frame(width: 34, height: 34)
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
                        .frame(width: 34, height: 34)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.secondaryText)
                        .clipShape(Circle())
                }
            }

            if let caution = JointGuardEngine.cautionReasonTR(for: exercise, activeGuards: store.jointGuards) {
                HStack(spacing: 8) {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.caption)
                        .foregroundStyle(DemirTheme.warning)
                    Text(caution)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(DemirTheme.warning)
                    Spacer()
                    Button("Değiştir") {
                        DemirTheme.hapticLight()
                        swapTargetExerciseLog = exLog
                    }
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(DemirTheme.warning.opacity(0.2))
                    .foregroundStyle(DemirTheme.warning)
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(DemirTheme.warning.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if hasPhoto || !savedNote.isEmpty {
                Button {
                    DemirTheme.hapticLight()
                    if hasPhoto {
                        previewingPhotoExercise = exercise
                    } else {
                        noteDraft = savedNote
                        editingNoteExercise = exercise
                    }
                } label: {
                    HStack(spacing: 6) {
                        if hasPhoto {
                            Image(systemName: "camera.fill")
                                .font(.caption2)
                                .foregroundStyle(DemirTheme.accent)
                        } else {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                        Text(savedNote.isEmpty ? "Kayıtlı makine fotoğrafı" : savedNote)
                            .font(.caption)
                            .foregroundStyle(DemirTheme.neutralText)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            HStack {
                Text("SET").frame(width: 32, alignment: .center)
                Spacer()
                Text("KG").frame(width: 102, alignment: .center)
                Spacer()
                Text("TEKRAR").frame(width: 86, alignment: .center)
                Spacer()
                Text("").frame(width: 38)
            }
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(DemirTheme.secondaryText)

            ForEach(Array(exLog.sets.enumerated()), id: \.element.id) { idx, st in
                let prevSet = prevSets.indices.contains(idx) ? prevSets[idx] : nil
                VStack(alignment: .leading, spacing: 4) {
                    if let prev = prevSet, !st.completed {
                        Button {
                            store.copyPreviousSet(exerciseLogId: exLog.id, setIndex: idx)
                        } label: {
                            Text("Önce \(formatKg(prev.weight))×\(prev.reps)")
                                .font(.caption2.weight(.medium).monospacedDigit())
                                .foregroundStyle(DemirTheme.secondaryText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(DemirTheme.surfaceElevated)
                                .clipShape(Capsule())
                        }
                        .padding(.leading, 38)
                    }

                    HStack(spacing: 4) {
                        Button {
                            DemirTheme.hapticLight()
                            let types = SetType.allCases
                            let nextIdx = (types.firstIndex(of: st.type) ?? 0) + 1
                            store.updateSet(exerciseLogId: exLog.id, setId: st.id, type: types[nextIdx % types.count])
                        } label: {
                            Text(st.type == .normal ? "\(idx + 1)" : st.type.rawValue)
                                .font(.caption.bold().monospacedDigit())
                                .frame(width: 32, height: 38)
                                .background(st.type == .warmup ? DemirTheme.warning.opacity(0.2) : DemirTheme.surfaceElevated)
                                .foregroundStyle(st.type == .warmup ? DemirTheme.warning : DemirTheme.neutralText)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }

                        Spacer()

                        HStack(spacing: 2) {
                            stepBtn("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight - 2.5) }
                            Button {
                                DemirTheme.hapticLight()
                                editInputText = formatKg(st.weight)
                                editTarget = SetValueEditTarget(
                                    exerciseLogId: exLog.id,
                                    setId: st.id,
                                    isWeight: true,
                                    initialValue: st.weight,
                                    title: "Ağırlık (kg)"
                                )
                            } label: {
                                Text(formatKg(st.weight))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(DemirTheme.neutralText)
                                    .frame(minWidth: 44, minHeight: 38)
                            }
                            stepBtn("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, weight: st.weight + 2.5) }
                        }

                        Spacer()

                        HStack(spacing: 2) {
                            stepBtn("-") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps - 1) }
                            Button {
                                DemirTheme.hapticLight()
                                editInputText = "\(st.reps)"
                                editTarget = SetValueEditTarget(
                                    exerciseLogId: exLog.id,
                                    setId: st.id,
                                    isWeight: false,
                                    initialValue: Double(st.reps),
                                    title: "Tekrar"
                                )
                            } label: {
                                Text("\(st.reps)")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(DemirTheme.neutralText)
                                    .frame(minWidth: 30, minHeight: 38)
                            }
                            stepBtn("+") { store.updateSet(exerciseLogId: exLog.id, setId: st.id, reps: st.reps + 1) }
                        }

                        Spacer()

                        Button {
                            DemirTheme.hapticMedium()
                            store.toggleSetCompleted(exerciseLogId: exLog.id, setId: st.id)
                        } label: {
                            Image(systemName: st.completed ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .frame(width: 38, height: 38)
                                .foregroundStyle(st.completed ? DemirTheme.accent : DemirTheme.secondaryText.opacity(0.5))
                        }
                    }
                }
                .padding(.vertical, 3)
                .background(st.completed ? DemirTheme.accent.opacity(0.06) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Button {
                DemirTheme.hapticLight()
                store.addSet(exerciseLogId: exLog.id)
            } label: {
                Text("+ Set Ekle")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(DemirTheme.surfaceElevated)
                    .foregroundStyle(DemirTheme.secondaryText)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private func formatKg(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(value))" : String(format: "%.1f", value)
    }

    private func stepBtn(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            Text(symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
                .frame(width: 28, height: 36)
                .background(DemirTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func numericEditSheet(target: SetValueEditTarget) -> some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextField(target.title, text: $editInputText)
                    .keyboardType(target.isWeight ? .decimalPad : .numberPad)
                    .font(.title.weight(.semibold).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .background(DemirTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                DemirPrimaryButton(title: "Uygula") {
                    let normalized = editInputText.replacingOccurrences(of: ",", with: ".")
                    if target.isWeight, let val = Double(normalized) {
                        store.updateSet(exerciseLogId: target.exerciseLogId, setId: target.setId, weight: val)
                    } else if !target.isWeight, let val = Int(normalized) {
                        store.updateSet(exerciseLogId: target.exerciseLogId, setId: target.setId, reps: val)
                    }
                    editTarget = nil
                }
                Spacer()
            }
            .padding(20)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle(target.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { editTarget = nil }
                }
            }
        }
        .presentationDetents([.height(240)])
        .preferredColorScheme(.dark)
    }

    private func machinePhotoPreviewSheet(exercise: Exercise) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let uiImage = photoStore.loadImage(for: exercise.id) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    if let note = store.exerciseNotes[exercise.id], !note.isEmpty {
                        DemirCard {
                            Text("Kişisel Ayar Notu")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(DemirTheme.secondaryText)
                            Text(note)
                                .font(.body)
                                .foregroundStyle(DemirTheme.neutralText)
                        }
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { previewingPhotoExercise = nil }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
    }

    private func noteEditorSheet(exercise: Exercise) -> some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextField("Örn. Koltuk 4, pim 55 kg", text: $noteDraft)
                    .padding(12)
                    .background(DemirTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                DemirPrimaryButton(title: "Kaydet") {
                    store.saveExerciseNote(noteDraft, for: exercise.id)
                    editingNoteExercise = nil
                }
                Spacer()
            }
            .padding(20)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Makine Notu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { editingNoteExercise = nil }
                }
            }
        }
        .presentationDetents([.height(230)])
        .preferredColorScheme(.dark)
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
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func swapExerciseSheet(exLog: ExerciseLog) -> some View {
        let currentEx = store.catalog.exerciseById[exLog.exerciseId]
        let existingIds = Set(store.activeWorkout?.exercises.map(\.exerciseId) ?? [])
        let suggestions: [AlternativeSuggestion] = currentEx.map {
            EquipmentMatcherEngine.findAlternatives(
                for: $0,
                profile: store.gymProfile,
                excludeIds: existingIds,
                jointGuards: store.jointGuards,
                catalog: store.catalog,
                limit: 8
            )
        } ?? []

        return NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    if let cur = currentEx {
                        Text("\(cur.name) dolu mu? Aktif salonundaki boş bir alternatifle tek dokunuşla değiştir.")
                            .font(.caption)
                            .foregroundStyle(DemirTheme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(suggestions) { alt in
                        Button {
                            DemirTheme.hapticSuccess()
                            store.swapExercise(exerciseLogId: exLog.id, newExerciseId: alt.exercise.id)
                            swapTargetExerciseLog = nil
                        } label: {
                            DemirCard(padding: 14, cornerRadius: 16) {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(alt.exercise.name)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(DemirTheme.neutralText)
                                                .multilineTextAlignment(.leading)
                                            Text(alt.isAvailable ? "Salonda Var" : "Eksik")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(alt.isAvailable ? DemirTheme.accent.opacity(0.18) : DemirTheme.surfaceElevated)
                                                .foregroundStyle(alt.isAvailable ? DemirTheme.accent : DemirTheme.secondaryText)
                                                .clipShape(Capsule())
                                        }
                                        Text(alt.reasonTR)
                                            .font(.caption2)
                                            .foregroundStyle(DemirTheme.secondaryText)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .foregroundStyle(alt.isAvailable ? DemirTheme.accent : DemirTheme.secondaryText)
                                }
                            }
                        }
                        .buttonStyle(DemirPressScaleStyle())
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Alet Dolu · Değiştir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { swapTargetExerciseLog = nil }
                        .foregroundStyle(DemirTheme.accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
    }
}
