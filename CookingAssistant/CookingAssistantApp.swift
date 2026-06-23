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

    private var keyIsReady: Bool {
        !Secrets.groqKey.isEmpty || KeychainService.load(key: "groq_api_key") != nil
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasCompletedOnboarding || keyIsReady {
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
