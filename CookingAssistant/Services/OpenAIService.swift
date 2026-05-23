import Foundation
import UIKit

// MARK: - Error types

enum OpenAIError: LocalizedError {
    case invalidAPIKey
    case noIngredientsFound
    case networkError(Error)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey:
            return "Invalid API key. Please check your key in Settings."
        case .noIngredientsFound:
            return "No ingredients detected. Try retaking the photo."
        case .networkError(let e):
            return "Network error: \(e.localizedDescription)"
        case .decodingError:
            return "Failed to parse API response."
        }
    }
}

// MARK: - OpenAIService

final class OpenAIService {

    // MARK: - Private types

    private struct StreamChunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta
        }
        let choices: [Choice]
    }

    private struct ChatResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message
        }
        let choices: [Choice]
    }

    private struct ModelsResponse: Decodable {
        let data: [ModelObject]
        struct ModelObject: Decodable { let id: String }
    }

    // MARK: - Constants

    private let baseURL = "https://api.openai.com/v1"
    private let visionModel = "gpt-4o"
    private let recipeModel = "gpt-4o"
    private let qaModel = "gpt-4o"

    // MARK: - API key resolution

    private var apiKey: String {
        KeychainService.load(key: "openai_api_key") ?? Secrets.openAIKey
    }

    // MARK: - Image compression

    private func compressedJPEG(from image: UIImage, maxBytes: Int = 1_000_000) -> Data {
        var quality: CGFloat = 0.9
        var data = image.jpegData(compressionQuality: quality) ?? Data()
        while data.count > maxBytes && quality > 0.1 {
            quality -= 0.1
            data = image.jpegData(compressionQuality: quality) ?? Data()
        }
        return data
    }

    // MARK: - Request builder

    private func makeRequest(url: URL, body: [String: Any]) throws -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    // MARK: - Public API

    /// Identifies ingredients in the provided image data.
    /// Returns an array of ingredient name strings.
    func identifyIngredients(imageData: Data) async throws -> [String] {
        let base64 = imageData.base64EncodedString()
        let imageURL = "data:image/jpeg;base64,\(base64)"

        let messages: [[String: Any]] = [
            [
                "role": "user",
                "content": [
                    [
                        "type": "text",
                        "text": "Look at this image and identify all the food ingredients visible. Return ONLY a JSON array of ingredient name strings, with no extra text, markdown, or explanation. Example format: [\"eggs\", \"butter\", \"flour\"]. If no ingredients are visible, return an empty array []."
                    ],
                    [
                        "type": "image_url",
                        "image_url": ["url": imageURL]
                    ]
                ] as [[String: Any]]
            ]
        ]

        let body: [String: Any] = [
            "model": visionModel,
            "messages": messages,
            "max_tokens": 300,
            "temperature": 0.2
        ]

        let url = URL(string: "\(baseURL)/chat/completions")!
        let request: URLRequest
        do {
            request = try makeRequest(url: url, body: body)
        } catch {
            throw OpenAIError.networkError(error)
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw OpenAIError.networkError(error)
        }

        if let httpResponse = response as? HTTPURLResponse {
            if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                throw OpenAIError.invalidAPIKey
            }
        }

        guard let chatResponse = try? JSONDecoder().decode(ChatResponse.self, from: data),
              let content = chatResponse.choices.first?.message.content else {
            throw OpenAIError.decodingError
        }

        // Strip any markdown code fences if present
        let cleaned = content
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let jsonData = cleaned.data(using: .utf8),
              let names = try? JSONDecoder().decode([String].self, from: jsonData) else {
            throw OpenAIError.decodingError
        }

        guard !names.isEmpty else {
            throw OpenAIError.noIngredientsFound
        }

        return names
    }

    /// Streams recipe text tokens for the given ingredient list.
    func generateRecipe(ingredients: [String]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                let messages: [[String: Any]] = [
                    [
                        "role": "system",
                        "content": "You are a professional chef. When given a list of ingredients, generate a complete recipe with: a dish name, an ingredient list with quantities, and numbered preparation steps."
                    ],
                    [
                        "role": "user",
                        "content": "I have these ingredients: \(ingredients.joined(separator: ", ")). Please create a recipe."
                    ]
                ]

                let body: [String: Any] = [
                    "model": recipeModel,
                    "messages": messages,
                    "max_tokens": 1500,
                    "temperature": 0.7,
                    "stream": true
                ]

                let url = URL(string: "\(baseURL)/chat/completions")!
                let request: URLRequest
                do {
                    request = try self.makeRequest(url: url, body: body)
                } catch {
                    continuation.finish(throwing: OpenAIError.networkError(error))
                    return
                }

                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)

                    if let httpResponse = response as? HTTPURLResponse {
                        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                            continuation.finish(throwing: OpenAIError.invalidAPIKey)
                            return
                        }
                    }

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        if line == "data: [DONE]" { break }
                        if let data = line.dropFirst(6).data(using: .utf8),
                           let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data),
                           let token = chunk.choices.first?.delta.content {
                            continuation.yield(token)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: OpenAIError.networkError(error))
                }
            }
        }
    }

    /// Streams Q&A follow-up response tokens.
    /// messages: full conversation array of dicts with "role" and "content" keys.
    /// Trims to last 8 messages if estimated token count > 6000.
    func sendFollowUp(messages: [[String: Any]]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                let trimmedMessages = self.trimMessages(messages, maxTokenEstimate: 6000, keepLast: 8)

                let body: [String: Any] = [
                    "model": qaModel,
                    "messages": trimmedMessages,
                    "max_tokens": 600,
                    "temperature": 0.5,
                    "stream": true
                ]

                let url = URL(string: "\(baseURL)/chat/completions")!
                let request: URLRequest
                do {
                    request = try self.makeRequest(url: url, body: body)
                } catch {
                    continuation.finish(throwing: OpenAIError.networkError(error))
                    return
                }

                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)

                    if let httpResponse = response as? HTTPURLResponse {
                        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                            continuation.finish(throwing: OpenAIError.invalidAPIKey)
                            return
                        }
                    }

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        if line == "data: [DONE]" { break }
                        if let data = line.dropFirst(6).data(using: .utf8),
                           let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data),
                           let token = chunk.choices.first?.delta.content {
                            continuation.yield(token)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: OpenAIError.networkError(error))
                }
            }
        }
    }

    /// Validates the API key via GET /v1/models — throws on 401/403.
    func validateAPIKey(_ key: String) async throws {
        let url = URL(string: "\(baseURL)/models")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        let (_, response): (Data, URLResponse)
        do {
            (_, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw OpenAIError.networkError(error)
        }

        if let httpResponse = response as? HTTPURLResponse {
            if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                throw OpenAIError.invalidAPIKey
            }
        }
    }

    // MARK: - Private helpers

    /// Estimates token count as characters / 4 (rough approximation).
    private func estimatedTokenCount(for messages: [[String: Any]]) -> Int {
        let totalChars = messages.reduce(0) { count, message in
            let content = message["content"] as? String ?? ""
            return count + content.count
        }
        return totalChars / 4
    }

    /// Returns messages trimmed to the last `keepLast` entries if token estimate exceeds `maxTokenEstimate`.
    /// Always preserves the system message at index 0 if present.
    private func trimMessages(
        _ messages: [[String: Any]],
        maxTokenEstimate: Int,
        keepLast: Int
    ) -> [[String: Any]] {
        guard estimatedTokenCount(for: messages) > maxTokenEstimate else {
            return messages
        }

        // Separate system message (if any) from the rest
        var systemMessages: [[String: Any]] = []
        var conversationMessages: [[String: Any]] = []

        for message in messages {
            if (message["role"] as? String) == "system" {
                systemMessages.append(message)
            } else {
                conversationMessages.append(message)
            }
        }

        // Keep only the last `keepLast` non-system messages
        let trimmed = conversationMessages.suffix(keepLast)
        return systemMessages + trimmed
    }
}
