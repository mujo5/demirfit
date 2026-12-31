import Foundation

public enum VoiceWorkoutCommand: Equatable, Sendable {
    case logSet(weightKg: Double?, reps: Int?)
    case completeCurrentSet
    case adjustRest(deltaSeconds: Int)
    case skipRest
    case swapBusyMachine
    case repeatNextCue
}

public enum VoiceCommandParser {
    private static func firstNumber(matching pattern: String, in text: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: nsRange),
              match.numberOfRanges >= 2,
              let numRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        let cleaned = text[numRange].replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }

    public static func parse(_ transcript: String) -> VoiceWorkoutCommand? {
        let lower = transcript
            .lowercased(with: Locale(identifier: "tr_TR"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !lower.isEmpty else { return nil }

        // Busy machine swap
        if lower.contains("alet dolu") || lower.contains("makine dolu") || lower.contains("dolu") || lower.contains("alternatif") {
            return .swapBusyMachine
        }

        // Repeat / next cue
        if lower.contains("sıradaki") || lower.contains("siradaki") || lower.contains("ne yapıyoruz") || lower.contains("tekrar söyle") {
            return .repeatNextCue
        }

        // Skip rest
        if lower.contains("dinlenmeyi geç") || lower.contains("dinlenme geç") || lower.contains("atla") || lower.contains("dinlenmeyi bitir") {
            return .skipRest
        }

        // Adjust rest (+ / - seconds)
        if lower.contains("uzat") || lower.contains("ekle") || lower.contains("artır") || lower.contains("artir") {
            if let sec = firstNumber(matching: #"(\d+)\s*(?:saniye|sn|s)?"#, in: lower) {
                return .adjustRest(deltaSeconds: max(5, Int(sec)))
            }
            return .adjustRest(deltaSeconds: 30)
        }
        if lower.contains("azalt") || lower.contains("kısalt") || lower.contains("kisalt") || lower.contains("düşür") {
            if let sec = firstNumber(matching: #"(\d+)\s*(?:saniye|sn|s)?"#, in: lower) {
                return .adjustRest(deltaSeconds: -max(5, Int(sec)))
            }
            return .adjustRest(deltaSeconds: -15)
        }

        // Log set with weight and/or reps ("80 kilo 8 tekrar kaydet", "75 kg 10", "82,5 kilo 6")
        let weight = firstNumber(matching: #"(\d+(?:[.,]\d+)?)\s*(?:kilo|kg)"#, in: lower)
        var reps = firstNumber(matching: #"(\d+)\s*(?:tekrar|rep|tane)"#, in: lower).map { Int($0) }
        if reps == nil, weight != nil {
            reps = firstNumber(matching: #"(?:kilo|kg)\s+(\d+)\b"#, in: lower).map { Int($0) }
        }
        if weight != nil || reps != nil {
            return .logSet(weightKg: weight, reps: reps)
        }

        // Shorthand two numbers ("80 8 kaydet" or "60 12")
        if let regex = try? NSRegularExpression(pattern: #"\b(\d+(?:[.,]\d+)?)\s+(\d+)\b"#),
           let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..<lower.endIndex, in: lower)),
           let r1 = Range(match.range(at: 1), in: lower),
           let r2 = Range(match.range(at: 2), in: lower),
           let w = Double(lower[r1].replacingOccurrences(of: ",", with: ".")),
           let rp = Int(lower[r2]),
           w >= 0, rp > 0, rp <= 100 {
            return .logSet(weightKg: w, reps: rp)
        }

        // Complete current set
        if lower.contains("set bitti") || lower.contains("bitti") || lower.contains("tamam") || lower.contains("kaydet") || lower.contains("onayla") {
            return .completeCurrentSet
        }

        return nil
    }
}
