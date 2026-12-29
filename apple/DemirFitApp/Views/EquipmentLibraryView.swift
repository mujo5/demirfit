import DemirFitCore
import SwiftUI

struct EquipmentLibraryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var mode = 0 // 0 = Hareketler, 1 = Ekipmanlar
    @State private var searchText = ""
    @State private var onlyAvailable = false
    @State private var muscleFilter = "all"

    private let emerald = Color(red: 0.20, green: 0.83, blue: 0.60)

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
            List {
                Picker("Görünüm", selection: $mode) {
                    Text("Hareketler (\(store.catalog.exercises.count))").tag(0)
                    Text("Ekipmanlar (\(store.catalog.equipment.count))").tag(1)
                }
                .pickerStyle(.segmented)

                Toggle("Sadece Salonumdaki Aletler", isOn: $onlyAvailable)
                    .tint(emerald)

                if mode == 0 {
                    Picker("Kas Grubu", selection: $muscleFilter) {
                        Text("Tüm Kaslar").tag("all")
                        ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { m in
                            Text(MuscleCatalog.labelsTR[m] ?? m).tag(m)
                        }
                    }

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
                                if let personal = store.exerciseNotes[ex.id], !personal.isEmpty {
                                    Text("★ Kayıtlı ayar: \(personal)")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.cyan)
                                } else {
                                    Text("⚙ \(ex.machineSetup.seatHeight)")
                                        .font(.caption2)
                                        .foregroundStyle(emerald)
                                        .lineLimit(2)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                } else {
                    ForEach(filteredEquipment) { eq in
                        let avail = store.gymProfile.availableEquipmentIds.contains(eq.id)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(eq.name)
                                    .font(.subheadline.bold())
                                Spacer()
                                Text(avail ? "Var" : "Yok")
                                    .font(.caption2.bold())
                                    .foregroundStyle(avail ? emerald : .secondary)
                            }
                            Text(eq.description)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text("⚙ \(eq.setupSummary)")
                                .font(.caption2)
                                .foregroundStyle(emerald)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
            .navigationTitle("Aletler & Hareketler")
            .searchable(text: $searchText, prompt: "Hareket veya alet ara...")
        }
    }
}
