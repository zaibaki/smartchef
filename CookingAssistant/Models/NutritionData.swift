import Foundation

struct NutritionData: Equatable {
    let calories: Int
    let protein: String
    let carbs: String
    let fat: String
    let fiber: String
    let note: String
}

extension NutritionData: Codable {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // AI sometimes returns calories as a decimal (e.g. 112.5) — round to Int
        if let intVal = try? c.decode(Int.self, forKey: .calories) {
            calories = intVal
        } else {
            calories = Int((try c.decode(Double.self, forKey: .calories)).rounded())
        }
        protein = try c.decode(String.self, forKey: .protein)
        carbs   = try c.decode(String.self, forKey: .carbs)
        fat     = try c.decode(String.self, forKey: .fat)
        fiber   = try c.decode(String.self, forKey: .fiber)
        note    = try c.decode(String.self, forKey: .note)
    }
}
