import SwiftUI

@main
struct DemirFitApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .task {
                    await HealthKitManager.shared.requestAuthorization()
                    await store.syncHealthKitBiometrics()
                    await RestNotificationManager.shared.requestAuthorizationIfNeeded()
                }
                .onOpenURL { url in
                    store.handleIncomingURL(url)
                }
        }
    }
}
