import AVFoundation
import Foundation
import UIKit

@MainActor
public final class VoiceCoachManager: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    public static let shared = VoiceCoachManager()
    private let synthesizer = AVSpeechSynthesizer()

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    private func preferredTurkishVoice() -> AVSpeechSynthesisVoice? {
        let trVoices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased().hasPrefix("tr") }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }
        return trVoices.first ?? AVSpeechSynthesisVoice(language: "tr-TR")
    }

    private func activateDuckingSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playback,
                mode: .spokenAudio,
                options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers]
            )
            try session.setActive(true)
        } catch {
            // Best effort: never crash workout logging if audio session is busy.
        }
    }

    nonisolated private func deactivateDuckingSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    public func speak(_ text: String, enabled: Bool = true) {
        guard enabled, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        activateDuckingSession()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredTurkishVoice()
        utterance.rate = 0.50
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
    }

    private func formatWeightSpeech(_ kg: Double) -> String {
        if kg <= 0 { return "vücut ağırlığı" }
        let rounded = (kg * 10).rounded() / 10
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded)) kilo"
        }
        return String(format: "%.1f kilo", rounded).replacingOccurrences(of: ".", with: " virgül ")
    }

    public func announceWorkoutStart(
        workoutName: String,
        firstExerciseName: String,
        setupHint: String,
        targetKg: Double,
        targetReps: Int,
        enabled: Bool
    ) {
        let cleanSetup = setupHint.trimmingCharacters(in: .whitespacesAndNewlines)
        let setupPart = cleanSetup.isEmpty ? "" : " Kurulum: \(cleanSetup)."
        let text = "\(workoutName) başladı. İlk hareket: \(firstExerciseName). Hedef \(formatWeightSpeech(targetKg)), \(targetReps) tekrar.\(setupPart)"
        speak(text, enabled: enabled)
    }

    public func announceExerciseBrief(
        name: String,
        setupHint: String,
        targetKg: Double,
        targetReps: Int,
        setNumber: Int,
        totalSets: Int,
        enabled: Bool
    ) {
        let cleanSetup = setupHint.trimmingCharacters(in: .whitespacesAndNewlines)
        let setupPart = cleanSetup.isEmpty ? "" : " Ayar: \(cleanSetup)."
        let text = "\(name). Set \(setNumber) bölü \(totalSets). Hedef \(formatWeightSpeech(targetKg)), \(targetReps) tekrar.\(setupPart)"
        speak(text, enabled: enabled)
    }

    public func announceSetCompleted(restSeconds: Int, isNewPR: Bool, enabled: Bool) {
        let prefix = isNewPR ? "Harika, yeni kişisel rekor! " : "Set tamamlandı. "
        speak("\(prefix)\(restSeconds) saniye dinlenme.", enabled: enabled)
    }

    public func announceRestWarningTenSeconds(enabled: Bool) {
        speak("Son on saniye, hazırlan.", enabled: enabled)
    }

    public func announceRestFinished(
        nextExerciseName: String,
        setNumber: Int,
        targetKg: Double,
        targetReps: Int,
        setupHint: String,
        enabled: Bool
    ) {
        let cleanSetup = setupHint.trimmingCharacters(in: .whitespacesAndNewlines)
        let setupPart = cleanSetup.isEmpty ? "" : " Not: \(cleanSetup)."
        speak(
            "Dinlenme bitti. Sıradaki: \(nextExerciseName), set \(setNumber). Hedef \(formatWeightSpeech(targetKg)), \(targetReps) tekrar.\(setupPart)",
            enabled: enabled
        )
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        deactivateDuckingSession()
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        deactivateDuckingSession()
    }

    public func hapticLight() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.prepare()
        gen.impactOccurred()
    }

    public func hapticSuccess() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.success)
    }

    public func hapticWarning() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.warning)
    }
}
