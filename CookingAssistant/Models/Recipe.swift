import Foundation
import SwiftData

@Model
final class Recipe {
    var name: String
    var ingredients: [String]
    var steps: [String]
    var fullText: String
    var recipeJSON: String = ""
    var isFavourite: Bool = false
    var createdAt: Date

    init(name: String, ingredients: [String], steps: [String], fullText: String, recipeJSON: String = "", isFavourite: Bool = false, createdAt: Date = Date()) {
        self.name = name
        self.ingredients = ingredients
        self.steps = steps
        self.fullText = fullText
        self.recipeJSON  = recipeJSON
        self.isFavourite = isFavourite
        self.createdAt   = createdAt
    }
}
