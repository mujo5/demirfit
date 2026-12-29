import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(onSwitchTab: { selectedTab = $0 })
                .tabItem {
                    Label("Bugün", systemImage: "house.fill")
                }
                .tag(0)

            EquipmentLibraryView()
                .tabItem {
                    Label("Aletler", systemImage: "cube.transparent.fill")
                }
                .tag(1)

            ActiveWorkoutView()
                .tabItem {
                    Label("Antrenman", systemImage: "dumbbell.fill")
                }
                .badge(store.activeWorkout != nil ? "●" : nil)
                .tag(2)

            ProgressAnalyticsView()
                .tabItem {
                    Label("İlerleme", systemImage: "chart.line.uptrend.xyaxis")
                }
                .tag(3)

            BodyNutritionView()
                .tabItem {
                    Label("Vücut", systemImage: "heart.text.square.fill")
                }
                .tag(4)
        }
        .tint(DemirTheme.emerald)
        .preferredColorScheme(.dark)
        .onAppear {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(red: 0.025, green: 0.032, blue: 0.055, alpha: 0.96)
            appearance.shadowColor = UIColor(white: 1.0, alpha: 0.08)
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
}
