import SwiftUI
import SwiftData

// MARK: - HistoryView

/// SRS F-09: Browse and reopen saved recipes.
struct HistoryView: View {
    @Environment(CookingViewModel.self) private var viewModel

    // Sorted descending — viewModel.loadSavedRecipes() already orders by createdAt DESC,
    // but we re-sort here so the list updates correctly after deletes.
    private var sortedRecipes: [Recipe] {
        viewModel.savedRecipes.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        Group {
            if sortedRecipes.isEmpty {
                emptyState
            } else {
                recipeList
            }
        }
        .navigationTitle("Recipe History")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            viewModel.loadSavedRecipes()
        }
    }

    // MARK: - Recipe list

    private var recipeList: some View {
        List {
            ForEach(sortedRecipes) { recipe in
                NavigationLink {
                    SavedRecipeView(recipe: recipe)
                } label: {
                    RecipeRowView(recipe: recipe)
                }
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
            }
            .onDelete(perform: deleteRecipes)
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 18) {
            Spacer()

            Image(systemName: "camera.badge.clock")
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text("No saved recipes yet.")
                    .font(.headline)
                    .foregroundStyle(.primary)

                Text("Start cooking!")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Delete handler

    private func deleteRecipes(at offsets: IndexSet) {
        let recipesToDelete = offsets.map { sortedRecipes[$0] }
        for recipe in recipesToDelete {
            PersistenceController.shared.container.mainContext.delete(recipe)
        }
        try? PersistenceController.shared.container.mainContext.save()
        // Refresh the view model list
        viewModel.loadSavedRecipes()
    }
}

// MARK: - RecipeRowView

private struct RecipeRowView: View {
    let recipe: Recipe

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(recipe.name.isEmpty ? "Unnamed Recipe" : recipe.name)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)

            Text(Self.dateFormatter.string(from: recipe.createdAt))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - SavedRecipeView

/// Detail view for a single saved recipe, with a "Cook Again" entry point.
struct SavedRecipeView: View {
    let recipe: Recipe
    @Environment(CookingViewModel.self) private var viewModel

    @State private var navigateToCookMode = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Recipe header
                VStack(alignment: .leading, spacing: 6) {
                    Text(recipe.name.isEmpty ? "Unnamed Recipe" : recipe.name)
                        .font(.title2.bold())
                        .foregroundStyle(.primary)

                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.caption)
                        Text(formattedDate)
                            .font(.caption)
                        Spacer()
                        if !recipe.steps.isEmpty {
                            Image(systemName: "list.number")
                                .font(.caption)
                            Text("\(recipe.steps.count) steps")
                                .font(.caption)
                        }
                    }
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                Divider()
                    .padding(.horizontal, 20)

                // Full recipe text
                if !recipe.fullText.isEmpty {
                    Text(recipe.fullText)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .lineSpacing(5)
                        .padding(.horizontal, 20)
                        .textSelection(.enabled)
                } else if !recipe.steps.isEmpty {
                    // Fallback: render numbered steps manually
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                                    .background(Color.accentColor, in: Circle())
                                    .padding(.top, 1)

                                Text(step)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                    .lineSpacing(4)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }

                Spacer(minLength: 100) // room for floating button
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("Recipe")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            cookAgainButton
        }
        .navigationDestination(isPresented: $navigateToCookMode) {
            CookModeView()
        }
    }

    // MARK: - Cook Again button

    private var cookAgainButton: some View {
        Button {
            loadAndCook()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "flame.fill")
                Text("Cook Again")
                    .font(.body.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
        }
        .background(
            Color(uiColor: .systemBackground)
                .shadow(color: .black.opacity(0.06), radius: 8, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Helpers

    private var formattedDate: String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: recipe.createdAt)
    }

    /// Loads the recipe steps into the ViewModel and navigates to CookModeView.
    private func loadAndCook() {
        viewModel.cookSteps = recipe.steps
        viewModel.currentStepIndex = 0
        viewModel.recipeText = recipe.fullText
        viewModel.startCookMode()
        navigateToCookMode = true
    }
}

// MARK: - Previews

#Preview("History — filled") {
    struct Wrapper: View {
        @State private var vm: CookingViewModel = {
            let vm = CookingViewModel()
            vm.savedRecipes = [
                Recipe(
                    name: "Classic Spaghetti Carbonara",
                    ingredients: ["spaghetti", "eggs", "pancetta", "Parmesan"],
                    steps: ["Boil spaghetti.", "Fry pancetta.", "Mix eggs and cheese.", "Combine off-heat."],
                    fullText: "A classic Roman pasta dish made with eggs, cheese, pancetta and black pepper."
                ),
                Recipe(
                    name: "Lemon Butter Chicken",
                    ingredients: ["chicken", "lemon", "butter", "garlic"],
                    steps: ["Season chicken.", "Sear in butter.", "Add lemon juice.", "Bake 20 min."],
                    fullText: "Tender chicken thighs cooked in a lemony butter sauce."
                )
            ]
            return vm
        }()

        var body: some View {
            NavigationStack {
                HistoryView()
            }
            .environment(vm)
        }
    }
    return Wrapper()
}

#Preview("History — empty") {
    struct Wrapper: View {
        @State private var vm = CookingViewModel()
        var body: some View {
            NavigationStack { HistoryView() }
                .environment(vm)
        }
    }
    return Wrapper()
}
