---
name: verify-srs
description: Check a feature's implementation against the SRS acceptance criteria and flag gaps or deviations. Use after implementing a feature or when asked to review compliance.
---

You are checking the implementation of one or more features of the CookingAssistant app against the SRS acceptance criteria.

## Process

### 1. Identify the feature(s) to check

The user will specify a feature ID (F-01 through F-11) or a description. If unspecified, check all implemented features.

### 2. Read the implementation

Read the relevant files:
- `New Group/CookingAssistant/Services/OpenAIService.swift`
- `New Group/CookingAssistant/ViewModels/CookingViewModel.swift`
- `New Group/CookingAssistant/Views/<relevant view>.swift`
- `New Group/CookingAssistant/Models/<relevant model>.swift`
- `New Group/CookingAssistant/Persistence/PersistenceController.swift`

### 3. Check each criterion

For each feature, evaluate these acceptance criteria:

**F-01 / F-02 — Camera + Ingredient Detection**
- [ ] Camera preview launches within 1s of opening the app
- [ ] Captured JPEG does not exceed 1 MB before Base64 encoding
- [ ] GPT-4o returns a valid JSON array of ingredient strings
- [ ] API errors show a user-facing message and return to the camera screen
- [ ] Detected ingredients appear in a scrollable list

**F-03 — Ingredient Review**
- [ ] User can delete any detected ingredient
- [ ] User can add a custom ingredient via a text field
- [ ] "Generate Recipe" button is disabled when the list is empty
- [ ] All edits persist until the user navigates back

**F-04 / F-05 — Streaming Recipe Generation + Display**
- [ ] First token renders within 3s of tapping "Generate Recipe"
- [ ] Recipe text updates incrementally (typewriter effect) without jank
- [ ] Completed recipe includes: dish name, ingredient list with quantities, ≥3 numbered steps
- [ ] User can cancel streaming via a "Stop" button

**F-06 — Cook Mode**
- [ ] Steps parsed via numbered line detection (`^\d+\.`)
- [ ] Steps displayed in ≥22pt font
- [ ] Next/Back buttons or horizontal swipe navigates between steps
- [ ] "Step X of Y" progress indicator shown
- [ ] `UIApplication.shared.isIdleTimerDisabled = true` while in Cook Mode
- [ ] Exit button visible at all times

**F-07 — Text Follow-up Q&A**
- [ ] Text input accessible from both RecipeView and CookModeView
- [ ] Full recipe text included in conversation context
- [ ] Response streams token-by-token
- [ ] Multiple Q&A turns supported in one session
- [ ] Q&A thread preserved when navigating between RecipeView and CookModeView

**F-08 — Recipe Save**
- [ ] Recipe persisted to SwiftData on stream completion
- [ ] SwiftData store has `isExcludedFromBackup = true`

**F-09 — Recipe History**
- [ ] Saved recipes browsable in a list
- [ ] Tapping a recipe opens it in RecipeView

**F-10 — API Key Onboarding**
- [ ] Key stored in Keychain with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`
- [ ] Key never stored in UserDefaults or plist
- [ ] Validation call completes within 5s with success/failure feedback
- [ ] Key updatable/deletable from Settings

**Security / Privacy (non-functional)**
- [ ] Images never written to disk
- [ ] No third-party analytics SDK
- [ ] Camera permission requested on CameraView appear, not at launch
- [ ] No Microphone permission in Info.plist

### 4. Report

Output a checklist per feature:
- ✓ for passing criteria
- ✗ for failing or missing criteria, with the specific file and line (or "not implemented") 
- ⚠ for criteria that cannot be verified from static code alone (e.g., timing, visual jank)

End with a prioritised list of gaps to fix, ordered by SRS priority (Must Have → Should Have → Nice to Have).
