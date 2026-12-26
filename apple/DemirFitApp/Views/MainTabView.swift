import SwiftUI

struct MainTabView: View {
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
                    Label("Aletler", systemImage: "book.fill")
                }
                .tag(1)

            ActiveWorkoutView()
                .tabItem {
                    Label("Antrenman", systemImage: "dumbbell.fill")
                }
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
        .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
    }
}
