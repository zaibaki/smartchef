# SmartChef 🍳 

SmartChef is an AI-powered iOS Cooking Assistant that streamlines the healthy eating process. Using Google Gemini 1.5 Flash, the app supports vision-based ingredient detection, instant recipe generation, interactive cooking Q&A, and meal planning. 

Designed under the **"Chef's Canvas"** design system, SmartChef combines a premium, minimalist aesthetic with modern iOS development standards.

---

## Features

- 📸 **AI Ingredient Detection (Vision):** Take a photo of the contents of your fridge or pantry, and let Google Gemini detect ingredients automatically.
- 📝 **Tailored Recipe Generation:** Get instant, customized, and healthy recipes based on ingredients you have. Recipes are generated in real-time using text streaming.
- 💬 **Interactive Kitchen Assistant:** Chat with the AI directly on any recipe page to ask for ingredient substitutes, allergen warnings, or cooking tips.
- 📅 **Dynamic Meal Planner:** Create weekly or daily meal plans complete with nutritional breakdowns.
- 📖 **Cook Mode:** Enjoy a distraction-free, full-screen UI with step-by-step swipe navigation and a visual progress indicator.
- 💾 **Offline First & Persistence:** All recipes, histories, and meal plans are stored locally on-device using SwiftData.

---

## Tech Stack & Architecture

- **Platform:** iOS 17.6+ (Swift 5.10+, Xcode 15.0+)
- **Frameworks:** SwiftUI, SwiftData, Swift Concurrency (`async/await`, `AsyncThrowingStream`)
- **AI Backend:** Google Gemini 1.5 Flash (via secure REST client integration)
- **Architecture:** Strict MVVM
  - **Views:** Declarative, minimalist layout using custom layouts and Serif typography.
  - **ViewModels:** `@MainActor` state machines managing view states and business logic.
  - **Services:** Decoupled interfaces returning async streams or throwing operations.
  - **Persistence:** Managed strictly via `PersistenceController` wrappers.

---

## Design System: Chef's Canvas

SmartChef is styled around a customized, high-contrast premium cookbook aesthetic:
- **Palette:** Creamy off-white backgrounds (`CreamBackground`), deep charcoal text (`Charcoal`), and soft sage accents (`SageGreen`).
- **Typography:** Premium system serif fonts for headers to emulate a classical, elegant cookbook.
- **Layouts:** High negative space, minimalist components, and responsive gesture-based navigation.

---

## Getting Started

### Prerequisites
- Xcode 15.0+
- iOS 17.6+ SDK
- **Google Gemini API Key**: Get one for free at [Google AI Studio](https://aistudio.google.com/app/apikey)

### Configuration

1. **Clone the Repository:**
   ```bash
   git clone git@github.com:zaibaki/smartchef.git
   cd smartchef
   ```

2. **Add Your Secrets:**
   Create a `Secrets.swift` file in the `CookingAssistant/` directory to store your API Key. This file is gitignored to protect your credentials.
   ```swift
   enum Secrets {
       static let geminiKey = "YOUR_GEMINI_API_KEY_HERE"
   }
   ```

3. **Build and Run:**
   Open `CookingAssistant.xcodeproj` in Xcode, select an iOS 17.6+ Simulator or device, and build (`Cmd + R`).

---

## Security in Production
During development, the API key is read from `Secrets.swift`. For production environments, the app is configured to store and access secrets exclusively through the secure **iOS Keychain**.

## License
This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.
