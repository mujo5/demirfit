import Charts
import Combine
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
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Bölüm", selection: $tab) {
                        Text("Beslenme").tag(0)
                        Text("Vücut").tag(1)
                        Text("Sağlık").tag(2)
                    }
                    .pickerStyle(.segmented)

                    if tab == 0 {
                        nutritionTab
                    } else if tab == 1 {
                        bodyTab
                    } else {
                        healthTab
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Vücut")
            .onReceive(breathTimer) { _ in
                guard breathActive else { return }
                let prevLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                breathSec += 1
                let curLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                if breathSec >= 120 {
                    breathActive = false
                    breathSec = 0
                    DemirTheme.hapticSuccess()
                    VoiceCoachManager.shared.speak("Soğuma nefesi tamamlandı.", enabled: store.voiceCoachEnabled)
                } else if curLabel != prevLabel {
                    DemirTheme.hapticLight()
                }
            }
        }
    }

    @ViewBuilder
    private var nutritionTab: some View {
        let todayKey = AppStore.todayKey()
        let water = store.waterByDate[todayKey, default: 0]
        let todayMeals = store.nutritionEntries.filter { $0.dateKey == todayKey }
        let cal = todayMeals.reduce(0) { $0 + $1.calories }
        let pro = todayMeals.reduce(0) { $0 + $1.proteinG }

        DemirCard(padding: 18) {
            Text("Bugün")
                .font(.caption.weight(.medium))
                .foregroundStyle(DemirTheme.secondaryText)

            HStack {
                Spacer()
                DemirCircularRing(
                    progress: Double(cal) / Double(max(1, store.nutritionTargets.calories)),
                    valueText: "\(cal)",
                    subtitle: "kcal",
                    tint: DemirTheme.accent,
                    size: 80
                )
                Spacer()
                DemirCircularRing(
                    progress: Double(pro) / Double(max(1, store.nutritionTargets.proteinG)),
                    valueText: "\(pro)g",
                    subtitle: "protein",
                    tint: DemirTheme.warning,
                    size: 80
                )
                Spacer()
                DemirCircularRing(
                    progress: Double(water) / Double(max(1, store.nutritionTargets.waterMl)),
                    valueText: String(format: "%.1fL", Double(water) / 1000.0),
                    subtitle: "su",
                    tint: DemirTheme.neutralText,
                    size: 80
                )
                Spacer()
            }
            .padding(.vertical, 6)

            HStack(spacing: 10) {
                Button("+250 ml Su") {
                    DemirTheme.hapticLight()
                    store.addWater(ml: 250)
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(DemirTheme.surfaceElevated)
                .foregroundStyle(DemirTheme.neutralText)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button("+500 ml Su") {
                    DemirTheme.hapticLight()
                    store.addWater(ml: 500)
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(DemirTheme.accent)
                .foregroundStyle(.black)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }

        DemirCard {
            Text("Hızlı Öğün")
                .font(.caption.weight(.medium))
                .foregroundStyle(DemirTheme.secondaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    quickMealChip("Tavuk + Pirinç", detail: "54g P · 580 kcal") {
                        store.addMeal(name: "Tavuk + Pirinç", calories: 580, protein: 54, carbs: 64, fat: 9)
                    }
                    quickMealChip("Whey Shake", detail: "24g P · 120 kcal") {
                        store.addMeal(name: "Whey Shake", calories: 120, protein: 24, carbs: 3, fat: 2)
                    }
                    quickMealChip("3 Yumurta", detail: "21g P · 310 kcal") {
                        store.addMeal(name: "3 Yumurta", calories: 310, protein: 21, carbs: 18, fat: 16)
                    }
                }
            }
        }

        DemirCard {
            Text("Özel Öğün")
                .font(.caption.weight(.medium))
                .foregroundStyle(DemirTheme.secondaryText)
            TextField("Öğün adı", text: $mealName)
                .padding(11)
                .background(DemirTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            HStack(spacing: 10) {
                TextField("Kalori", text: $mealCal)
                    .keyboardType(.numberPad)
                    .padding(11)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Protein (g)", text: $mealPro)
                    .keyboardType(.numberPad)
                    .padding(11)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            DemirPrimaryButton(title: "Öğün Ekle") {
                if !mealName.isEmpty {
                    store.addMeal(name: mealName, calories: Int(mealCal) ?? 0, protein: Int(mealPro) ?? 0, carbs: 0, fat: 0)
                    mealName = ""; mealCal = ""; mealPro = ""
                    DemirTheme.hapticLight()
                }
            }
        }
    }

    private func quickMealChip(_ title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DemirTheme.neutralText)
                Text(detail)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(DemirTheme.secondaryText)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(DemirTheme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    @ViewBuilder
    private var bodyTab: some View {
        let rolling = TrainingAnalyticsEngine.rollingWeightAverage(measurements: store.measurements, window: 7)

        DemirCard {
            HStack {
                Text("Kilo Trendi (7g Ort.)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DemirTheme.neutralText)
                Spacer()
                if let last = rolling.last {
                    Text(String(format: "%.1f kg", last.rollingAvgKg))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(DemirTheme.accent)
                }
            }

            if rolling.count < 2 {
                Text("Trend grafiği için en az 2 kilo ölçümü kaydet.")
                    .font(.footnote)
                    .foregroundStyle(DemirTheme.secondaryText)
            } else {
                Chart(rolling) { pt in
                    PointMark(
                        x: .value("Tarih", pt.date),
                        y: .value("Kilo", pt.weightKg)
                    )
                    .foregroundStyle(Color.white.opacity(0.45))
                    .symbolSize(24)

                    LineMark(
                        x: .value("Tarih", pt.date),
                        y: .value("Ort", pt.rollingAvgKg)
                    )
                    .foregroundStyle(DemirTheme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                    .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) {
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                            .foregroundStyle(DemirTheme.secondaryText)
                    }
                }
                .chartYAxis {
                    AxisMarks {
                        AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                        AxisValueLabel().foregroundStyle(DemirTheme.secondaryText)
                    }
                }
                .frame(height: 180)
            }
        }

        DemirCard {
            Text("Ölçüm Kaydet")
                .font(.caption.weight(.medium))
                .foregroundStyle(DemirTheme.secondaryText)
            HStack(spacing: 10) {
                TextField("Kilo (kg)", text: $weightText)
                    .keyboardType(.decimalPad)
                    .padding(11)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Bel (cm) opsiyonel", text: $waistText)
                    .keyboardType(.decimalPad)
                    .padding(11)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            DemirPrimaryButton(title: "Kaydet") {
                if let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) {
                    let waist = Double(waistText.replacingOccurrences(of: ",", with: "."))
                    store.addMeasurement(BodyMeasurement(weightKg: w, waistCm: waist))
                    weightText = ""; waistText = ""
                    DemirTheme.hapticSuccess()
                }
            }
        }

        DemirCard {
            Text("TDEE & Makro Hedefi")
                .font(.caption.weight(.medium))
                .foregroundStyle(DemirTheme.secondaryText)
            HStack(spacing: 8) {
                TextField("Yaş", text: $bioAge)
                    .keyboardType(.numberPad)
                    .padding(10)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Boy (cm)", text: $bioHeight)
                    .keyboardType(.decimalPad)
                    .padding(10)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Kilo", text: $bioWeight)
                    .keyboardType(.decimalPad)
                    .padding(10)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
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
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(DemirTheme.surfaceElevated)
            .foregroundStyle(DemirTheme.accent)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    @ViewBuilder
    private var healthTab: some View {
        DemirCard {
            Text("Tansiyon (Manşonlu Alet)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.neutralText)
            Text("Akıllı saatler doğrudan tansiyon ölçmez. Üst kol manşonlu alet ölçümlerini kaydedebilirsin.")
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)

            if let latest = store.latestBloodPressure {
                let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: latest.systolic, diastolic: latest.diastolic)
                HStack {
                    Text("\(latest.systolic)/\(latest.diastolic)")
                        .font(.title2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(DemirTheme.neutralText)
                    Text("mmHg")
                        .font(.caption)
                        .foregroundStyle(DemirTheme.secondaryText)
                    Spacer()
                    Text(assessment.categoryTR)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background((assessment.severity == "normal" ? DemirTheme.accent : DemirTheme.warning).opacity(0.16))
                        .foregroundStyle(assessment.severity == "normal" ? DemirTheme.accent : DemirTheme.warning)
                        .clipShape(Capsule())
                }
                Text(assessment.guidanceTR)
                    .font(.caption)
                    .foregroundStyle(DemirTheme.secondaryText)
            }

            HStack(spacing: 10) {
                TextField("Sistolik (120)", text: $bpSysText)
                    .keyboardType(.numberPad)
                    .padding(11)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                TextField("Diyastolik (80)", text: $bpDiaText)
                    .keyboardType(.numberPad)
                    .padding(11)
                    .background(DemirTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            DemirPrimaryButton(title: "Tansiyon Kaydet") {
                if let s = Int(bpSysText), let d = Int(bpDiaText), s > 60, d > 30 {
                    store.addBloodPressure(systolic: s, diastolic: d)
                    bpSysText = ""; bpDiaText = ""
                    DemirTheme.hapticSuccess()
                }
            }

            if !store.bloodPressureLogs.isEmpty {
                Divider().overlay(DemirTheme.hairline)
                ForEach(Array(store.bloodPressureLogs.prefix(5))) { log in
                    HStack {
                        Text("\(log.systolic)/\(log.diastolic) mmHg")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(DemirTheme.neutralText)
                        Spacer()
                        Text(log.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(DemirTheme.secondaryText)
                        Button(role: .destructive) {
                            store.deleteBloodPressure(id: log.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }

        if let vo2 = HealthKitManager.shared.latestVO2Max {
            DemirCard(padding: 14) {
                HStack {
                    Text("VO₂max (Apple Sağlık)")
                        .font(.subheadline)
                        .foregroundStyle(DemirTheme.secondaryText)
                    Spacer()
                    Text(String(format: "%.1f ml/kg/dk", vo2))
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(DemirTheme.accent)
                }
            }
        }

        DemirCard {
            let phase = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec)
            Text("2 Dk 4-4-6 Soğuma Nefesi")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemirTheme.neutralText)

            HStack(spacing: 16) {
                DemirCircularRing(
                    progress: breathActive ? Double(breathSec) / 120.0 : 0.0,
                    valueText: breathActive ? "\(phase.remainingInPhase)s" : "2:00",
                    subtitle: breathActive ? phase.labelTR : "hazır",
                    tint: DemirTheme.accent,
                    size: 76
                )
                VStack(alignment: .leading, spacing: 6) {
                    Text(breathActive ? "\(phase.labelTR) · \(120 - breathSec)s kaldı" : "Nabız düşüşü ve toparlanma için")
                        .font(.subheadline)
                        .foregroundStyle(DemirTheme.neutralText)
                    Button(breathActive ? "Durdur" : "Başlat") {
                        if breathActive {
                            breathActive = false
                            breathSec = 0
                        } else {
                            breathSec = 0
                            breathActive = true
                            DemirTheme.hapticLight()
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(breathActive ? DemirTheme.danger.opacity(0.2) : DemirTheme.accent)
                    .foregroundStyle(breathActive ? DemirTheme.danger : .black)
                    .clipShape(Capsule())
                }
                Spacer()
            }
        }
    }
}
