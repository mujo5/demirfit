import AVFoundation
import Foundation

/// Eyes-free Turkish voice coach optimized for Apple Watch SE (no Always-On Display).
/// Plays concise spoken cues directly to connected AirPods or the watch speaker.
@MainActor
public final class WatchVoiceCoach: ObservableObject {
    public static let shared = WatchVoiceCoach()
    private let synthesizer = AVSpeechSynthesizer()
    private let enabledKey = "demirfit_watch_voice_coach_enabled"

    @Published public var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: enabledKey) }
    }

    private init() {
        if UserDefaults.standard.object(forKey: enabledKey) == nil {
            self.isEnabled = true
        } else {
            self.isEnabled = UserDefaults.standard.bool(forKey: enabledKey)
        }
    }

    public func announceTenSecondsLeft() {
        speak("10 saniye kaldı.")
    }

    public func announceSetCompleted(restSeconds: Int) {
        speak("Set tamamlandı. \(restSeconds) saniye dinlenme.")
    }

    public func announceRestFinished(nextExercise: String, weightKg: Double, reps: Int) {
        let shortName = nextExercise.components(separatedBy: "(").first?.trimmingCharacters(in: .whitespaces) ?? nextExercise
        if weightKg > 0 {
            let wStr = weightKg.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(weightKg))" : String(format: "%.1f", weightKg)
            speak("Dinlenme bitti. Sıradaki: \(shortName), \(wStr) kilo, \(reps) tekrar.")
        } else {
            speak("Dinlenme bitti. Sıradaki: \(shortName), \(reps) tekrar.")
        }
    }

    public func announceHighHeartRateExtend() {
        speak("Nabzın yüksek. 20 saniye daha dinlen.")
    }

    public func announceSaunaReminder() {
        speak("Uyarı: Apple Watch SE'yi yüksek ısıdan korumak için saunadan önce çıkar, bitince 500 mililitre su iç.")
    }

    private func speak(_ text: String) {
        guard isEnabled else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "tr-TR")
        utterance.rate = 0.50
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
    }
}
