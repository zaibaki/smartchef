import SwiftUI

// MARK: - IngredientsView

struct IngredientsView: View {
    @Environment(CookingViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    @State private var newIngredient = ""
    @State private var navigateToRecipe = false
    @FocusState private var addFieldFocused: Bool

    var body: some View {
        @Bindable var viewModel = viewModel
        VStack(spacing: 0) {
            // Custom Header
            HStack {
                Text("Kitchen")
                    .font(AppTheme.serifTitle())
                    .foregroundStyle(AppTheme.text)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 20))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .padding(.horizontal, AppTheme.padding)
            .padding(.top, 20)
            .padding(.bottom, 32)

            if viewModel.isAnalyzing {
                analyzingState
            } else if viewModel.ingredients.isEmpty && viewModel.errorMessage != nil {
                errorState
            } else {
                ingredientsContent
            }
        }
        .chefCanvasBackground()
        .navigationBarHidden(true)
        .navigationDestination(isPresented: $navigateToRecipe) {
            RecipeView()
        }
    }

    private var analyzingState: some View {
        VStack(spacing: 24) {
            Spacer()
            ProgressView()
                .tint(AppTheme.accent)
                .scaleEffect(1.5)

            VStack(spacing: 8) {
                Text("CONSULTING THE CHEF")
                    .font(AppTheme.caption(12).weight(.bold))
                    .kerning(2)
                    .foregroundStyle(AppTheme.secondaryText)

                Text("Identifying your ingredients...")
                    .font(AppTheme.body())
                    .foregroundStyle(AppTheme.text)
            }
            Spacer()
        }
    }

    private var errorState: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(.red.opacity(0.6))

            VStack(spacing: 12) {
                Text("Identification Failed")
                    .font(AppTheme.serifTitle(24))

                Text(viewModel.errorMessage ?? "An unknown error occurred.")
                    .font(AppTheme.body())
                    .foregroundStyle(AppTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }

            Button {
                dismiss()
            } label: {
                Text("Try Again")
                    .font(AppTheme.body().weight(.medium))
                    .padding(.horizontal, 32)
                    .padding(.vertical, 14)
                    .background(AppTheme.accent)
                    .foregroundStyle(.white)
                    .cornerRadius(AppTheme.cornerRadius)
            }
            Spacer()
        }
    }

    private var ingredientsContent: some View {
        @Bindable var viewModel = viewModel
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    // Detected List
                    VStack(alignment: .leading, spacing: 16) {
                        Text("DETECTED")
                            .font(AppTheme.caption(12).weight(.bold))
                            .kerning(1.5)
                            .foregroundStyle(AppTheme.secondaryText)

                        if viewModel.ingredients.isEmpty {
                            Text("No ingredients found. Add them manually below.")
                                .font(AppTheme.body().italic())
                                .foregroundStyle(AppTheme.secondaryText)
                                .padding(.vertical, 10)
                        } else {
                            ForEach($viewModel.ingredients) { $ingredient in
                                HStack {
                                    TextField("Ingredient", text: $ingredient.name)
                                        .font(AppTheme.body())
                                        .foregroundStyle(AppTheme.text)
                                    Spacer()
                                    Button {
                                        if let index = viewModel.ingredients.firstIndex(where: { $0.id == ingredient.id }) {
                                            viewModel.ingredients.remove(at: index)
                                        }
                                    } label: {
                                        Image(systemName: "minus.circle")
                                            .foregroundStyle(AppTheme.secondaryText.opacity(0.5))
                                    }
                                }
                                Divider().background(AppTheme.border)
                            }
                        }
                    }

                    // Add Manual
                    VStack(alignment: .leading, spacing: 16) {
                        Text("ADD MORE")
                            .font(AppTheme.caption(12).weight(.bold))
                            .kerning(1.5)
                            .foregroundStyle(AppTheme.secondaryText)

                        HStack {
                            TextField("Something else...", text: $newIngredient)
                                .font(AppTheme.body())
                                .focused($addFieldFocused)
                                .submitLabel(.done)
                                .onSubmit { addIngredient() }

                            Button(action: addIngredient) {
                                Image(systemName: "plus")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                        Rectangle()
                            .frame(height: 1)
                            .foregroundStyle(AppTheme.border)
                    }
                }
                .padding(.horizontal, AppTheme.padding)
            }

            // Bottom Action
            VStack(spacing: 0) {
                Divider().background(AppTheme.border)
                Button {
                    Task {
                        await viewModel.generateRecipe()
                        if viewModel.errorMessage == nil { navigateToRecipe = true }
                    }
                } label: {
                    if viewModel.isGenerating {
                        ProgressView().tint(.white)
                    } else {
                        Text("Generate Recipe")
                            .font(AppTheme.body().weight(.medium))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(viewModel.ingredients.isEmpty ? AppTheme.secondaryText : AppTheme.accent)
                .foregroundStyle(.white)
                .cornerRadius(AppTheme.cornerRadius)
                .padding(AppTheme.padding)
                .disabled(viewModel.ingredients.isEmpty || viewModel.isGenerating)
            }
            .background(AppTheme.background)
        }
    }

    private func addIngredient() {
        let trimmed = newIngredient.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        viewModel.ingredients.append(Ingredient(name: trimmed))
        newIngredient = ""
    }
}

