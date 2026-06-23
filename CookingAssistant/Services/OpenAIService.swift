import Foundation
import UIKit

// MARK: - Error types

enum OpenAIError: LocalizedError {
    case invalidAPIKey
    case noIngredientsFound
    case networkError(Error)
    case decodingError(String)
    case rateLimited

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey:        return "Invalid API key. Please update Secrets.swift."
        case .noIngredientsFound:   return "No ingredients detected. Try a clearer photo."
        case .networkError(let e):  return "Connection error: \(e.localizedDescription)"
        case .decodingError(let c): return "Failed to parse AI response: \(c)"
        case .rateLimited:          return "Rate limit reached. Wait a moment and try again."
        }
    }
}

// MARK: - OpenAIService (Groq backend)

final class OpenAIService {

    private let baseURL     = "https://api.groq.com/openai/v1"
    private let visionModel = "meta-llama/llama-4-scout-17b-16e-instruct"
    private let textModel   = "llama-3.3-70b-versatile"

    private var apiKey: String {
        KeychainService.load(key: "groq_api_key") ?? Secrets.groqKey
    }

    // MARK: - Ingredient detection (vision)

    func identifyIngredients(imageData: Data) async throws -> [String] {
        let base64 = imageData.base64EncodedString()
        let body: [String: Any] = [
            "model": visionModel,
            "max_tokens": 300,
            "temperature": 0.2,
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "text",
                     "text": "Identify all food ingredients in this image. Return ONLY a JSON array of strings, e.g. [\"tomato\",\"basil\"]. No other text."],
                    ["type": "image_url",
                     "image_url": ["url": "data:image/jpeg;base64,\(base64)"]]
                ]
            ]]
        ]
        let (data, response) = try await post(path: "/chat/completions", body: body)
        try checkStatus(response, data: data)

        struct Response: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable { let content: String? }
                let message: Message
            }
            let choices: [Choice]
        }
        guard let result = try? JSONDecoder().decode(Response.self, from: data),
              let raw = result.choices.first?.message.content else {
            throw OpenAIError.decodingError("Missing content in response")
        }
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let jsonData = cleaned.data(using: .utf8),
              let names = try? JSONDecoder().decode([String].self, from: jsonData) else {
            throw OpenAIError.decodingError("Invalid JSON array: \(cleaned)")
        }
        if names.isEmpty { throw OpenAIError.noIngredientsFound }
        return names
    }

    // MARK: - Recipe generation (streaming JSON)

    func generateRecipe(ingredients: [String]) -> AsyncThrowingStream<String, Error> {
        let list = ingredients.joined(separator: ", ")
        let prompt = """
        Create a recipe using these ingredients: \(list).

        Return ONLY valid JSON with no markdown fences, no extra text, exactly this shape:
        {
          "name": "Recipe Name",
          "description": "One sentence appetising description",
          "servings": "4",
          "prepTime": "10 min",
          "cookTime": "20 min",
          "totalTime": "30 min",
          "difficulty": "Easy",
          "ingredients": [
            {"amount": "2 cups", "item": "ingredient name"}
          ],
          "steps": [
            {"number": 1, "text": "Full step instruction."}
          ],
          "tips": ["Optional helpful tip"]
        }
        """
        let body: [String: Any] = [
            "model": textModel,
            "max_tokens": 1500,
            "temperature": 0.7,
            "stream": true,
            "messages": [
                ["role": "system", "content": "You are a professional chef. Always respond with valid JSON only."],
                ["role": "user",   "content": prompt]
            ]
        ]
        return streamCompletion(body: body)
    }

    // MARK: - Follow-up Q&A (streaming, with optional image)

    func sendFollowUp(messages: [[String: Any]], hasImage: Bool = false) -> AsyncThrowingStream<String, Error> {
        let trimmed = messages.count > 20 ? Array(messages.suffix(20)) : messages
        let body: [String: Any] = [
            "model": hasImage ? visionModel : textModel,
            "max_tokens": 600,
            "temperature": 0.5,
            "stream": true,
            "messages": trimmed
        ]
        return streamCompletion(body: body)
    }

    // MARK: - Nutrition (non-streaming JSON)

    func getNutrition(recipe: RecipeData) async throws -> NutritionData {
        let ingredientList = recipe.ingredients.map { "\($0.amount) \($0.item)" }.joined(separator: ", ")
        let prompt = """
        Estimate nutrition per serving for a recipe called "\(recipe.name)" (serves \(recipe.servings)) with ingredients: \(ingredientList).
        Return ONLY valid JSON, no markdown:
        {"calories":450,"protein":"28g","carbs":"35g","fat":"18g","fiber":"4g","note":"Per serving, estimated"}
        """
        let body: [String: Any] = [
            "model": textModel,
            "max_tokens": 150,
            "temperature": 0.1,
            "messages": [
                ["role": "system", "content": "You are a nutritionist. Always respond with valid JSON only."],
                ["role": "user",   "content": prompt]
            ]
        ]
        let (data, response) = try await post(path: "/chat/completions", body: body)
        try checkStatus(response, data: data)

        struct Resp: Decodable {
            struct Choice: Decodable {
                struct Msg: Decodable { let content: String? }
                let message: Msg
            }
            let choices: [Choice]
        }
        guard let raw = (try? JSONDecoder().decode(Resp.self, from: data))?.choices.first?.message.content else {
            throw OpenAIError.decodingError("No content")
        }
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let jsonData = cleaned.data(using: .utf8),
              let nutrition = try? JSONDecoder().decode(NutritionData.self, from: jsonData) else {
            throw OpenAIError.decodingError("Invalid nutrition JSON: \(cleaned)")
        }
        return nutrition
    }

    // MARK: - Key validation

    func validateAPIKey(_ key: String) async throws {
        var request = URLRequest(url: URL(string: "\(baseURL)/models")!)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        try checkStatus(response, data: data)
    }

    // MARK: - Private helpers

    private func post(path: String, body: [String: Any]) async throws -> (Data, URLResponse) {
        var request = URLRequest(url: URL(string: baseURL + path)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await URLSession.shared.data(for: request)
    }

    private func streamCompletion(body: [String: Any]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    var request = URLRequest(url: URL(string: "\(baseURL)/chat/completions")!)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                    request.httpBody = try JSONSerialization.data(withJSONObject: body)

                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                        var errBody = ""
                        for try await line in bytes.lines { errBody += line; if errBody.count > 500 { break } }
                        print("DEBUG: Groq stream error \(http.statusCode): \(errBody)")
                        throw OpenAIError.decodingError("HTTP \(http.statusCode)")
                    }

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let payload = line.dropFirst(6)
                        if payload == "[DONE]" { break }

                        struct Chunk: Decodable {
                            struct Choice: Decodable {
                                struct Delta: Decodable { let content: String? }
                                let delta: Delta
                            }
                            let choices: [Choice]
                        }
                        if let data = payload.data(using: .utf8),
                           let chunk = try? JSONDecoder().decode(Chunk.self, from: data),
                           let token = chunk.choices.first?.delta.content {
                            continuation.yield(token)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func checkStatus(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse, http.statusCode != 200 else { return }
        let body = String(data: data, encoding: .utf8) ?? "Status \(http.statusCode)"
        print("DEBUG: Groq API Error (\(http.statusCode)): \(body)")
        switch http.statusCode {
        case 401, 403: throw OpenAIError.invalidAPIKey
        case 429:      throw OpenAIError.rateLimited
        default:       throw OpenAIError.decodingError(body)
        }
    }
}
