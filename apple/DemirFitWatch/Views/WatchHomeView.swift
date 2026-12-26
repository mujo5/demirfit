import SwiftUI

struct WatchHomeView: View {
    @EnvironmentObject private var workoutManager: WatchWorkoutManager

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "dumbbell.fill")
                .font(.title2)
                .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
            Text("DemirFit")
                .font(.headline)
            Text("Telefondan antrenman seç veya hızlı başlat.")
                .font(.caption2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Hızlı Başlat") {
                workoutManager.startStrengthSession()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
            .foregroundStyle(.black)
        }
        .padding()
    }
}
