import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(onSwitchTab: { selectedTab = $0 })
                .tabItem {
                    Label("Bugün", systemImage: "house")
                }
                .tag(0)

            EquipmentLibraryView()
                .tabItem {
                    Label("Hareketler", systemImage: "square.grid.2x2")
                }
                .tag(1)

            ActiveWorkoutView()
                .tabItem {
                    Label("Antrenman", systemImage: "dumbbell")
                }
                .badge(store.activeWorkout != nil ? "●" : nil)
                .tag(2)

            ProgressAnalyticsView()
                .tabItem {
                    Label("İlerleme", systemImage: "chart.bar")
                }
                .tag(3)

            BodyNutritionView()
                .tabItem {
                    Label("Vücut", systemImage: "heart")
                }
                .tag(4)
        }
        .tint(DemirTheme.accent)
        .preferredColorScheme(.dark)
        .onAppear {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(red: 0.04, green: 0.04, blue: 0.048, alpha: 1.0)
            appearance.shadowColor = UIColor(white: 1.0, alpha: 0.07)
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
}
