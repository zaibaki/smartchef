# Gemini Stream Skill

This skill handles implementing or debugging Gemini API calls in `GeminiService.swift`.

## Vision (Ingredient Detection)

Endpoint: `POST https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent`

Body:
```json
{
  "contents": [{
    "parts": [
      {"text": "Identify ingredients..."},
      {"inline_data": {"mime_type": "image/jpeg", "data": "BASE64"}}
    ]
  }]
}
```

## Streaming (Recipe / Q&A)

Endpoint: `POST https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:streamGenerateContent?alt=sse`

Parse the SSE stream: `data: { ... }`.
Extract content from `candidates[0].content.parts[0].text`.
Combine tokens in the ViewModels.
