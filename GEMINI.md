# Gemini CLI - Cooking Assistant

This project is an AI-powered iOS Cooking Assistant that uses computer vision to detect ingredients and generates recipes using OpenAI's GPT-4o model.

## Project Overview

- **Platform:** iOS 17.6+
- **Frameworks:** SwiftUI, SwiftData, Swift Concurrency (async/await, AsyncThrowingStream)
- **AI Backend:** OpenAI GPT-4o (Vision for ingredients, Streaming Text for recipes and Q&A)
- **Architecture:** Strict MVVM
  - **Views:** Declarative SwiftUI components in `CookingAssistant/Views/`
  - **ViewModels:** `@MainActor` Observable classes in `CookingAssistant/ViewModels/`. `CookingViewModel` is the central state machine.
  - **Services:** API wrappers in `CookingAssistant/Services/`. `OpenAIService` handles all AI logic.
  - **Models:** SwiftData models in `CookingAssistant/Models/`.

## Getting Started

### Prerequisites

- Xcode 15.0+
- iOS 17.6+ SDK
- OpenAI API Key

### Configuration

1. **Secrets:** Create a file named `Secrets.swift` in the root of the `CookingAssistant/` directory (this file is gitignored).
   ```swift
   enum Secrets {
       static let openAIKey = "your-api-key-here"
   }
   ```
2. **Build:** Open `CookingAssistant.xcodeproj` and build the target.

### Testing

- **Unit Tests:** Run tests in the `CookingAssistantTests` target.
- **UI Tests:** Run tests in the `CookingAssistantUITests` target.

## Development Conventions

### Code Style & Architecture

- **Strict MVVM:** Views must not contain business logic. ViewModels own all state and logic.
- **Concurrency:** Use `async/await` and `AsyncThrowingStream` for all asynchronous operations.
- **Persistence:** Use **SwiftData** via `PersistenceController`. Avoid legacy Core Data.
- **Errors:** Wrap all API calls in `do/catch` and provide user-friendly error messages.

### Git Workflow

- **Branching:** Use `feature/<name>` for new features and `fix/<name>` for bug fixes.
- **Commits:** Use conventional commits:
  - `feat:` for new features
  - `fix:` for bug fixes
  - `chore:` for maintenance
  - `refactor:` for code restructuring
- **Main Branch:** Never force-push to `main`.

### OpenAI Integration

- **Model:** Always use `gpt-4o` for vision, recipe generation, and Q&A.
- **Streaming:** Recipe generation and Q&A responses must be streamed to the UI.
- **Vision:** Compress images to JPEG (< 1MB) before sending. Never store raw images to disk.

## Source Layout

```
CookingAssistant/
├── App/                # App entry point and lifecycle
├── Models/             # SwiftData @Model definitions
├── Persistence/        # SwiftData container management
├── Services/           # API and Keychain services
├── ViewModels/         # MainActor state machines
└── Views/              # SwiftUI views and components
```

## Key Files

- `CookingAssistantApp.swift`: Entry point.
- `CookingViewModel.swift`: Central logic and state management.
- `OpenAIService.swift`: OpenAI API implementation.
- `PersistenceController.swift`: SwiftData setup.
- `CLAUDE.md`: Detailed technical guidance for LLM assistants.
