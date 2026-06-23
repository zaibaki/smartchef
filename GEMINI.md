# Gemini CLI - Cooking Assistant (Revamped)

This project is an AI-powered iOS Cooking Assistant that uses Google Gemini for vision-based ingredient detection and recipe generation.

## Project Overview

- **Platform:** iOS 17.6+
- **Frameworks:** SwiftUI, SwiftData, Swift Concurrency
- **AI Backend:** **Google Gemini 1.5 Flash** (Vision, Streaming Text, Chat)
- **Architecture:** Strict MVVM
  - **Design System:** "Chef's Canvas" (Minimalist & Elegant) defined in `AppTheme.swift`.
  - **Service:** `GeminiService.swift` handles all AI communication using REST.

## Getting Started

### Prerequisites

- Xcode 15.0+
- iOS 17.6+ SDK
- **Google Gemini API Key** (Get one at [Google AI Studio](https://aistudio.google.com/app/apikey))

### Configuration

1. **Secrets:** Create a file named `Secrets.swift` in the `CookingAssistant/` directory.
   ```swift
   enum Secrets {
       static let geminiKey = "your-gemini-key-here"
   }
   ```
2. **Build:** Open `CookingAssistant.xcodeproj` and build.

## Design System: Chef's Canvas

- **Colors:** Creamy off-white backgrounds, deep charcoal text, Sage Green accents.
- **Typography:** System Serif for titles and headers to evoke a premium cookbook feel.
- **Layout:** High negative space, minimalist components, and intuitive swipe-based navigation.

## Key Files

- `GeminiService.swift`: The core AI engine replacing OpenAI.
- `AppTheme.swift`: Centralized design constants.
- `CookingViewModel.swift`: Main state machine.
- `CLAUDE.md`: Technical guidance for assistants.
