import SwiftUI

struct OnboardingPage: Identifiable {
    let id: Int
    let symbol: String
    let title: String
    let message: String
    let colors: [Color]
}

struct OnboardingFlow: View {
    let onComplete: () -> Void
    @State private var page = 0

    private let pages = [
        OnboardingPage(
            id: 0,
            symbol: "wallet.bifold",
            title: "Control Your Budget",
            message: "Allocate funds across sessions and always know where your bankroll is going.",
            colors: [AppTheme.emerald, AppTheme.cyan]
        ),
        OnboardingPage(
            id: 1,
            symbol: "calendar.badge.clock",
            title: "Plan Every Session",
            message: "Schedule entertainment in advance and assign a budget before you play.",
            colors: [AppTheme.cyan, AppTheme.sapphire]
        ),
        OnboardingPage(
            id: 2,
            symbol: "scope",
            title: "Stay On Track",
            message: "Monitor spending, follow time limits and avoid exceeding your plan.",
            colors: [AppTheme.sapphire, AppTheme.cyan]
        ),
        OnboardingPage(
            id: 3,
            symbol: "chart.line.uptrend.xyaxis",
            title: "Learn From Every Session",
            message: "Compare planned versus actual results and improve your decision-making.",
            colors: [AppTheme.gold, AppTheme.emerald]
        ),
        OnboardingPage(
            id: 4,
            symbol: "shield",
            title: "Entertainment With Limits",
            message: "Set boundaries, track spending and keep gaming enjoyable.",
            colors: [AppTheme.emerald, AppTheme.cyan]
        )
    ]

    var body: some View {
        OceanScreen {
            VStack(spacing: 18) {
                TabView(selection: $page) {
                    ForEach(pages) { item in
                        VStack(spacing: 28) {
                            Spacer()
                            Image(systemName: item.symbol)
                                .font(.system(size: 92, weight: .light))
                                .foregroundStyle(item.colors.first ?? .white)
                                .frame(height: 220)

                            Text(item.title)
                                .font(.largeTitle.bold())
                                .multilineTextAlignment(.center)
                            Text(item.message)
                                .font(.title3)
                                .foregroundStyle(AppTheme.secondaryText)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                            Spacer()
                        }
                        .tag(item.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                Button(page == pages.count - 1 ? "Get Started" : "Next") {
                    if page == pages.count - 1 {
                        onComplete()
                    } else {
                        withAnimation { page += 1 }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 24)

                Text("18+ Only · Play Responsibly")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
                    .padding(.bottom, 12)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Spacer()
                Button("Skip", action: onComplete)
                    .foregroundStyle(AppTheme.cyan)
                    .accessibilityLabel("Skip onboarding")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
        }
    }
}
