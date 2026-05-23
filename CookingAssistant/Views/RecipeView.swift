import SwiftUI

// MARK: - RecipeView

struct RecipeView: View {
    @Environment(CookingViewModel.self) private var viewModel

    @State private var question = ""
    @State private var navigateToCookMode = false
    @FocusState private var questionFieldFocused: Bool

    // Derived navigation title: first non-empty line of recipeText, or a fallback.
    private var navigationTitle: String {
        if viewModel.isGenerating && viewModel.recipeText.isEmpty {
            return "Recipe"
        }
        let firstLine = viewModel.recipeText
            .components(separatedBy: .newlines)
            .first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? ""
        return firstLine.isEmpty ? "Recipe" : String(firstLine.prefix(60))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // ---- Recipe text ----
                        recipeTextSection

                        // ---- Start Cooking button (shown after generation finishes) ----
                        if !viewModel.isGenerating && !viewModel.recipeText.isEmpty {
                            startCookingButton
                        }

                        // ---- Q&A section ----
                        qaSection

                        // Invisible anchor at the very bottom.
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 120) // leave room for the fixed input bar
                }
                // Auto-scroll as recipe streams in.
                .onChange(of: viewModel.recipeText) { _, _ in
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                // Also scroll when Q&A thread updates.
                .onChange(of: viewModel.qaThread) { _, _ in
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }

            // Fixed Q&A input bar pinned to the bottom.
            qaInputBar
        }
        .navigationTitle(navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Stop button shown while streaming.
            if viewModel.isGenerating {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        viewModel.cancelGeneration()
                    } label: {
                        Label("Stop", systemImage: "stop.circle.fill")
                            .symbolRenderingMode(.multicolor)
                    }
                }
            }
        }
        .navigationDestination(isPresented: $navigateToCookMode) {
            CookModeView()
        }
        // Error alert.
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - Recipe Text Section

    private var recipeTextSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if viewModel.isGenerating && viewModel.recipeText.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .scaleEffect(0.9)
                    Text("Generating recipe…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            } else {
                Text(viewModel.recipeText)
                    .font(.body)
                    .lineSpacing(5)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                // Inline streaming indicator at the end of text.
                if viewModel.isGenerating {
                    HStack(spacing: 6) {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .scaleEffect(0.7)
                        Text("Writing…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - Start Cooking Button

    private var startCookingButton: some View {
        Button {
            viewModel.startCookMode()
            navigateToCookMode = true
        } label: {
            Label("Start Cooking", systemImage: "flame.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .tint(.orange)
    }

    // MARK: - Q&A Section

    private var qaSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !viewModel.qaThread.isEmpty {
                Divider()

                Text("Ask a Question")
                    .font(.title3.weight(.semibold))
                    .padding(.top, 4)

                ForEach(viewModel.qaThread) { entry in
                    QAEntryRow(entry: entry)
                }
            } else if !viewModel.isGenerating && !viewModel.recipeText.isEmpty {
                Divider()

                Text("Ask a Question")
                    .font(.title3.weight(.semibold))
                    .padding(.top, 4)

                Text("Have a question about this recipe? Ask below.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Q&A Input Bar

    private var qaInputBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 10) {
                TextField("Ask about this recipe…", text: $question, axis: .vertical)
                    .focused($questionFieldFocused)
                    .lineLimit(1...4)
                    .submitLabel(.send)
                    .onSubmit { sendQuestion() }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(.secondarySystemBackground))
                    )

                Button {
                    sendQuestion()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(canSend ? Color.orange : Color.secondary)
                }
                .disabled(!canSend)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial)
        }
    }

    // MARK: - Helpers

    private var canSend: Bool {
        !question.trimmingCharacters(in: .whitespaces).isEmpty && !viewModel.isGenerating
    }

    private func sendQuestion() {
        let trimmed = question.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        question = ""
        questionFieldFocused = false
        Task { await viewModel.sendFollowUp(trimmed) }
    }
}

// MARK: - QAEntryRow

private struct QAEntryRow: View {
    let entry: QAEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Question
            Text(entry.question)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            // Answer
            if entry.isStreaming && entry.answer.isEmpty {
                HStack(spacing: 6) {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .scaleEffect(0.7)
                    Text("Thinking…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(entry.answer)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if entry.isStreaming {
                    HStack(spacing: 4) {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .scaleEffect(0.6)
                        Text("Writing…")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(.secondarySystemBackground))
        )
    }
}
