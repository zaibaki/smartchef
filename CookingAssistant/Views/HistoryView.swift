import SwiftUI
import SwiftData

// MARK: - HistoryView

struct HistoryView: View {
    @Environment(CookingViewModel.self) private var viewModel
    @State private var showFavouritesOnly = false

    private var displayedRecipes: [Recipe] {
        let sorted = viewModel.savedRecipes.sorted { $0.createdAt > $1.createdAt }
        return showFavouritesOnly ? sorted.filter(\.isFavourite) : sorted
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                if displayedRecipes.isEmpty {
                    emptyState
                } else {
                    recipeList
                }
            }
        }
        .chefCanvasBackground()
        .onAppear { viewModel.loadSavedRecipes() }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Your Recipes")
                    .font(AppTheme.serifTitle())
                    .foregroundStyle(AppTheme.text)
                Spacer()
            }
            .padding(.horizontal, AppTheme.padding)
            .padding(.top, 20)

            HStack(spacing: 8) {
                filterChip(label: "All", active: !showFavouritesOnly) {
                    withAnimation { showFavouritesOnly = false }
                }
                filterChip(label: "⭐ Favourites", active: showFavouritesOnly) {
                    withAnimation { showFavouritesOnly = true }
                }
                Spacer()
            }
            .padding(.horizontal, AppTheme.padding)
            .padding(.bottom, 8)
        }
    }

    private func filterChip(label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(AppTheme.caption(12).weight(active ? .semibold : .regular))
                .foregroundStyle(active ? .white : AppTheme.secondaryText)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(active ? AppTheme.accent : AppTheme.border.opacity(0.5))
                .clipShape(Capsule())
        }
    }

    // MARK: - List

    private var recipeList: some View {
        ScrollView {
            VStack(spacing: 16) {
                ForEach(displayedRecipes) { recipe in
                    NavigationLink {
                        SavedRecipeView(recipe: recipe)
                    } label: {
                        RecipeRowView(recipe: recipe, onToggleFavourite: {
                            viewModel.toggleFavourite(recipe)
                        })
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, AppTheme.padding)
            .padding(.bottom, 20)
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: showFavouritesOnly ? "star" : "book.pages")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(AppTheme.accent.opacity(0.3))
            Text(showFavouritesOnly ? "No favourites yet." : "Your cookbook is empty.")
                .font(AppTheme.body())
                .foregroundStyle(AppTheme.secondaryText)
            Spacer()
        }
    }
}

// MARK: - Recipe row

private struct RecipeRowView: View {
    let recipe: Recipe
    let onToggleFavourite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Text(recipe.name.isEmpty ? "Untitled Recipe" : recipe.name)
                    .font(AppTheme.serifTitle(20))
                    .foregroundStyle(AppTheme.text)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: onToggleFavourite) {
                    Image(systemName: recipe.isFavourite ? "star.fill" : "star")
                        .font(.system(size: 18))
                        .foregroundStyle(recipe.isFavourite ? .yellow : AppTheme.secondaryText.opacity(0.5))
                }
            }

            HStack {
                Text(recipe.createdAt, style: .date)
                    .font(AppTheme.caption())
                Spacer()
                if !recipe.steps.isEmpty {
                    Text("\(recipe.steps.count) STEPS")
                        .font(AppTheme.caption(10).weight(.bold))
                        .kerning(1)
                }
            }
            .foregroundStyle(AppTheme.secondaryText)
        }
        .padding(20)
        .background(AppTheme.cardBackground)
        .cornerRadius(AppTheme.cornerRadius)
        .overlay(RoundedRectangle(cornerRadius: AppTheme.cornerRadius).stroke(AppTheme.border, lineWidth: 0.5))
    }
}

// MARK: - Saved recipe detail

struct SavedRecipeView: View {
    let recipe: Recipe
    @Environment(CookingViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss
    @State private var navigateToCookMode = false
    @State private var parsedRecipe: RecipeData? = nil

    var body: some View {
        VStack(spacing: 0) {
            navBar
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let rd = parsedRecipe {
                        structuredContent(rd)
                    } else {
                        fallbackContent
                    }
                    cookAgainButton
                }
                .padding(AppTheme.padding)
                .padding(.bottom, 20)
            }
        }
        .chefCanvasBackground()
        .navigationBarHidden(true)
        .navigationDestination(isPresented: $navigateToCookMode) {
            CookModeView()
        }
        .onAppear { parseRecipe() }
    }

    // MARK: Nav bar

    private var navBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(AppTheme.accent)
            }
            Spacer()
            Text("SAVED RECIPE")
                .font(AppTheme.caption(11).weight(.bold))
                .kerning(2)
                .foregroundStyle(AppTheme.secondaryText)
            Spacer()
            Button {
                viewModel.toggleFavourite(recipe)
            } label: {
                Image(systemName: recipe.isFavourite ? "star.fill" : "star")
                    .font(.system(size: 20))
                    .foregroundStyle(recipe.isFavourite ? .yellow : AppTheme.secondaryText)
            }
        }
        .padding(.horizontal, AppTheme.padding)
        .padding(.vertical, 16)
    }

    // MARK: Structured cards

    @ViewBuilder
    private func structuredContent(_ rd: RecipeData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(rd.name)
                .font(AppTheme.serifTitle(32))
                .foregroundStyle(AppTheme.text)
            if !rd.description.isEmpty {
                Text(rd.description)
                    .font(AppTheme.body(15))
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineSpacing(4)
            }
            Text(recipe.createdAt, style: .date)
                .font(AppTheme.caption())
                .foregroundStyle(AppTheme.secondaryText.opacity(0.6))
        }

        // Meta chips
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                metaChip(icon: "clock",        label: rd.totalTime)
                metaChip(icon: "person.2",     label: "\(rd.servings) servings")
                metaChip(icon: "flame",        label: rd.difficulty)
                metaChip(icon: "timer",        label: "Prep \(rd.prepTime)")
                metaChip(icon: "frying.pan",   label: "Cook \(rd.cookTime)")
            }
            .padding(2)
        }

        // Ingredients
        card(title: "Ingredients") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(rd.ingredients.indices, id: \.self) { i in
                    let ing = rd.ingredients[i]
                    HStack(alignment: .top, spacing: 8) {
                        Text("•").foregroundStyle(AppTheme.accent)
                        Text("\(ing.amount)  \(ing.item)")
                            .font(AppTheme.body(15))
                            .foregroundStyle(AppTheme.text)
                    }
                }
            }
        }

        // Steps
        card(title: "Instructions") {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(rd.steps, id: \.number) { step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(step.number)")
                            .font(AppTheme.caption(12).weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(AppTheme.accent, in: Circle())
                        Text(step.text)
                            .font(AppTheme.body(15))
                            .foregroundStyle(AppTheme.text)
                            .lineSpacing(4)
                    }
                }
            }
        }

        // Tips
        if !rd.tips.isEmpty {
            card(title: "Chef's Tips") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(rd.tips, id: \.self) { tip in
                        HStack(alignment: .top, spacing: 8) {
                            Text("💡").font(.system(size: 13))
                            Text(tip)
                                .font(AppTheme.body(14))
                                .foregroundStyle(AppTheme.text)
                                .lineSpacing(3)
                        }
                    }
                }
            }
        }
    }

    // MARK: Fallback (plain text)

    private var fallbackContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(recipe.name.isEmpty ? "Untitled Recipe" : recipe.name)
                .font(AppTheme.serifTitle(32))
                .foregroundStyle(AppTheme.text)
            Text(recipe.createdAt, style: .date)
                .font(AppTheme.caption())
                .foregroundStyle(AppTheme.secondaryText)
            Text(recipe.fullText)
                .font(AppTheme.body(16))
                .foregroundStyle(AppTheme.text)
                .lineSpacing(AppTheme.lineSpacing)
        }
    }

    // MARK: Cook button

    private var cookAgainButton: some View {
        Button {
            viewModel.cookSteps    = recipe.steps
            viewModel.currentStepIndex = 0
            viewModel.recipeText   = recipe.fullText
            viewModel.startCookMode()
            navigateToCookMode = true
        } label: {
            HStack {
                Text("Cook Again")
                Image(systemName: "flame")
            }
            .font(AppTheme.body().weight(.medium))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(AppTheme.accent)
            .foregroundStyle(.white)
            .cornerRadius(AppTheme.cornerRadius)
        }
        .padding(.top, 8)
    }

    // MARK: Helpers

    private func parseRecipe() {
        guard parsedRecipe == nil, !recipe.recipeJSON.isEmpty else { return }
        guard let start = recipe.recipeJSON.firstIndex(of: "{"),
              let end   = recipe.recipeJSON.lastIndex(of: "}") else { return }
        let json = String(recipe.recipeJSON[start...end])
        parsedRecipe = try? JSONDecoder().decode(RecipeData.self, from: Data(json.utf8))
    }

    private func metaChip(icon: String, label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 11))
            Text(label).font(AppTheme.caption(12))
        }
        .foregroundStyle(AppTheme.secondaryText)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(AppTheme.border.opacity(0.4))
        .cornerRadius(20)
    }

    private func card<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title.uppercased())
                .font(AppTheme.caption(11).weight(.bold))
                .kerning(1.5)
                .foregroundStyle(AppTheme.secondaryText)
            content()
        }
        .padding(AppTheme.padding)
        .background(AppTheme.cardBackground)
        .cornerRadius(AppTheme.cornerRadius)
        .overlay(RoundedRectangle(cornerRadius: AppTheme.cornerRadius).stroke(AppTheme.border, lineWidth: 0.5))
    }
}
