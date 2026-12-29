import DemirFitCore
import SwiftUI

struct BodyNutritionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var tab = 0 // 0 = Beslenme, 1 = Vücut, 2 = Sağlık
    @State private var weightText = ""
    @State private var waistText = ""
    @State private var bpSysText = ""
    @State private var bpDiaText = ""
    @State private var mealName = ""
    @State private var mealCal = ""
    @State private var mealPro = ""

    @State private var bioAge = "29"
    @State private var bioHeight = "178"
    @State private var bioWeight = "80"
    @State private var bioGoal: NutritionGoal = .cut

    @State private var breathActive = false
    @State private var breathSec = 0
    private let breathTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Bölüm", selection: $tab) {
                        Text("Beslenme").tag(0)
                        Text("Vücut").tag(1)
                        Text("Sağlık").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }

                if tab == 0 {
                    nutritionSections
                } else if tab == 1 {
                    bodySections
                } else {
                    healthSections
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Vücut")
            .onReceive(breathTimer) { _ in
                guard breathActive else { return }
                let prevLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                breathSec += 1
                let curLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                if breathSec >= 120 {
                    breathActive = false; breathSec = 0
                    DemirTheme.hapticSuccess()
                    VoiceCoachManager.shared.speak("Soğuma nefesi tamamlandı.", enabled: store.voiceCoachEnabled)
                } else if curLabel != prevLabel {
                    DemirTheme.hapticLight()
                }
            }
        }
    }

    @ViewBuilder
    private var nutritionSections: some View {
        let todayKey = AppStore.todayKey()
        let water = store.waterByDate[todayKey, default: 0]
        let todayMeals = store.nutritionEntries.filter { $0.dateKey == todayKey }
        let cal = todayMeals.reduce(0) { $0 + $1.calories }
        let pro = todayMeals.reduce(0) { $0 + $1.proteinG }

        Section("Bugün") {
            HStack {
                Spacer()
                DemirCircularRing(progress: Double(cal) / Double(max(1, store.nutritionTargets.calories)), valueText: "\(cal)", subtitle: "kcal", tint: DemirTheme.accent, size: 76)
                Spacer()
                DemirCircularRing(progress: Double(pro) / Double(max(1, store.nutritionTargets.proteinG)), valueText: "\(pro)g", subtitle: "protein", tint: DemirTheme.warning, size: 76)
                Spacer()
                DemirCircularRing(progress: Double(water) / Double(max(1, store.nutritionTargets.waterMl)), valueText: String(format: "%.1fL", Double(water) / 1000.0), subtitle: "su", tint: DemirTheme.neutralText, size: 76)
                Spacer()
            }
            .padding(.vertical, 6)
            HStack {
                Button("+250 ml Su") { DemirTheme.hapticLight(); store.addWater(ml: 250) }
                    .buttonStyle(.bordered)
                Spacer()
                Button("+500 ml Su") { DemirTheme.hapticLight(); store.addWater(ml: 500) }
                    .buttonStyle(.borderedProminent)
                    .tint(DemirTheme.accent)
                    .foregroundStyle(.black)
            }
        }

        Section("Hızlı Öğün") {
            Button("Tavuk Göğsü + Pirinç (54g P)") { store.addMeal(name: "Tavuk + Pirinç", calories: 580, protein: 54, carbs: 64, fat: 9) }
            Button("Whey Shake (24g P)") { store.addMeal(name: "Whey Shake", calories: 120, protein: 24, carbs: 3, fat: 2) }
            Button("3 Yumurta + Tam Buğday (21g P)") { store.addMeal(name: "3 Yumurta", calories: 310, protein: 21, carbs: 18, fat: 16) }
        }

        Section("Özel Öğün") {
            TextField("Öğün adı", text: $mealName)
            HStack {
                TextField("Kalori", text: $mealCal).keyboardType(.numberPad)
                TextField("Protein (g)", text: $mealPro).keyboardType(.numberPad)
            }
            Button("Ekle") {
                if !mealName.isEmpty {
                    store.addMeal(name: mealName, calories: Int(mealCal) ?? 0, protein: Int(mealPro) ?? 0, carbs: 0, fat: 0)
                    mealName = ""; mealCal = ""; mealPro = ""
                    DemirTheme.hapticLight()
                }
            }
            .fontWeight(.semibold)
            .foregroundStyle(DemirTheme.accent)
        }
    }

    @ViewBuilder
    private var bodySections: some View {
        let rolling = TrainingAnalyticsEngine.rollingWeightAverage(measurements: store.measurements, window: 7)
        Section("Ölçüm Kaydet") {
            if let last = rolling.last {
                LabeledContent("Son / 7g Ort.", value: String(format: "%.1f / %.1f kg", last.weightKg, last.rollingAvgKg))
            }
            TextField("Kilo (kg)", text: $weightText).keyboardType(.decimalPad)
            TextField("Bel (cm) opsiyonel", text: $waistText).keyboardType(.decimalPad)
            Button("Kaydet") {
                if let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) {
                    let waist = Double(waistText.replacingOccurrences(of: ",", with: "."))
                    store.addMeasurement(BodyMeasurement(weightKg: w, waistCm: waist))
                    weightText = ""; waistText = ""
                    DemirTheme.hapticSuccess()
                }
            }
            .fontWeight(.semibold)
            .foregroundStyle(DemirTheme.accent)
        }

        Section("TDEE & Makro Hedefi") {
            TextField("Yaş", text: $bioAge).keyboardType(.numberPad)
            TextField("Boy (cm)", text: $bioHeight).keyboardType(.decimalPad)
            TextField("Kilo (kg)", text: $bioWeight).keyboardType(.decimalPad)
            Picker("Hedef", selection: $bioGoal) {
                Text("Yağ Yakımı").tag(NutritionGoal.cut)
                Text("Koruma").tag(NutritionGoal.maintain)
                Text("Kas Kazanımı").tag(NutritionGoal.bulk)
            }
            .pickerStyle(.segmented)
            Button("Hedeflere Uygula") {
                let bio = UserBiometrics(
                    sex: store.userBiometrics.sex,
                    age: Int(bioAge) ?? 29,
                    heightCm: Double(bioHeight) ?? 178,
                    weightKg: Double(bioWeight.replacingOccurrences(of: ",", with: ".")) ?? 80,
                    activity: .moderate,
                    goal: bioGoal
                )
                store.applyBiometricsTargets(bio)
                DemirTheme.hapticSuccess()
            }
            .fontWeight(.semibold)
            .foregroundStyle(DemirTheme.accent)
        }
    }

    @ViewBuilder
    private var healthSections: some View {
        Section("Tansiyon (Manşonlu Alet)") {
            Text("Watch SE doğrudan tansiyon ölçmez. Üst kol manşonlu alet ölçümlerini kaydedebilirsin.")
                .font(.footnote).foregroundStyle(.secondary)
            if let latest = store.latestBloodPressure {
                let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: latest.systolic, diastolic: latest.diastolic)
                LabeledContent("Son Ölçüm", value: "\(latest.systolic)/\(latest.diastolic) mmHg")
                Text("\(assessment.categoryTR): \(assessment.guidanceTR)")
                    .font(.footnote)
                    .foregroundStyle(assessment.severity == "normal" ? DemirTheme.accent : DemirTheme.warning)
            }
            HStack {
                TextField("Sistolik (120)", text: $bpSysText).keyboardType(.numberPad)
                TextField("Diyastolik (80)", text: $bpDiaText).keyboardType(.numberPad)
            }
            Button("Tansiyon Kaydet") {
                if let s = Int(bpSysText), let d = Int(bpDiaText), s > 60, d > 30 {
                    store.addBloodPressure(systolic: s, diastolic: d)
                    bpSysText = ""; bpDiaText = ""
                    DemirTheme.hapticSuccess()
                }
            }
            .fontWeight(.semibold)
            .foregroundStyle(DemirTheme.accent)

            ForEach(Array(store.bloodPressureLogs.prefix(5))) { log in
                BloodPressureRowView(log: log) {
                    store.deleteBloodPressure(id: log.id)
                }
            }

            if let vo2 = HealthKitManager.shared.latestVO2Max {
                LabeledContent("VO₂max", value: String(format: "%.1f ml/kg/dk", vo2))
            }
        }

        Section("2 Dk 4-4-6 Soğuma Nefesi") {
            let phase = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec)
            if breathActive {
                HStack {
                    Text("\(phase.labelTR) · \(phase.remainingInPhase)s")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(DemirTheme.accent)
                    Spacer()
                    Text("\(120 - breathSec)s kaldı")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Button("Durdur", role: .destructive) {
                    breathActive = false; breathSec = 0
                }
            } else {
                Button("Soğuma Nefesini Başlat") {
                    breathSec = 0; breathActive = true
                    DemirTheme.hapticLight()
                }
                .fontWeight(.semibold)
                .foregroundStyle(DemirTheme.accent)
            }
        }
    }
}

private struct BloodPressureRowView: View {
    let log: BloodPressureLog
    let onDelete: () -> Void

    var body: some View {
        HStack {
            Text("\(log.systolic)/\(log.diastolic) mmHg")
                .font(.subheadline.monospacedDigit())
            Spacer()
            Text(log.date.formatted(date: .abbreviated, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .swipeActions {
            Button("Sil", role: .destructive, action: onDelete)
        }
    }
}
