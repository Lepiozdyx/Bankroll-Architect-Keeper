import Charts
import SwiftData
import SwiftUI

struct AnalyticsView: View {
    @Query(sort: \GamingSession.scheduledAt) private var sessions: [GamingSession]

    private var completed: [GamingSession] {
        sessions.filter { $0.state == .completed }
    }

    private var totalResult: Double {
        completed.reduce(0) { $0 + ($1.finalResult ?? 0) }
    }

    private var totalSpent: Double {
        completed.reduce(0) { $0 + $1.accumulatedLosses }
    }

    private var roi: Double {
        guard totalSpent > 0 else { return 0 }
        return totalResult / totalSpent
    }

    private var discipline: Double {
        let ratings = completed.compactMap(\.disciplineRating)
        guard !ratings.isEmpty else { return 0 }
        return Double(ratings.reduce(0, +)) / Double(ratings.count)
    }

    var body: some View {
        OceanScreen {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    LazyVGrid(columns: [.init(), .init()], spacing: 14) {
                        MetricTile(title: "Total Sessions", value: "\(sessions.count)", symbol: "calendar")
                        MetricTile(
                            title: "Completed",
                            value: "\(completed.count)",
                            symbol: "target",
                            tint: AppTheme.emerald
                        )
                        MetricTile(
                            title: "ROI",
                            value: roi.formatted(.percent.precision(.fractionLength(1))),
                            symbol: "chart.line.uptrend.xyaxis",
                            tint: roi >= 0 ? AppTheme.emerald : AppTheme.coral
                        )
                        MetricTile(
                            title: "Discipline",
                            value: discipline == 0 ? "—" : String(format: "%.1f/5", discipline),
                            symbol: "star",
                            tint: AppTheme.gold
                        )
                    }

                    if completed.isEmpty {
                        GlassCard {
                            EmptyStateView(
                                symbol: "chart.bar",
                                title: "No analytics yet",
                                message: "Complete your first session to see plan accuracy, bankroll trend and game distribution."
                            )
                        }
                    } else {
                        AnalyticsChartCard(title: "Plan vs Actual Spending") {
                            Chart(completed) { session in
                                BarMark(
                                    x: .value("Date", session.scheduledAt, unit: .day),
                                    y: .value("Planned", session.plannedBudget)
                                )
                                .foregroundStyle(AppTheme.cyan.opacity(0.45))
                                BarMark(
                                    x: .value("Date", session.scheduledAt, unit: .day),
                                    y: .value("Actual", session.accumulatedLosses)
                                )
                                .foregroundStyle(
                                    session.followedBudget ? AppTheme.emerald : AppTheme.coral
                                )
                            }
                        }

                        AnalyticsChartCard(title: "Bankroll Trend") {
                            if runningResults.isEmpty {
                                EmptyStateView(
                                    symbol: "chart.line.uptrend.xyaxis",
                                    title: "No trend data",
                                    message: "Completed sessions with a saved result will appear here."
                                )
                                .frame(height: 220)
                            } else {
                                Chart(runningResults) { point in
                                    LineMark(
                                        x: .value("Date", point.date),
                                        y: .value("Result", point.value)
                                    )
                                    .foregroundStyle(AppTheme.cyan)
                                    PointMark(
                                        x: .value("Date", point.date),
                                        y: .value("Result", point.value)
                                    )
                                    .foregroundStyle(AppTheme.cyan)
                                }
                            }
                        }

                        AnalyticsChartCard(title: "Game Distribution") {
                            Chart(gameDistribution, id: \.game) { item in
                                SectorMark(
                                    angle: .value("Budget", item.amount),
                                    innerRadius: .ratio(0.5)
                                )
                                .foregroundStyle(by: .value("Game", item.game))
                            }
                        }

                        AnalyticsChartCard(title: "Discipline Distribution") {
                            Chart(disciplineDistribution, id: \.rating) { item in
                                BarMark(
                                    x: .value("Rating", "\(item.rating)★"),
                                    y: .value("Sessions", item.count)
                                )
                                .foregroundStyle(AppTheme.gold)
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Analytics")
    }

    private var runningResults: [TrendPoint] {
        var total = 0.0
        return completed.compactMap { session in
            guard let result = session.finalResult else { return nil }
            total += result
            return TrendPoint(date: session.scheduledAt, value: total)
        }
    }

    private var gameDistribution: [(game: String, amount: Double)] {
        Dictionary(grouping: completed, by: { $0.game.rawValue })
            .map { (game: $0.key, amount: $0.value.reduce(0) { $0 + $1.plannedBudget }) }
            .sorted { $0.amount > $1.amount }
    }

    private var disciplineDistribution: [(rating: Int, count: Int)] {
        Dictionary(grouping: completed.compactMap(\.disciplineRating), by: { $0 })
            .map { (rating: $0.key, count: $0.value.count) }
            .sorted { $0.rating < $1.rating }
    }
}

struct TrendPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

struct AnalyticsChartCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 18) {
                Text(title).font(.title3.bold())
                content
                    .frame(height: 220)
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 4))
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading)
                    }
            }
        }
    }
}
