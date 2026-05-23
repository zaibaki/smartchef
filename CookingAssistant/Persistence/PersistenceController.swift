import Foundation
import SwiftData

@MainActor
final class PersistenceController {
    static let shared = PersistenceController()
    let container: ModelContainer

    private init() {
        let schema = Schema([Recipe.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            container = try ModelContainer(for: schema, configurations: [config])
            excludeFromBackup()
        } catch {
            fatalError("SwiftData container failed: \(error)")
        }
    }

    private func excludeFromBackup() {
        guard let url = container.configurations.first?.url else { return }
        try? (url as NSURL).setResourceValue(true, forKey: .isExcludedFromBackupKey)
    }

    func save(_ recipe: Recipe) {
        container.mainContext.insert(recipe)
        try? container.mainContext.save()
    }

    func fetchAllRecipes() throws -> [Recipe] {
        let descriptor = FetchDescriptor<Recipe>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        return try container.mainContext.fetch(descriptor)
    }

    func deleteAllRecipes() throws {
        let recipes = try fetchAllRecipes()
        recipes.forEach { container.mainContext.delete($0) }
        try container.mainContext.save()
    }
}
