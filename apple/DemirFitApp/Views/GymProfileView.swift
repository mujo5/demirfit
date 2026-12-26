import DemirFitCore
import SwiftUI

struct GymProfileView: View {
    @EnvironmentObject private var store: AppStore
    @State private var genDays = 4
    @State private var genGoal: TrainingGoal = .hypertrophy

    var body: some View {
        List {
            Section("Kayıtlı Salonlar") {
                ForEach(store.savedGyms) { gym in
                    Button {
                        store.selectGym(gym.id)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(gym.name)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                Text("\(gym.availableEquipmentIds.count) alet · \(gym.hours)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if gym.id == store.activeGymId {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                }
            }

            if !store.activeGym.unverifiedEquipmentIds.isEmpty {
                Section("Salonda 30 sn'de Teyit Et") {
                    ForEach(store.activeGym.unverifiedEquipmentIds, id: \.self) { eqId in
                        if let eq = store.catalog.equipmentById[eqId] {
                            HStack {
                                Text(eq.name)
                                    .font(.caption.bold())
                                Spacer()
                                Button("Var") { store.verifyEquipment(eqId, exists: true) }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.green)
                                    .font(.caption2)
                                Button("Yok") { store.verifyEquipment(eqId, exists: false) }
                                    .buttonStyle(.bordered)
                                    .tint(.red)
                                    .font(.caption2)
                            }
                        }
                    }
                }
            }

            Section("Bu Salona Özel Program Üret") {
                Picker("Gün / Hafta", selection: $genDays) {
                    ForEach(2...6, id: \.self) { d in
                        Text("\(d) Gün").tag(d)
                    }
                }
                Picker("Hedef", selection: $genGoal) {
                    ForEach(TrainingGoal.allCases, id: \.self) { g in
                        Text(g.labelTR).tag(g)
                    }
                }
                Button {
                    store.generateAndActivateProgram(daysPerWeek: genDays, goal: genGoal)
                } label: {
                    Label("Program Üret ve Aktif Yap", systemImage: "wand.and.stars")
                        .fontWeight(.bold)
                }
            }

            Section("Tüm Aletler (\(store.activeGym.availableEquipmentIds.count) / \(store.catalog.equipment.count))") {
                ForEach(store.catalog.equipment) { eq in
                    Toggle(isOn: Binding(
                        get: { store.activeGym.availableEquipmentIds.contains(eq.id) },
                        set: { store.verifyEquipment(eq.id, exists: $0) }
                    )) {
                        VStack(alignment: .leading) {
                            Text(eq.name).font(.subheadline)
                            Text(eq.category.displayNameTR).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
                }
            }
        }
        .navigationTitle("Salon & Plan")
    }
}
