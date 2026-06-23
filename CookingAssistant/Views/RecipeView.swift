import SwiftUI
import PhotosUI

// MARK: - RecipeView

struct RecipeView: View {
    @Environment(CookingViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    @State private var question              = ""
    @State private var qaImage: UIImage?     = nil
    @State private var qaPhotoItem: PhotosPickerItem? = nil
    @State private var checkedIngredients: Set<Int> = []
    @State private var hiddenIngredients: Set<Int>  = []
    @State private var checkedSteps: Set<Int>       = []
    @State private var scaleFactor: Double           = 1.0
    @State private var timerEndDates: [Int: Date]   = [:]
    @State private var tipIndex: Int                 = 0
    @State private var navigateToCookMode    = false
    @State private var showCopiedToast       = false
    @FocusState private var inputFocused: Bool

    private let scaleOptions: [(Double, String)] = [(0.5,"½×"),(1,"1×"),(2,"2×"),(3,"3×")]

    var body: some View {
        VStack(spacing: 0) {
            navBar
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: 1).id("top")
                        if viewModel.isGenerating && viewModel.recipeData == nil {
                            loadingView
                        } else if let recipe = viewModel.recipeData {
                            recipeHero(recipe)
                            metaRow(recipe)
                            scaleRow
                            ingredientsCard(recipe)
                            stepsCard(recipe)
                            if !recipe.tips.isEmpty { tipsCard(recipe) }
                            nutritionSection
                            startCookingButton
                            chatSection
                        } else if !viewModel.recipeText.isEmpty {
                            Text(viewModel.recipeText)
                                .font(AppTheme.body())
                                .foregroundStyle(AppTheme.text)
                                .padding(AppTheme.padding)
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(.bottom, 120)
                }
                .onChange(of: viewModel.qaThread.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.3)) { proxy.scrollTo("bottom", anchor: .bottom) }
                }
                .onChange(of: viewModel.recipeData != nil) { _, has in
                    if has { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { proxy.scrollTo("top", anchor: .top) } }
                }
            }
        }
        .chefCanvasBackground()
        .navigationBarHidden(true)
        .safeAreaInset(edge: .bottom) { inputBar }
        .navigationDestination(isPresented: $navigateToCookMode) { CookModeView() }
        .onChange(of: qaPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) { qaImage = UIImage(data: data) }
                qaPhotoItem = nil
            }
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) { Button("OK", role: .cancel) {} } message: { Text(viewModel.errorMessage ?? "") }
        .overlay(alignment: .top) {
            if showCopiedToast {
                Text("Shopping list copied!")
                    .font(AppTheme.caption(13).weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(AppTheme.accent, in: Capsule())
                    .padding(.top, 60)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    // MARK: - Nav bar

    private var navBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(AppTheme.accent)
            }
            Spacer()
            Text("RECIPE")
                .font(AppTheme.caption(13).weight(.bold))
                .kerning(2)
                .foregroundStyle(AppTheme.secondaryText)
            Spacer()
            HStack(spacing: 14) {
                if viewModel.isGenerating {
                    Button { viewModel.cancelGeneration() } label: {
                        Image(systemName: "stop.fill").font(.system(size: 16)).foregroundStyle(.red)
                    }
                } else if let recipe = viewModel.recipeData {
                    ShareLink(item: shareText(recipe)) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 17))
                            .foregroundStyle(AppTheme.accent)
                    }
                }
            }
        }
        .padding(.horizontal, AppTheme.padding)
        .padding(.vertical, 14)
    }

    // MARK: - Loading

    private var loadingView: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 140)
            ProgressView().scaleEffect(1.2).tint(AppTheme.accent)
            Text("THE CHEF IS CRAFTING YOUR RECIPE")
                .font(AppTheme.caption(11).weight(.bold))
                .kerning(2).foregroundStyle(AppTheme.secondaryText)
            Spacer(minLength: 140)
        }.frame(maxWidth: .infinity)
    }

    // MARK: - Hero

    private func recipeHero(_ r: RecipeData) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            difficultyBadge(r.difficulty)
            Text(r.name).font(AppTheme.serifTitle(28)).foregroundStyle(AppTheme.text)
            Text(r.description).font(AppTheme.body(15)).foregroundStyle(AppTheme.secondaryText).lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppTheme.padding)
    }

    private func difficultyBadge(_ level: String) -> some View {
        Text(level.uppercased())
            .font(AppTheme.caption(10).weight(.bold)).kerning(1)
            .foregroundStyle(AppTheme.accent)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .overlay(Capsule().stroke(AppTheme.accent.opacity(0.4), lineWidth: 1))
    }

    // MARK: - Meta chips

    private func metaRow(_ r: RecipeData) -> some View {
        HStack(spacing: 10) {
            metaChip(icon: "clock",    label: "Prep",   value: r.prepTime)
            metaChip(icon: "flame",    label: "Cook",   value: r.cookTime)
            metaChip(icon: "person.2", label: "Serves", value: scaledServings(r.servings))
        }
        .padding(.horizontal, AppTheme.padding)
        .padding(.bottom, 12)
    }

    private func metaChip(icon: String, label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 15)).foregroundStyle(AppTheme.accent)
            Text(value).font(AppTheme.body(13).weight(.semibold)).foregroundStyle(AppTheme.text)
            Text(label.uppercased()).font(AppTheme.caption(9).weight(.bold)).kerning(0.8).foregroundStyle(AppTheme.secondaryText)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(AppTheme.cardBackground)
        .cornerRadius(AppTheme.cornerRadius)
        .overlay(RoundedRectangle(cornerRadius: AppTheme.cornerRadius).stroke(AppTheme.border, lineWidth: 0.5))
    }

    // MARK: - Scale row

    private var scaleRow: some View {
        HStack(spacing: 0) {
            Text("SCALE").font(AppTheme.caption(11).weight(.bold)).kerning(1.5).foregroundStyle(AppTheme.secondaryText)
            Spacer()
            HStack(spacing: 6) {
                ForEach(scaleOptions, id: \.0) { factor, label in
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { scaleFactor = factor }
                    } label: {
                        Text(label)
                            .font(AppTheme.caption(13).weight(.semibold))
                            .foregroundStyle(scaleFactor == factor ? .white : AppTheme.secondaryText)
                            .frame(width: 40, height: 32)
                            .background(scaleFactor == factor ? AppTheme.accent : AppTheme.cardBackground, in: RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppTheme.border, lineWidth: 0.5))
                    }
                }
            }
        }
        .padding(.horizontal, AppTheme.padding)
        .padding(.bottom, 12)
    }

    // MARK: - Ingredients card

    private func ingredientsCard(_ r: RecipeData) -> some View {
        sectionCard(title: "INGREDIENTS", icon: "list.bullet") {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Spacer()
                    Button {
                        let list = r.ingredients
                            .enumerated()
                            .filter { !hiddenIngredients.contains($0.offset) }
                            .map { "• \(scaleAmount($0.element.amount, by: scaleFactor)) \($0.element.item)" }
                            .joined(separator: "\n")
                        UIPasteboard.general.string = list
                        withAnimation { showCopiedToast = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            withAnimation { showCopiedToast = false }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.doc").font(.system(size: 11))
                            Text("Copy list").font(AppTheme.caption(11))
                        }
                        .foregroundStyle(AppTheme.accent)
                    }
                }
                .padding(.bottom, 8)

                ForEach(Array(r.ingredients.enumerated()), id: \.offset) { idx, ingredient in
                    if !hiddenIngredients.contains(idx) {
                        HStack(spacing: 12) {
                            Button {
                                if checkedIngredients.contains(idx) { checkedIngredients.remove(idx) }
                                else { checkedIngredients.insert(idx) }
                            } label: {
                                Image(systemName: checkedIngredients.contains(idx) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20))
                                    .foregroundStyle(checkedIngredients.contains(idx) ? AppTheme.accent : AppTheme.border)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(ingredient.item)
                                    .font(AppTheme.body(15))
                                    .foregroundStyle(checkedIngredients.contains(idx) ? AppTheme.secondaryText : AppTheme.text)
                                    .strikethrough(checkedIngredients.contains(idx))
                                if !ingredient.amount.isEmpty {
                                    Text(scaleAmount(ingredient.amount, by: scaleFactor))
                                        .font(AppTheme.caption(12)).foregroundStyle(AppTheme.secondaryText)
                                }
                            }
                            Spacer()
                            Button {
                                withAnimation(.easeOut(duration: 0.2)) { _ = hiddenIngredients.insert(idx) }
                            } label: {
                                Image(systemName: "xmark").font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppTheme.secondaryText.opacity(0.4)).padding(6)
                            }
                        }
                        .padding(.vertical, 10)
                        let next = r.ingredients.indices.filter { i in i > idx && !hiddenIngredients.contains(i) }
                        if !next.isEmpty { Divider().background(AppTheme.border) }
                    }
                }
            }
        }
    }

    // MARK: - Steps card

    private func stepsCard(_ r: RecipeData) -> some View {
        sectionCard(title: "INSTRUCTIONS", icon: "text.alignleft") {
            VStack(spacing: 16) {
                ForEach(Array(r.steps.enumerated()), id: \.offset) { _, step in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 14) {
                            Button {
                                if checkedSteps.contains(step.number) { checkedSteps.remove(step.number) }
                                else { checkedSteps.insert(step.number) }
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(checkedSteps.contains(step.number) ? AppTheme.accent : AppTheme.accent.opacity(0.1))
                                        .frame(width: 30, height: 30)
                                    if checkedSteps.contains(step.number) {
                                        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                                    } else {
                                        Text("\(step.number)").font(AppTheme.caption(12).weight(.bold)).foregroundStyle(AppTheme.accent)
                                    }
                                }
                            }.padding(.top, 1)

                            Text(step.text)
                                .font(AppTheme.body(15))
                                .foregroundStyle(checkedSteps.contains(step.number) ? AppTheme.secondaryText : AppTheme.text)
                                .lineSpacing(4).strikethrough(checkedSteps.contains(step.number))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        // Timer row if step has a duration
                        if let duration = parseDuration(from: step.text) {
                            timerRow(stepNumber: step.number, duration: duration)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Timer

    private func timerRow(stepNumber: Int, duration: Int) -> some View {
        HStack(spacing: 8) {
            if let endDate = timerEndDates[stepNumber] {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let remaining = max(0, Int(endDate.timeIntervalSince(ctx.date)))
                    HStack(spacing: 6) {
                        Image(systemName: remaining == 0 ? "checkmark.circle.fill" : "timer")
                            .font(.system(size: 13))
                            .foregroundStyle(remaining == 0 ? .green : AppTheme.accent)
                        Text(remaining == 0 ? "Done!" : timeString(remaining))
                            .font(AppTheme.caption(13).monospacedDigit().weight(.medium))
                            .foregroundStyle(remaining == 0 ? .green : AppTheme.accent)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(AppTheme.accent.opacity(0.08), in: Capsule())
                }
                Button {
                    timerEndDates.removeValue(forKey: stepNumber)
                } label: {
                    Image(systemName: "xmark.circle").font(.system(size: 14)).foregroundStyle(AppTheme.secondaryText)
                }
            } else {
                Button {
                    timerEndDates[stepNumber] = Date().addingTimeInterval(TimeInterval(duration))
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "timer").font(.system(size: 12))
                        Text("Start \(timeString(duration)) timer")
                            .font(AppTheme.caption(12).weight(.medium))
                    }
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(AppTheme.accent.opacity(0.08), in: Capsule())
                }
            }
            Spacer()
        }
        .padding(.leading, 44)
    }

    // MARK: - Tips card

    private func tipsCard(_ r: RecipeData) -> some View {
        sectionCard(title: "CHEF'S TIPS", icon: "lightbulb") {
            VStack(spacing: 14) {
                // Auto-cycling tip
                ZStack {
                    ForEach(r.tips.indices, id: \.self) { i in
                        HStack(alignment: .top, spacing: 10) {
                            Text("💡")
                                .font(.system(size: 14))
                            Text(r.tips[i])
                                .font(AppTheme.body(14))
                                .foregroundStyle(AppTheme.text)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                        }
                        .opacity(tipIndex == i ? 1 : 0)
                        .offset(y: tipIndex == i ? 0 : 10)
                        .animation(.easeInOut(duration: 0.5), value: tipIndex)
                    }
                }
                .frame(minHeight: 48, alignment: .top)

                // Dot indicators + manual tap
                if r.tips.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(r.tips.indices, id: \.self) { i in
                            Circle()
                                .fill(i == tipIndex ? AppTheme.accent : AppTheme.accent.opacity(0.25))
                                .frame(width: i == tipIndex ? 7 : 5, height: i == tipIndex ? 7 : 5)
                                .animation(.easeInOut(duration: 0.3), value: tipIndex)
                                .onTapGesture { tipIndex = i }
                        }
                        Spacer()
                        Button {
                            withAnimation {
                                tipIndex = (tipIndex + 1) % r.tips.count
                            }
                        } label: {
                            Image(systemName: "arrow.right.circle")
                                .font(.system(size: 18))
                                .foregroundStyle(AppTheme.accent.opacity(0.7))
                        }
                    }
                }
            }
        }
        .onAppear {
            guard r.tips.count > 1 else { return }
            startTipTimer(count: r.tips.count)
        }
    }

    private func startTipTimer(count: Int) {
        Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { t in
            guard count > 1 else { t.invalidate(); return }
            withAnimation(.easeInOut(duration: 0.5)) {
                tipIndex = (tipIndex + 1) % count
            }
        }
    }

    // MARK: - Nutrition section

    private var nutritionSection: some View {
        Group {
            if let n = viewModel.nutritionData {
                sectionCard(title: "NUTRITION", icon: "chart.bar") {
                    VStack(spacing: 12) {
                        HStack {
                            VStack(spacing: 2) {
                                Text("\(n.calories)").font(AppTheme.serifTitle(32)).foregroundStyle(AppTheme.accent)
                                Text("CALORIES").font(AppTheme.caption(9).weight(.bold)).kerning(1).foregroundStyle(AppTheme.secondaryText)
                            }
                            Spacer()
                            macroChip(label: "Protein", value: n.protein, color: .blue.opacity(0.7))
                            macroChip(label: "Carbs",   value: n.carbs,   color: .orange.opacity(0.7))
                            macroChip(label: "Fat",     value: n.fat,     color: .purple.opacity(0.7))
                            macroChip(label: "Fiber",   value: n.fiber,   color: .green.opacity(0.7))
                        }
                        Text(n.note)
                            .font(AppTheme.caption(11))
                            .foregroundStyle(AppTheme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                Button {
                    Task { await viewModel.fetchNutrition() }
                } label: {
                    HStack(spacing: 8) {
                        if viewModel.isFetchingNutrition {
                            ProgressView().scaleEffect(0.7).tint(.white)
                        } else {
                            Image(systemName: "chart.bar").font(.system(size: 14))
                        }
                        Text(viewModel.isFetchingNutrition ? "Calculating..." : "Get Nutrition Info")
                            .font(AppTheme.body(14).weight(.medium))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(AppTheme.accent.opacity(0.1))
                    .foregroundStyle(AppTheme.accent)
                    .cornerRadius(AppTheme.cornerRadius)
                    .overlay(RoundedRectangle(cornerRadius: AppTheme.cornerRadius).stroke(AppTheme.accent.opacity(0.3), lineWidth: 1))
                }
                .disabled(viewModel.isFetchingNutrition || viewModel.recipeData == nil)
                .padding(.horizontal, AppTheme.padding)
                .padding(.bottom, 12)
            }
        }
    }

    private func macroChip(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(AppTheme.body(13).weight(.semibold)).foregroundStyle(color)
            Text(label.uppercased()).font(AppTheme.caption(8).weight(.bold)).kerning(0.5).foregroundStyle(AppTheme.secondaryText)
        }
        .frame(width: 52)
    }

    // MARK: - Section card

    private func sectionCard<C: View>(title: String, icon: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 12)).foregroundStyle(AppTheme.accent)
                Text(title).font(AppTheme.caption(11).weight(.bold)).kerning(1.5).foregroundStyle(AppTheme.secondaryText)
            }
            content()
        }
        .padding(AppTheme.padding)
        .background(AppTheme.cardBackground)
        .cornerRadius(AppTheme.cornerRadius)
        .overlay(RoundedRectangle(cornerRadius: AppTheme.cornerRadius).stroke(AppTheme.border, lineWidth: 0.5))
        .padding(.horizontal, AppTheme.padding)
        .padding(.bottom, 12)
    }

    // MARK: - Start cooking

    private var startCookingButton: some View {
        Button {
            viewModel.startCookMode()
            navigateToCookMode = true
        } label: {
            HStack(spacing: 8) {
                Text("Start Cooking").font(AppTheme.body().weight(.semibold))
                Image(systemName: "arrow.right").font(.system(size: 15, weight: .semibold))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 18)
            .background(AppTheme.accent).foregroundStyle(.white).cornerRadius(AppTheme.cornerRadius)
        }
        .padding(.horizontal, AppTheme.padding).padding(.vertical, 8)
    }

    // MARK: - Chat

    private var chatSection: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Rectangle().frame(height: 0.5).foregroundStyle(AppTheme.border)
                HStack(spacing: 6) {
                    Image(systemName: "fork.knife").font(.system(size: 10)).foregroundStyle(AppTheme.accent)
                    Text("ASK THE CHEF").font(AppTheme.caption(10).weight(.bold)).kerning(1.5).foregroundStyle(AppTheme.secondaryText)
                }
                Rectangle().frame(height: 0.5).foregroundStyle(AppTheme.border)
            }
            .padding(.horizontal, AppTheme.padding).padding(.vertical, 20)

            if viewModel.qaThread.isEmpty {
                Text("Ask about substitutions, technique, nutrition — anything.")
                    .font(AppTheme.body(14)).foregroundStyle(AppTheme.secondaryText)
                    .multilineTextAlignment(.center).padding(.horizontal, AppTheme.padding).padding(.bottom, 16)
            } else {
                VStack(spacing: 20) {
                    ForEach(viewModel.qaThread) { entry in chatBubble(entry) }
                }
                .padding(.horizontal, AppTheme.padding)
            }
        }
    }

    private func chatBubble(_ entry: QAEntry) -> some View {
        VStack(alignment: .trailing, spacing: 10) {
            HStack(alignment: .top, spacing: 6) {
                Spacer(minLength: 40)
                VStack(alignment: .trailing, spacing: 6) {
                    if let img = entry.questionImage {
                        Image(uiImage: img).resizable().scaledToFill()
                            .frame(width: 160, height: 110).clipped().cornerRadius(14)
                    }
                    if !entry.question.isEmpty {
                        Text(entry.question).font(AppTheme.body(15)).foregroundStyle(.white)
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
                Button { withAnimation { viewModel.deleteQAEntry(id: entry.id) } } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 18)).foregroundStyle(AppTheme.border)
                }.padding(.top, 4)
            }
            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    Circle().fill(AppTheme.accent.opacity(0.1)).frame(width: 30, height: 30)
                    Image(systemName: "fork.knife").font(.system(size: 13)).foregroundStyle(AppTheme.accent)
                }.padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    if entry.answer.isEmpty && entry.isStreaming {
                        HStack(spacing: 4) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle().fill(AppTheme.accent.opacity(0.4)).frame(width: 6, height: 6)
                            }
                        }
                        .padding(12).background(AppTheme.cardBackground).cornerRadius(18)
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.border, lineWidth: 0.5))
                    } else {
                        Text(entry.answer).font(AppTheme.body(15)).foregroundStyle(AppTheme.text).lineSpacing(4)
                            .padding(12).background(AppTheme.cardBackground).cornerRadius(18)
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.border, lineWidth: 0.5))
                        if entry.isStreaming {
                            ProgressView().scaleEffect(0.5).tint(AppTheme.accent).padding(.leading, 4)
                        }
                    }
                }
                Spacer(minLength: 40)
            }
        }
    }

    // MARK: - Input bar

    private var inputBar: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(spacing: 6) {
                if let img = qaImage {
                    HStack {
                        Image(uiImage: img).resizable().scaledToFill()
                            .frame(width: 56, height: 56).clipped().cornerRadius(8)
                        Button { qaImage = nil } label: {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 18)).foregroundStyle(AppTheme.secondaryText)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, AppTheme.padding).padding(.top, 8)
                }
                HStack(spacing: 10) {
                    PhotosPicker(selection: $qaPhotoItem, matching: .images) {
                        Image(systemName: "photo").font(.system(size: 20)).foregroundStyle(AppTheme.secondaryText).padding(6)
                    }
                    TextField("Ask the chef anything...", text: $question, axis: .vertical)
                        .font(AppTheme.body(15)).lineLimit(1...4).focused($inputFocused)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(AppTheme.cardBackground)
                        .cornerRadius(AppTheme.cornerRadius)
                        .overlay(RoundedRectangle(cornerRadius: AppTheme.cornerRadius).stroke(AppTheme.border, lineWidth: 0.5))
                    Button { sendQuestion() } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                            .foregroundStyle(question.isEmpty && qaImage == nil ? AppTheme.border : AppTheme.accent)
                    }.disabled(question.isEmpty && qaImage == nil)
                }
                .padding(.horizontal, AppTheme.padding).padding(.vertical, 10)
            }
            .background(AppTheme.background.opacity(0.97))
        }
    }

    private func sendQuestion() {
        let trimmed = question.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty || qaImage != nil else { return }
        let img = qaImage; question = ""; qaImage = nil; inputFocused = false
        Task { await viewModel.sendFollowUp(trimmed.isEmpty ? "What can you tell me about this image?" : trimmed, image: img) }
    }

    // MARK: - Helpers

    private func shareText(_ r: RecipeData) -> String {
        var t = "🍽️ \(r.name)\n\(r.description)\n\n"
        t += "Serves \(r.servings) · Prep \(r.prepTime) · Cook \(r.cookTime)\n\n"
        t += "INGREDIENTS\n" + r.ingredients.map { "• \(scaleAmount($0.amount, by: scaleFactor)) \($0.item)" }.joined(separator: "\n")
        t += "\n\nINSTRUCTIONS\n" + r.steps.map { "\($0.number). \($0.text)" }.joined(separator: "\n")
        if !r.tips.isEmpty { t += "\n\nTIPS\n" + r.tips.map { "• \($0)" }.joined(separator: "\n") }
        return t
    }

    private func scaleAmount(_ amount: String, by factor: Double) -> String {
        guard factor != 1.0, !amount.isEmpty else { return amount }
        let pattern = try? NSRegularExpression(pattern: #"(\d+(?:[./]\d+)?)"#)
        let ns = amount as NSString
        guard let match = pattern?.firstMatch(in: amount, range: NSRange(location: 0, length: ns.length)),
              let r = Range(match.range(at: 1), in: amount) else { return amount }
        let numStr = String(amount[r])
        let value: Double
        if numStr.contains("/") {
            let p = numStr.split(separator: "/")
            value = (Double(p[0]) ?? 1) / (Double(p[1]) ?? 1)
        } else { value = Double(numStr) ?? 1 }
        let scaled = value * factor
        let formatted = formatNum(scaled)
        return amount.replacingCharacters(in: r, with: formatted)
    }

    private func formatNum(_ n: Double) -> String {
        let whole = Int(n); let frac = n - Double(whole)
        let fracs: [(Double, String)] = [(0.25,"¼"),(0.33,"⅓"),(0.5,"½"),(0.67,"⅔"),(0.75,"¾")]
        if frac < 0.08 { return "\(whole == 0 ? 1 : whole)" }
        for (v, sym) in fracs { if abs(frac - v) < 0.08 { return whole == 0 ? sym : "\(whole) \(sym)" } }
        return String(format: n < 10 ? "%.1f" : "%.0f", n).replacingOccurrences(of: ".0", with: "")
    }

    private func scaledServings(_ servings: String) -> String {
        guard scaleFactor != 1.0 else { return servings }
        return scaleAmount(servings, by: scaleFactor)
    }

    private func parseDuration(from text: String) -> Int? {
        let lower = text.lowercased()
        let hrPat  = try? NSRegularExpression(pattern: #"(\d+)(?:\s*[-–]\s*\d+)?\s*(?:hours?|hrs?)"#)
        let minPat = try? NSRegularExpression(pattern: #"(\d+)(?:\s*[-–]\s*\d+)?\s*(?:minutes?|mins?)"#)
        let range  = NSRange(lower.startIndex..., in: lower)
        if let m = hrPat?.firstMatch(in: lower, range: range), let r = Range(m.range(at: 1), in: lower), let h = Int(lower[r]) { return h * 3600 }
        if let m = minPat?.firstMatch(in: lower, range: range), let r = Range(m.range(at: 1), in: lower), let mins = Int(lower[r]) { return mins * 60 }
        return nil
    }

    private func timeString(_ seconds: Int) -> String {
        let m = seconds / 60; let s = seconds % 60
        return m > 0 ? (s > 0 ? "\(m)m \(s)s" : "\(m)m") : "\(s)s"
    }
}
