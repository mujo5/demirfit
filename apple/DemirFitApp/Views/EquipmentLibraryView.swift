import DemirFitCore
import SwiftUI

struct EquipmentLibraryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var searchText = ""
    @State private var onlyAvailable = false

    private var filteredExercises: [Exercise] {
        store.catalog.exercises.filter { ex in
            if onlyAvailable && !EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile) {
                return false
            }
            if searchText.isEmpty { return true }
            let eqName = store.catalog.equipmentById[ex.equipmentId]?.name ?? ""
            return ex.name.localizedCaseInsensitiveContains(searchText)
                || eqName.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Toggle("Sadece Salonumdaki Aletler", isOn: $onlyAvailable)
                    .tint(Color(red: 0.20, green: 0.83, blue: 0.60))

                ForEach(filteredExercises) { ex in
                    let available = EquipmentMatcherEngine.isAvailable(ex, profile: store.gymProfile)
                    NavigationLink {
                        ExerciseDetailView(exercise: ex)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(ex.name)
                                    .font(.subheadline.bold())
                                Spacer()
                                Circle()
                                    .fill(available ? Color.green : Color.orange)
                                    .frame(width: 8, height: 8)
                            }
                            Text(store.catalog.equipmentById[ex.equipmentId]?.name ?? ex.equipmentId)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("⚙ \(ex.machineSetup.seatHeight)")
                                .font(.caption2)
                                .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                                .lineLimit(2)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Alet & Hareket Rehberi")
            .searchable(text: $searchText, prompt: "Hareket veya alet ara...")
        }
    }
}
