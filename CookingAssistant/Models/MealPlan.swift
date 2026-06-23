import Foundation
import SwiftData

@Model
final class MealPlan {
    var date: Date
    var mealType: String
    var recipeName: String
    var recipeJSON: String

    init(date: Date, mealType: String, recipeName: String, recipeJSON: String = "") {
        self.date       = date
        self.mealType   = mealType
        self.recipeName = recipeName
        self.recipeJSON = recipeJSON
    }
}
