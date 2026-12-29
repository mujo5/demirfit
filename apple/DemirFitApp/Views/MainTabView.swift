import Combine
import DemirFitCore
import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedTab = 0
    @State private var nowDate = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                DashboardView(onSwitchTab: { selectedTab = $0 })
                    .tabItem {
                        Label("Bugün", systemImage: "flame.fill")
                    }
                    .tag(0)

                ActiveWorkoutView()
                    .tabItem {
                        Label("Antrenman", systemImage: "dumbbell.fill")
                    }
                    .badge(store.activeWorkout != nil ? "●" : nil)
                    .tag(1)

                EquipmentLibraryView()
                    .tabItem {
                        Label("Hareketler", systemImage: "square.grid.2x2.fill")
                    }
                    .tag(2)

                AnalyticsHubView()
                    .tabItem {
                        Label("Analiz", systemImage: "chart.xyaxis.line")
                    }
                    .tag(3)
            }
            .tint(DemirTheme.accent)

            if let workout = store.activeWorkout, selectedTab != 1 {
                floatingWorkoutMiniBar(workout: workout)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 56)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .preferredColorScheme(.dark)
        .onReceive(ticker) { date in
            if store.activeWorkout != nil {
                nowDate = date
            }
        }
        .onAppear {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor.black
            appearance.shadowColor = UIColor(white: 1.0, alpha: 0.08)
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }

    private func floatingWorkoutMiniBar(workout: WorkoutSession) -> some View {
        let elapsed = max(0, Int(nowDate.timeIntervalSince(workout.startedAt)))
        return Button {
            DemirTheme.hapticLight()
            withAnimation(DemirTheme.crispSpring) {
                selectedTab = 1
            }
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(DemirTheme.accent)
                    .frame(width: 8, height: 8)

                VStack(alignment: .leading, spacing: 1) {
                    Text(workout.name)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DemirTheme.neutralText)
                        .lineLimit(1)
                    if let restEnd = store.restEndDate, restEnd > nowDate {
                        HStack(spacing: 4) {
                            Text("Dinlenme")
                                .font(.caption2)
                                .foregroundStyle(DemirTheme.secondaryText)
                            Text(timerInterval: nowDate...restEnd, countsDown: true)
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(DemirTheme.accent)
                        }
                    } else {
                        Text(String(format: "%02d:%02d  ·  %d kg", elapsed / 60, elapsed % 60, Int(workout.totalTonnageKg)))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                }

                Spacer()

                Text("Dön")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(DemirTheme.accent)
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(DemirTheme.accent.opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(DemirPressScaleStyle())
    }
}
