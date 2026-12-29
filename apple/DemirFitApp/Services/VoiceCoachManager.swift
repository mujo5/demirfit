import AVFoundation
import Foundation
import UIKit

@MainActor
public final class VoiceCoachManager: ObservableObject {
    public static let shared = VoiceCoachManager()
    private let synthesizer = AVSpeechSynthesizer()

    public func speak(_ text: String, enabled: Bool = true) {
        guard enabled else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "tr-TR")
        utterance.rate = 0.50
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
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
