---
name: openai-stream
description: Implement or debug an OpenAI API call in OpenAIService.swift — vision (ingredient detection), streaming SSE recipe generation, or follow-up Q&A. Use when adding a new OpenAI call or fixing one that isn't streaming correctly.
---

You are implementing or fixing an OpenAI API call in `New Group/CookingAssistant/Services/OpenAIService.swift`.

## Call types and parameters

### Vision — ingredient detection (non-streaming)
```
POST https://api.openai.com/v1/chat/completions
model: gpt-4o
max_tokens: 300
temperature: 0.2
stream: false
messages:
  - role: system, content: "You are a kitchen assistant. Identify all visible ingredients..."
  - role: user, content: [{ type: image_url, image_url: { url: "data:image/jpeg;base64,<BASE64>" } },
                          { type: text, text: "List ingredients as a JSON array of strings." }]
```
Parse `choices[0].message.content` — expect a JSON array of strings.

### Recipe generation (streaming SSE)
```
POST https://api.openai.com/v1/chat/completions
model: gpt-4o
max_tokens: 1500
temperature: 0.7
stream: true
messages:
  - role: system, content: "You are a professional chef..."
  - role: user, content: "I have these ingredients: <list>. Create a recipe with: dish name, ingredients with quantities, numbered steps."
```

### Follow-up Q&A (streaming SSE)
```
model: gpt-4o, max_tokens: 600, temperature: 0.5, stream: true
messages: full conversation array (system + recipe + prior Q&A + new user question)
```
Trim to last 8 turns if estimated token count > 6000.

## Streaming implementation pattern

Use `URLSession` bytes stream + `AsyncThrowingStream`:

```swift
func generateRecipe(ingredients: [String]) -> AsyncThrowingStream<String, Error> {
    AsyncThrowingStream { continuation in
        Task {
            do {
                var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
                request.httpMethod = "POST"
                request.setValue("Bearer \(Secrets.openAIKey)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: body)

                let (bytes, _) = try await URLSession.shared.bytes(for: request)
                for try await line in bytes.lines {
                    guard line.hasPrefix("data: "),
                          let data = line.dropFirst(6).data(using: .utf8),
                          let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data),
                          let token = chunk.choices.first?.delta.content
                    else { continue }
                    if line == "data: [DONE]" { break }
                    continuation.yield(token)
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }
}
```

## Structs to decode SSE chunks

```swift
struct StreamChunk: Decodable {
    struct Choice: Decodable {
        struct Delta: Decodable { let content: String? }
        let delta: Delta
    }
    let choices: [Choice]
}
```

## Common mistakes to check

1. `data: [DONE]` line will fail JSON decoding — guard against it before decoding.
2. Image JPEG must be ≤ 1 MB before Base64. Compress with `jpegData(compressionQuality:)` in a loop.
3. Never write image data to disk — keep it in memory for the API call lifecycle only.
4. Authorization header: `Bearer <key>`, not `Token <key>`.
5. For Q&A, always include the full recipe text in the conversation array — do not summarize it.
