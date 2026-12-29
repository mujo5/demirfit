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

    var body: some View {
        NavigationStack {
            let todayKey = AppStore.todayKey()
            let water = store.waterByDate[todayKey, default: 0]
            let todayMeals = store.nutritionEntries.filter { $0.dateKey == todayKey }
            let cal = todayMeals.reduce(0) { $0 + $1.calories }
            let pro = todayMeals.reduce(0) { $0 + $1.proteinG }

            ScrollView {
                VStack(spacing: 14) {
                    // Daily Macro Rings Card
                    DemirCard(accentGlow: DemirTheme.emerald) {
                        DemirSectionHeader(eyebrow: "Günlük Takip", title: "Kalori, Protein & Hidrasyon")
                        HStack(spacing: 12) {
                            Spacer()
                            DemirCircularRing(
                                progress: Double(cal) / Double(max(1, store.nutritionTargets.calories)),
                                valueText: "\(cal)",
                                subtitle: "/\(store.nutritionTargets.calories)",
                                tint: DemirTheme.emerald,
                                size: 84
                            )
                            Spacer()
                            DemirCircularRing(
                                progress: Double(pro) / Double(max(1, store.nutritionTargets.proteinG)),
                                valueText: "\(pro)g",
                                subtitle: "/\(store.nutritionTargets.proteinG)g",
                                tint: DemirTheme.amber,
                                size: 84
                            )
                            Spacer()
                            DemirCircularRing(
                                progress: Double(water) / Double(max(1, store.nutritionTargets.waterMl)),
                                valueText: String(format: "%.1fL", Double(water) / 1000.0),
                                subtitle: String(format: "/%.1fL", Double(store.nutritionTargets.waterMl) / 1000.0),
                                tint: DemirTheme.cyan,
                                size: 84
                            )
                            Spacer()
                        }
                        HStack(spacing: 8) {
                            Button {
                                DemirTheme.hapticLight(); store.addWater(ml: 250)
                            } label: {
                                Text("+250 ml Su")
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(DemirTheme.cardElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 11))
                            }
                            Button {
                                DemirTheme.hapticLight(); store.addWater(ml: 500)
                            } label: {
                                Text("+500 ml (Sauna/Havuz)")
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(DemirTheme.cyan)
                                    .foregroundStyle(.black)
                                    .clipShape(RoundedRectangle(cornerRadius: 11))
                            }
                        }
                    }

                    // TDEE & Macro Calculator
                    DemirCard {
                        DisclosureGroup("Kişisel TDEE & Makro Hesaplayıcı", isExpanded: $showTDEE) {
                            VStack(spacing: 10) {
                                TextField("Yaş", text: $bioAge).keyboardType(.numberPad)
                                    .padding(10).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                                TextField("Boy (cm)", text: $bioHeight).keyboardType(.decimalPad)
                                    .padding(10).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                                TextField("Kilo (kg)", text: $bioWeight).keyboardType(.decimalPad)
                                    .padding(10).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                                Picker("Hedef", selection: $bioGoal) {
                                    Text("Yağ Yakımı").tag(NutritionGoal.cut)
                                    Text("Koruma").tag(NutritionGoal.maintain)
                                    Text("Kas Kazanımı").tag(NutritionGoal.bulk)
                                }
                                .pickerStyle(.segmented)
                                DemirPrimaryButton(title: "Günlük Hedeflere Uygula") {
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
                                    DemirTheme.hapticSuccess()
                                }
                            }
                            .padding(.top, 8)
                        }
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                    }

                    // Blood Pressure & Safety
                    DemirCard(accentGlow: DemirTheme.coral) {
                        DemirSectionHeader(eyebrow: "Kardiyo Güvenlik", title: "Tansiyon Günlüğü (Manşonlu)")
                        Text("Apple Watch SE doğrudan tansiyon ölçmez. Üst kol manşonlu alet veya Apple Sağlık ölçümlerini buraya kaydet.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        if let latest = store.latestBloodPressure {
                            let assessment = HealthSafetyEngine.evaluateBloodPressure(systolic: latest.systolic, diastolic: latest.diastolic)
                            HStack {
                                Text("Son Ölçüm").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text("\(latest.systolic)/\(latest.diastolic) mmHg")
                                    .font(.headline.bold().monospacedDigit())
                                    .foregroundStyle(.white)
                            }
                            Text("\(assessment.categoryTR): \(assessment.guidanceTR)")
                                .font(.caption2.bold())
                                .foregroundStyle(assessment.severity == "normal" ? DemirTheme.emerald : DemirTheme.amber)
                        }

                        HStack(spacing: 8) {
                            TextField("Sistolik", text: $bpSysText).keyboardType(.numberPad)
                                .padding(10).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                            TextField("Diyastolik", text: $bpDiaText).keyboardType(.numberPad)
                                .padding(10).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                            Button("Kaydet") {
                                if let s = Int(bpSysText), let d = Int(bpDiaText), s > 60, d > 30 {
                                    store.addBloodPressure(systolic: s, diastolic: d)
                                    bpSysText = ""; bpDiaText = ""
                                    DemirTheme.hapticSuccess()
                                }
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .background(DemirTheme.coral)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        ForEach(store.bloodPressureLogs.prefix(5)) { log in
                            HStack {
                                Text("\(log.systolic)/\(log.diastolic) mmHg")
                                    .font(.caption.monospacedDigit())
                                Spacer()
                                Button(role: .destructive) {
                                    store.deleteBloodPressure(id: log.id)
                                } label: {
                                    Image(systemName: "trash").font(.caption2).foregroundStyle(DemirTheme.coral)
                                }
                            }
                        }

                        if let vo2 = HealthKitManager.shared.latestVO2Max {
                            Divider().overlay(Color.white.opacity(0.08))
                            HStack {
                                Text("VO₂max (Apple Sağlık)").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.1f ml/kg/dk", vo2))
                                    .font(.caption.bold().monospacedDigit()).foregroundStyle(DemirTheme.cyan)
                            }
                        }
                    }

                    // 2-min 4-4-6 Cooldown Breathing
                    DemirCard(accentGlow: DemirTheme.teal) {
                        DemirSectionHeader(eyebrow: "Toparlanma", title: "2 Dk 4-4-6 Soğuma Nefesi")
                        let phase = HealthSafetyEngine.breathingPhase(elapsedSeconds: breathSec)
                        if breathActive {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(phase.labelTR) · \(phase.remainingInPhase)s")
                                        .font(.headline.bold())
                                        .foregroundStyle(DemirTheme.teal)
                                    Text("Döngü \(phase.cycleNumber) (\(120 - breathSec)s kaldı)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Durdur", role: .destructive) {
                                    breathActive = false
                                    breathSec = 0
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 14).padding(.vertical, 9)
                                .background(DemirTheme.coral.opacity(0.18))
                                .foregroundStyle(DemirTheme.coral)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        } else {
                            Text("4 sn nefes al · 4 sn tut · 6 sn yavaşça ver. Antrenman sonrası nabız düşüşünü hızlandırır.")
                                .font(.caption2).foregroundStyle(.secondary)
                            DemirPrimaryButton(title: "Soğuma Nefesini Başlat (2 dk)", systemImage: "wind") {
                                breathSec = 0
                                breathActive = true
                            }
                        }
                    }

                    // Quick & Custom Meals
                    DemirCard {
                        DemirSectionHeader(eyebrow: "Beslenme", title: "Hızlı & Özel Öğün Ekle")
                        VStack(spacing: 6) {
                            quickMealBtn("Tavuk Göğsü (200g) + Pirinç (54g P)") {
                                store.addMeal(name: "Tavuk + Pirinç", calories: 580, protein: 54, carbs: 64, fat: 9)
                            }
                            quickMealBtn("Whey Shake (24g P)") {
                                store.addMeal(name: "Whey Shake", calories: 120, protein: 24, carbs: 3, fat: 2)
                            }
                            quickMealBtn("3 Yumurta + Tam Buğday (21g P)") {
                                store.addMeal(name: "3 Yumurta", calories: 310, protein: 21, carbs: 18, fat: 16)
                            }
                        }
                        HStack(spacing: 6) {
                            TextField("Öğün adı", text: $mealName)
                                .padding(9).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 9))
                            TextField("kcal", text: $mealCal).keyboardType(.numberPad).frame(width: 58)
                                .padding(9).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 9))
                            TextField("P(g)", text: $mealPro).keyboardType(.numberPad).frame(width: 48)
                                .padding(9).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 9))
                            Button("Ekle") {
                                if !mealName.isEmpty {
                                    store.addMeal(name: mealName, calories: Int(mealCal) ?? 0, protein: Int(mealPro) ?? 0, carbs: 0, fat: 0)
                                    mealName = ""; mealCal = ""; mealPro = ""
                                    DemirTheme.hapticLight()
                                }
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 11).padding(.vertical, 9)
                            .background(DemirTheme.emerald)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                        }
                    }

                    // Body Measurements & 7-Day Rolling Average
                    DemirCard {
                        DemirSectionHeader(eyebrow: "Trend", title: "Vücut Ölçümü & 7 Günlük Ortalama")
                        let rolling = TrainingAnalyticsEngine.rollingWeightAverage(measurements: store.measurements, window: 7)
                        if let last = rolling.last {
                            HStack {
                                Text("Son Kilo / 7g Ort.").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.1f kg / %.1f kg", last.weightKg, last.rollingAvgKg))
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(DemirTheme.emerald)
                            }
                        }
                        HStack(spacing: 8) {
                            TextField("Kilo (kg)", text: $weightText).keyboardType(.decimalPad)
                                .padding(10).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                            TextField("Bel (cm)", text: $waistText).keyboardType(.decimalPad)
                                .padding(10).background(DemirTheme.cardElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                            Button("Kaydet") {
                                if let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) {
                                    let waist = Double(waistText.replacingOccurrences(of: ",", with: "."))
                                    store.addMeasurement(BodyMeasurement(weightKg: w, waistCm: waist))
                                    weightText = ""; waistText = ""
                                    DemirTheme.hapticSuccess()
                                }
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .background(DemirTheme.emerald)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
                .padding()
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("Vücut & Sağlık")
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

    private func quickMealBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            DemirTheme.hapticLight()
            action()
        } label: {
            HStack {
                Text("+ \(title)").font(.caption.bold()).foregroundStyle(.white)
                Spacer()
                Image(systemName: "plus.circle.fill").foregroundStyle(DemirTheme.emerald)
            }
            .padding(10)
            .background(DemirTheme.cardElevated)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}
