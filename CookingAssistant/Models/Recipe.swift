import Foundation
import SwiftData

@Model
final class Recipe {
    var id: UUID
    var name: String
    var ingredients: [String]
    var steps: [String]
    var fullText: String
    var createdAt: Date

    init(name: String, ingredients: [String], steps: [String], fullText: String) {
        self.id = UUID()
        self.name = name
        self.ingredients = ingredients
        self.steps = steps
        self.fullText = fullText
        self.createdAt = Date()
    }
}
