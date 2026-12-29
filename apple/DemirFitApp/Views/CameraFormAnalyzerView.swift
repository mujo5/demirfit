import AVFoundation
import DemirFitCore
import SwiftUI
import Vision

@MainActor
final class CameraFormSessionController: NSObject, ObservableObject {
    @Published var skeletonPoints: [String: PosePoint2D] = [:]
    @Published var metrics = FormFrameMetrics(
        primaryAngleDeg: 0,
        repCount: 0,
        phaseLabelTR: "Hazır",
        formCueTR: "Yan açıdan kameraya geç, vücudun tam kadrajda olsun.",
        isGoodDepth: false,
        wristTrack: []
    )
    @Published var isAuthorized = false
    @Published var authorizationDenied = false
    @Published var usingFrontCamera = false
    @Published var voiceEnabled = true
    @Published var mode: FormAnalysisMode = .squat

    nonisolated(unsafe) let captureSession = AVCaptureSession()
    nonisolated(unsafe) private let sessionQueue = DispatchQueue(label: "com.demirfit.camera.session", qos: .userInitiated)
    nonisolated(unsafe) private let visionQueue = DispatchQueue(label: "com.demirfit.camera.vision", qos: .userInteractive)
    nonisolated(unsafe) private let videoOutput = AVCaptureVideoDataOutput()
    nonisolated(unsafe) private let poseCounter = LiveFormRepCounter()
    nonisolated(unsafe) private var activeMode: FormAnalysisMode = .squat
    nonisolated(unsafe) private var lastRepCount = 0
    nonisolated(unsafe) private var configured = false

    func configure(initialMode: FormAnalysisMode) {
        self.mode = initialMode
        self.activeMode = initialMode
        checkPermissionAndStart()
    }

    func setMode(_ newMode: FormAnalysisMode) {
        mode = newMode
        activeMode = newMode
        resetReps()
    }

    func resetReps() {
        visionQueue.async { [weak self] in
            self?.poseCounter.reset()
            self?.lastRepCount = 0
        }
        metrics = FormFrameMetrics(
            primaryAngleDeg: 0,
            repCount: 0,
            phaseLabelTR: "Hazır",
            formCueTR: "Sıfırlandı. Yeni tekrara başla.",
            isGoodDepth: false,
            wristTrack: []
        )
    }

    func checkPermissionAndStart() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isAuthorized = true
            authorizationDenied = false
            startCapture()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    self.isAuthorized = granted
                    self.authorizationDenied = !granted
                    if granted { self.startCapture() }
                }
            }
        default:
            isAuthorized = false
            authorizationDenied = true
        }
    }

    func startCapture() {
        let front = usingFrontCamera
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if !self.configured {
                self.captureSession.beginConfiguration()
                self.captureSession.sessionPreset = .high
                self.attachCamera(front: front)

                self.videoOutput.alwaysDiscardsLateVideoFrames = true
                self.videoOutput.videoSettings = [
                    kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
                ]
                self.videoOutput.setSampleBufferDelegate(self, queue: self.visionQueue)
                if self.captureSession.canAddOutput(self.videoOutput) {
                    self.captureSession.addOutput(self.videoOutput)
                }
                if let conn = self.videoOutput.connection(with: .video), conn.isVideoRotationAngleSupported(90) {
                    conn.videoRotationAngle = 90
                }
                self.captureSession.commitConfiguration()
                self.configured = true
            }
            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
            }
        }
    }

    func stopCapture() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.captureSession.isRunning {
                self.captureSession.stopRunning()
            }
        }
    }

    func flipCamera() {
        usingFrontCamera.toggle()
        let front = usingFrontCamera
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.captureSession.beginConfiguration()
            for input in self.captureSession.inputs {
                self.captureSession.removeInput(input)
            }
            self.attachCamera(front: front)
            if let conn = self.videoOutput.connection(with: .video) {
                if conn.isVideoRotationAngleSupported(90) {
                    conn.videoRotationAngle = 90
                }
                if conn.isVideoMirroringSupported {
                    conn.automaticallyAdjustsVideoMirroring = false
                    conn.isVideoMirrored = front
                }
            }
            self.captureSession.commitConfiguration()
        }
    }

    nonisolated private func attachCamera(front: Bool) {
        let pos: AVCaptureDevice.Position = front ? .front : .back
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: pos)
            ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              captureSession.canAddInput(input) else { return }
        captureSession.addInput(input)
    }

    nonisolated private static func convertPoint(_ pt: VNRecognizedPoint?) -> PosePoint2D? {
        guard let pt, pt.confidence >= 0.2 else { return nil }
        // Vision normalized coordinates have origin bottom-left; flip Y for SwiftUI Canvas.
        return PosePoint2D(x: Double(pt.location.x), y: Double(1.0 - pt.location.y), confidence: Double(pt.confidence))
    }
}

extension CameraFormSessionController: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return
        }
        guard let observation = request.results?.first,
              let recognized = try? observation.recognizedPoints(.all) else {
            return
        }

        let keys: [(String, VNHumanBodyPoseObservation.JointName)] = [
            ("neck", .neck),
            ("leftShoulder", .leftShoulder),
            ("rightShoulder", .rightShoulder),
            ("leftElbow", .leftElbow),
            ("rightElbow", .rightElbow),
            ("leftWrist", .leftWrist),
            ("rightWrist", .rightWrist),
            ("leftHip", .leftHip),
            ("rightHip", .rightHip),
            ("leftKnee", .leftKnee),
            ("rightKnee", .rightKnee),
            ("leftAnkle", .leftAnkle),
            ("rightAnkle", .rightAnkle),
        ]

        var map: [String: PosePoint2D] = [:]
        for (k, joint) in keys {
            if let p = Self.convertPoint(recognized[joint]) {
                map[k] = p
            }
        }

        // Choose side with higher joint confidence for crisp side-profile measurement.
        let leftScore = (map["leftShoulder"]?.confidence ?? 0)
            + (map["leftHip"]?.confidence ?? 0)
            + (map["leftKnee"]?.confidence ?? 0)
        let rightScore = (map["rightShoulder"]?.confidence ?? 0)
            + (map["rightHip"]?.confidence ?? 0)
            + (map["rightKnee"]?.confidence ?? 0)
        let useLeft = leftScore >= rightScore

        let shoulder = useLeft ? map["leftShoulder"] : map["rightShoulder"]
        let elbow = useLeft ? map["leftElbow"] : map["rightElbow"]
        let wrist = useLeft ? map["leftWrist"] : map["rightWrist"]
        let hip = useLeft ? map["leftHip"] : map["rightHip"]
        let knee = useLeft ? map["leftKnee"] : map["rightKnee"]
        let ankle = useLeft ? map["leftAnkle"] : map["rightAnkle"]

        let newMetrics = poseCounter.process(
            shoulder: shoulder,
            elbow: elbow,
            wrist: wrist,
            hip: hip,
            knee: knee,
            ankle: ankle,
            mode: activeMode
        )

        let announcedRep: Int?
        if newMetrics.repCount > lastRepCount {
            lastRepCount = newMetrics.repCount
            announcedRep = newMetrics.repCount
        } else {
            announcedRep = nil
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.skeletonPoints = map
            self.metrics = newMetrics
            if let rep = announcedRep {
                DemirTheme.hapticSuccess()
                if self.voiceEnabled {
                    let cue = newMetrics.isGoodDepth ? "\(rep). Güzel derinlik." : "\(rep)."
                    VoiceCoachManager.shared.speak(cue, enabled: true)
                }
            }
        }
    }
}

private struct CameraPreviewLayerView: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        uiView.previewLayer.session = session
    }
}

struct CameraFormAnalyzerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var controller = CameraFormSessionController()

    let initialMode: FormAnalysisMode
    var exerciseName: String = "Canlı Form Analizi"

    private let bonePairs: [(String, String)] = [
        ("neck", "leftShoulder"), ("neck", "rightShoulder"),
        ("leftShoulder", "leftElbow"), ("leftElbow", "leftWrist"),
        ("rightShoulder", "rightElbow"), ("rightElbow", "rightWrist"),
        ("leftShoulder", "leftHip"), ("rightShoulder", "rightHip"),
        ("leftHip", "rightHip"),
        ("leftHip", "leftKnee"), ("leftKnee", "leftAnkle"),
        ("rightHip", "rightKnee"), ("rightKnee", "rightAnkle"),
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if controller.isAuthorized {
                CameraPreviewLayerView(session: controller.captureSession)
                    .ignoresSafeArea()

                // Live Volt Skeleton & Wrist Bar-Path Overlay
                Canvas { ctx, size in
                    // Bar path polyline (amber -> Volt glow)
                    let track = controller.metrics.wristTrack
                    if track.count >= 2 {
                        var path = Path()
                        path.move(to: CGPoint(x: track[0].x * size.width, y: track[0].y * size.height))
                        for pt in track.dropFirst() {
                            path.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                        }
                        ctx.stroke(path, with: .color(DemirTheme.warning.opacity(0.9)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    }

                    // Skeleton bones
                    for (a, b) in bonePairs {
                        guard let pa = controller.skeletonPoints[a],
                              let pb = controller.skeletonPoints[b] else { continue }
                        var seg = Path()
                        seg.move(to: CGPoint(x: pa.x * size.width, y: pa.y * size.height))
                        seg.addLine(to: CGPoint(x: pb.x * size.width, y: pb.y * size.height))
                        ctx.stroke(seg, with: .color(DemirTheme.accent.opacity(0.92)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    }

                    // Joints
                    for pt in controller.skeletonPoints.values {
                        let r: CGFloat = 5.5
                        let rect = CGRect(x: pt.x * size.width - r, y: pt.y * size.height - r, width: r * 2, height: r * 2)
                        ctx.fill(Path(ellipseIn: rect), with: .color(.black))
                        ctx.stroke(Path(ellipseIn: rect), with: .color(DemirTheme.accent), lineWidth: 2.2)
                    }
                }
                .allowsHitTesting(false)
                .ignoresSafeArea()
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "camera.fill")
                        .font(.largeTitle)
                        .foregroundStyle(DemirTheme.secondaryText)
                    Text(controller.authorizationDenied ? "Kamera İzni Gerekli" : "Kamera Hazırlanıyor")
                        .font(.headline)
                        .foregroundStyle(DemirTheme.neutralText)
                    Text("Ayarlar > DemirFit > Kamera iznini açarak canlı form analizi yapabilirsin. Görüntüler kaydedilmez.")
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            }

            // HUD Overlay
            VStack {
                HStack(spacing: 8) {
                    Button {
                        DemirTheme.hapticLight()
                        controller.stopCapture()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.bold))
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                            .foregroundStyle(.white)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(FormAnalysisMode.allCases) { m in
                                Button {
                                    DemirTheme.hapticLight()
                                    controller.setMode(m)
                                } label: {
                                    Text(m.shortLabelTR)
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(controller.mode == m ? DemirTheme.accent : Color.black.opacity(0.45))
                                        .foregroundStyle(controller.mode == m ? .black : .white)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    Button {
                        DemirTheme.hapticLight()
                        controller.voiceEnabled.toggle()
                    } label: {
                        Image(systemName: controller.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                            .foregroundStyle(controller.voiceEnabled ? DemirTheme.accent : .white)
                    }

                    Button {
                        DemirTheme.hapticLight()
                        controller.flipCamera()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                Spacer()

                // Bottom Glass Telemetry Card
                VStack(spacing: 10) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exerciseName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(DemirTheme.secondaryText)
                                .lineLimit(1)
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("\(controller.metrics.repCount)")
                                    .font(DemirTheme.metricFont(44, weight: .bold))
                                    .foregroundStyle(DemirTheme.accent)
                                Text("tekrar")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DemirTheme.secondaryText)
                            }
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 4) {
                            Text("\(controller.metrics.primaryAngleDeg)°")
                                .font(DemirTheme.metricFont(28, weight: .bold))
                                .foregroundStyle(DemirTheme.neutralText)
                            Text(controller.metrics.phaseLabelTR)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(controller.metrics.isGoodDepth ? DemirTheme.accent : DemirTheme.surfaceElevated)
                                .foregroundStyle(controller.metrics.isGoodDepth ? .black : DemirTheme.neutralText)
                                .clipShape(Capsule())
                        }
                    }

                    HStack {
                        Text(controller.metrics.formCueTR)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DemirTheme.neutralText)
                            .lineLimit(2)
                        Spacer()
                        Button("Sıfırla") {
                            DemirTheme.hapticLight()
                            controller.resetReps()
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(DemirTheme.surfaceElevated)
                        .foregroundStyle(DemirTheme.neutralText)
                        .clipShape(Capsule())
                    }
                }
                .padding(16)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 18)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            controller.configure(initialMode: initialMode)
        }
        .onDisappear {
            controller.stopCapture()
        }
    }
}
