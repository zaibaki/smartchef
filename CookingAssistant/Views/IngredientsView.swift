import SwiftUI

// MARK: - IngredientsView

struct IngredientsView: View {
    @Environment(CookingViewModel.self) private var viewModel

    @State private var newIngredient = ""
    @State private var navigateToRecipe = false
    @FocusState private var addFieldFocused: Bool

    var body: some View {
        @Bindable var viewModel = viewModel
        ZStack {
            List {
                // Detected ingredients section.
                Section {
                    ForEach($viewModel.ingredients) { $ingredient in
                        HStack(spacing: 12) {
                            Image(systemName: "circle.fill")
                                .font(.system(size: 7))
                                .foregroundStyle(.secondary)
                            TextField("Ingredient", text: $ingredient.name)
                                .font(.body)
                        }
                    }
                    .onDelete { offsets in
                        viewModel.ingredients.remove(atOffsets: offsets)
                    }
                } header: {
                    Text("Detected Ingredients")
                        .font(.caption.uppercaseSmallCaps())
                        .foregroundStyle(.secondary)
                }

                // Add ingredient row.
                Section {
                    HStack(spacing: 8) {
                        TextField("New ingredient…", text: $newIngredient)
                            .focused($addFieldFocused)
                            .submitLabel(.done)
                            .onSubmit { addIngredient() }

                        Button("Add") {
                            addIngredient()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(newIngredient.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Ingredients")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
            // Spacer so the list content doesn't hide behind the fixed bottom button.
            .safeAreaInset(edge: .bottom) {
                generateButton
            }

            // Generating overlay.
            if viewModel.isGenerating {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()

                VStack(spacing: 14) {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .scaleEffect(1.4)
                        .tint(.white)
                    Text("Generating…")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                }
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .navigationDestination(isPresented: $navigateToRecipe) {
            RecipeView()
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

    // MARK: - Generate Recipe Button

    private var generateButton: some View {
        Button {
            Task {
                await viewModel.generateRecipe()
                if viewModel.errorMessage == nil {
                    navigateToRecipe = true
                }
            }
        } label: {
            Label("Generate Recipe", systemImage: "wand.and.stars")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .tint(.orange)
        .disabled(viewModel.ingredients.isEmpty || viewModel.isGenerating)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            .regularMaterial,
            in: Rectangle()
        )
    }

    // MARK: - Helpers

    private func addIngredient() {
        let trimmed = newIngredient.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        viewModel.ingredients.append(Ingredient(name: trimmed))
        newIngredient = ""
        addFieldFocused = false
    }
}
