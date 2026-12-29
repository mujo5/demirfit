import AVFoundation
import SwiftUI

private final class BarcodeScannerCoordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate, ObservableObject {
    nonisolated(unsafe) let session = AVCaptureSession()
    nonisolated(unsafe) private let queue = DispatchQueue(label: "com.demirfit.barcode.session", qos: .userInitiated)
    nonisolated(unsafe) private var lastScannedCode: String?
    nonisolated(unsafe) private var lastScanTime: Date = .distantPast
    nonisolated(unsafe) private var configured = false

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
                    output.metadataObjectTypes = [.ean13, .ean8, .upce, .code128]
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
              let code = obj.stringValue, !code.isEmpty else { return }
        let now = Date()
        if code == lastScannedCode && now.timeIntervalSince(lastScanTime) < 2.0 {
            return
        }
        lastScannedCode = code
        lastScanTime = now
        Task { @MainActor [weak self] in
            self?.onCodeDetected?(code)
        }
    }
}

private struct BarcodeCameraPreview: UIViewRepresentable {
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

struct BarcodeScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore

    @StateObject private var scanner = BarcodeScannerCoordinator()
    @State private var manualBarcode = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var product: ScannedFoodProduct?
    @State private var grams: Double = 100
    @State private var cameraAuthorized = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                if let prod = product {
                    productResultView(prod)
                } else {
                    ZStack {
                        if cameraAuthorized {
                            BarcodeCameraPreview(session: scanner.session)
                        } else {
                            Color.black
                            VStack(spacing: 8) {
                                Image(systemName: "barcode.viewfinder")
                                    .font(.largeTitle)
                                    .foregroundStyle(DemirTheme.secondaryText)
                                Text("Kamera izni verildiğinde barkod otomatik taranır.")
                                    .font(.caption)
                                    .foregroundStyle(DemirTheme.secondaryText)
                                    .multilineTextAlignment(.center)
                            }
                            .padding()
                        }

                        // Volt Reticle
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(DemirTheme.accent, lineWidth: 2.5)
                            .frame(width: 240, height: 120)

                        if isLoading {
                            ProgressView()
                                .tint(DemirTheme.accent)
                                .padding(14)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                    }
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))

                    HStack(spacing: 8) {
                        TextField("Barkod gir (örn. 869...)", text: $manualBarcode)
                            .keyboardType(.numberPad)
                            .padding(12)
                            .background(DemirTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        Button("Ara") {
                            lookup(barcode: manualBarcode)
                        }
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(DemirTheme.accent)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    if let err = errorMessage {
                        Text(err)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DemirTheme.warning)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Text("OpenFoodFacts veritabanından 100g besin değerleri otomatik çekilir.")
                        .font(.caption2)
                        .foregroundStyle(DemirTheme.secondaryText)
                    Spacer()
                }
            }
            .padding(16)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Barkod Tara")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        scanner.toggleTorch()
                    } label: {
                        Image(systemName: scanner.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                            .foregroundStyle(scanner.torchOn ? DemirTheme.accent : DemirTheme.neutralText)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            scanner.onCodeDetected = { code in
                DemirTheme.hapticLight()
                lookup(barcode: code)
            }
            checkCameraPermission()
        }
        .onDisappear {
            scanner.stop()
        }
    }

    private func productResultView(_ prod: ScannedFoodProduct) -> some View {
        let factor = grams / 100.0
        let kcal = Int((prod.kcalPer100g * factor).rounded())
        let pro = Int((prod.proteinPer100g * factor).rounded())
        let carb = Int((prod.carbsPer100g * factor).rounded())
        let fat = Int((prod.fatPer100g * factor).rounded())

        return VStack(spacing: 16) {
            DemirCard(padding: 18) {
                if !prod.brand.isEmpty {
                    Text(prod.brand)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DemirTheme.accent)
                }
                Text(prod.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(DemirTheme.neutralText)
                Text("Barkod: \(prod.barcode)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(DemirTheme.secondaryText)

                HStack(spacing: 8) {
                    macroTile("Kalori", "\(kcal)", "kcal")
                    macroTile("Protein", "\(pro)", "g")
                    macroTile("Karb", "\(carb)", "g")
                    macroTile("Yağ", "\(fat)", "g")
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Miktar")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DemirTheme.secondaryText)
                        Spacer()
                        Text("\(Int(grams)) g")
                            .font(DemirTheme.metricFont(15, weight: .bold))
                            .foregroundStyle(DemirTheme.accent)
                    }
                    Slider(value: $grams, in: 20...500, step: 10)
                        .tint(DemirTheme.accent)
                }
            }

            DemirPrimaryButton(title: "Öğün Olarak Ekle") {
                store.addMeal(
                    name: "\(prod.name) (\(Int(grams))g)",
                    calories: kcal,
                    protein: pro,
                    carbs: carb,
                    fat: fat
                )
                DemirTheme.hapticSuccess()
                dismiss()
            }

            Button("Başka Barkod Tara") {
                product = nil
                errorMessage = nil
                grams = 100
                scanner.start()
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(DemirTheme.secondaryText)
            Spacer()
        }
    }

    private func macroTile(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(DemirTheme.secondaryText)
            Text(value).font(DemirTheme.metricFont(18, weight: .bold)).foregroundStyle(DemirTheme.neutralText)
            Text(unit).font(.system(size: 10)).foregroundStyle(DemirTheme.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(DemirTheme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func checkCameraPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAuthorized = true
            scanner.start()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    cameraAuthorized = granted
                    if granted { scanner.start() }
                }
            }
        default:
            cameraAuthorized = false
        }
    }

    private func lookup(barcode: String) {
        let cleaned = barcode.filter(\.isNumber)
        guard cleaned.count >= 8 else {
            errorMessage = "Lütfen en az 8 haneli barkod gir."
            return
        }
        isLoading = true
        errorMessage = nil
        Task {
            do {
                let found = try await BarcodeNutritionService.fetchProduct(barcode: cleaned)
                product = found
                scanner.stop()
                DemirTheme.hapticSuccess()
            } catch {
                errorMessage = error.localizedDescription
                DemirTheme.hapticLight()
            }
            isLoading = false
        }
    }
}
