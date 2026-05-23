//
//  CookingAssistantApp.swift
//  CookingAssistant
//
//  Created by Richie on 20/05/2026.
//

import SwiftUI
import SwiftData

@main
struct CookingAssistantApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var viewModel = CookingViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if hasCompletedOnboarding {
                    MainTabView()
                } else {
                    OnboardingView()
                }
            }
            .environment(viewModel)
        }
        .modelContainer(PersistenceController.shared.container)
    }
}
