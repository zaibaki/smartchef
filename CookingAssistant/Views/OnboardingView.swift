import SwiftUI

// MARK: - OnboardingView

/// SRS F-10: API key entry, Keychain storage, and validation feedback.
struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    @State private var apiKey = ""
    @State private var isValidating = false
    @State private var validationError: String? = nil
    @FocusState private var isFieldFocused: Bool

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .center, spacing: 0) {
                Spacer(minLength: 60)

                // Elegant Headline
                VStack(spacing: 12) {
                    Text("The Cooking Assistant")
                        .font(AppTheme.serifTitle(34))
                        .foregroundStyle(AppTheme.text)
                        .multilineTextAlignment(.center)

                    Text("Enter your Gemini API key to begin your culinary journey.")
                        .font(AppTheme.body(16))
                        .foregroundStyle(AppTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }

                Spacer(minLength: 60)

                // Minimalist Input field
                VStack(alignment: .leading, spacing: 12) {
                    Text("API KEY")
                        .font(AppTheme.caption(12).weight(.bold))
                        .kerning(1.2)
                        .foregroundStyle(AppTheme.secondaryText)

                    SecureField("Paste your key here", text: $apiKey)
                        .font(AppTheme.body())
                        .foregroundStyle(AppTheme.text)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .focused($isFieldFocused)
                        .submitLabel(.go)
                        .onSubmit {
                            Task { await validateAndProceed() }
                        }

                    Rectangle()
                        .frame(height: 1)
                        .foregroundStyle(borderColor)
                }
                .padding(.horizontal, 40)

                if let error = validationError {
                    Text(error)
                        .font(AppTheme.caption())
                        .foregroundStyle(.red)
                        .padding(.top, 8)
                        .padding(.horizontal, 40)
                        .transition(.opacity)
                }

                Spacer(minLength: 40)

                // Validate button
                Button {
                    Task { await validateAndProceed() }
                } label: {
                    Text(isValidating ? "Validating..." : "Start Cooking")
                        .font(AppTheme.body().weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(AppTheme.accent)
                        .foregroundStyle(.white)
                        .cornerRadius(AppTheme.cornerRadius)
                }
                .disabled(isValidating || apiKey.isEmpty)
                .padding(.horizontal, 40)

                Spacer(minLength: 24)

                // Get key link
                Button {
                    if let url = URL(string: "https://aistudio.google.com/app/apikey") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("Get a Gemini API Key")
                        .font(AppTheme.caption())
                        .foregroundStyle(AppTheme.accent)
                        .underline()
                }
                .buttonStyle(.plain)

                Spacer(minLength: 48)
            }
        }
        .chefCanvasBackground()
        .onTapGesture {
            isFieldFocused = false
        }
    }

    private var borderColor: Color {
        if validationError != nil { return .red.opacity(0.5) }
        if isFieldFocused { return AppTheme.accent }
        return AppTheme.border
    }

    @MainActor
    private func validateAndProceed() async {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { return }

        isFieldFocused = false
        isValidating = true
        validationError = nil

        do {
            try await GeminiService().validateAPIKey(trimmedKey)
            KeychainService.save(key: "gemini_api_key", value: trimmedKey)
            hasCompletedOnboarding = true
        } catch {
            validationError = error.localizedDescription
        }

        isValidating = false
    }
}


// MARK: - Preview

#Preview("Onboarding") {
    OnboardingView()
}
