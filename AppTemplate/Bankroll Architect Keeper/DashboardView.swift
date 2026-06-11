import SwiftData
import SwiftUI

struct DashboardView: View {
    @Query(sort: \GamingSession.scheduledAt) private var sessions: [GamingSession]
    @Query private var budgets: [MonthlyBudget]
    @Query private var profiles: [UserProfile]
    @State private var showPlanner = false
    @State private var showQuickStart = false
    var onShowAnalytics: () -> Void = {}

    private var snapshot: BudgetSnapshot {
        BudgetCalculator.snapshot(for: .now, budgets: budgets, sessions: sessions)
    }

    private var upcoming: GamingSession? {
        sessions.first { $0.state == .active }
            ?? sessions.first { $0.state == .planned && $0.scheduledAt >= .now }
    }

    private var recent: [GamingSession] {
        sessions.filter { $0.state == .completed }.suffix(3).reversed()
    }

    var body: some View {
        OceanScreen {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hello, \(profiles.first?.name ?? "Player")")
                            .font(.largeTitle.bold())
                        Text(Date.now.formatted(.dateTime.month(.wide).year()))
                            .foregroundStyle(AppTheme.secondaryText)
                    }

                    BudgetOverviewCard(snapshot: snapshot)

                    if let upcoming {
                        UpcomingSessionCard(
                            session: upcoming,
                            onSessionCompleted: onShowAnalytics
                        )
                    } else {
                        GlassCard {
                            EmptyStateView(
                                symbol: "calendar.badge.plus",
                                title: "No upcoming sessions",
                                message: "Create a plan before you play so your time and budget have clear limits."
                            )
                            Button("Plan a Session") { showPlanner = true }
                                .buttonStyle(PrimaryButtonStyle())
                        }
                    }

                    LazyVGrid(columns: [.init(), .init()], spacing: 16) {
                        DashboardAction(
                            title: "Create Session",
                            symbol: "plus",
                            tint: AppTheme.cyan
                        ) { showPlanner = true }
                        NavigationLink {
                            CalendarView(onShowAnalytics: onShowAnalytics)
                        } label: {
                            DashboardActionLabel(title: "Calendar", symbol: "calendar", tint: .blue)
                        }
                        NavigationLink {
                            AnalyticsView()
                        } label: {
                            DashboardActionLabel(
                                title: "Analytics",
                                symbol: "chart.line.uptrend.xyaxis",
                                tint: AppTheme.gold
                            )
                        }
                        DashboardAction(
                            title: "Quick Start",
                            symbol: "waveform.path.ecg",
                            tint: AppTheme.emerald
                        ) { showQuickStart = true }
                    }

                    if !recent.isEmpty {
                        Text("Recent Activity").font(.title2.bold())
                        GlassCard {
                            VStack(spacing: 14) {
                                ForEach(recent) { session in
                                    HStack {
                                        Image(systemName: "waveform.path.ecg")
                                            .foregroundStyle(
                                                (session.finalResult ?? 0) >= 0
                                                    ? AppTheme.emerald : AppTheme.coral
                                            )
                                        VStack(alignment: .leading) {
                                            Text(session.game.rawValue)
                                            Text(session.scheduledAt, style: .date)
                                                .font(.caption)
                                                .foregroundStyle(AppTheme.secondaryText)
                                        }
                                        Spacer()
                                        Text(AppCurrency.format(session.finalResult ?? 0, sign: true))
                                            .font(.headline.monospacedDigit())
                                            .foregroundStyle(
                                                (session.finalResult ?? 0) >= 0
                                                    ? AppTheme.emerald : AppTheme.coral
                                            )
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showPlanner) {
            NavigationStack { SessionPlannerView() }
        }
        .sheet(isPresented: $showQuickStart) {
            NavigationStack { SessionPlannerView(quickStart: true) }
        }
    }
}

struct BudgetOverviewCard: View {
    let snapshot: BudgetSnapshot

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "wallet.bifold")
                        .font(.title2)
                        .foregroundStyle(AppTheme.cyan)
                    VStack(alignment: .leading) {
                        Text("Monthly Bankroll")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.secondaryText)
                        Text(AppCurrency.format(snapshot.bankroll))
                            .font(.largeTitle.monospacedDigit())
                    }
                }
                HStack {
                    budgetValue("Allocated", snapshot.allocated, AppTheme.cyan)
                    Spacer()
                    budgetValue("Spent", snapshot.spent, AppTheme.coral)
                    Spacer()
                    budgetValue("Available", snapshot.available, AppTheme.emerald)
                }
                VStack(spacing: 7) {
                    HStack {
                        Text("Budget Allocation")
                        Spacer()
                        Text(snapshot.allocationProgress, format: .percent.precision(.fractionLength(0)))
                    }
                    .font(.caption)
                    ProgressView(value: snapshot.allocationProgress)
                        .tint(AppTheme.cyan)
                }
            }
        }
    }

    private func budgetValue(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(AppTheme.secondaryText)
            Text(AppCurrency.format(value))
                .font(.headline.monospacedDigit())
                .foregroundStyle(color)
        }
    }
}

struct UpcomingSessionCard: View {
    let session: GamingSession
    var onSessionCompleted: () -> Void = {}

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Upcoming Session").font(.title3.bold())
                    Spacer()
                    Text(session.scheduledAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(AppTheme.cyan)
                }
                HStack {
                    Image(systemName: "clock")
                        .font(.title2)
                        .foregroundStyle(AppTheme.sapphire)
                    VStack(alignment: .leading) {
                        Text(session.game.rawValue).font(.headline)
                        Text(session.scheduledAt.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("Budget").font(.caption).foregroundStyle(AppTheme.secondaryText)
                        Text(AppCurrency.format(session.plannedBudget))
                            .foregroundStyle(AppTheme.cyan)
                            .font(.title3.monospacedDigit())
                    }
                }
                if let target = session.targetResult {
                    Label("Target: \(AppCurrency.format(target))", systemImage: "target")
                        .foregroundStyle(AppTheme.gold)
                }
                NavigationLink {
                    LiveSessionView(
                        session: session,
                        onSessionCompleted: onSessionCompleted
                    )
                } label: {
                    Text(session.state == .active ? "Continue Session" : "Start Session")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}

struct DashboardActionLabel: View {
    let title: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: 52, height: 52)
                .background(tint.opacity(0.16), in: Circle())
            Text(title).font(.subheadline.bold()).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, minHeight: 130)
        .background(.blue.opacity(0.35), in: RoundedRectangle(cornerRadius: 22))
    }
}

struct DashboardAction: View {
    let title: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            DashboardActionLabel(title: title, symbol: symbol, tint: tint)
        }
        .buttonStyle(.plain)
    }
}
