import SwiftUI

// MARK: - CookModeView

/// SRS F-06: Full-screen text Cook Mode with manual step navigation.
struct CookModeView: View {
    @Environment(CookingViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    @State private var question = ""
    @State private var isSendingQuestion = false
    @State private var showCompletionAlert = false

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
    private var progress: Double {
        guard hasSteps else { return 0 }
        return Double(viewModel.currentStepIndex + 1) / Double(viewModel.cookSteps.count)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Minimalist Progress Header
            VStack(spacing: 12) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    Spacer()
                    Text("STEP \(viewModel.currentStepIndex + 1) OF \(viewModel.cookSteps.count)")
                        .font(AppTheme.caption(12).weight(.bold))
                        .kerning(1.5)
                        .foregroundStyle(AppTheme.secondaryText)
                    Spacer()
                    Spacer().frame(width: 20)
                }
                .padding(.horizontal, AppTheme.padding)
                
                // Thin Progress Bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(AppTheme.border)
                            .frame(height: 2)
                        Rectangle()
                            .fill(AppTheme.accent)
                            .frame(width: geo.size.width * progress, height: 2)
                            .animation(.spring(), value: progress)
                    }
                }
                .frame(height: 2)
            }
            .padding(.top, 16)

            Spacer()

            // Step Content
            ScrollView {
                VStack(spacing: 40) {
                    Text("\(viewModel.currentStepIndex + 1)")
                        .font(AppTheme.serifTitle(48))
                        .foregroundStyle(AppTheme.accent.opacity(0.3))
                    
                    Text(currentStep)
                        .font(AppTheme.serifTitle(28))
                        .foregroundStyle(AppTheme.text)
                        .multilineTextAlignment(.center)
                        .lineSpacing(10)
                        .padding(.horizontal, 32)
                        .id(viewModel.currentStepIndex)
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                }
                .padding(.vertical, 60)
            }
            .gesture(swipeGesture)

            Spacer()

            // Navigation Arrows
            HStack {
                Button(action: goBack) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 24, weight: .light))
                        .padding(20)
                }
                .disabled(isFirstStep)
                .foregroundStyle(isFirstStep ? AppTheme.border : AppTheme.accent)

                Spacer()
                
                Button(action: goNext) {
                    HStack(spacing: 8) {
                        Text(isLastStep ? "FINISH" : "")
                            .font(AppTheme.caption(14).weight(.bold))
                        Image(systemName: isLastStep ? "checkmark" : "arrow.right")
                            .font(.system(size: 24, weight: .light))
                    }
                    .padding(20)
                }
                .foregroundStyle(AppTheme.accent)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .chefCanvasBackground()
        .navigationBarHidden(true)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .alert("Bon Appétit!", isPresented: $showCompletionAlert) {
            Button("Done") { dismiss() }
        } message: {
            Text("You've completed all the steps. Enjoy your creation!")
        }
    }

    private func goNext() {
        if isLastStep { showCompletionAlert = true }
        else { withAnimation { viewModel.currentStepIndex += 1 } }
    }

    private func goBack() {
        if !isFirstStep { withAnimation { viewModel.currentStepIndex -= 1 } }
    }

    private var swipeGesture: some Gesture {
        DragGesture().onEnded { value in
            if value.translation.width < -50 { goNext() }
            else if value.translation.width > 50 { goBack() }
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
