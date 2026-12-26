import DemirFitCore
import SwiftUI

struct GymProfileView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            Section("Hazır Profiller") {
                Button("Tam Donanımlı Spor Salonu") { store.applyProfilePreset(.commercial) }
                Button("Orta Boy / Site Salonu") { store.applyProfilePreset(.medium) }
                Button("Ev & Minimal Ekipman") { store.applyProfilePreset(.home) }
            }

            Section("Tek Tek Alet Seçimi (\(store.gymProfile.availableEquipmentIds.count) / \(store.catalog.equipment.count))") {
                ForEach(store.catalog.equipment) { eq in
                    Toggle(isOn: Binding(
                        get: { store.gymProfile.availableEquipmentIds.contains(eq.id) },
                        set: { _ in store.toggleEquipment(eq.id) }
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
        .navigationTitle("Ekipman Profili")
    }
}
