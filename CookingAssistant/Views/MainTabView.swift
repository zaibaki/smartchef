import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView(selectedTab: $selectedTab)
                    .chefCanvasBackground()
            }
            .tag(0)
            .tabItem { Label("Home", systemImage: "house") }

            NavigationStack {
                HistoryView()
                    .chefCanvasBackground()
            }
            .tag(1)
            .tabItem { Label("Recipes", systemImage: "book.pages") }

            NavigationStack {
                MealPlannerView()
            }
            .tag(2)
            .tabItem { Label("Planner", systemImage: "calendar") }
        }
        .tint(AppTheme.accent)
    }
}
