import SwiftUI

struct HomeView: View {
    @Environment(CookingViewModel.self) private var viewModel
    @Binding var selectedTab: Int
    @State private var navigateToCamera = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("The Kitchen")
                        .font(AppTheme.serifTitle(40))
                        .foregroundStyle(AppTheme.text)
                    
                    Text("What are we creating today?")
                        .font(AppTheme.body())
                        .foregroundStyle(AppTheme.secondaryText)
                }
                .padding(.top, 40)
                
                // Primary Action: Start Cooking
                Button {
                    navigateToCamera = true
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("New Recipe")
                                .font(AppTheme.serifTitle(22))
                            Text("Identify ingredients via camera")
                                .font(AppTheme.caption())
                        }
                        Spacer()
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 32, weight: .light))
                    }
                    .padding(24)
                    .background(AppTheme.accent)
                    .foregroundStyle(.white)
                    .cornerRadius(AppTheme.cornerRadius)
                }
                
                // Recent Activity / History Preview
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text("RECENTS")
                            .font(AppTheme.caption(12).weight(.bold))
                            .kerning(1.5)
                            .foregroundStyle(AppTheme.secondaryText)
                        Spacer()
                        Button {
                            selectedTab = 1
                        } label: {
                            Text("View All")
                                .font(AppTheme.caption())
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    
                    if viewModel.savedRecipes.isEmpty {
                        Text("Your cookbook is waiting for its first entry.")
                            .font(AppTheme.body().italic())
                            .foregroundStyle(AppTheme.secondaryText)
                            .padding(.vertical, 20)
                    } else {
                        ForEach(viewModel.savedRecipes.prefix(3)) { recipe in
                            NavigationLink {
                                SavedRecipeView(recipe: recipe)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(recipe.name)
                                            .font(AppTheme.serifTitle(18))
                                            .foregroundStyle(AppTheme.text)
                                        Text(recipe.createdAt, style: .date)
                                            .font(AppTheme.caption(12))
                                            .foregroundStyle(AppTheme.secondaryText)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.border)
                                }
                                .padding(.vertical, 12)
                            }
                            Divider().background(AppTheme.border)
                        }
                    }
                }
                
                // Inspiration Card
                VStack(alignment: .leading, spacing: 16) {
                    Text("INSPIRATION")
                        .font(AppTheme.caption(12).weight(.bold))
                        .kerning(1.5)
                        .foregroundStyle(AppTheme.secondaryText)
                    
                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                            .fill(AppTheme.border.opacity(0.3))
                            .frame(height: 180)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Cooking Tip")
                                .font(AppTheme.caption(10).weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppTheme.accent, in: Capsule())
                                .foregroundStyle(.white)
                            
                            Text("Always let your protein rest before slicing to keep it juicy.")
                                .font(AppTheme.serifTitle(20))
                                .foregroundStyle(AppTheme.text)
                        }
                        .padding(20)
                    }
                }
                
                Spacer(minLength: 40)
            }
            .padding(.horizontal, AppTheme.padding)
        }
        .chefCanvasBackground()
        .navigationDestination(isPresented: $navigateToCamera) {
            CameraView()
        }
    }
}
