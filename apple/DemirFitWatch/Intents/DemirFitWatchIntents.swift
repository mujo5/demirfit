import AppIntents
import DemirFitCore
import Foundation

@available(watchOS 10.0, *)
public struct StartBerlikaWorkoutIntent: AppIntent {
    public static var title: LocalizedStringResource = "Berlika Antrenmanını Başlat"
    public static var description = IntentDescription("DemirFit Watch üzerinde Berlika Spor Tesisi kuvvet antrenmanını başlatır (Action Button ve Siri uyumlu).")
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
    public static var description = IntentDescription("Aktif seti tamamlayıp titreşimli dinlenme sayacını başlatır.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let store = WatchStandaloneStore.shared
        if let set = store.currentSetLog {
            store.completeCurrentSet(weightKg: set.weight, reps: set.reps)
            WatchWorkoutManager.shared.startRestCountdown(seconds: store.currentExerciseLog?.restSeconds ?? 90)
        } else {
            WatchSessionClient.shared.sendCompletedSet()
        }
        return .result()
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
    }
}
