import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            NavigationStack {
                CameraView()
            }
            .tabItem { Label("Cook", systemImage: "camera.fill") }

            NavigationStack {
                HistoryView()
            }
            .tabItem { Label("History", systemImage: "clock.fill") }
        }
    }
}
