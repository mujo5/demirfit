import DemirFitCore
import SwiftUI

struct GymSetupWizardView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore

    @State private var step = 0 // 0..3
    @State private var gymName = ""
    @State private var gymCity = ""
    @State private var gymHours = "08:00 – 22:00"
    @State private var selectedTemplate: GymTemplatePreset = .municipalMid
    @State private var selectedEquipment = Set(GymSetupEngine.equipmentIds(for: .municipalMid))
    @State private var closedDays = Set<String>()
    @State private var recoveryAmenities = Set<String>()
    @State private var scanText = ""
    @State private var showTextScanner = false
    @State private var scanNote: String?

    @State private var wearable: WearableMode = .phoneOnly
    @State private var trainingGoal: TrainingGoal = .hypertrophy
    @State private var daysPerWeek = 4
    @State private var ageText = "29"
    @State private var heightText = "178"
    @State private var weightText = "80"

    private let weekdays = ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"]
    private let shortDays = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]
    private let allAmenities = ["Havuz", "Sauna / Hamam", "Reformer Pilates"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                progressHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                ScrollView {
                    VStack(spacing: 14) {
                        switch step {
                        case 0: step1GymBasics
                        case 1: step2Equipment
                        case 2: step3DeviceAndGoal
                        default: step4Summary
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }

                bottomNavigationBar
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Salon Kurulum Sihirbazı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear {
                wearable = store.wearableMode
                ageText = "\(store.userBiometrics.age)"
                heightText = "\(Int(store.userBiometrics.heightCm))"
                weightText = String(format: "%.0f", store.userBiometrics.weightKg)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var progressHeader: some View {
        VStack(spacing: 8) {
            HStack {
                Text("ADIM \(step + 1) / 4")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(DemirTheme.accent)
                Spacer()
                Text(stepTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DemirTheme.secondaryText)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(DemirTheme.accent)
                        .frame(width: geo.size.width * CGFloat(step + 1) / 4.0)
                        .animation(DemirTheme.crispSpring, value: step)
                }
            }
            .frame(height: 5)
        }
    }

    private var stepTitle: String {
        switch step {
        case 0: return "Salon Bilgileri & Şablon"
        case 1: return "Salondaki Aletler"
        case 2: return "Cihaz & Hedef"
        default: return "Özet & Başlat"
        }
    }

    @ViewBuilder
    private var step1GymBasics: some View {
        DemirCard {
            Text("Salon Adı & Çalışma Saatleri")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            TextField("Örn. Merkez Fitness, Site Salonu, Ev", text: $gymName)
                .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            HStack(spacing: 10) {
                TextField("Şehir (opsiyonel)", text: $gymCity)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Saatler", text: $gymHours)
                    .padding(11).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Text("Kapalı Olduğu Günler (Varsa)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            HStack(spacing: 6) {
                ForEach(0..<weekdays.count, id: \.self) { i in
                    let day = weekdays[i]
                    let active = closedDays.contains(day)
                    Button {
                        DemirTheme.hapticLight()
                        if active { closedDays.remove(day) } else { closedDays.insert(day) }
                    } label: {
                        Text(shortDays[i])
                            .font(.caption2.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(active ? DemirTheme.warning : DemirTheme.surfaceElevated)
                            .foregroundStyle(active ? .black : DemirTheme.neutralText)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
        }

        DemirCard {
            Text("Hızlı Salon Şablonu")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            ForEach(GymTemplatePreset.allCases) { preset in
                let isSelected = selectedTemplate == preset
                let count = GymSetupEngine.equipmentIds(for: preset, catalog: store.catalog).count
                Button {
                    DemirTheme.hapticLight()
                    selectedTemplate = preset
                    selectedEquipment = Set(GymSetupEngine.equipmentIds(for: preset, catalog: store.catalog))
                    gymHours = preset.defaultHoursTR
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.titleTR)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(DemirTheme.neutralText)
                            Text(preset.subtitleTR)
                                .font(.caption)
                                .foregroundStyle(DemirTheme.secondaryText)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Text("\(count)")
                            .font(DemirTheme.metricFont(13, weight: .bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(isSelected ? DemirTheme.accent : DemirTheme.surfaceElevated)
                            .foregroundStyle(isSelected ? .black : DemirTheme.neutralText)
                            .clipShape(Capsule())
                    }
                    .padding(12)
                    .background(isSelected ? DemirTheme.accentSoft : Color.black.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(isSelected ? DemirTheme.accent : DemirTheme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }

        DemirCard {
            Button {
                withAnimation(DemirTheme.crispSpring) { showTextScanner.toggle() }
            } label: {
                HStack {
                    Label("Metinden / Siteden Otomatik Tara", systemImage: "doc.text.magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DemirTheme.accent)
                    Spacer()
                    Image(systemName: showTextScanner ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                }
            }

            if showTextScanner {
                TextField("Salon açıklamasını buraya yapıştır (alet listesi, saat, havuz/sauna...)", text: $scanText, axis: .vertical)
                    .lineLimit(3...6)
                    .padding(10)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button("Aletleri Otomatik Çıkar") {
                    let res = GymSetupEngine.extractFromText(scanText, catalog: store.catalog)
                    if !res.equipmentIds.isEmpty {
                        selectedEquipment = Set(res.equipmentIds)
                    }
                    for d in res.closedDays { closedDays.insert(d) }
                    for a in res.recoveryAmenities { recoveryAmenities.insert(a) }
                    scanNote = "\(res.equipmentIds.count) alet, \(res.closedDays.count) kapalı gün, \(res.recoveryAmenities.count) ek imkan bulundu."
                    DemirTheme.hapticSuccess()
                }
                .font(.caption.weight(.bold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(DemirTheme.accent)
                .foregroundStyle(.black)
                .clipShape(Capsule())
                if let note = scanNote {
                    Text(note).font(.caption).foregroundStyle(DemirTheme.accent)
                }
            }
        }
    }

    @ViewBuilder
    private var step2Equipment: some View {
        DemirCard(padding: 14) {
            HStack {
                Text("Seçili Ekipman")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                Text("\(selectedEquipment.count) / \(store.catalog.equipment.count)")
                    .font(DemirTheme.metricFont(16, weight: .bold))
                    .foregroundStyle(DemirTheme.accent)
            }
            Text("Ek İmkanlar")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(allAmenities, id: \.self) { am in
                        DemirChip(label: am, isSelected: recoveryAmenities.contains(am)) {
                            if recoveryAmenities.contains(am) {
                                recoveryAmenities.remove(am)
                            } else {
                                recoveryAmenities.insert(am)
                            }
                        }
                    }
                }
            }
        }

        let categories = EquipmentCategory.allCases
        ForEach(categories, id: \.self) { cat in
            let items = store.catalog.equipment.filter { $0.category == cat }
            if !items.isEmpty {
                let allSelected = items.allSatisfy { selectedEquipment.contains($0.id) }
                DemirCard(padding: 14) {
                    HStack {
                        Text(cat.displayNameTR)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(DemirTheme.neutralText)
                        Spacer()
                        Button(allSelected ? "Tümünü Kaldır" : "Tümünü Seç") {
                            DemirTheme.hapticLight()
                            if allSelected {
                                items.forEach { selectedEquipment.remove($0.id) }
                            } else {
                                items.forEach { selectedEquipment.insert($0.id) }
                            }
                        }
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(DemirTheme.accent)
                    }
                    ForEach(items) { eq in
                        Toggle(isOn: Binding(
                            get: { selectedEquipment.contains(eq.id) },
                            set: { on in
                                if on { selectedEquipment.insert(eq.id) } else { selectedEquipment.remove(eq.id) }
                            }
                        )) {
                            Text(eq.name)
                                .font(.subheadline)
                                .foregroundStyle(DemirTheme.neutralText)
                        }
                        .tint(DemirTheme.accent)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var step3DeviceAndGoal: some View {
        DemirCard {
            Text("Hangi Cihazla Kullanıyorsun?")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            ForEach(WearableMode.allCases) { mode in
                let active = wearable == mode
                Button {
                    DemirTheme.hapticLight()
                    wearable = mode
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: mode.systemImage)
                            .font(.title3)
                            .frame(width: 32)
                            .foregroundStyle(active ? DemirTheme.accent : DemirTheme.secondaryText)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mode.labelTR)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(DemirTheme.neutralText)
                            Text(mode.subtitleTR)
                                .font(.caption)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                        Spacer()
                        Image(systemName: active ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(active ? DemirTheme.accent : DemirTheme.secondaryText.opacity(0.4))
                    }
                    .padding(12)
                    .background(active ? DemirTheme.accentSoft : Color.black.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(active ? DemirTheme.accent : DemirTheme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }

        DemirCard {
            Text("Hedef & Haftalık Sıklık")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            Picker("Hedef", selection: $trainingGoal) {
                ForEach(TrainingGoal.allCases, id: \.self) { g in
                    Text(g.labelTR).tag(g)
                }
            }
            .pickerStyle(.menu)
            .tint(DemirTheme.accent)

            HStack {
                Text("Haftada Kaç Gün?")
                    .font(.subheadline)
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                Stepper("\(daysPerWeek) Gün", value: $daysPerWeek, in: 2...6)
                    .fixedSize()
            }
        }

        DemirCard {
            Text("Kişisel Ölçümler (Makro Hedefi İçin)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DemirTheme.secondaryText)
            HStack(spacing: 8) {
                TextField("Yaş", text: $ageText).keyboardType(.numberPad)
                    .padding(10).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Boy (cm)", text: $heightText).keyboardType(.decimalPad)
                    .padding(10).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Kilo (kg)", text: $weightText).keyboardType(.decimalPad)
                    .padding(10).background(DemirTheme.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    @ViewBuilder
    private var step4Summary: some View {
        let finalName = gymName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? selectedTemplate.titleTR : gymName.trimmingCharacters(in: .whitespacesAndNewlines)
        let bio = buildBiometrics()
        let previewTargets = TDEEEngine.calculate(bio).targets

        DemirCard(padding: 20) {
            Text("KURULUM HAZIR")
                .font(.caption.weight(.bold))
                .foregroundStyle(DemirTheme.accent)
            Text(finalName)
                .font(.title2.weight(.bold))
                .foregroundStyle(DemirTheme.neutralText)
            summaryRow("Ekipman", "\(selectedEquipment.count) / \(store.catalog.equipment.count) alet")
            summaryRow("Saatler", gymHours.isEmpty ? "Belirtilmedi" : gymHours)
            if !closedDays.isEmpty {
                summaryRow("Kapalı Gün", closedDays.sorted().joined(separator: ", "))
            }
            summaryRow("Cihaz Modu", wearable.labelTR)
            summaryRow("Program", "\(daysPerWeek) gün · \(trainingGoal.labelTR)")
            summaryRow("Günlük Hedef", "\(previewTargets.calories) kcal · \(previewTargets.proteinG)g P")
        }

        Text("Kurulumdan sonra istediğin zaman yeni salon ekleyebilir, aletleri güncelleyebilir veya salonunu bağlantı olarak paylaşabilirsin.")
            .font(.caption)
            .foregroundStyle(DemirTheme.secondaryText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
    }

    private func summaryRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.subheadline).foregroundStyle(DemirTheme.secondaryText)
            Spacer()
            Text(v).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(DemirTheme.neutralText)
        }
    }

    private var bottomNavigationBar: some View {
        HStack(spacing: 10) {
            if step > 0 {
                Button("Geri") {
                    DemirTheme.hapticLight()
                    withAnimation(DemirTheme.crispSpring) { step -= 1 }
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: 100, minHeight: 50)
                .background(DemirTheme.surface)
                .foregroundStyle(DemirTheme.neutralText)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            DemirPrimaryButton(
                title: step < 3 ? "Devam Et" : "Kurulumu Tamamla",
                systemImage: step < 3 ? "arrow.right" : "checkmark.circle.fill",
                minHeight: 50
            ) {
                if step < 3 {
                    withAnimation(DemirTheme.crispSpring) { step += 1 }
                } else {
                    finishWizard()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.92))
    }

    private func buildBiometrics() -> UserBiometrics {
        let nutritionGoal: NutritionGoal = trainingGoal == .strength ? .maintain : (trainingGoal == .hypertrophy ? .bulk : .cut)
        return UserBiometrics(
            sex: store.userBiometrics.sex,
            age: Int(ageText) ?? store.userBiometrics.age,
            heightCm: Double(heightText.replacingOccurrences(of: ",", with: ".")) ?? store.userBiometrics.heightCm,
            weightKg: Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? store.userBiometrics.weightKg,
            activity: .moderate,
            goal: nutritionGoal
        )
    }

    private func finishWizard() {
        let finalName = gymName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? selectedTemplate.titleTR
            : gymName.trimmingCharacters(in: .whitespacesAndNewlines)
        let eqIds = selectedEquipment.isEmpty ? ["exercise_mat"] : Array(selectedEquipment).sorted()
        let newGym = GymFacility(
            id: "custom-gym-\(UUID().uuidString.prefix(8))",
            name: finalName,
            city: gymCity.trimmingCharacters(in: .whitespacesAndNewlines),
            address: "",
            phone: "",
            sourceUrl: "",
            hours: gymHours.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "08:00 – 22:00" : gymHours,
            closedDays: Array(closedDays).sorted(),
            equipmentBrand: selectedTemplate.titleTR,
            analysisSummary: "Sihirbaz ile oluşturuldu (\(eqIds.count) alet).",
            recoveryAmenities: Array(recoveryAmenities).sorted(),
            verifiedEquipmentIds: eqIds,
            unverifiedEquipmentIds: [],
            availableEquipmentIds: eqIds,
            isCustom: true
        )
        store.completeGymSetupWizard(
            gym: newGym,
            wearable: wearable,
            goal: trainingGoal,
            daysPerWeek: daysPerWeek,
            biometrics: buildBiometrics()
        )
        DemirTheme.hapticSuccess()
        dismiss()
    }
}
