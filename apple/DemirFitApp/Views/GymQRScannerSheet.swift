import AVFoundation
import DemirFitCore
import SwiftUI

private final class GymQRCameraCoordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate, ObservableObject {
    nonisolated(unsafe) let session = AVCaptureSession()
    nonisolated(unsafe) private let queue = DispatchQueue(label: "com.demirfit.qr.session", qos: .userInitiated)
    nonisolated(unsafe) private var configured = false
    nonisolated(unsafe) private var lastRaw: String?
    nonisolated(unsafe) private var lastTime: Date = .distantPast

    @Published var torchOn = false
    var onCodeDetected: ((String) -> Void)?

    func start() {
        queue.async { [weak self] in
            guard let self else { return }
            if !self.configured {
                self.session.beginConfiguration()
                if let device = AVCaptureDevice.default(for: .video),
                   let input = try? AVCaptureDeviceInput(device: device),
                   self.session.canAddInput(input) {
                    self.session.addInput(input)
                }
                let output = AVCaptureMetadataOutput()
                if self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                    output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
                    output.metadataObjectTypes = [.qr]
                }
                self.session.commitConfiguration()
                self.configured = true
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            let next = !torchOn
            device.torchMode = next ? .on : .off
            device.unlockForConfiguration()
            torchOn = next
        } catch {
            // ignore torch error
        }
    }

    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let raw = obj.stringValue, !raw.isEmpty else { return }
        let now = Date()
        if raw == lastRaw && now.timeIntervalSince(lastTime) < 2.0 { return }
        lastRaw = raw
        lastTime = now
        Task { @MainActor [weak self] in
            self?.onCodeDetected?(raw)
        }
    }
}

private struct GymQRCameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class LayerView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> LayerView {
        let v = LayerView()
        v.backgroundColor = .black
        v.previewLayer.session = session
        v.previewLayer.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ uiView: LayerView, context: Context) {
        uiView.previewLayer.session = session
    }
}

struct GymQRScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore

    let onSwitchTab: (Int) -> Void
    var initialBrief: GymCheckInBrief? = nil

    @StateObject private var camera = GymQRCameraCoordinator()
    @State private var cameraAuthorized = false
    @State private var manualInput = ""
    @State private var checkInBrief: GymCheckInBrief?
    @State private var scannedEquipment: EquipmentItem?
    @State private var pendingTurnstile: (fingerprint: String, label: String)?
    @State private var selectedBindGymId: String = ""
    @State private var showWizard = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let brief = checkInBrief {
                        GymCheckInBriefView(
                            brief: brief,
                            onStartRecommended: {
                                startRecommendedWorkout(brief: brief)
                            },
                            onOpenAnalytics: {
                                dismiss()
                                onSwitchTab(3)
                            }
                        )
                    } else if let eq = scannedEquipment {
                        machineCardView(equipment: eq)
                    } else if let turnstile = pendingTurnstile {
                        turnstileBindView(fingerprint: turnstile.fingerprint, label: turnstile.label)
                    } else {
                        scannerBody
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle(checkInBrief != nil ? "Giriş Başarılı" : "Salon QR Giriş")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Kapat") { dismiss() }
                        .foregroundStyle(DemirTheme.secondaryText)
                }
                if checkInBrief == nil && scannedEquipment == nil && pendingTurnstile == nil && cameraAuthorized {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            camera.toggleTorch()
                        } label: {
                            Image(systemName: camera.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                                .foregroundStyle(camera.torchOn ? DemirTheme.accent : DemirTheme.neutralText)
                        }
                    }
                }
            }
            .onAppear {
                selectedBindGymId = store.activeGymId
                if let initial = initialBrief {
                    checkInBrief = initial
                    return
                }
                camera.onCodeDetected = { raw in
                    processQR(raw)
                }
                requestCameraAndStart()
            }
            .onDisappear {
                camera.stop()
            }
            .sheet(isPresented: $showWizard) {
                GymSetupWizardView()
                    .environmentObject(store)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var scannerBody: some View {
        VStack(spacing: 14) {
            ZStack {
                if cameraAuthorized {
                    GymQRCameraPreview(session: camera.session)
                } else {
                    Color.black
                    VStack(spacing: 8) {
                        Image(systemName: "qrcode.viewfinder")
                            .font(.system(size: 42))
                            .foregroundStyle(DemirTheme.secondaryText)
                        Text("Kamera izni verildiğinde salon veya makine QR kodu otomatik okunur.")
                            .font(.caption)
                            .foregroundStyle(DemirTheme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(20)
                }

                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(DemirTheme.accent, lineWidth: 2.5)
                    .frame(width: 220, height: 220)
            }
            .frame(height: 290)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))

            DemirCard(padding: 14, cornerRadius: 16) {
                Text("Desteklenen QR Türleri")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DemirTheme.secondaryText)
                VStack(alignment: .leading, spacing: 6) {
                    Label("DemirFit Salon QR → Giriş + alet listesi + gelişim özeti", systemImage: "building.2.fill")
                    Label("Salon Turnike / Üyelik QR → Bir kez bağla, her girişte otomatik tanı", systemImage: "person.badge.key.fill")
                    Label("Makine Üzeri QR → 3D form + son ağırlık + hızlı sete ekle", systemImage: "dumbbell.fill")
                }
                .font(.caption)
                .foregroundStyle(DemirTheme.neutralText)
            }

            DemirPrimaryButton(
                title: "Hızlı Giriş Yap · \(store.activeGym.name)",
                systemImage: "checkmark.seal.fill"
            ) {
                DemirTheme.hapticSuccess()
                camera.stop()
                checkInBrief = store.recordGymCheckIn(gym: store.activeGym, isNewlyImported: false, source: "manual")
            }

            HStack(spacing: 8) {
                TextField("QR kodu / link yapıştır...", text: $manualInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(DemirTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Button("Oku") {
                    processQR(manualInput)
                }
                .font(.subheadline.weight(.bold))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(DemirTheme.surfaceElevated)
                .foregroundStyle(DemirTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private func turnstileBindView(fingerprint: String, label: String) -> some View {
        VStack(spacing: 14) {
            DemirCard(padding: 18, cornerRadius: 20) {
                HStack(spacing: 10) {
                    Image(systemName: "person.badge.key.fill")
                        .font(.title2)
                        .foregroundStyle(DemirTheme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Turnike / Üyelik QR'ı Algılandı")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(DemirTheme.neutralText)
                        Text(label)
                            .font(.caption2.monospaced())
                            .foregroundStyle(DemirTheme.secondaryText)
                            .lineLimit(1)
                    }
                }
                Text("Bu QR'ı bir kez spor salonuna bağla; bundan sonraki her girişte okuttuğunda otomatik giriş ve gelişim özetin açılsın.")
                    .font(.caption)
                    .foregroundStyle(DemirTheme.secondaryText)

                Picker("Salon Seç", selection: $selectedBindGymId) {
                    ForEach(store.savedGyms) { gym in
                        Text("\(gym.name) (\(gym.availableEquipmentIds.count) alet)").tag(gym.id)
                    }
                }
                .pickerStyle(.menu)
                .tint(DemirTheme.accent)
            }

            DemirPrimaryButton(title: "Bu Salona Bağla ve Giriş Yap", systemImage: "link.badge.plus") {
                if let brief = store.bindExternalTurnstileQR(fingerprint: fingerprint, toGymId: selectedBindGymId) {
                    DemirTheme.hapticSuccess()
                    checkInBrief = brief
                    pendingTurnstile = nil
                }
            }

            Button("Yeni Salon Kurulum Sihirbazı Aç") {
                showWizard = true
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(DemirTheme.accent)
            .padding(.top, 4)
        }
    }

    private func machineCardView(equipment: EquipmentItem) -> some View {
        let matchingExercises: [Exercise] = store.catalog.exercises.filter { $0.equipmentId == equipment.id }
        let topExercises: [Exercise] = Array(matchingExercises.prefix(5))
        let heroExercise = matchingExercises.first

        return VStack(spacing: 14) {
            DemirCard(padding: 18, cornerRadius: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("MAKİNE QR")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(DemirTheme.accent)
                        Text(equipment.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(DemirTheme.neutralText)
                    }
                    Spacer()
                    Image(systemName: "dumbbell.fill")
                        .font(.title2)
                        .foregroundStyle(DemirTheme.accent)
                }

                if !equipment.setupSummary.isEmpty {
                    Text(equipment.setupSummary)
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                }
            }

            if let hero = heroExercise {
                ExerciseStageView(exercise: hero, height: 220)
            }

            DemirCard(padding: 14, cornerRadius: 18) {
                Text("Bu Aletteki Hareketler")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DemirTheme.secondaryText)
                ForEach(topExercises, id: \.id) { ex in
                    machineExerciseRow(ex, equipment: equipment)
                }
            }

            Button("Farklı QR Okut") {
                scannedEquipment = nil
                camera.start()
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(DemirTheme.secondaryText)
        }
    }

    private func machineExerciseRow(_ ex: Exercise, equipment: EquipmentItem) -> some View {
        let prev = store.previousWorkingSets(for: ex.id).last
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(ex.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DemirTheme.neutralText)
                if let prev {
                    Text("Son: \(Int(prev.weight)) kg × \(prev.reps)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(DemirTheme.accent)
                }
            }
            Spacer()
            Button(store.activeWorkout != nil ? "Ekle" : "Başlat") {
                DemirTheme.hapticSuccess()
                if store.activeWorkout == nil {
                    store.startQuickWorkout(name: "\(equipment.name) Seansı", firstExerciseId: ex.id)
                } else {
                    store.addExercise(exerciseId: ex.id)
                }
                dismiss()
                onSwitchTab(1)
            }
            .font(.caption.weight(.bold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(DemirTheme.accent)
            .foregroundStyle(.black)
            .clipShape(Capsule())
        }
        .padding(.vertical, 4)
    }

    private func requestCameraAndStart() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAuthorized = true
            camera.start()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    cameraAuthorized = granted
                    if granted { camera.start() }
                }
            }
        default:
            cameraAuthorized = false
        }
    }

    private func processQR(_ raw: String) {
        guard let parsed = GymSetupEngine.parseScannedQR(raw, catalog: store.catalog) else { return }
        camera.stop()
        switch parsed {
        case .gymShare(let gym):
            DemirTheme.hapticSuccess()
            checkInBrief = store.recordGymCheckIn(gym: gym, isNewlyImported: true, source: "qr")
        case .machine(let eqId, let gymId):
            DemirTheme.hapticSuccess()
            if let gymId, let g = store.savedGyms.first(where: { $0.id == gymId }) {
                store.selectGym(g.id)
            }
            scannedEquipment = store.catalog.equipmentById[eqId]
        case .externalTurnstile(let fp, let label):
            if let boundGymId = store.gymQrBindings[fp],
               let gym = store.savedGyms.first(where: { $0.id == boundGymId }) {
                DemirTheme.hapticSuccess()
                checkInBrief = store.recordGymCheckIn(gym: gym, isNewlyImported: false, source: "turnstile_qr")
            } else {
                DemirTheme.hapticMedium()
                pendingTurnstile = (fp, label)
            }
        }
    }

    private func startRecommendedWorkout(brief: GymCheckInBrief) {
        DemirTheme.hapticMedium()
        let prog = store.currentProgram
        let day = prog.days.first(where: { $0.id == brief.recommendedDayId }) ?? prog.days[0]
        store.startWorkout(program: prog, day: day)
        dismiss()
        onSwitchTab(1)
    }
}

struct GymCheckInBriefView: View {
    let brief: GymCheckInBrief
    let onStartRecommended: () -> Void
    let onOpenAnalytics: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            DemirCard(padding: 20, cornerRadius: 22) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(DemirTheme.accent.opacity(0.18))
                            .frame(width: 52, height: 52)
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title)
                            .foregroundStyle(DemirTheme.accent)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("Hoş Geldin")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(DemirTheme.accent)
                            if brief.isNewlyImported {
                                Text("Yeni Salon Eklendi")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(DemirTheme.surfaceElevated)
                                    .foregroundStyle(DemirTheme.accent)
                                    .clipShape(Capsule())
                            }
                        }
                        Text(brief.gym.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(DemirTheme.neutralText)
                        Text("\(brief.gym.availableEquipmentIds.count) alet  ·  \(brief.gym.hours)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                    Spacer()
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                statTile(title: "Bu Salonda", value: "\(brief.totalVisitsAtGym). Giriş")
                statTile(title: "Bu Ay", value: "\(brief.monthlyVisits) Ziyaret")
                statTile(title: "Aktif Seri", value: "\(brief.weeklyStreak) Hafta")
                statTile(title: "Son 30 Gün", value: "\(brief.recentPrCount30d) PR")
            }

            DemirCard(padding: 16, cornerRadius: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("HAZIRLIK SKORU")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(DemirTheme.secondaryText)
                        Text("\(brief.readinessScore) / 100")
                            .font(DemirTheme.metricFont(28, weight: .bold))
                            .foregroundStyle(brief.readinessScore >= 75 ? DemirTheme.accent : DemirTheme.warning)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("SON ANTRENMAN")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(DemirTheme.secondaryText)
                        if let lastName = brief.lastSessionName {
                            Text(lastName)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(DemirTheme.neutralText)
                            Text("\(Int(brief.lastSessionTonnageKg)) kg tonaj")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(DemirTheme.accent)
                        } else {
                            Text("İlk antrenmanına hazır")
                                .font(.caption)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                    }
                }
            }

            DemirCard(padding: 16, cornerRadius: 18) {
                Text("BUGÜNÜN ÖNERİSİ")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DemirTheme.accent)
                Text(brief.recommendedDayName)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(DemirTheme.neutralText)
            }

            DemirPrimaryButton(
                title: "Antrenmanı Başlat · \(brief.recommendedDayName)",
                systemImage: "play.fill",
                action: onStartRecommended
            )

            Button(action: onOpenAnalytics) {
                Label("Gelişim & Analizi Gör", systemImage: "chart.xyaxis.line")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 46)
                    .background(DemirTheme.surface)
                    .foregroundStyle(DemirTheme.neutralText)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
            }
        }
    }

    private func statTile(title: String, value: String) -> some View {
        DemirCard(padding: 14, cornerRadius: 16) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            Text(value)
                .font(DemirTheme.metricFont(20, weight: .bold))
                .foregroundStyle(DemirTheme.neutralText)
        }
    }
}
