---
name: implement-feature
description: Scaffold the full MVVM stack for a CookingAssistant SRS feature (F-01 through F-11). Use when starting a new feature from scratch or when the user says "implement F-0X".
---

You are implementing a feature for the AI-Powered Cooking Assistant iOS app. Follow this exact process:

## 1. Identify the feature

The user will provide a feature ID (e.g. F-01, F-04) or a description. Map it to the SRS section:

- F-01 / F-02: Camera capture + GPT-4o ingredient detection → `CameraView`, `OpenAIService.identifyIngredients`
- F-03: Ingredient review (edit detected list) → `IngredientsView`
- F-04 / F-05: Streaming recipe generation + display → `OpenAIService.generateRecipe`, `RecipeView`
- F-06: Cook Mode (step-by-step text) → `CookModeView`, `CookingViewModel.startCookMode/parseSteps`
- F-07: Text follow-up Q&A → `RecipeView` + `CookModeView` text input, `OpenAIService.sendFollowUp`
- F-08: Recipe save → `PersistenceController` + Core Data write on stream completion
- F-09: Recipe history → history list view + `PersistenceController` fetch
- F-10: API key onboarding → `OnboardingView`, Keychain write, validation call to OpenAI models endpoint
- F-11: Settings → `SettingsView` (cuisine style, dietary restrictions, Cook Mode text size, delete all data)

## 2. Scaffold in layer order

Always create/modify files in this order to avoid forward-reference errors:

1. **Models** (`New Group/CookingAssistant/Models/`) — new Swift value types if needed
2. **Services** (`New Group/CookingAssistant/Services/OpenAIService.swift`) — new method(s) for API calls
3. **ViewModel** (`New Group/CookingAssistant/ViewModels/CookingViewModel.swift`) — `@Published` state + methods that call the service
4. **View** (`New Group/CookingAssistant/Views/`) — SwiftUI struct bound to the ViewModel

## 3. Implementation rules

- ViewModels are `@MainActor ObservableObject`. Views use `@StateObject` or `@ObservedObject`.
- Services return `AsyncThrowingStream<String, Error>` for streaming calls, `throws` for one-shot calls.
- All API calls in `do/catch`; set an `errorMessage: String?` `@Published` var and show it in the View.
- Images: compress to JPEG ≤ 1 MB, Base64-encode in memory only — never write to disk.
- Cook Mode: set `UIApplication.shared.isIdleTimerDisabled = true` on appear, `false` on disappear.
- Camera permission: request on `CameraView` appear, not at app launch.

## 4. Check acceptance criteria

After scaffolding, list each acceptance criterion from the SRS for this feature and mark each ✓ or ✗.
Call out any criterion that is not yet met and explain what's missing.

## 5. Do not over-build

Only implement what the SRS acceptance criteria require for the given feature ID. Do not add features from other feature IDs unless explicitly requested.
