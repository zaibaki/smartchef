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
                Spacer(minLength: 48)

                // App icon / logo mark
                appLogo

                Spacer(minLength: 32)

                // Headline
                VStack(spacing: 8) {
                    Text("Cooking Assistant")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)

                    Text("Enter your OpenAI API key to get started")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Spacer(minLength: 40)

                // Input card
                inputCard

                Spacer(minLength: 24)

                // Validate / Get started button
                validateButton

                Spacer(minLength: 16)

                // Where to get a key
                getKeyLink

                Spacer(minLength: 48)
            }
            .padding(.horizontal, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .onTapGesture {
            isFieldFocused = false
        }
    }

    // MARK: - App logo

    private var appLogo: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28)
                .fill(
                    LinearGradient(
                        colors: [Color.accentColor, Color.accentColor.opacity(0.6)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 100, height: 100)
                .shadow(color: Color.accentColor.opacity(0.35), radius: 16, y: 8)

            Image(systemName: "fork.knife")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Input card

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("API Key")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Image(systemName: "key.fill")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)

                SecureField("sk-…", text: $apiKey)
                    .font(.body)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .focused($isFieldFocused)
                    .submitLabel(.go)
                    .onSubmit {
                        Task { await validateAndProceed() }
                    }

                if !apiKey.isEmpty {
                    Button {
                        apiKey = ""
                        validationError = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear API key")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(borderColor, lineWidth: 1.5)
            )

            // Inline error message
            if let error = validationError {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.caption)
                    Text(error)
                        .font(.caption)
                }
                .foregroundStyle(.red)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Text("Your key is stored securely in the iOS Keychain and never leaves your device.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .animation(.easeInOut(duration: 0.2), value: validationError)
    }

    // MARK: - Validate button

    private var validateButton: some View {
        Button {
            Task { await validateAndProceed() }
        } label: {
            ZStack {
                if isValidating {
                    HStack(spacing: 10) {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                        Text("Validating…")
                            .font(.body.weight(.semibold))
                    }
                } else {
                    Text("Get Started")
                        .font(.body.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(buttonBackgroundColor)
            )
            .foregroundStyle(.white)
        }
        .disabled(isValidating || apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .animation(.easeInOut(duration: 0.15), value: isValidating)
    }

    // MARK: - Get key link

    private var getKeyLink: some View {
        Button {
            if let url = URL(string: "https://platform.openai.com/api-keys") {
                UIApplication.shared.open(url)
            }
        } label: {
            HStack(spacing: 4) {
                Text("Where do I get a key?")
                Image(systemName: "arrow.up.right.square")
                    .font(.caption)
            }
            .font(.subheadline)
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private var borderColor: Color {
        if validationError != nil { return .red }
        if isFieldFocused { return Color.accentColor }
        return Color(uiColor: .separator)
    }

    private var buttonBackgroundColor: Color {
        apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? Color(uiColor: .systemGray3)
            : Color.accentColor
    }

    @MainActor
    private func validateAndProceed() async {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { return }

        isFieldFocused = false
        isValidating = true
        validationError = nil

        do {
            try await OpenAIService().validateAPIKey(trimmedKey)
            // Success — persist and mark onboarding complete
            KeychainService.save(key: "openai_api_key", value: trimmedKey)
            hasCompletedOnboarding = true
        } catch let error as OpenAIError {
            validationError = error.localizedDescription
        } catch {
            validationError = "Validation failed: \(error.localizedDescription)"
        }

        isValidating = false
    }
}

// MARK: - Preview

#Preview("Onboarding") {
    OnboardingView()
}
