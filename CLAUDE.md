# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

AI-Powered Cooking Assistant — iOS 17.6+, SwiftUI, Swift Concurrency (async/await, AsyncThrowingStream).
AI backend: Google Gemini 1.5 Flash (vision + streaming text). No server-side backend — all AI is delegated to the Google Gemini API over HTTPS.

## Architecture

Strict MVVM with "Chef's Canvas" design system:
- **Views** — declarative SwiftUI structs, minimalist design, serif typography
- **ViewModels** — `@MainActor ObservableObject` classes, own all state and business logic
- **Services** — wrap external API calls, return `AsyncThrowingStream` or `throws` Swift types
- **Persistence** — accessed only through `PersistenceController` singleton

Central ViewModel is `CookingViewModel` — treat it as the single state machine for the full cooking flow.

## Source layout

The actual source path on disk is:

```
CookingAssistant/
├── App/CookingAssistantApp.swift
├── Services/GeminiService.swift        # all Gemini calls
├── ViewModels/CookingViewModel.swift   # @MainActor central state
├── Views/
│   ├── AppTheme.swift                  # design system constants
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

## Persistence

Use **SwiftData** (`@Model` macro).
Set `isExcludedFromBackup = true` on the persistent store URL.

## Gemini API

All calls go through `GeminiService`. 

API base: `https://generativelanguage.googleapis.com/v1` (v1, not v1beta — 1.5 models are 404 on v1beta)

| Call | model | max_tokens | temperature | stream |
|------|-------|-----------|-------------|--------|
| Ingredient detection (vision) | gemini-1.5-flash-002 | 300 | 0.2 | false |
| Recipe generation | gemini-1.5-flash-002 | 1500 | 0.7 | true |
| Follow-up Q&A | gemini-1.5-flash-002 | 600 | 0.5 | true |

## API key

During development: store the key in `Secrets.swift` (this file is gitignored — never commit it).

```swift
// Secrets.swift — gitignored
enum Secrets {
    static let geminiKey = "AIza..."
}
```

In production: store exclusively in iOS Keychain.

## Cook Mode

- Distraction-free, full-screen reading.
- Swipe-based navigation or subtle arrows.
- Minimalist progress bar at the top.

## Non-functional constraints

- All API calls wrapped in `do/catch` with descriptive `GeminiError` types.
- No analytics SDK or third-party tracking in v1.0.
- No force-push to `main`.

## Git conventions

- Branches: `feature/<name>`, `fix/<name>`
- Commits: conventional format — `feat:`, `fix:`, `chore:`, `refactor:`
- One logical change per commit

## Secrets.swift gitignore

Add `Secrets.swift` to `.gitignore` if not already present.
