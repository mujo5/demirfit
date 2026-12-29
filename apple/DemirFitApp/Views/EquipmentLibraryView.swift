import DemirFitCore
import SwiftUI

struct EquipmentLibraryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var mode = 0 // 0 = Hareketler, 1 = Ekipmanlar
    @State private var searchText = ""
    @State private var onlyAvailable = false
    @State private var muscleFilter = "all"

    private var filteredExercises: [Exercise] {
        store.catalog.exercises.filter { ex in
            if onlyAvailable && !EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile) {
                return false
            }
            if muscleFilter != "all" && !ex.primaryMuscles.contains(muscleFilter) {
                return false
            }
            if searchText.isEmpty { return true }
            let eqName = store.catalog.equipmentById[ex.equipmentId]?.name ?? ""
            return ex.name.localizedCaseInsensitiveContains(searchText)
                || eqName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredEquipment: [EquipmentItem] {
        store.catalog.equipment.filter { eq in
            if onlyAvailable && !store.gymProfile.availableEquipmentIds.contains(eq.id) { return false }
            if searchText.isEmpty { return true }
            return eq.name.localizedCaseInsensitiveContains(searchText)
                || eq.description.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    // Segmented switcher
                    HStack(spacing: 6) {
                        segmentButton("Hareketler (\(store.catalog.exercises.count))", index: 0)
                        segmentButton("Ekipmanlar (\(store.catalog.equipment.count))", index: 1)
                    }
                    .padding(4)
                    .background(DemirTheme.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.borderStroke, lineWidth: 1))

                    // Filter strip
                    HStack {
                        Button {
                            DemirTheme.hapticLight()
                            onlyAvailable.toggle()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: onlyAvailable ? "checkmark.circle.fill" : "building.2")
                                Text("Sadece Salonum")
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(onlyAvailable ? DemirTheme.emerald.opacity(0.20) : DemirTheme.cardSurface)
                            .foregroundStyle(onlyAvailable ? DemirTheme.emerald : .secondary)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(onlyAvailable ? DemirTheme.emerald.opacity(0.45) : DemirTheme.borderStroke, lineWidth: 1))
                        }
                        Spacer()
                        Text(mode == 0 ? "\(filteredExercises.count) hareket" : "\(filteredEquipment.count) alet")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    // Horizontal Muscle Filter Chips
                    if mode == 0 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                DemirChip(label: "Tüm Kaslar", isSelected: muscleFilter == "all") {
                                    muscleFilter = "all"
                                }
                                ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { m in
                                    DemirChip(label: MuscleCatalog.labelsTR[m] ?? m, isSelected: muscleFilter == m) {
                                        muscleFilter = m
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }

                        ForEach(filteredExercises) { ex in
                            let available = EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile)
                            NavigationLink {
                                ExerciseDetailView(exercise: ex)
                            } label: {
                                DemirCard(padding: 14) {
                                    HStack(alignment: .top) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack(spacing: 6) {
                                                Text(ex.name)
                                                    .font(.subheadline.bold())
                                                    .foregroundStyle(.white)
                                                    .multilineTextAlignment(.leading)
                                                Text("3D")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(DemirTheme.emerald.opacity(0.18))
                                                    .foregroundStyle(DemirTheme.emerald)
                                                    .clipShape(Capsule())
                                            }
                                            Text(store.catalog.equipmentById[ex.equipmentId]?.name ?? ex.equipmentId)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        HStack(spacing: 5) {
                                            Circle()
                                                .fill(available ? DemirTheme.emerald : DemirTheme.amber)
                                                .frame(width: 8, height: 8)
                                            Image(systemName: "chevron.right")
                                                .font(.caption2.bold())
                                                .foregroundStyle(.secondary)
                                        }
                                    }

                                    HStack(spacing: 5) {
                                        ForEach(ex.primaryMuscles, id: \.self) { m in
                                            Text(MuscleCatalog.labelsTR[m] ?? m)
                                                .font(.system(size: 10, weight: .semibold))
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(DemirTheme.cyan.opacity(0.14))
                                                .foregroundStyle(DemirTheme.cyan)
                                                .clipShape(Capsule())
                                        }
                                        Text("Tempo \(ex.tempo)")
                                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }

                                    if let personal = store.exerciseNotes[ex.id], !personal.isEmpty {
                                        Text("★ Kayıtlı ayar: \(personal)")
                                            .font(.caption2.bold())
                                            .foregroundStyle(DemirTheme.cyan)
                                    } else {
                                        Text("⚙ \(ex.machineSetup.seatHeight)")
                                            .font(.caption2)
                                            .foregroundStyle(DemirTheme.emerald.opacity(0.9))
                                            .lineLimit(2)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        ForEach(filteredEquipment) { eq in
                            let avail = store.gymProfile.availableEquipmentIds.contains(eq.id)
                            DemirCard(padding: 14) {
                                HStack {
                                    Text(eq.name)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.white)
                                    Spacer()
                                    Text(avail ? "Salonda Var" : "Eksik")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background((avail ? DemirTheme.emerald : DemirTheme.amber).opacity(0.16))
                                        .foregroundStyle(avail ? DemirTheme.emerald : DemirTheme.amber)
                                        .clipShape(Capsule())
                                }
                                Text(eq.description)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("⚙ \(eq.setupSummary)")
                                    .font(.caption2)
                                    .foregroundStyle(DemirTheme.emerald)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("3D Kütüphane")
            .searchable(text: $searchText, prompt: "Hareket veya alet ara...")
        }
    }

    private func segmentButton(_ title: String, index: Int) -> some View {
        Button {
            DemirTheme.hapticLight()
            withAnimation(.easeInOut(duration: 0.18)) { mode = index }
        } label: {
            Text(title)
                .font(.caption.bold())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(mode == index ? DemirTheme.emerald.opacity(0.20) : Color.clear)
                .foregroundStyle(mode == index ? DemirTheme.emerald : .secondary)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}
