import AVFoundation
import DemirFitCore
import Foundation
import Speech

@MainActor
public final class HandsFreeVoiceListener: ObservableObject {
    public static let shared = HandsFreeVoiceListener()

    @Published public var isListening = false
    @Published public var lastTranscript = ""
    @Published public var statusTR = "Hazır"

    public var onCommand: ((VoiceWorkoutCommand) -> Void)?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "tr-TR"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var lastHandledText = ""
    private var lastHandledAt = Date.distantPast

    private init() {}

    public func toggleListening() {
        if isListening {
            stop()
        } else {
            Task { await start() }
        }
    }

    public func start() async {
        guard !isListening else { return }
        let speechStatus = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else {
            statusTR = "Konuşma tanıma izni verilmedi"
            return
        }

        let micAllowed: Bool
        if #available(iOS 17.0, *) {
            micAllowed = await AVAudioApplication.requestRecordPermission()
        } else {
            micAllowed = await withCheckedContinuation { cont in
                AVAudioSession.sharedInstance().requestRecordPermission { ok in cont.resume(returning: ok) }
            }
        }
        guard micAllowed else {
            statusTR = "Mikrofon izni verilmedi"
            return
        }

        guard let recognizer, recognizer.isAvailable else {
            statusTR = "Türkçe konuşma tanıma kullanılamıyor"
            return
        }

        stop()

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetooth])
        try? session.setActive(true, options: .notifyOthersOnDeactivation)

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            req.requiresOnDeviceRecognition = true
        }
        request = req

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak req] buffer, _ in
            req?.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
            isListening = true
            statusTR = recognizer.supportsOnDeviceRecognition ? "Dinleniyor (çevrimdışı TR)" : "Dinleniyor (TR)"
        } catch {
            statusTR = "Mikrofon başlatılamadı"
            return
        }

        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            if let result {
                let text = result.bestTranscription.formattedString
                let isFinal = result.isFinal
                Task { @MainActor in
                    guard let self else { return }
                    self.lastTranscript = text
                    if let cmd = VoiceCommandParser.parse(text) {
                        let now = Date()
                        if isFinal || text != self.lastHandledText || now.timeIntervalSince(self.lastHandledAt) > 2.2 {
                            self.lastHandledText = text
                            self.lastHandledAt = now
                            self.onCommand?(cmd)
                            if isFinal {
                                self.lastTranscript = ""
                            }
                        }
                    }
                }
            }
            if error != nil {
                Task { @MainActor in
                    self?.stop()
                }
            }
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        isListening = false
        statusTR = "Hazır"
    }
}
