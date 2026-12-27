import DemirFitCore
import SwiftUI

struct BodyNutritionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var weightText = ""
    @State private var waistText = ""

    var body: some View {
        NavigationStack {
            let todayKey = AppStore.todayKey()
            let water = store.waterByDate[todayKey, default: 0]
            let todayMeals = store.nutritionEntries.filter { $0.dateKey == todayKey }
            let cal = todayMeals.reduce(0) { $0 + $1.calories }
            let pro = todayMeals.reduce(0) { $0 + $1.proteinG }

            List {
                Section("Günlük Özet") {
                    HStack {
                        Text("Kalori")
                        Spacer()
                        Text("\(cal) / \(store.nutritionTargets.calories) kcal").monospacedDigit()
                    }
                    HStack {
                        Text("Protein")
                        Spacer()
                        Text("\(pro) / \(store.nutritionTargets.proteinG) g").monospacedDigit()
                    }
                    HStack {
                        Text("Su")
                        Spacer()
                        Text("\(water) / \(store.nutritionTargets.waterMl) ml").monospacedDigit()
                    }
                    HStack {
                        Button("+250 ml Su") { store.addWater(ml: 250) }
                            .buttonStyle(.bordered)
                        Button("+500 ml Su") { store.addWater(ml: 500) }
                            .buttonStyle(.borderedProminent)
                            .tint(.cyan)
                    }
                }

                Section("Hızlı Yüksek Proteinli Öğünler") {
                    Button("+ Tavuk Göğsü (200g) + Pirinç (54g P)") {
                        store.addMeal(name: "Tavuk + Pirinç", calories: 580, protein: 54, carbs: 64, fat: 9)
                    }
                    Button("+ Whey Shake (24g P)") {
                        store.addMeal(name: "Whey Shake", calories: 120, protein: 24, carbs: 3, fat: 2)
                    }
                    Button("+ 3 Yumurta + Tam Buğday (21g P)") {
                        store.addMeal(name: "3 Yumurta", calories: 310, protein: 21, carbs: 18, fat: 16)
                    }
                }

                Section("Sağlık & Tansiyon Güvenliği (Apple Sağlık)") {
                    if let bp = HealthKitManager.shared.latestBloodPressure {
                        let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: bp.systolic, diastolic: bp.diastolic)
                        HStack {
                            Text("Son Manşonlu Tansiyon")
                            Spacer()
                            Text("\(bp.systolic)/\(bp.diastolic) mmHg")
                                .font(.subheadline.bold().monospacedDigit())
                        }
                        Text("\(assessment.categoryTR): \(assessment.guidanceTR)")
                            .font(.caption)
                            .foregroundStyle(assessment.severity == "normal" ? .green : .orange)
                    } else {
                        Text("Apple Watch SE doğrudan tansiyon ölçmez; üst kol manşonlu alet verileri Apple Sağlık üzerinden buraya gelir.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let vo2 = HealthKitManager.shared.latestVO2Max {
                        HStack {
                            Text("VO₂max (Kardiyo Fitness)")
                            Spacer()
                            Text(String(format: "%.1f ml/kg/dk", vo2)).monospacedDigit()
                        }
                    }
                }

                Section("Vücut Ölçümü Kaydet (HealthKit Senkron)") {
                    TextField("Kilo (kg)", text: $weightText)
                        .keyboardType(.decimalPad)
                    TextField("Bel (cm) - opsiyonel", text: $waistText)
                        .keyboardType(.decimalPad)
                    Button("Ölçümü Kaydet") {
                        if let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) {
                            let waist = Double(waistText.replacingOccurrences(of: ",", with: "."))
                            store.addMeasurement(BodyMeasurement(weightKg: w, waistCm: waist))
                            weightText = ""
                            waistText = ""
                        }
                    }
                }
            }
            .navigationTitle("Vücut & Beslenme")
        }
    }
}
