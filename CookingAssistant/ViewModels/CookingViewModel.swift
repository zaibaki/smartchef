import Foundation
import UIKit
import Observation

@Observable
@MainActor
final class CookingViewModel {

    // MARK: - Observable properties

    var capturedImage: UIImage? = nil
    var ingredients: [Ingredient] = []
    var isAnalyzing = false
    var recipeText = ""
    var isGenerating = false
    var cookSteps: [String] = []
    var currentStepIndex = 0
    var qaThread: [QAEntry] = []
    var errorMessage: String? = nil
    var savedRecipes: [Recipe] = []

    // MARK: - Private state

    private var generationTask: Task<Void, Never>?
    private let service = OpenAIService()
    private let persistence = PersistenceController.shared

    // MARK: - Init

    init() {
        loadSavedRecipes()
    }

    // MARK: - Photo analysis

    /// Compresses the image and sends it to the vision API to identify ingredients.
    func analyzePhoto(_ image: UIImage) async {
        isAnalyzing = true
        capturedImage = image
        errorMessage = nil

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

    /// Streams a recipe from the API based on current ingredients.
    func generateRecipe() async {
        guard !ingredients.isEmpty else { return }

        isGenerating = true
        recipeText = ""
        errorMessage = nil

        let ingredientNames = ingredients.map(\.name)

        generationTask = Task {
            do {
                for try await token in service.generateRecipe(ingredients: ingredientNames) {
                    guard !Task.isCancelled else { break }
                    recipeText += token
                }
                if !Task.isCancelled {
                    saveCurrentRecipe()
                }
            } catch {
                if !Task.isCancelled {
                    errorMessage = error.localizedDescription
                }
            }
            isGenerating = false
        }

        await generationTask?.value
    }

    /// Cancels an in-flight recipe generation stream.
    func cancelGeneration() {
        generationTask?.cancel()
        isGenerating = false
    }

    // MARK: - Cook mode

    /// Parses the current recipe text into numbered steps and enters cook mode.
    func startCookMode() {
        cookSteps = parseSteps(from: recipeText)
        currentStepIndex = 0
    }

    // MARK: - Q&A

    /// Sends a follow-up question about the current recipe and streams the answer.
    func sendFollowUp(_ question: String) async {
        // Append a new entry for this question (answer starts empty, streaming = true)
        let entry = QAEntry(question: question, answer: "", isStreaming: true)
        qaThread.append(entry)
        let entryIndex = qaThread.count - 1

        // Build the messages array
        var messages: [[String: Any]] = []

        // System context
        messages.append([
            "role": "system",
            "content": "You are a helpful cooking assistant. Answer questions about the recipe concisely and accurately."
        ])

        // Provide the full recipe as assistant knowledge
        if !recipeText.isEmpty {
            messages.append([
                "role": "assistant",
                "content": recipeText
            ])
        }

        // Add prior Q&A pairs (excluding the new entry we just appended)
        for i in 0..<(qaThread.count - 1) {
            let prior = qaThread[i]
            messages.append(["role": "user", "content": prior.question])
            if !prior.answer.isEmpty {
                messages.append(["role": "assistant", "content": prior.answer])
            }
        }

        // Append the new question
        messages.append(["role": "user", "content": question])

        // Stream the response
        do {
            for try await token in service.sendFollowUp(messages: messages) {
                qaThread[entryIndex].answer += token
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        qaThread[entryIndex].isStreaming = false
    }

    // MARK: - Persistence

    /// Saves the current recipe text to the SwiftData store.
    func saveCurrentRecipe() {
        guard !recipeText.isEmpty else { return }

        let name = parseRecipeName(from: recipeText)
        let steps = parseSteps(from: recipeText)
        let ingredientNames = ingredients.map(\.name)

        let recipe = Recipe(
            name: name,
            ingredients: ingredientNames,
            steps: steps,
            fullText: recipeText
        )
        persistence.save(recipe)
        loadSavedRecipes()
    }

    /// Loads all saved recipes from the SwiftData store.
    func loadSavedRecipes() {
        savedRecipes = (try? persistence.fetchAllRecipes()) ?? []
    }

    // MARK: - Parsing helpers

    /// Parses numbered steps from recipe text.
    /// Matches lines beginning with a digit followed by . or ) and whitespace.
    func parseSteps(from text: String) -> [String] {
        let lines = text.components(separatedBy: .newlines)
        var steps: [String] = []

        // Regex: one or more digits, then '.' or ')', then one or more whitespace chars, then content
        let pattern = #"^\d+[\.\)]\s+(.+)"#
        let regex = try? NSRegularExpression(pattern: pattern)

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            let range = NSRange(trimmed.startIndex..., in: trimmed)
            if let match = regex?.firstMatch(in: trimmed, range: range),
               let captureRange = Range(match.range(at: 1), in: trimmed) {
                steps.append(String(trimmed[captureRange]))
            }
        }

        return steps
    }

    /// Finds the recipe name: the first non-empty line that does not start with a digit.
    private func parseRecipeName(from text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "#*_"))
                .trimmingCharacters(in: .whitespacesAndNewlines)

            guard !trimmed.isEmpty else { continue }
            guard !trimmed.first!.isNumber else { continue }
            return trimmed
        }
        return "Untitled Recipe"
    }

    // MARK: - Image compression (inline helper)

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
