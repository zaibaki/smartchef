# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

AI-Powered Cooking Assistant — iOS 17.6+, SwiftUI, Swift Concurrency (async/await, AsyncThrowingStream).
AI backend: OpenAI GPT-4o (vision + streaming text). No server-side backend — all AI is delegated to the OpenAI API over HTTPS.

## Architecture

Strict MVVM:
- **Views** — declarative SwiftUI structs, no business logic
- **ViewModels** — `@MainActor ObservableObject` classes, own all state and business logic
- **Services** — wrap external API calls, return `AsyncThrowingStream` or `throws` Swift types
- **Persistence** — accessed only through `PersistenceController` singleton

Central ViewModel is `CookingViewModel` — treat it as the single state machine for the full cooking flow.

## Source layout

The Xcode group is named `"New Group"` — the actual source path on disk is:

```
New Group/CookingAssistant/
├── App/CookingAssistantApp.swift
├── Services/OpenAIService.swift        # all OpenAI calls
├── ViewModels/CookingViewModel.swift   # @MainActor central state
├── Views/
│   ├── CameraView.swift
│   ├── IngredientsView.swift
│   ├── RecipeView.swift
│   └── CookModeView.swift
├── Models/
│   ├── Recipe.swift
│   ├── Ingredient.swift
│   └── QAEntry.swift
└── Persistence/PersistenceController.swift
```

When creating new files, place them under `New Group/CookingAssistant/<layer>/`.

## Persistence

Use **SwiftData** (`@Model` macro) — not Core Data. The SRS references Core Data but we use SwiftData.
Set `isExcludedFromBackup = true` on the persistent store URL — recipes must not sync to iCloud in v1.0.

## OpenAI API

All calls go through `OpenAIService`. Parameters per call type:

| Call | model | max_tokens | temperature | stream |
|------|-------|-----------|-------------|--------|
| Ingredient detection (vision) | gpt-4o | 300 | 0.2 | false |
| Recipe generation | gpt-4o | 1500 | 0.7 | true |
| Follow-up Q&A | gpt-4o | 600 | 0.5 | true |

Q&A context: trim conversation to last 8 turns before sending if estimated token count exceeds 6000.

Image prep: compress to JPEG, enforce max 1 MB before Base64-encoding. Images must never be written to disk — keep in memory only for the duration of the API call.

## API key

During development: store the key in `Secrets.swift` (this file is gitignored — never commit it).

```swift
// Secrets.swift — gitignored
enum Secrets {
    static let openAIKey = "sk-..."
}
```

In production (F-10): store exclusively in iOS Keychain with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. Never store in UserDefaults, plist, or any plaintext file.

## Cook Mode

- Parse numbered steps from recipe text using numbered line detection (e.g. `^\d+\.`)
- Set `UIApplication.shared.isIdleTimerDisabled = true` on enter, restore to `false` on exit
- Minimum 22pt font for step text
- Text input for follow-up Q&A must be accessible from both `RecipeView` and `CookModeView`

## Camera

Use `AVCaptureSession`. Request camera permission only when `CameraView` first appears — not at app launch. No microphone permission (SRS v1.1 removed voice; Cook Mode is text-only with manual navigation).

## Non-functional constraints

- All API calls wrapped in `do/catch`; surface user-visible retry prompts on failure
- Streaming: preserve partial text if SSE stream drops; show Retry option
- No analytics SDK or third-party tracking in v1.0
- No force-push to `main`

## Git conventions

- Branches: `feature/<name>`, `fix/<name>`
- Commits: conventional format — `feat:`, `fix:`, `chore:`, `refactor:`
- One logical change per commit

## Secrets.swift gitignore

Add `Secrets.swift` to `.gitignore` if not already present.
