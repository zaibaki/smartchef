import Foundation

struct RecipeData: Codable, Equatable {

    struct Ingredient: Codable, Equatable {
        let amount: String
        let item: String
    }

    struct Step: Codable, Equatable {
        let number: Int
        let text: String
    }

    let name: String
    let description: String
    let servings: String
    let prepTime: String
    let cookTime: String
    let totalTime: String
    let difficulty: String
    let ingredients: [Ingredient]
    let steps: [Step]
    let tips: [String]
}
