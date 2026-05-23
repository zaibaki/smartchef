import SwiftUI

// MARK: - CookModeView

/// SRS F-06: Full-screen text Cook Mode with manual step navigation.
struct CookModeView: View {
    @Environment(CookingViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    @State private var question = ""
    @State private var isSendingQuestion = false
    @State private var showCompletionAlert = false
    @State private var dragOffset: CGFloat = 0

    // MARK: - Derived state

    private var hasSteps: Bool { !viewModel.cookSteps.isEmpty }
    private var isFirstStep: Bool { viewModel.currentStepIndex == 0 }
    private var isLastStep: Bool {
        guard hasSteps else { return false }
        return viewModel.currentStepIndex >= viewModel.cookSteps.count - 1
    }
    private var currentStep: String {
        guard hasSteps else { return "" }
        return viewModel.cookSteps[viewModel.currentStepIndex]
    }
    private var latestAnswer: QAEntry? {
        viewModel.qaThread.last { !$0.answer.isEmpty || $0.isStreaming }
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Header ──────────────────────────────────────────────────
                headerBar

                Divider()

                // ── Step content ─────────────────────────────────────────────
                stepContent
                    .gesture(swipeGesture)

                Divider()

                // ── Navigation buttons ────────────────────────────────────────
                navigationButtons
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)

                Divider()

                // ── Q&A panel ─────────────────────────────────────────────────
                qaPanel
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .alert("Great job! Enjoy your meal.", isPresented: $showCompletionAlert) {
            Button("Done") {
                showCompletionAlert = false
                dismiss()
            }
        } message: {
            Text("You've completed all the steps.")
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - Header bar

    private var headerBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Exit cook mode")
            }
            .buttonStyle(.plain)
            .padding(.leading, 20)

            Spacer()

            if hasSteps {
                Text("Step \(viewModel.currentStepIndex + 1) of \(viewModel.cookSteps.count)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer()
                .frame(width: 44) // balance exit button width
        }
        .padding(.vertical, 14)
    }

    // MARK: - Step content

    private var stepContent: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .center, spacing: 0) {
                    Spacer(minLength: 32)

                    if hasSteps {
                        // Step number chip
                        Text("Step \(viewModel.currentStepIndex + 1)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color.accentColor, in: Capsule())
                            .padding(.bottom, 24)

                        // Step text — minimum 22pt
                        Text(currentStep)
                            .font(.system(size: 24, weight: .regular, design: .rounded))
                            .minimumScaleFactor(0.7)
                            .multilineTextAlignment(.center)
                            .lineSpacing(6)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 28)
                            .animation(.easeInOut(duration: 0.25), value: viewModel.currentStepIndex)
                            .id(viewModel.currentStepIndex) // forces text re-render on step change
                    } else {
                        Text("No steps available.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }

                    Spacer(minLength: 32)
                }
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    // MARK: - Navigation buttons

    private var navigationButtons: some View {
        HStack(spacing: 20) {
            // Back button
            Button {
                goBack()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.left")
                    Text("Back")
                }
                .font(.body.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(isFirstStep ? Color(uiColor: .systemGray5) : Color(uiColor: .systemGray6))
                )
                .foregroundStyle(isFirstStep ? .tertiary : .primary)
            }
            .disabled(isFirstStep)

            // Next / Done button
            Button {
                goNext()
            } label: {
                HStack(spacing: 8) {
                    Text(isLastStep ? "Done" : "Next")
                    if !isLastStep {
                        Image(systemName: "chevron.right")
                    } else {
                        Image(systemName: "checkmark")
                    }
                }
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.accentColor))
                .foregroundStyle(.white)
            }
        }
    }

    // MARK: - Q&A panel

    private var qaPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Latest answer display
            if let entry = latestAnswer {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(Color.accentColor)
                            .font(.caption)
                        Text("Assistant")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        if entry.isStreaming {
                            ProgressView()
                                .scaleEffect(0.6)
                        }
                    }

                    Text(entry.isStreaming && entry.answer.isEmpty ? "Thinking…" : entry.answer)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(12)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .transition(.opacity.combined(with: .move(edge: .bottom)))
                .animation(.easeInOut, value: entry.answer)
            }

            // Input row
            HStack(spacing: 10) {
                TextField("Ask a question about this step…", text: $question, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...3)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                    .submitLabel(.send)
                    .onSubmit {
                        sendQuestion()
                    }

                Button {
                    sendQuestion()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(canSend ? Color.accentColor : Color(uiColor: .systemGray4))
                }
                .disabled(!canSend)
            }
        }
    }

    // MARK: - Helpers

    private var canSend: Bool {
        !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSendingQuestion
    }

    private func goNext() {
        guard hasSteps else { return }
        if isLastStep {
            showCompletionAlert = true
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                viewModel.currentStepIndex += 1
            }
        }
    }

    private func goBack() {
        guard hasSteps, !isFirstStep else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            viewModel.currentStepIndex -= 1
        }
    }

    private func sendQuestion() {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSendingQuestion else { return }
        question = ""
        isSendingQuestion = true
        Task {
            await viewModel.sendFollowUp(trimmed)
            isSendingQuestion = false
        }
    }

    // MARK: - Swipe gesture

    /// Swipe left → Next step; swipe right → Back step.
    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 40, coordinateSpace: .local)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                // Only handle predominantly horizontal swipes
                guard abs(horizontal) > abs(vertical) * 1.2 else { return }
                if horizontal < -40 {
                    goNext()
                } else if horizontal > 40 {
                    goBack()
                }
            }
    }
}

// MARK: - Preview

#Preview {
    struct PreviewWrapper: View {
        @State private var vm: CookingViewModel = {
            let vm = CookingViewModel()
            vm.cookSteps = [
                "Preheat your oven to 200°C (fan-forced). Line a baking tray with non-stick baking paper.",
                "In a large bowl, mix together 2 cups of flour, 1 tsp baking powder, and a pinch of salt.",
                "Add 100g butter cut into cubes and rub in with your fingertips until the mixture looks like fine breadcrumbs.",
                "Pour in 150ml milk gradually, mixing until a soft dough forms. Do not over-mix.",
                "Turn out onto a lightly floured surface, pat to 2 cm thickness, and cut into rounds."
            ]
            vm.currentStepIndex = 0
            return vm
        }()

        var body: some View {
            CookModeView()
                .environment(vm)
        }
    }
    return PreviewWrapper()
}
