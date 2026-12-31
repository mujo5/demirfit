import DemirFitCore
import SwiftUI

struct GymProfileView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var ble = BLEHeartRateManager.shared
    @State private var genDays = 4
    @State private var genGoal: TrainingGoal = .hypertrophy
    @State private var showWizard = false
    @State private var posterGym: GymFacility?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                DemirPrimaryButton(
                    title: "Yeni Salon Kurulum Sihirbazı",
                    systemImage: "plus.circle.fill"
                ) {
                    showWizard = true
                }

                // Device Mode Selector
                DemirCard {
                    Text("Cihaz Tercihi")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DemirTheme.secondaryText)
                    Picker("Cihaz", selection: Binding(
                        get: { store.wearableMode },
                        set: { store.setWearableMode($0) }
                    )) {
                        ForEach(WearableMode.allCases) { mode in
                            Text(mode.labelTR).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(store.wearableMode.subtitleTR)
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                }

                // BLE 0x180D Universal Heart Rate Sensor Card
                DemirCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Bluetooth Nabız Sensörü (BLE 0x180D)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(DemirTheme.secondaryText)
                            Text(ble.statusTR)
                                .font(.caption2)
                                .foregroundStyle(ble.connectedDeviceName != nil ? DemirTheme.accent : DemirTheme.secondaryText)
                        }
                        Spacer()
                        if let bpm = ble.liveHeartRateBpm {
                            Text("\(bpm) BPM")
                                .font(DemirTheme.metricFont(18, weight: .bold))
                                .foregroundStyle(DemirTheme.danger)
                        }
                    }

                    if let connected = ble.connectedDeviceName {
                        HStack {
                            Label(connected, systemImage: "heart.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(DemirTheme.accent)
                            Spacer()
                            Button("Kes") {
                                ble.disconnect()
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(DemirTheme.surfaceElevated)
                            .foregroundStyle(DemirTheme.danger)
                            .clipShape(Capsule())
                        }
                    } else {
                        Button {
                            if ble.isScanning { ble.stopScanning() } else { ble.startScanning() }
                        } label: {
                            Label(
                                ble.isScanning ? "Taramayı Durdur" : "Garmin / Polar / Göğüs Bandı Tara",
                                systemImage: ble.isScanning ? "antenna.radiowaves.left.and.right.slash" : "dot.radiowaves.left.and.right"
                            )
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(DemirTheme.surfaceElevated)
                            .foregroundStyle(DemirTheme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        ForEach(ble.discoveredDevices) { dev in
                            Button {
                                ble.connect(deviceId: dev.id)
                            } label: {
                                HStack {
                                    Text(dev.name).font(.caption.weight(.semibold)).foregroundStyle(DemirTheme.neutralText)
                                    Spacer()
                                    Text("\(dev.rssi) dBm").font(.caption2.monospacedDigit()).foregroundStyle(DemirTheme.secondaryText)
                                    Text("Bağlan").font(.caption2.weight(.bold)).foregroundStyle(DemirTheme.accent)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }

                // Joint Guard Card
                DemirCard {
                    Text("Eklem / Sakatlık Koruma Filtresi")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DemirTheme.secondaryText)
                    Text("Seçili bölgelere yüksek yük bindiren hareketlerde program üretici güvenli alternatifi öne alır ve sette uyarı verir.")
                        .font(.caption2)
                        .foregroundStyle(DemirTheme.secondaryText)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(JointGuard.allCases) { guardItem in
                            let on = store.jointGuards.contains(guardItem)
                            Button {
                                DemirTheme.hapticLight()
                                store.toggleJointGuard(guardItem)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: on ? "shield.lefthalf.filled" : "shield")
                                        .font(.caption)
                                    Text(guardItem.labelTR)
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(on ? DemirTheme.accent : DemirTheme.surfaceElevated)
                                .foregroundStyle(on ? .black : DemirTheme.neutralText)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }

                // Saved Gyms
                DemirCard {
                    Text("Kayıtlı Salonlar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DemirTheme.secondaryText)
                    ForEach(store.savedGyms) { gym in
                        let isActive = gym.id == store.activeGymId
                        HStack(spacing: 10) {
                            Button {
                                DemirTheme.hapticLight()
                                store.selectGym(gym.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(gym.name)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(DemirTheme.neutralText)
                                    Text("\(gym.availableEquipmentIds.count) alet  ·  \(gym.hours)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(DemirTheme.secondaryText)
                                }
                            }
                            Spacer()
                            if let shareURL = URL(string: GymSetupEngine.encodeGymShareURL(gym)) {
                                ShareLink(item: shareURL) {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.caption)
                                        .padding(8)
                                        .background(DemirTheme.surfaceElevated)
                                        .foregroundStyle(DemirTheme.neutralText)
                                        .clipShape(Circle())
                                }
                            }
                            Button {
                                DemirTheme.hapticLight()
                                posterGym = gym
                            } label: {
                                Image(systemName: "qrcode")
                                    .font(.caption)
                                    .padding(8)
                                    .background(DemirTheme.surfaceElevated)
                                    .foregroundStyle(DemirTheme.accent)
                                    .clipShape(Circle())
                            }
                            if gym.isCustom && store.savedGyms.count > 1 {
                                Button(role: .destructive) {
                                    store.deleteCustomGym(id: gym.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .padding(8)
                                        .background(DemirTheme.surfaceElevated)
                                        .foregroundStyle(DemirTheme.danger)
                                        .clipShape(Circle())
                                }
                            }
                            if isActive {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(DemirTheme.accent)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                if !store.activeGym.unverifiedEquipmentIds.isEmpty {
                    DemirCard {
                        Text("Salonda Hızlı Teyit")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DemirTheme.secondaryText)
                        ForEach(store.activeGym.unverifiedEquipmentIds, id: \.self) { eqId in
                            if let eq = store.catalog.equipmentById[eqId] {
                                HStack {
                                    Text(eq.name)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(DemirTheme.neutralText)
                                    Spacer()
                                    Button("Var") { store.verifyEquipment(eqId, exists: true) }
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(DemirTheme.accent).foregroundStyle(.black).clipShape(Capsule())
                                    Button("Yok") { store.verifyEquipment(eqId, exists: false) }
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(DemirTheme.surfaceElevated).foregroundStyle(DemirTheme.danger).clipShape(Capsule())
                                }
                            }
                        }
                    }
                }

                // Program Generator
                DemirCard {
                    Text("Bu Salona Özel Program Üret")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DemirTheme.secondaryText)
                    HStack {
                        Text("Haftalık Gün")
                            .font(.subheadline)
                            .foregroundStyle(DemirTheme.neutralText)
                        Spacer()
                        Stepper("\(genDays) Gün", value: $genDays, in: 2...6)
                            .fixedSize()
                    }
                    Picker("Hedef", selection: $genGoal) {
                        ForEach(TrainingGoal.allCases, id: \.self) { g in
                            Text(g.labelTR).tag(g)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(DemirTheme.accent)
                    Button {
                        DemirTheme.hapticSuccess()
                        store.generateAndActivateProgram(daysPerWeek: genDays, goal: genGoal)
                    } label: {
                        Label("Program Üret ve Aktif Yap", systemImage: "wand.and.stars")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(DemirTheme.surfaceElevated)
                            .foregroundStyle(DemirTheme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }

                // Equipment Checklist
                DemirCard {
                    HStack {
                        Text("Aktif Salon Ekipmanları")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DemirTheme.secondaryText)
                        Spacer()
                        Text("\(store.activeGym.availableEquipmentIds.count) / \(store.catalog.equipment.count)")
                            .font(DemirTheme.metricFont(13, weight: .bold))
                            .foregroundStyle(DemirTheme.accent)
                    }
                    ForEach(store.catalog.equipment) { eq in
                        Toggle(isOn: Binding(
                            get: { store.activeGym.availableEquipmentIds.contains(eq.id) },
                            set: { store.verifyEquipment(eq.id, exists: $0) }
                        )) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(eq.name).font(.subheadline).foregroundStyle(DemirTheme.neutralText)
                                Text(eq.category.displayNameTR).font(.caption2).foregroundStyle(DemirTheme.secondaryText)
                            }
                        }
                        .tint(DemirTheme.accent)
                    }
                }
            }
            .padding(16)
        }
        .background(DemirTheme.bgCanvas.ignoresSafeArea())
        .navigationTitle("Salon & Cihaz")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showWizard) {
            GymSetupWizardView()
        }
        .sheet(item: $posterGym) { gym in
            GymQRPosterSheet(gym: gym)
                .environmentObject(store)
        }
    }
}
