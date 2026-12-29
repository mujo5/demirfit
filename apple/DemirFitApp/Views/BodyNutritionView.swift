import DemirFitCore
import SwiftUI

struct BodyNutritionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var weightText = ""
    @State private var waistText = ""

    @State private var bpSysText = ""
    @State private var bpDiaText = ""

    @State private var mealName = ""
    @State private var mealCal = ""
    @State private var mealPro = ""

    @State private var showTDEE = false
    @State private var bioAge = "29"
    @State private var bioHeight = "178"
    @State private var bioWeight = "80"
    @State private var bioGoal: NutritionGoal = .cut

    @State private var breathActive = false
    @State private var breathSec = 0
    private let breathTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private let emerald = Color(red: 0.20, green: 0.83, blue: 0.60)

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
                        Button("+500 ml (Sauna/Havuz)") { store.addWater(ml: 500) }
                            .buttonStyle(.borderedProminent)
                            .tint(.cyan)
                            .foregroundStyle(.black)
                    }
                }

                // TDEE & Macro Calculator
                Section {
                    DisclosureGroup("Kişisel TDEE & Makro Hesaplayıcı", isExpanded: $showTDEE) {
                        TextField("Yaş", text: $bioAge).keyboardType(.numberPad)
                        TextField("Boy (cm)", text: $bioHeight).keyboardType(.decimalPad)
                        TextField("Kilo (kg)", text: $bioWeight).keyboardType(.decimalPad)
                        Picker("Hedef", selection: $bioGoal) {
                            Text("Yağ Yakımı").tag(NutritionGoal.cut)
                            Text("Koruma").tag(NutritionGoal.maintain)
                            Text("Kas Kazanımı").tag(NutritionGoal.bulk)
                        }
                        Button("Günlük Hedeflere Uygula") {
                            let bio = UserBiometrics(
                                sex: store.userBiometrics.sex,
                                age: Int(bioAge) ?? 29,
                                heightCm: Double(bioHeight) ?? 178,
                                weightKg: Double(bioWeight.replacingOccurrences(of: ",", with: ".")) ?? 80,
                                activity: .moderate,
                                goal: bioGoal
                            )
                            store.applyBiometricsTargets(bio)
                            showTDEE = false
                            VoiceCoachManager.shared.hapticSuccess()
                        }
                        .fontWeight(.bold)
                        .foregroundStyle(emerald)
                    }
                }

                // Blood Pressure & Safety
                Section("Tansiyon Günlüğü & Egzersiz Güvenliği") {
                    Text("Apple Watch SE doğrudan tansiyon ölçmez. Üst kol manşonlu alet veya Apple Sağlık ölçümlerini buraya kaydet.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if let latest = store.latestBloodPressure {
                        let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: latest.systolic, diastolic: latest.diastolic)
                        HStack {
                            Text("Son Ölçüm")
                            Spacer()
                            Text("\(latest.systolic)/\(latest.diastolic) mmHg")
                                .font(.subheadline.bold().monospacedDigit())
                        }
                        Text("\(assessment.categoryTR): \(assessment.guidanceTR)")
                            .font(.caption2)
                            .foregroundStyle(assessment.severity == "normal" ? emerald : .orange)
                    }

                    HStack {
                        TextField("Sistolik (120)", text: $bpSysText).keyboardType(.numberPad)
                        TextField("Diyastolik (80)", text: $bpDiaText).keyboardType(.numberPad)
                        Button("Kaydet") {
                            if let s = Int(bpSysText), let d = Int(bpDiaText), s > 60, d > 30 {
                                store.addBloodPressure(systolic: s, diastolic: d)
                                bpSysText = ""
                                bpDiaText = ""
                                VoiceCoachManager.shared.hapticSuccess()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.pink)
                    }

                    ForEach(store.bloodPressureLogs.prefix(5)) { log in
                        HStack {
                            Text("\(log.systolic)/\(log.diastolic) mmHg")
                                .font(.caption.monospacedDigit())
                            Spacer()
                            Button(role: .destructive) {
                                store.deleteBloodPressure(id: log.id)
                            } label: {
                                Image(systemName: "trash").font(.caption2)
                            }
                        }
                    }

                    if let vo2 = HealthKitManager.shared.latestVO2Max {
                        HStack {
                            Text("VO₂max (Apple Sağlık)")
                            Spacer()
                            Text(String(format: "%.1f ml/kg/dk", vo2)).monospacedDigit()
                        }
                    }
                }

                // 2-min 4-4-6 Cooldown Breathing
                Section("2 Dk 4-4-6 Soğuma Nefesi") {
                    let phase = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec)
                    if breathActive {
                        HStack {
                            Text("\(phase.labelTR) · \(phase.remainingInPhase)s")
                                .font(.headline.bold())
                                .foregroundStyle(.teal)
                            Spacer()
                            Text("Döngü \(phase.cycleNumber) (\(120 - breathSec)s)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Button("Durdur", role: .destructive) {
                            breathActive = false
                            breathSec = 0
                        }
                    } else {
                        Text("4 sn nefes al · 4 sn tut · 6 sn yavaşça ver. Antrenman sonrası nabız düşüşünü hızlandırır.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Button("Soğuma Nefesini Başlat (2 dk)") {
                            breathSec = 0
                            breathActive = true
                            VoiceCoachManager.shared.hapticLight()
                        }
                        .foregroundStyle(.teal)
                        .fontWeight(.bold)
                    }
                }

                Section("Hızlı & Özel Öğün Ekle") {
                    Button("+ Tavuk Göğsü (200g) + Pirinç (54g P)") {
                        store.addMeal(name: "Tavuk + Pirinç", calories: 580, protein: 54, carbs: 64, fat: 9)
                    }
                    Button("+ Whey Shake (24g P)") {
                        store.addMeal(name: "Whey Shake", calories: 120, protein: 24, carbs: 3, fat: 2)
                    }
                    Button("+ 3 Yumurta + Tam Buğday (21g P)") {
                        store.addMeal(name: "3 Yumurta", calories: 310, protein: 21, carbs: 18, fat: 16)
                    }
                    HStack {
                        TextField("Öğün adı", text: $mealName)
                        TextField("kcal", text: $mealCal).keyboardType(.numberPad).frame(width: 55)
                        TextField("P(g)", text: $mealPro).keyboardType(.numberPad).frame(width: 45)
                        Button("Ekle") {
                            if !mealName.isEmpty {
                                store.addMeal(name: mealName, calories: Int(mealCal) ?? 0, protein: Int(mealPro) ?? 0, carbs: 0, fat: 0)
                                mealName = ""
                                mealCal = ""
                                mealPro = ""
                            }
                        }
                        .font(.caption.bold())
                    }
                }

                Section("Vücut Ölçümü & 7 Günlük Trend") {
                    let rolling = TrainingAnalyticsEngine.rollingWeightAverage(measurements: store.measurements, window: 7)
                    if let last = rolling.last {
                        HStack {
                            Text("Son Kilo / 7g Ort.")
                            Spacer()
                            Text(String(format: "%.1f kg / %.1f kg", last.weightKg, last.rollingAvgKg))
                                .font(.caption.bold().monospacedDigit())
                                .foregroundStyle(emerald)
                        }
                    }
                    TextField("Kilo (kg)", text: $weightText).keyboardType(.decimalPad)
                    TextField("Bel (cm) - opsiyonel", text: $waistText).keyboardType(.decimalPad)
                    Button("Ölçümü Kaydet") {
                        if let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) {
                            let waist = Double(waistText.replacingOccurrences(of: ",", with: "."))
                            store.addMeasurement(BodyMeasurement(weightKg: w, waistCm: waist))
                            weightText = ""
                            waistText = ""
                            VoiceCoachManager.shared.hapticSuccess()
                        }
                    }
                }
            }
            .navigationTitle("Vücut & Sağlık")
            .onReceive(breathTimer) { _ in
                guard breathActive else { return }
                let prevLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                breathSec += 1
                let curLabel = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec).labelTR
                if breathSec >= 120 {
                    breathActive = false
                    breathSec = 0
                    VoiceCoachManager.shared.hapticSuccess()
                    VoiceCoachManager.shared.speak("Soğuma nefesi tamamlandı.", enabled: store.voiceCoachEnabled)
                } else if curLabel != prevLabel {
                    VoiceCoachManager.shared.hapticLight()
                }
            }
        }
    }
}
