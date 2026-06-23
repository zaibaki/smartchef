import Foundation
import UIKit

// MARK: - Error types

enum GeminiError: LocalizedError {
    case invalidAPIKey
    case noIngredientsFound
    case quotaExceeded(String)
    case networkError(Error)
    case decodingError(String)
    case safetyBlock

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey:
            return "Invalid API key. Please check your key in Onboarding."
        case .noIngredientsFound:
            return "No ingredients detected. Try a clearer photo."
        case .quotaExceeded(let detail):
            return "Rate limit reached. Wait a moment and try again.\n\(detail)"
        case .networkError(let e):
            return "Connection error: \(e.localizedDescription)"
        case .decodingError(let context):
            return "Failed to parse AI response: \(context)"
        case .safetyBlock:
            return "The AI response was blocked by safety filters. Try a different request."
        }
    }
}

// MARK: - GeminiService

final class GeminiService {

    // MARK: - Constants

    private let baseURL = "https://generativelanguage.googleapis.com/v1"
    private let modelName = "gemini-1.5-flash-002"

    // MARK: - API key resolution

    private var apiKey: String {
        KeychainService.load(key: "gemini_api_key") ?? Secrets.geminiKey
    }

    // MARK: - Public API

    /// Identifies ingredients in the provided image data using Gemini 1.5 Flash.
    func identifyIngredients(imageData: Data) async throws -> [String] {
        let base64 = imageData.base64EncodedString()
        print("DEBUG: Sending image to Gemini for ingredient detection...")
        
        let body: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": "Identify all food ingredients in this image. Return ONLY a JSON array of strings, e.g. [\"tomato\", \"basil\"]. No other text."],
                        ["inline_data": ["mime_type": "image/jpeg", "data": base64]]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.2,
                "maxOutputTokens": 300
            ]
        ]

        let url = URL(string: "\(baseURL)/models/\(modelName):generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        
        try handleStatusErrors(response, data: data)

        // Parse non-streaming response
        struct Response: Decodable {
            struct Candidate: Decodable {
                struct Content: Decodable {
                    struct Part: Decodable { let text: String? }
                    let parts: [Part]
                }
                let content: Content
            }
            let candidates: [Candidate]
        }

        guard let result = try? JSONDecoder().decode(Response.self, from: data),
              let rawText = result.candidates.first?.content.parts.first?.text else {
            print("DEBUG: Gemini response missing text parts")
            throw GeminiError.decodingError("Missing text in response parts")
        }

        print("DEBUG: Gemini raw response: \(rawText)")

        // Clean text (remove markdown code fences if Gemini ignores instruction)
        let cleanedText = rawText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let jsonData = cleanedText.data(using: .utf8),
              let names = try? JSONDecoder().decode([String].self, from: jsonData) else {
            print("DEBUG: Failed to decode JSON array from Gemini: \(cleanedText)")
            throw GeminiError.decodingError("Invalid JSON array format")
        }

        print("DEBUG: Successfully detected \(names.count) ingredients")
        if names.isEmpty { throw GeminiError.noIngredientsFound }
        return names
    }

    /// Streams recipe text tokens using Gemini 1.5 Flash.
    func generateRecipe(ingredients: [String]) -> AsyncThrowingStream<String, Error> {
        let prompt = "I have these ingredients: \(ingredients.joined(separator: ", ")). Generate a complete recipe with a name, quantities, and numbered steps."
        let systemInstruction = "You are a professional chef. Format the response beautifully."
        
        return streamContent(prompt: prompt, systemInstruction: systemInstruction)
    }

    /// Streams Q&A follow-up response tokens.
    func sendFollowUp(messages: [[String: Any]]) -> AsyncThrowingStream<String, Error> {
        // Map OpenAI-style messages to Gemini format
        var contents: [[String: Any]] = []
        for msg in messages {
            let role = (msg["role"] as? String) == "user" ? "user" : "model"
            let text = msg["content"] as? String ?? ""
            contents.append([
                "role": role,
                "parts": [["text": text]]
            ])
        }

        let url = URL(string: "\(baseURL)/models/\(modelName):streamGenerateContent?alt=sse&key=\(apiKey)")!
        return streamRequest(url: url, body: ["contents": contents])
    }

    /// Validates the API key via models/list and logs available model names.
    func validateAPIKey(_ key: String) async throws {
        let url = URL(string: "\(baseURL)/models?key=\(key)")!
        let request = URLRequest(url: url)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleStatusErrors(response, data: data)

        struct ModelList: Decodable {
            struct Model: Decodable { let name: String }
            let models: [Model]
        }
        if let list = try? JSONDecoder().decode(ModelList.self, from: data) {
            let names = list.models.map(\.name).joined(separator: "\n  ")
            print("DEBUG: Available models for this key:\n  \(names)")
        }
    }

    // MARK: - Private Helpers

    private func streamContent(prompt: String, systemInstruction: String) -> AsyncThrowingStream<String, Error> {
        let body: [String: Any] = [
            "contents": [
                ["role": "user", "parts": [["text": prompt]]]
            ],
            "system_instruction": [
                "parts": [["text": systemInstruction]]
            ],
            "generationConfig": [
                "temperature": 0.7,
                "maxOutputTokens": 1500
            ]
        ]
        
        let url = URL(string: "\(baseURL)/models/\(modelName):streamGenerateContent?alt=sse&key=\(apiKey)")!
        return streamRequest(url: url, body: body)
    }

    private func streamRequest(url: URL, body: [String: Any]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: body)

                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                        var body = ""
                        for try await line in bytes.lines { body += line; if body.count > 500 { break } }
                        print("DEBUG: Gemini stream error \(http.statusCode): \(body)")
                        if http.statusCode == 429 { throw GeminiError.quotaExceeded(body) }
                        throw GeminiError.decodingError("HTTP \(http.statusCode): \(body)")
                    }

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let jsonStr = line.dropFirst(6)
                        if jsonStr.isEmpty { continue }

                        struct Chunk: Decodable {
                            struct Candidate: Decodable {
                                struct Content: Decodable {
                                    struct Part: Decodable { let text: String? }
                                    let parts: [Part]
                                }
                                let content: Content
                            }
                            let candidates: [Candidate]
                        }

                        if let data = jsonStr.data(using: .utf8),
                           let chunk = try? JSONDecoder().decode(Chunk.self, from: data),
                           let token = chunk.candidates.first?.content.parts.first?.text {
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

    private func handleStatusErrors(_ response: URLResponse, data: Data?) throws {
        guard let http = response as? HTTPURLResponse else { return }
        if http.statusCode == 200 { return }
        
        let apiErrorMessage = data.flatMap { String(data: $0, encoding: .utf8) } ?? "Status \(http.statusCode)"
        print("DEBUG: Gemini API Error (\(http.statusCode)): \(apiErrorMessage)")

        if http.statusCode == 400 || http.statusCode == 401 || http.statusCode == 403 {
            throw GeminiError.decodingError("Invalid API Key or Region: \(apiErrorMessage)")
        }
        if http.statusCode == 429 {
            let detail = data.flatMap { String(data: $0, encoding: .utf8) } ?? "No details"
            print("DEBUG: Gemini 429 body: \(detail)")
            throw GeminiError.quotaExceeded(detail)
        }
        
        throw GeminiError.decodingError(apiErrorMessage)
    }
}
