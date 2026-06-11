import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var bootstrapError: String?

    var body: some View {
        Group {
            if hasCompletedOnboarding {
                MainTabView()
            } else {
                OnboardingFlow {
                    hasCompletedOnboarding = true
                }
            }
        }
        .task {
            do {
                try AppBootstrap.prepare(context: modelContext)
            } catch {
                bootstrapError = "Your saved data could not be prepared. Please restart the app."
            }
        }
        .alert("Data Error", isPresented: .constant(bootstrapError != nil)) {
            Button("OK") { bootstrapError = nil }
        } message: {
            Text(bootstrapError ?? "")
        }
    }
}

struct MainTabView: View {
    @State private var selectedTab: MainTab = .home

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                DashboardView {
                    selectedTab = .analytics
                }
            }
                .tabItem { Label("Home", systemImage: "house") }
                .tag(MainTab.home)
            NavigationStack {
                CalendarView {
                    selectedTab = .analytics
                }
            }
                .tabItem { Label("Calendar", systemImage: "calendar") }
                .tag(MainTab.calendar)
            NavigationStack { AnalyticsView() }
                .tabItem { Label("Analytics", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(MainTab.analytics)
            NavigationStack { ProfileView() }
                .tabItem { Label("Profile", systemImage: "person") }
                .tag(MainTab.profile)
        }
        .tint(AppTheme.cyan)
        .preferredColorScheme(.dark)
    }
}

private enum MainTab: Hashable {
    case home
    case calendar
    case analytics
    case profile
}

#Preview {
    ContentView()
        .modelContainer(for: [MonthlyBudget.self, GamingSession.self, SessionTransaction.self, UserProfile.self], inMemory: true)
}
