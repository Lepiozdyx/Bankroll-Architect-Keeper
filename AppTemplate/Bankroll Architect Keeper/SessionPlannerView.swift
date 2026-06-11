import SwiftData
import SwiftUI

struct SessionPlannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var sessions: [GamingSession]
    @Query private var budgets: [MonthlyBudget]

    let quickStart: Bool
    let editingSession: GamingSession?

    @State private var scheduledAt: Date
    @State private var game: GameKind
    @State private var platform: String
    @State private var budgetText: String
    @State private var targetText: String
    @State private var durationMinutes: Int
    @State private var notes: String
    @State private var errorMessage: String?

    init(quickStart: Bool = false, editingSession: GamingSession? = nil, selectedDate: Date? = nil) {
        self.quickStart = quickStart
        self.editingSession = editingSession
        let requestedDate = editingSession?.scheduledAt ?? selectedDate ?? .now
        let initialDate = quickStart ? Date.now : max(requestedDate, Date.now)
        _scheduledAt = State(initialValue: initialDate)
        _game = State(initialValue: editingSession?.game ?? .slots)
        _platform = State(initialValue: editingSession?.platform ?? "")
        _budgetText = State(initialValue: editingSession.map { String($0.plannedBudget) } ?? "")
        _targetText = State(initialValue: editingSession?.targetResult.map { String($0) } ?? "")
        _durationMinutes = State(initialValue: editingSession?.plannedDurationMinutes ?? 60)
        _notes = State(initialValue: editingSession?.notes ?? "")
    }

    private var available: Double {
        let snapshot = BudgetCalculator.snapshot(for: scheduledAt, budgets: budgets, sessions: sessions)
        return snapshot.available + (editingSession?.plannedBudget ?? 0)
    }

    var body: some View {
        OceanScreen {
            Form {
                Section {
                    LabeledContent("Available Bankroll") {
                        Text(AppCurrency.format(available))
                            .foregroundStyle(AppTheme.emerald)
                            .font(.headline.monospacedDigit())
                    }
                }
                .glassListRow()

                Section("Session Details") {
                    if !quickStart {
                        DatePicker(
                            "Date and Time",
                            selection: $scheduledAt,
                            in: Date.now...,
                            displayedComponents: [.date, .hourAndMinute]
                        )
                    }
                    Picker("Game Type", selection: $game) {
                        ForEach(GameKind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    TextField("Platform or casino", text: $platform)
                    TextField("Planned Budget", text: $budgetText)
                        .keyboardType(.decimalPad)
                    if !quickStart {
                        TextField("Target Result (Optional)", text: $targetText)
                            .keyboardType(.decimalPad)
                    }
                    Picker("Duration", selection: $durationMinutes) {
                        Text("30 minutes").tag(30)
                        Text("1 hour").tag(60)
                        Text("2 hours").tag(120)
                        Text("3 hours").tag(180)
                        Text("4 hours").tag(240)
                    }
                    if !quickStart {
                        TextField("Notes", text: $notes, axis: .vertical)
                            .lineLimit(3...6)
                    }
                }
                .glassListRow()

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(AppTheme.coral)
                    }
                    .glassListRow()
                }

                Section {
                    Button(editingSession == nil ? (quickStart ? "Create and Start" : "Create Session") : "Save Changes") {
                        save()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(quickStart ? "Quick Start" : (editingSession == nil ? "Plan Session" : "Edit Session"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .keyboardDismissToolbar()
    }

    private func save() {
        guard let budget = Double(budgetText), budget > 0 else {
            errorMessage = "Enter a planned budget greater than zero."
            return
        }
        guard budget <= available else {
            errorMessage = "This budget exceeds your available monthly bankroll by \(AppCurrency.format(budget - available))."
            return
        }
        if let limitError = limitValidationError(for: budget) {
            errorMessage = limitError
            return
        }
        guard !platform.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Enter the platform or venue."
            return
        }

        let target = targetText.isEmpty ? nil : Double(targetText)
        let session: GamingSession
        if let editingSession {
            editingSession.scheduledAt = scheduledAt
            editingSession.game = game
            editingSession.platform = platform.trimmingCharacters(in: .whitespacesAndNewlines)
            editingSession.plannedBudget = budget
            editingSession.targetResult = target
            editingSession.plannedDurationMinutes = durationMinutes
            editingSession.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            session = editingSession
        } else {
            session = GamingSession(
                scheduledAt: quickStart ? .now : scheduledAt,
                game: game,
                platform: platform.trimmingCharacters(in: .whitespacesAndNewlines),
                plannedBudget: budget,
                targetResult: target,
                plannedDurationMinutes: durationMinutes,
                notes: notes,
                state: quickStart ? .active : .planned
            )
            if quickStart { session.startedAt = .now }
            modelContext.insert(session)
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            errorMessage = "The session could not be saved. Please try again."
        }
    }

    private func limitValidationError(for budget: Double) -> String? {
        let monthBudget = budgets.first { $0.monthStart.startOfMonth == scheduledAt.startOfMonth }
        let otherSessions = sessions.filter { session in
            (editingSession.map { session.persistentModelID != $0.persistentModelID } ?? true)
                && session.state != .cancelled
                && session.state != .missed
        }
        if let dailyLimit = monthBudget?.dailyLimit {
            let dailyTotal = otherSessions
                .filter { $0.scheduledAt.isSameDay(as: scheduledAt) }
                .reduce(0) { $0 + $1.plannedBudget }
            if dailyTotal + budget > dailyLimit {
                return "This session would exceed the \(AppCurrency.format(dailyLimit)) daily limit."
            }
        }
        if let weeklyLimit = monthBudget?.weeklyLimit {
            let calendar = Calendar.current
            let week = calendar.dateInterval(of: .weekOfYear, for: scheduledAt)
            let weeklyTotal = otherSessions
                .filter { session in
                    guard let week else { return false }
                    return week.contains(session.scheduledAt)
                }
                .reduce(0) { $0 + $1.plannedBudget }
            if weeklyTotal + budget > weeklyLimit {
                return "This session would exceed the \(AppCurrency.format(weeklyLimit)) weekly limit."
            }
        }
        return nil
    }
}
