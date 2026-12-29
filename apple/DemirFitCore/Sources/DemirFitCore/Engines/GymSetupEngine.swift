import Foundation

public enum WearableMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case phoneOnly = "phone_only"
    case appleWatch = "apple_watch"
    case otherWearable = "other_wearable"

    public var id: String { rawValue }

    public var labelTR: String {
        switch self {
        case .phoneOnly: return "Sadece Telefon"
        case .appleWatch: return "Apple Watch"
        case .otherWearable: return "Diğer Saat"
        }
    }

    public var subtitleTR: String {
        switch self {
        case .phoneOnly: return "iPhone / Web tam özellikli, saat gerekmez"
        case .appleWatch: return "Canlı nabız, bilekten set & Apple Sağlık senkronu"
        case .otherWearable: return "Garmin, Galaxy Watch vb. manuel HRV/nabız girişi"
        }
    }

    public var systemImage: String {
        switch self {
        case .phoneOnly: return "iphone"
        case .appleWatch: return "applewatch"
        case .otherWearable: return "clock.badge.checkmark"
        }
    }
}

public enum GymTemplatePreset: String, CaseIterable, Identifiable, Sendable {
    case commercialFull = "commercial_full"
    case municipalMid = "municipal_mid"
    case boutiqueStudio = "boutique_studio"
    case homeGym = "home_gym"
    case travelHotel = "travel_hotel"

    public var id: String { rawValue }

    public var titleTR: String {
        switch self {
        case .commercialFull: return "Ticari Salon"
        case .municipalMid: return "Belediye / Site"
        case .boutiqueStudio: return "Serbest Ağırlık"
        case .homeGym: return "Ev Salonu"
        case .travelHotel: return "Otel / Seyahat"
        }
    }

    public var subtitleTR: String {
        switch self {
        case .commercialFull: return "Geniş makine, kablo, serbest ağırlık ve kardiyo parkuru"
        case .municipalMid: return "Temel makineler, kablo, dambıl ve kardiyo alanı"
        case .boutiqueStudio: return "Barbell, rack, dambıl, barfiks ve fonksiyonel ekipman"
        case .homeGym: return "Dambıl, ayarlanabilir sehpa, mat ve direnç bandı"
        case .travelHotel: return "Minimal dambıl, mat, koşu bandı veya vücut ağırlığı"
        }
    }

    public var defaultHoursTR: String {
        switch self {
        case .commercialFull: return "07:00 – 23:00"
        case .municipalMid: return "08:00 – 22:00"
        case .boutiqueStudio: return "08:00 – 22:00"
        case .homeGym: return "7/24"
        case .travelHotel: return "06:00 – 22:00"
        }
    }
}

public struct GymTextExtractionResult: Sendable, Equatable {
    public let equipmentIds: [String]
    public let closedDays: [String]
    public let recoveryAmenities: [String]
}

public enum GymSetupEngine {
    public static func equipmentIds(
        for template: GymTemplatePreset,
        catalog: CatalogRepository = .shared
    ) -> [String] {
        let valid = Set(catalog.equipment.map(\.id))
        let raw: [String]
        switch template {
        case .commercialFull:
            raw = catalog.equipment.map(\.id)
        case .municipalMid:
            raw = [
                "barbell", "ez_bar", "dumbbell", "flat_bench", "incline_bench", "squat_rack",
                "chest_press_machine", "pec_deck_machine", "cable_crossover", "lat_pulldown_machine",
                "seated_cable_row", "leg_press_machine", "leg_extension_machine", "leg_curl_machine",
                "shoulder_press_machine", "smith_machine", "pullup_bar", "dip_station",
                "exercise_mat", "treadmill", "recumbent_bike", "elliptical"
            ]
        case .boutiqueStudio:
            raw = [
                "barbell", "ez_bar", "dumbbell", "flat_bench", "incline_bench", "squat_rack",
                "cable_crossover", "lat_pulldown_machine", "seated_cable_row",
                "pullup_bar", "dip_station", "resistance_band", "exercise_mat",
                "hyperextension_bench", "decline_ab_bench", "treadmill"
            ]
        case .homeGym:
            raw = [
                "dumbbell", "flat_bench", "incline_bench", "pullup_bar",
                "resistance_band", "exercise_mat", "ez_bar"
            ]
        case .travelHotel:
            raw = [
                "dumbbell", "flat_bench", "exercise_mat", "resistance_band", "treadmill"
            ]
        }
        return raw.filter { valid.contains($0) }
    }

    public static func extractFromText(
        _ rawText: String,
        catalog: CatalogRepository = .shared
    ) -> GymTextExtractionResult {
        let lower = rawText.lowercased(with: Locale(identifier: "tr_TR"))
        var matchedEq = Set<String>()
        var closedDays: [String] = []
        var amenities: [String] = []

        let rules: [(String, [String])] = [
            ("barbell", ["barbell", "halter", "olimpik bar", "bench press", "squat"]),
            ("ez_bar", ["ez bar", "ez-bar", "z bar", "z-bar"]),
            ("dumbbell", ["dambıl", "dambil", "dumbbell"]),
            ("flat_bench", ["bench", "sehpa"]),
            ("incline_bench", ["incline", "eğimli sehpa", "egimli sehpa"]),
            ("squat_rack", ["squat rack", "power rack", "kafes", "rack"]),
            ("smith_machine", ["smith"]),
            ("chest_press_machine", ["chest press", "göğüs pres", "gogus pres", "göğüs makine"]),
            ("pec_deck_machine", ["pec deck", "butterfly", "kelebek"]),
            ("cable_crossover", ["cable", "kablo", "crossover", "makara"]),
            ("lat_pulldown_machine", ["lat pulldown", "pulldown", "sırt çekiş", "sirt cekis"]),
            ("seated_cable_row", ["seated row", "cable row", "kürek makine", "kurek makine"]),
            ("row_machine", ["row machine", "t-bar", "chest supported"]),
            ("assisted_pullup_dip", ["assisted", "destekli barfiks"]),
            ("leg_press_machine", ["leg press", "bacak pres"]),
            ("hack_squat_machine", ["hack squat"]),
            ("leg_extension_machine", ["leg extension", "ön bacak makine"]),
            ("leg_curl_machine", ["leg curl", "arka bacak makine"]),
            ("calf_raise_machine", ["calf", "baldır", "kalf"]),
            ("shoulder_press_machine", ["shoulder press", "omuz pres", "omuz makine"]),
            ("preacher_curl_machine", ["preacher", "scott curl"]),
            ("dip_station", ["dip", "paralel bar"]),
            ("pullup_bar", ["barfiks", "pull up", "pull-up", "pullup"]),
            ("resistance_band", ["direnç band", "direnc band", "lastik"]),
            ("exercise_mat", ["mat", "minder", "pilates", "core"]),
            ("hyperextension_bench", ["hyperextension", "back extension", "bel sehpası"]),
            ("decline_ab_bench", ["decline", "mekik sehpası"]),
            ("treadmill", ["koşu band", "kosu band", "treadmill"]),
            ("recumbent_bike", ["bisiklet", "bike", "spinning"]),
            ("elliptical", ["eliptik", "elliptical"]),
        ]

        let validEq = Set(catalog.equipment.map(\.id))
        for (eqId, keywords) in rules where validEq.contains(eqId) {
            if keywords.contains(where: { lower.contains($0) }) {
                matchedEq.insert(eqId)
            }
        }

        let weekdays: [(String, [String])] = [
            ("Pazartesi", ["pazartesi kapalı", "pazartesi günleri kapalı", "pzt kapalı"]),
            ("Salı", ["salı kapalı", "sali kapalı", "salı günleri kapalı"]),
            ("Çarşamba", ["çarşamba kapalı", "carsamba kapalı"]),
            ("Perşembe", ["perşembe kapalı", "persembe kapalı"]),
            ("Cuma", ["cuma kapalı"]),
            ("Cumartesi", ["cumartesi kapalı"]),
            ("Pazar", ["pazar kapalı", "pazar günleri kapalı"]),
        ]
        for (dayName, patterns) in weekdays {
            if patterns.contains(where: { lower.contains($0) }) {
                closedDays.append(dayName)
            }
        }

        if lower.contains("havuz") || lower.contains("yüzme") || lower.contains("pool") {
            amenities.append("Havuz")
        }
        if lower.contains("sauna") || lower.contains("hamam") || lower.contains("buhar") {
            amenities.append("Sauna / Hamam")
        }
        if lower.contains("reformer") || lower.contains("pilates") {
            amenities.append("Reformer Pilates")
        }

        return GymTextExtractionResult(
            equipmentIds: Array(matchedEq).sorted(),
            closedDays: closedDays,
            recoveryAmenities: amenities
        )
    }

    private struct ShareableGymPayload: Codable {
        let name: String
        let city: String
        let hours: String
        let closedDays: [String]
        let availableEquipmentIds: [String]
        let recoveryAmenities: [String]
    }

    public static func encodeGymShareURL(
        _ gym: GymFacility,
        baseURL: String = "https://mujo5.github.io/demirfit/"
    ) -> String {
        let payload = ShareableGymPayload(
            name: gym.name,
            city: gym.city,
            hours: gym.hours,
            closedDays: gym.closedDays,
            availableEquipmentIds: gym.availableEquipmentIds,
            recoveryAmenities: gym.recoveryAmenities
        )
        guard let data = try? JSONEncoder().encode(payload) else { return baseURL }
        let token = data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let sep = baseURL.contains("?") ? "&" : "?"
        return "\(baseURL)\(sep)importGym=\(token)"
    }

    public static func decodeGymShareToken(
        _ token: String,
        catalog: CatalogRepository = .shared
    ) -> GymFacility? {
        let trimmed = token.removingPercentEncoding?.trimmingCharacters(in: .whitespacesAndNewlines) ?? token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 12 else { return nil }
        var b64 = trimmed
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = b64.count % 4
        if rem > 0 { b64 += String(repeating: "=", count: 4 - rem) }
        guard let data = Data(base64Encoded: b64),
              let payload = try? JSONDecoder().decode(ShareableGymPayload.self, from: data),
              !payload.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }

        let validEq = Set(catalog.equipment.map(\.id))
        let filteredEq = payload.availableEquipmentIds.filter { validEq.contains($0) }
        guard !filteredEq.isEmpty else { return nil }

        return GymFacility(
            id: "shared-gym-\(UUID().uuidString.prefix(8))",
            name: payload.name,
            city: payload.city,
            address: "",
            phone: "",
            sourceUrl: "",
            hours: payload.hours.isEmpty ? "08:00 – 22:00" : payload.hours,
            closedDays: payload.closedDays,
            equipmentBrand: "Paylaşılan Kurulum",
            analysisSummary: "Bağlantıdan içe aktarıldı (\(filteredEq.count) alet).",
            recoveryAmenities: payload.recoveryAmenities,
            verifiedEquipmentIds: filteredEq,
            unverifiedEquipmentIds: [],
            availableEquipmentIds: filteredEq,
            isCustom: true
        )
    }
}
