import DemirFitCore
import SwiftUI

struct GymQRPosterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore

    let gym: GymFacility
    @State private var mode: Int = 0 // 0 = Salon Girişi, 1 = Makine Etiketi
    @State private var selectedEquipmentId: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("QR Türü", selection: $mode) {
                        Text("Salon Giriş QR").tag(0)
                        Text("Makine Etiketi").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if mode == 0 {
                        let shareUrl = GymSetupEngine.encodeGymShareURL(gym)
                        qrPosterCard(
                            badge: "SALON GİRİŞ QR",
                            title: gym.name,
                            subtitle: "\(gym.availableEquipmentIds.count) alet  ·  \(gym.hours)\nDemirFit ile okut → giriş yap, aletler & gelişim hazır",
                            payload: shareUrl
                        )
                    } else {
                        let eqList = gym.availableEquipmentIds.compactMap { store.catalog.equipmentById[$0] }
                        if !eqList.isEmpty {
                            let activeId = selectedEquipmentId.isEmpty ? eqList[0].id : selectedEquipmentId
                            let eq = store.catalog.equipmentById[activeId] ?? eqList[0]
                            Picker("Alet Seç", selection: $selectedEquipmentId) {
                                ForEach(eqList) { item in
                                    Text(item.name).tag(item.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(DemirTheme.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(DemirTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            let machineUrl = GymSetupEngine.encodeMachineShareURL(equipmentId: eq.id, gymId: gym.id)
                            qrPosterCard(
                                badge: "MAKİNE QR ETİKETİ",
                                title: eq.name,
                                subtitle: "\(gym.name)\nOkut → 3D form, son ağırlık ve tek tık sete ekle",
                                payload: machineUrl
                            )
                        }
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("QR Kartı Oluştur")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundStyle(DemirTheme.accent)
                }
            }
            .onAppear {
                if selectedEquipmentId.isEmpty, let first = gym.availableEquipmentIds.first {
                    selectedEquipmentId = first
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func qrPosterCard(badge: String, title: String, subtitle: String, payload: String) -> some View {
        let qrImage = QRCodeGenerator.generate(from: payload, scale: 10, quietZone: 28)

        VStack(spacing: 14) {
            Text(badge)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.black)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(DemirTheme.accent)
                .clipShape(Capsule())

            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)

            if let uiImg = qrImage {
                Image(uiImage: uiImg)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 240, height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Color.black.opacity(0.68))
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

        if let uiImg = qrImage {
            ShareLink(
                item: Image(uiImage: uiImg),
                preview: SharePreview("\(title) QR", image: Image(uiImage: uiImg))
            ) {
                Label("QR Görselini Paylaş / Yazdır", systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 48)
                    .background(DemirTheme.accent)
                    .foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        if let url = URL(string: payload) {
            ShareLink(item: url) {
                Label("Bağlantıyı Paylaş", systemImage: "link")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 46)
                    .background(DemirTheme.surface)
                    .foregroundStyle(DemirTheme.neutralText)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
            }
        }
    }
}
