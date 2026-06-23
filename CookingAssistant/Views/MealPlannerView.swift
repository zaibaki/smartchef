import SwiftUI
import SwiftData

// MARK: - MealPlannerView

struct MealPlannerView: View {
    @Environment(CookingViewModel.self) private var viewModel
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MealPlan.date) private var mealPlans: [MealPlan]

    @State private var weekOffset    = 0
    @State private var addingSlot:   (date: Date, type: String)? = nil
    @State private var pickingRecipe = false

    private let mealTypes = ["Breakfast", "Lunch", "Dinner"]

    private var weekDates: [Date] {
        let cal   = Calendar.current
        let today = cal.startOfDay(for: Date())
        let weekStart = cal.date(byAdding: .day, value: weekOffset * 7, to: today)!
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: weekStart) }
    }

    private var weekLabel: String {
        let fmt = DateFormatter(); fmt.dateFormat = "d MMM"
        return "\(fmt.string(from: weekDates.first!)) – \(fmt.string(from: weekDates.last!))"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(weekDates, id: \.self) { date in
                        dayCard(date: date)
                    }
                }
                .padding(.horizontal, AppTheme.padding)
                .padding(.vertical, 16)
            }
        }
        .chefCanvasBackground()
        .sheet(isPresented: Binding(
            get: { addingSlot != nil },
            set: { if !$0 { addingSlot = nil } }
        )) {
            if let slot = addingSlot {
                RecipePickerSheet(
                    savedRecipes: viewModel.savedRecipes,
                    onPick: { recipe in
                        let plan = MealPlan(date: slot.date, mealType: slot.type, recipeName: recipe.name, recipeJSON: recipe.recipeJSON)
                        modelContext.insert(plan)
                        try? modelContext.save()
                        addingSlot = nil
                    },
                    onDismiss: { addingSlot = nil }
                )
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Meal Planner")
                    .font(AppTheme.serifTitle()).foregroundStyle(AppTheme.text)
                Spacer()
            }
            .padding(.horizontal, AppTheme.padding)
            .padding(.top, 20)

            HStack(spacing: 20) {
                Button {
                    withAnimation { weekOffset -= 1 }
                } label: {
                    Image(systemName: "chevron.left").foregroundStyle(AppTheme.accent)
                }
                Spacer()
                Text(weekLabel)
                    .font(AppTheme.body(14).weight(.medium))
                    .foregroundStyle(AppTheme.text)
                Spacer()
                Button {
                    withAnimation { weekOffset += 1 }
                } label: {
                    Image(systemName: "chevron.right").foregroundStyle(AppTheme.accent)
                }
            }
            .padding(.horizontal, AppTheme.padding)
            .padding(.bottom, 8)
        }
    }

    // MARK: - Day card

    private func dayCard(date: Date) -> some View {
        let cal    = Calendar.current
        let isToday = cal.isDateInToday(date)
        let fmt    = DateFormatter(); fmt.dateFormat = "EEE d"
        let dayStr = fmt.string(from: date)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(dayStr.uppercased())
                    .font(AppTheme.caption(11).weight(.bold))
                    .kerning(1.2)
                    .foregroundStyle(isToday ? AppTheme.accent : AppTheme.secondaryText)
                if isToday {
                    Text("TODAY")
                        .font(AppTheme.caption(9).weight(.bold))
                        .kerning(1)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(AppTheme.accent, in: Capsule())
                }
                Spacer()
            }

            ForEach(mealTypes, id: \.self) { type in
                mealSlot(date: date, type: type)
            }
        }
        .padding(AppTheme.padding)
        .background(AppTheme.cardBackground)
        .cornerRadius(AppTheme.cornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                .stroke(isToday ? AppTheme.accent.opacity(0.4) : AppTheme.border, lineWidth: isToday ? 1 : 0.5)
        )
    }

    // MARK: - Meal slot

    private func mealSlot(date: Date, type: String) -> some View {
        let cal     = Calendar.current
        let planned = mealPlans.first {
            cal.isDate($0.date, inSameDayAs: date) && $0.mealType == type
        }

        return HStack(spacing: 10) {
            Text(type)
                .font(AppTheme.caption(11).weight(.medium))
                .foregroundStyle(AppTheme.secondaryText)
                .frame(width: 70, alignment: .leading)

            if let plan = planned {
                HStack {
                    Text(plan.recipeName)
                        .font(AppTheme.body(13))
                        .foregroundStyle(AppTheme.text)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        modelContext.delete(plan)
                        try? modelContext.save()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryText.opacity(0.5))
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(AppTheme.accent.opacity(0.08))
                .cornerRadius(6)
            } else {
                Button {
                    addingSlot = (date: date, type: type)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus").font(.system(size: 11))
                        Text("Add")
                    }
                    .font(AppTheme.caption(11))
                    .foregroundStyle(AppTheme.secondaryText)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(AppTheme.border.opacity(0.5))
                    .cornerRadius(6)
                }
            }
        }
    }
}

// MARK: - Recipe picker sheet

private struct RecipePickerSheet: View {
    let savedRecipes: [Recipe]
    let onPick: (Recipe) -> Void
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                if savedRecipes.isEmpty {
                    VStack(spacing: 20) {
                        Spacer()
                        Image(systemName: "book.pages")
                            .font(.system(size: 48, weight: .light))
                            .foregroundStyle(AppTheme.accent.opacity(0.3))
                        Text("No saved recipes yet.")
                            .font(AppTheme.body()).foregroundStyle(AppTheme.secondaryText)
                        Spacer()
                    }
                } else {
                    List(savedRecipes) { recipe in
                        Button {
                            onPick(recipe)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(recipe.name.isEmpty ? "Untitled" : recipe.name)
                                    .font(AppTheme.body()).foregroundStyle(AppTheme.text)
                                Text(recipe.createdAt, style: .date)
                                    .font(AppTheme.caption(12)).foregroundStyle(AppTheme.secondaryText)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Pick a Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onDismiss)
                }
            }
        }
        .chefCanvasBackground()
    }
}
