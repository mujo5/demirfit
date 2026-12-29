import DemirFitCore
import SwiftUI

struct EquipmentLibraryView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var photoStore = MachinePhotoStore.shared

    @State private var mode = 0
    @State private var searchText = ""
    @State private var onlyAvailable = false
    @State private var muscleFilter = "all"
    @State private var show3DGallery = false

    private var filteredExercises: [Exercise] {
        store.catalog.exercises.filter { ex in
            if onlyAvailable && !EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile) { return false }
            if muscleFilter != "all" && !ex.primaryMuscles.contains(muscleFilter) { return false }
            if searchText.isEmpty { return true }
            let eqName = store.catalog.equipmentById[ex.equipmentId]?.name ?? ""
            return ex.name.localizedCaseInsensitiveContains(searchText) || eqName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredEquipment: [EquipmentItem] {
        store.catalog.equipment.filter { eq in
            if onlyAvailable && !store.gymProfile.availableEquipmentIds.contains(eq.id) { return false }
            if searchText.isEmpty { return true }
            return eq.name.localizedCaseInsensitiveContains(searchText) || eq.description.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Picker("Görünüm", selection: $mode) {
                        Text("Hareketler").tag(0)
                        Text("Ekipmanlar").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if mode == 0 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                DemirChip(label: "Tümü", isSelected: muscleFilter == "all") { muscleFilter = "all" }
                                ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { m in
                                    DemirChip(label: MuscleCatalog.labelsTR[m] ?? m, isSelected: muscleFilter == m) {
                                        muscleFilter = m
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }

                        LazyVStack(spacing: 10) {
                            ForEach(filteredExercises) { ex in
                                exerciseRow(ex)
                            }
                        }
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(filteredEquipment) { eq in
                                equipmentRow(eq)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Hareketler")
            .searchable(text: $searchText, prompt: "Hareket veya alet ara")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        show3DGallery = true
                    } label: {
                        Image(systemName: "square.grid.2x2")
                            .foregroundStyle(DemirTheme.neutralText)
                    }
                    Button {
                        onlyAvailable.toggle()
                    } label: {
                        Image(systemName: onlyAvailable ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                            .foregroundStyle(onlyAvailable ? DemirTheme.accent : DemirTheme.neutralText)
                    }
                }
            }
            .sheet(isPresented: $show3DGallery) {
                Exercise3DGalleryView()
            }
        }
    }

    private func exerciseRow(_ ex: Exercise) -> some View {
        let available = EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile)
        let primaryLabel = ex.primaryMuscles.first.flatMap { MuscleCatalog.labelsTR[$0] } ?? ""
        let hasPhoto = photoStore.hasPhoto(for: ex.id)
        let hasNote = !(store.exerciseNotes[ex.id]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

        return NavigationLink {
            ExerciseDetailView(exercise: ex)
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(available ? DemirTheme.accent : DemirTheme.warning)
                    .frame(width: 7, height: 7)

                VStack(alignment: .leading, spacing: 3) {
                    Text(ex.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(DemirTheme.neutralText)
                        .multilineTextAlignment(.leading)
                    Text(store.catalog.equipmentById[ex.equipmentId]?.name ?? ex.equipmentId)
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                        .lineLimit(1)
                }

                Spacer()

                HStack(spacing: 6) {
                    if hasPhoto {
                        Image(systemName: "camera.fill")
                            .font(.caption2)
                            .foregroundStyle(DemirTheme.accent)
                    }
                    if hasNote {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                    if !primaryLabel.isEmpty {
                        Text(primaryLabel)
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(DemirTheme.surfaceElevated)
                            .foregroundStyle(DemirTheme.secondaryText)
                            .clipShape(Capsule())
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(DemirTheme.secondaryText.opacity(0.6))
                }
            }
            .padding(14)
            .background(DemirTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func equipmentRow(_ eq: EquipmentItem) -> some View {
        let avail = store.gymProfile.availableEquipmentIds.contains(eq.id)
        return HStack(spacing: 12) {
            Circle()
                .fill(avail ? DemirTheme.accent : DemirTheme.secondaryText.opacity(0.4))
                .frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text(eq.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(DemirTheme.neutralText)
                Text(eq.setupSummary)
                    .font(.caption)
                    .foregroundStyle(DemirTheme.secondaryText)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(14)
        .background(DemirTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
    }
}
