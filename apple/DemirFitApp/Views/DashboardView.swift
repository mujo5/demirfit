import DemirFitCore
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared
    let onSwitchTab: (Int) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Hero Next Workout Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(store.currentProgram.name)
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.18))
                                .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                                .clipShape(Capsule())
                            Spacer()
                            Label("~\(store.nextProgramDay.estimatedMinutes) dk", systemImage: "clock")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text(store.nextProgramDay.name)
                            .font(.title2.bold())
                        Text("Hedef: \(store.nextProgramDay.focus)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Button {
                            if store.activeWorkout == nil {
                                store.startWorkout(program: store.currentProgram, day: store.nextProgramDay)
                            }
                            onSwitchTab(2)
                        } label: {
                            HStack {
                                Image(systemName: store.activeWorkout == nil ? "play.fill" : "bolt.fill")
                                Text(store.activeWorkout == nil ? "Antrenmanı Başlat" : "Aktif Antrenmana Dön")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(red: 0.20, green: 0.83, blue: 0.60))
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding()
                    .background(Color(red: 0.07, green: 0.08, blue: 0.11))
                    .clipShape(RoundedRectangle(cornerRadius: 20))

                    // Watch Status Card
                    HStack {
                        Image(systemName: "applewatch")
                            .font(.title2)
                            .foregroundStyle(watch.isReachable ? .green : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Apple Watch Bağlantısı")
                                .font(.subheadline.bold())
                            Text(watch.isReachable ? "Bağlı · Canlı nabız ve titreşim hazır" : "Saat eşleşince otomatik bağlanır")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let hr = watch.liveHeartRateBpm {
                            Label("\(hr)", systemImage: "heart.fill")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.pink)
                        }
                    }
                    .padding()
                    .background(Color(red: 0.07, green: 0.08, blue: 0.11))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Gym Profile Shortcut
                    NavigationLink {
                        GymProfileView()
                    } label: {
                        HStack {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading) {
                                Text(store.gymProfile.name)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                Text("\(store.gymProfile.availableEquipmentIds.count) alet aktif")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(Color(red: 0.07, green: 0.08, blue: 0.11))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding()
            }
            .navigationTitle("DemirFit")
            .background(Color(red: 0.035, green: 0.04, blue: 0.06))
        }
    }
}
