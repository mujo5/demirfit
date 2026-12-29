import Foundation

public struct ScannedFoodProduct: Sendable, Equatable {
    public let barcode: String
    public let name: String
    public let brand: String
    public let kcalPer100g: Double
    public let proteinPer100g: Double
    public let carbsPer100g: Double
    public let fatPer100g: Double
    public let servingSizeLabel: String?

    public init(
        barcode: String,
        name: String,
        brand: String,
        kcalPer100g: Double,
        proteinPer100g: Double,
        carbsPer100g: Double,
        fatPer100g: Double,
        servingSizeLabel: String? = nil
    ) {
        self.barcode = barcode
        self.name = name
        self.brand = brand
        self.kcalPer100g = kcalPer100g
        self.proteinPer100g = proteinPer100g
        self.carbsPer100g = carbsPer100g
        self.fatPer100g = fatPer100g
        self.servingSizeLabel = servingSizeLabel
    }
}

public enum BarcodeNutritionError: LocalizedError {
    case invalidBarcode
    case productNotFound
    case networkFailure

    public var errorDescription: String? {
        switch self {
        case .invalidBarcode: return "Geçersiz barkod numarası."
        case .productNotFound: return "Ürün OpenFoodFacts veritabanında bulunamadı."
        case .networkFailure: return "Bağlantı kurulamadı. İnternetini kontrol et."
        }
    }
}

public enum BarcodeNutritionService {
    private struct APIResponse: Decodable {
        let status: Int?
        let product: APIProduct?
    }

    private struct APIProduct: Decodable {
        let product_name: String?
        let product_name_tr: String?
        let brands: String?
        let serving_size: String?
        let nutriments: [String: FlexibleDouble]?
    }

    private struct FlexibleDouble: Decodable {
        let value: Double

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let d = try? container.decode(Double.self) {
                self.value = d
            } else if let s = try? container.decode(String.self),
                      let d = Double(s.replacingOccurrences(of: ",", with: ".")) {
                self.value = d
            } else {
                self.value = 0
            }
        }
    }

    public static func fetchProduct(barcode: String) async throws -> ScannedFoodProduct {
        let cleaned = barcode.filter(\.isNumber)
        guard cleaned.count >= 8 else { throw BarcodeNutritionError.invalidBarcode }
        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(cleaned).json?fields=product_name,product_name_tr,brands,nutriments,serving_size") else {
            throw BarcodeNutritionError.invalidBarcode
        }

        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        req.setValue("DemirFit-iOS/1.0", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw BarcodeNutritionError.networkFailure
        }
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw BarcodeNutritionError.productNotFound
        }
        guard let parsed = parseOpenFoodFactsJSON(data, barcode: cleaned) else {
            throw BarcodeNutritionError.productNotFound
        }
        return parsed
    }

    public static func parseOpenFoodFactsJSON(_ data: Data, barcode: String) -> ScannedFoodProduct? {
        guard let resp = try? JSONDecoder().decode(APIResponse.self, from: data),
              resp.status == 1,
              let prod = resp.product else {
            return nil
        }

        let trName = prod.product_name_tr?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rawName = prod.product_name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let finalName = !trName.isEmpty ? trName : (!rawName.isEmpty ? rawName : "Ürün \(barcode)")

        let n = prod.nutriments ?? [:]
        let kcal = n["energy-kcal_100g"]?.value ?? ((n["energy_100g"]?.value ?? 0) / 4.184)
        let pro = n["proteins_100g"]?.value ?? 0
        let carb = n["carbohydrates_100g"]?.value ?? 0
        let fat = n["fat_100g"]?.value ?? 0

        return ScannedFoodProduct(
            barcode: barcode,
            name: finalName,
            brand: prod.brands?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            kcalPer100g: max(0, kcal),
            proteinPer100g: max(0, pro),
            carbsPer100g: max(0, carb),
            fatPer100g: max(0, fat),
            servingSizeLabel: prod.serving_size
        )
    }
}
