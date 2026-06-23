import Foundation
import UIKit
import Observation
import SwiftData

@Observable
@MainActor
final class CookingViewModel {

    // MARK: - Observable properties

    var capturedImage: UIImage?    = nil
    var ingredients: [Ingredient]  = []
    var isAnalyzing                = false
    var recipeText                 = ""       // raw JSON buffer
    var recipeData: RecipeData?    = nil      // parsed structured recipe
    var nutritionData: NutritionData? = nil
    var isFetchingNutrition        = false
    var isGenerating               = false
    var cookSteps: [String]        = []
    var currentStepIndex           = 0
    var qaThread: [QAEntry]        = []
    var errorMessage: String?      = nil
    var savedRecipes: [Recipe]     = []

    // MARK: - Private

    private var generationTask: Task<Void, Never>?
    private let service     = OpenAIService()
    private let persistence = PersistenceController.shared

    init() { loadSavedRecipes() }

    // MARK: - Photo analysis

    func analyzePhoto(_ image: UIImage) async {
        isAnalyzing   = true
        capturedImage = image
        errorMessage  = nil

        let imageData = compressedJPEG(from: image)
        do {
            let names = try await service.identifyIngredients(imageData: imageData)
            ingredients = names.map { Ingredient(name: $0) }
        } catch {
            errorMessage = error.localizedDescription
        }
        isAnalyzing = false
    }

    // MARK: - Recipe generation

    func generateRecipe() async {
        guard !ingredients.isEmpty else { return }
        isGenerating = true
        recipeText     = ""
        recipeData     = nil
        nutritionData  = nil
        qaThread       = []
        errorMessage   = nil

        let ingredientNames = ingredients.map(\.name)

        generationTask = Task {
            do {
                for try await token in service.generateRecipe(ingredients: ingredientNames) {
                    guard !Task.isCancelled else { break }
                    recipeText += token
                }
                if !Task.isCancelled {
                    parseRecipeJSON()
                    saveCurrentRecipe()
                }
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
            isGenerating = false
        }
        await generationTask?.value
    }

    func cancelGeneration() {
        generationTask?.cancel()
        isGenerating = false
        parseRecipeJSON()
    }

    // MARK: - Cook mode

    func startCookMode() {
        cookSteps        = recipeData?.steps.map(\.text) ?? parseSteps(from: recipeText)
        currentStepIndex = 0
    }

    // MARK: - Q&A with full conversation memory

    func sendFollowUp(_ question: String, image: UIImage? = nil) async {
        let entry = QAEntry(question: question, questionImage: image, answer: "", isStreaming: true)
        qaThread.append(entry)
        let idx = qaThread.count - 1

        let recipeContext: String
        if let rd = recipeData {
            recipeContext = "Recipe: \(rd.name). \(rd.description). Servings: \(rd.servings). Total time: \(rd.totalTime). Ingredients: \(rd.ingredients.map { "\($0.amount) \($0.item)" }.joined(separator: ", ")). Steps: \(rd.steps.map { "\($0.number). \($0.text)" }.joined(separator: " "))"
        } else {
            recipeContext = recipeText
        }

        var messages: [[String: Any]] = [[
            "role": "system",
            "content": "You are a professional chef assistant. \(recipeContext). Answer questions helpfully and conversationally. Remember the full conversation history."
        ]]

        // Full conversation history (memory)
        for i in 0..<(qaThread.count - 1) {
            let prior = qaThread[i]
            if let img = prior.questionImage,
               let jpeg = img.jpegData(compressionQuality: 0.6) {
                let b64 = jpeg.base64EncodedString()
                messages.append(["role": "user", "content": [
                    ["type": "text",       "text": prior.question],
                    ["type": "image_url",  "image_url": ["url": "data:image/jpeg;base64,\(b64)"]]
                ]])
            } else {
                messages.append(["role": "user", "content": prior.question])
            }
            messages.append(["role": "assistant", "content": prior.answer])
        }

        // Current message
        if let img = image, let jpeg = img.jpegData(compressionQuality: 0.6) {
            let b64 = jpeg.base64EncodedString()
            messages.append(["role": "user", "content": [
                ["type": "text",      "text": question],
                ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(b64)"]]
            ]])
        } else {
            messages.append(["role": "user", "content": question])
        }

        do {
            for try await token in service.sendFollowUp(messages: messages, hasImage: image != nil) {
                qaThread[idx].answer += token
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        qaThread[idx].isStreaming = false
    }

    // MARK: - Nutrition

    func fetchNutrition() async {
        guard let rd = recipeData else { return }
        isFetchingNutrition = true
        do {
            nutritionData = try await service.getNutrition(recipe: rd)
        } catch {
            errorMessage = error.localizedDescription
        }
        isFetchingNutrition = false
    }

    // MARK: - Favourites

    func toggleFavourite(_ recipe: Recipe) {
        recipe.isFavourite.toggle()
        try? persistence.container.mainContext.save()
        loadSavedRecipes()
    }

    // MARK: - Q&A management

    func deleteQAEntry(id: UUID) {
        qaThread.removeAll { $0.id == id }
    }

    // MARK: - Persistence

    func saveCurrentRecipe() {
        guard !recipeText.isEmpty else { return }
        let rd = recipeData
        let recipe = Recipe(
            name:        rd?.name ?? parseRecipeName(from: recipeText),
            ingredients: rd?.ingredients.map { "\($0.amount) \($0.item)" } ?? ingredients.map(\.name),
            steps:       rd?.steps.map(\.text) ?? parseSteps(from: recipeText),
            fullText:    recipeText,
            recipeJSON:  recipeText
        )
        persistence.save(recipe)
        loadSavedRecipes()
    }

    func loadSavedRecipes() {
        savedRecipes = (try? persistence.fetchAllRecipes()) ?? []
    }

    // MARK: - JSON parsing

    private func parseRecipeJSON() {
        guard let start = recipeText.firstIndex(of: "{"),
              let end   = recipeText.lastIndex(of: "}")  else { return }
        let jsonString = String(recipeText[start...end])
        guard let data   = jsonString.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(RecipeData.self, from: data) else { return }
        recipeData = parsed
    }

    // MARK: - Parsing helpers (fallback)

    func parseSteps(from text: String) -> [String] {
        let lines   = text.components(separatedBy: .newlines)
        var steps: [String] = []
        let regex   = try? NSRegularExpression(pattern: #"^\d+[\.\)]\s+(.+)"#)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let range = NSRange(trimmed.startIndex..., in: trimmed)
            if let match = regex?.firstMatch(in: trimmed, range: range),
               let cap = Range(match.range(at: 1), in: trimmed) {
                steps.append(String(trimmed[cap]))
            }
        }
        return steps
    }

    private func parseRecipeName(from text: String) -> String {
        for line in text.components(separatedBy: .newlines) {
            let t = line
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "#*_"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty && !t.first!.isNumber { return t }
        }
        return "Untitled Recipe"
    }

    private func compressedJPEG(from image: UIImage, maxBytes: Int = 1_000_000) -> Data {
        var quality: CGFloat = 0.9
        var data = image.jpegData(compressionQuality: quality) ?? Data()
        while data.count > maxBytes && quality > 0.1 {
            quality -= 0.1
            data = image.jpegData(compressionQuality: quality) ?? Data()
        }
        return data
    }
}
