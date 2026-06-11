import SwiftData
import SwiftUI

struct CalendarView: View {
    @Query(sort: \GamingSession.scheduledAt) private var sessions: [GamingSession]
    @State private var visibleMonth = Date.now.startOfMonth
    @State private var selectedDate = Date.now
    @State private var showPlanner = false
    var onShowAnalytics: () -> Void = {}

    private let columns = Array(repeating: GridItem(.flexible()), count: 7)

    private var calendarDays: [Date?] {
        let calendar = Calendar.current
        let range = calendar.range(of: .day, in: .month, for: visibleMonth) ?? 1..<2
        let firstWeekday = calendar.component(.weekday, from: visibleMonth)
        let prefix = Array<Date?>(repeating: nil, count: firstWeekday - 1)
        return prefix + range.compactMap {
            calendar.date(byAdding: .day, value: $0 - 1, to: visibleMonth)
        }.map(Optional.some)
    }

    var body: some View {
        OceanScreen {
            ScrollView {
                VStack(spacing: 20) {
                    HStack {
                        Button { moveMonth(-1) } label: {
                            Image(systemName: "chevron.left")
                        }
                        Spacer()
                        Text(visibleMonth.formatted(.dateTime.month(.wide).year()))
                            .font(.title2.bold())
                        Spacer()
                        Button { moveMonth(1) } label: {
                            Image(systemName: "chevron.right")
                        }
                    }
                    .font(.title3)

                    GlassCard {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(Calendar.current.shortWeekdaySymbols, id: \.self) {
                                Text($0)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.secondaryText)
                            }
                            ForEach(Array(calendarDays.enumerated()), id: \.offset) { _, date in
                                if let date {
                                    CalendarDayCell(
                                        date: date,
                                        sessions: sessions.filter { $0.scheduledAt.isSameDay(as: date) },
                                        selected: date.isSameDay(as: selectedDate)
                                    )
                                    .onTapGesture { selectedDate = date }
                                } else {
                                    Color.clear.frame(height: 48)
                                }
                            }
                        }
                    }

                    DaySessionsView(
                        date: selectedDate,
                        sessions: sessions.filter {
                            $0.scheduledAt.isSameDay(as: selectedDate)
                        },
                        onSessionCompleted: onShowAnalytics
                    )
                }
                .padding(20)
            }
        }
        .navigationTitle("Calendar")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showPlanner = true } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Create session")
            }
        }
        .sheet(isPresented: $showPlanner) {
            NavigationStack { SessionPlannerView(selectedDate: selectedDate) }
        }
        .onAppear { markMissedSessions() }
    }

    private func moveMonth(_ value: Int) {
        guard let date = Calendar.current.date(byAdding: .month, value: value, to: visibleMonth) else { return }
        visibleMonth = date
        selectedDate = date
    }

    private func markMissedSessions() {
        for session in sessions where session.state == .planned && session.scheduledAt < .now {
            session.state = .missed
        }
    }
}

struct CalendarDayCell: View {
    let date: Date
    let sessions: [GamingSession]
    let selected: Bool

    var body: some View {
        VStack(spacing: 5) {
            Text(date.formatted(.dateTime.day()))
                .font(.subheadline)
            HStack(spacing: 3) {
                ForEach(Array(sessions.prefix(3).enumerated()), id: \.offset) { _, session in
                    Circle()
                        .fill(color(for: session))
                        .frame(width: 6, height: 6)
                }
            }
            .frame(height: 8)
        }
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(selected ? AppTheme.cyan.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            if selected {
                RoundedRectangle(cornerRadius: 14).stroke(AppTheme.cyan)
            }
        }
        .contentShape(Rectangle())
    }

    private func color(for session: GamingSession) -> Color {
        switch session.state {
        case .planned, .active: AppTheme.sapphire
        case .missed: AppTheme.gold
        case .cancelled: .gray
        case .completed:
            if (session.finalResult ?? 0) > 0 { AppTheme.emerald }
            else if (session.finalResult ?? 0) < 0 { AppTheme.coral }
            else { .white }
        }
    }
}

struct DaySessionsView: View {
    @Environment(\.modelContext) private var modelContext
    let date: Date
    let sessions: [GamingSession]
    var onSessionCompleted: () -> Void = {}
    @State private var editingSession: GamingSession?
    @State private var deletingSession: GamingSession?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(date.formatted(date: .complete, time: .omitted))
                .font(.title3.bold())
            if sessions.isEmpty {
                GlassCard {
                    EmptyStateView(
                        symbol: "calendar.badge.plus",
                        title: "No sessions",
                        message: "Tap the plus button to plan a session for this day."
                    )
                }
            } else {
                ForEach(sessions) { session in
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(session.game.rawValue).font(.title3.bold())
                                    Text(session.platform)
                                        .foregroundStyle(AppTheme.secondaryText)
                                }
                                Spacer()
                                Text(session.state.rawValue.capitalized)
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(AppTheme.sapphire.opacity(0.3), in: Capsule())
                            }
                            Text(session.scheduledAt.formatted(date: .omitted, time: .shortened))
                            HStack {
                                LabeledContent("Budget", value: AppCurrency.format(session.plannedBudget))
                                if let result = session.finalResult {
                                    LabeledContent("Result", value: AppCurrency.format(result, sign: true))
                                }
                            }
                            if session.state == .planned || session.state == .active {
                                HStack {
                                    NavigationLink {
                                        LiveSessionView(
                                            session: session,
                                            onSessionCompleted: onSessionCompleted
                                        )
                                    } label: {
                                        Label("Start", systemImage: "play")
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(AppTheme.cyan)
                                    Button("Edit") { editingSession = session }
                                        .buttonStyle(.bordered)
                                    Button("Cancel") {
                                        session.state = .cancelled
                                        try? modelContext.save()
                                    }
                                    .buttonStyle(.bordered)
                                    Button(role: .destructive) { deletingSession = session } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { deletingSession = session } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .sheet(item: $editingSession) { session in
            NavigationStack { SessionPlannerView(editingSession: session) }
        }
        .confirmationDialog(
            "Delete this session?",
            isPresented: .constant(deletingSession != nil),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let deletingSession {
                    modelContext.delete(deletingSession)
                    try? modelContext.save()
                    self.deletingSession = nil
                }
            }
            Button("Cancel", role: .cancel) { deletingSession = nil }
        } message: {
            Text("This action cannot be undone.")
        }
    }
}
