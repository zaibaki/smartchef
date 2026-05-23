import Foundation

struct Ingredient: Identifiable, Hashable {
    var id = UUID()
    var name: String
}
