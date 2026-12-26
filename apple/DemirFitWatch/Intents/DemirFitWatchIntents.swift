import AppIntents
import DemirFitCore
import Foundation

@available(watchOS 10.0, *)
public struct StartBerlikaWorkoutIntent: AppIntent {
    public static var title: LocalizedStringResource = "Berlika Antrenmanını Başlat"
    public static var description = IntentDescription("DemirFit Watch SE/Ultra üzerinde Berlika Spor Tesisi kuvvet antrenmanını başlatır.")
    public static var openAppWhenRun: Bool = true

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        WatchWorkoutManager.shared.startSession(mode: .strength)
        if let firstDay = WatchStandaloneStore.shared.activeProgram.days.first {
            WatchStandaloneStore.shared.startDay(firstDay)
        }
        return .result()
    }
}

@available(watchOS 10.0, *)
public struct CompleteCurrentSetIntent: AppIntent {
    public static var title: LocalizedStringResource = "Seti Tamamla"
    public static var description = IntentDescription("Aktif seti tamamlayıp titreşimli ve sesli dinlenme sayacını başlatır.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let store = WatchStandaloneStore.shared
        if let set = store.currentSetLog {
            store.completeCurrentSet(weightKg: set.weight, reps: set.reps, rpe: set.rpe)
            WatchWorkoutManager.shared.startRestCountdown(seconds: store.currentExerciseLog?.restSeconds ?? 90)
        } else {
            WatchSessionClient.shared.sendCompletedSet()
        }
        return .result()
    }
}

@available(watchOS 10.0, *)
public struct StartRestTimerIntent: AppIntent {
    public static var title: LocalizedStringResource = "Dinlenme Sayacını Başlat"
    public static var description = IntentDescription("Belirtilen saniye kadar sesli ve titreşimli dinlenme sayacı başlatır.")

    @Parameter(title: "Saniye", default: 90)
    public var seconds: Int

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        WatchWorkoutManager.shared.startRestCountdown(seconds: seconds)
        return .result()
    }
}

@available(watchOS 10.0, *)
public struct SuggestAlternativeIntent: AppIntent {
    public static var title: LocalizedStringResource = "Alet Dolu Alternatif Söyle"
    public static var description = IntentDescription("Aktif hareketin aleti doluysa Berlika uyumlu en iyi alternatifi önerir.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let alt = WatchStandaloneStore.shared.currentAlternatives.first else {
            return .result(dialog: "Şu an aktif bir egzersiz veya alternatif bulunamadı.")
        }
        let msg = "Alternatif: \(alt.exercise.name). \(alt.reasonTR)"
        return .result(dialog: IntentDialog(stringLiteral: msg))
    }
}

@available(watchOS 10.0, *)
public struct DemirFitWatchShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartBerlikaWorkoutIntent(),
            phrases: [
                "\(.applicationName) ile Berlika antrenmanını başlat",
                "\(.applicationName) antrenman başlat"
            ],
            shortTitle: "Berlika Başlat",
            systemImageName: "dumbbell.fill"
        )
        AppShortcut(
            intent: CompleteCurrentSetIntent(),
            phrases: ["\(.applicationName) seti tamamla"],
            shortTitle: "Seti Tamamla",
            systemImageName: "checkmark.circle.fill"
        )
        AppShortcut(
            intent: StartRestTimerIntent(),
            phrases: ["\(.applicationName) dinlenme başlat"],
            shortTitle: "Dinlenme Başlat",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: SuggestAlternativeIntent(),
            phrases: ["\(.applicationName) alet dolu alternatif söyle"],
            shortTitle: "Alternatif Bul",
            systemImageName: "arrow.left.arrow.right"
        )
    }
}
