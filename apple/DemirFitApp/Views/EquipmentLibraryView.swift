import DemirFitCore
import SwiftUI

struct EquipmentLibraryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var mode = 0
    @State private var searchText = ""
    @State private var onlyAvailable = false
    @State private var muscleFilter = "all"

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
            List {
                Section {
                    Picker("Görünüm", selection: $mode) {
                        Text("Hareketler").tag(0)
                        Text("Ekipmanlar").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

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
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    }
                }

                if mode == 0 {
                    Section {
                        ForEach(filteredExercises) { ex in
                            let available = EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile)
                            NavigationLink {
                                ExerciseDetailView(exercise: ex)
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(available ? DemirTheme.accent : DemirTheme.warning)
                                        .frame(width: 7, height: 7)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ex.name)
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(DemirTheme.neutralText)
                                        Text(store.catalog.equipmentById[ex.equipmentId]?.name ?? ex.equipmentId)
                                            .font(.caption)
                                            .foregroundStyle(DemirTheme.secondaryText)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                } else {
                    Section {
                        ForEach(filteredEquipment) { eq in
                            let avail = store.gymProfile.availableEquipmentIds.contains(eq.id)
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(avail ? DemirTheme.accent : DemirTheme.secondaryText.opacity(0.4))
                                    .frame(width: 7, height: 7)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(eq.name)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(DemirTheme.neutralText)
                                    Text(eq.setupSummary)
                                        .font(.caption)
                                        .foregroundStyle(DemirTheme.secondaryText)
                                        .lineLimit(2)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Hareketler")
            .searchable(text: $searchText, prompt: "Hareket veya alet ara")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onlyAvailable.toggle()
                    } label: {
                        Image(systemName: onlyAvailable ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                            .foregroundStyle(onlyAvailable ? DemirTheme.accent : DemirTheme.neutralText)
                    }
                }
            }
        }
    }
}
