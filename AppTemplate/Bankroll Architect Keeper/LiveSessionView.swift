import SwiftData
import SwiftUI

struct LiveSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let session: GamingSession
    var onSessionCompleted: () -> Void = {}
    @State private var amountText = ""
    @State private var quickNote = ""
    @State private var errorMessage: String?
    @State private var showCompletion = false

    private var startDate: Date {
        session.startedAt ?? .now
    }

    var body: some View {
        OceanScreen {
            ScrollView {
                VStack(spacing: 24) {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        TimerCard(
                            elapsed: max(context.date.timeIntervalSince(startDate), 0),
                            limitMinutes: session.plannedDurationMinutes
                        )
                    }

                    GlassCard {
                        VStack(spacing: 14) {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("Planned Budget").foregroundStyle(AppTheme.secondaryText)
                                    Text(AppCurrency.format(session.plannedBudget))
                                        .font(.title.monospacedDigit())
                                }
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text("Remaining").foregroundStyle(AppTheme.secondaryText)
                                    Text(AppCurrency.format(session.remainingBudget))
                                        .font(.title.monospacedDigit())
                                        .foregroundStyle(
                                            session.remainingBudget > 0 ? AppTheme.emerald : AppTheme.coral
                                        )
                                }
                            }
                            ProgressView(
                                value: min(session.accumulatedLosses / max(session.plannedBudget, 1), 1)
                            )
                            .tint(session.followedBudget ? AppTheme.cyan : AppTheme.coral)
                        }
                    }

                    GlassCard {
                        VStack(spacing: 8) {
                            Text("Current Balance").foregroundStyle(AppTheme.secondaryText)
                            Text(AppCurrency.format(session.transactionResult, sign: true))
                                .font(.system(size: 46, weight: .medium, design: .monospaced))
                                .foregroundStyle(
                                    session.transactionResult >= 0 ? AppTheme.emerald : AppTheme.coral
                                )
                        }
                        .frame(maxWidth: .infinity)
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Record Transaction").font(.headline)
                            TextField("Amount", text: $amountText)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(OceanTextFieldStyle())
                            HStack {
                                Button {
                                    record(.win)
                                } label: {
                                    Label("Win", systemImage: "arrow.up.right")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(AppTheme.cyan)

                                Button {
                                    record(.loss)
                                } label: {
                                    Label("Loss", systemImage: "arrow.down.right")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(AppTheme.coral)
                            }

                            Divider()
                            TextField("Quick note", text: $quickNote, axis: .vertical)
                                .lineLimit(2...4)
                                .textFieldStyle(OceanTextFieldStyle())
                            Button("Add Note") {
                                let clean = quickNote.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !clean.isEmpty else { return }
                                session.notes += session.notes.isEmpty ? clean : "\n\(clean)"
                                quickNote = ""
                                try? modelContext.save()
                            }
                            .disabled(quickNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }

                    if !session.followedBudget {
                        GlassCard {
                            Label {
                                VStack(alignment: .leading) {
                                    Text("Budget Exceeded").font(.headline)
                                    Text("You have exceeded your planned budget. End the session and review your result.")
                                        .foregroundStyle(AppTheme.secondaryText)
                                }
                            } icon: {
                                Image(systemName: "exclamationmark.triangle")
                                    .foregroundStyle(AppTheme.coral)
                            }
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(AppTheme.coral)
                    }

                    Button("End Session") {
                        showCompletion = true
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(20)
            }
        }
        .navigationTitle("Live Session")
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDismissToolbar()
        .sheet(isPresented: $showCompletion) {
            NavigationStack {
                SessionCompletionView(session: session) {
                    showCompletion = false
                    DispatchQueue.main.async {
                        dismiss()
                        onSessionCompleted()
                    }
                }
            }
        }
        .onAppear {
            if session.startedAt == nil { session.startedAt = .now }
            session.state = .active
            try? modelContext.save()
        }
    }

    private func record(_ direction: TransactionDirection) {
        guard let amount = Double(amountText), amount > 0 else {
            errorMessage = "Enter an amount greater than zero."
            return
        }
        let transaction = SessionTransaction(amount: amount, direction: direction, session: session)
        modelContext.insert(transaction)
        do {
            try modelContext.save()
            amountText = ""
            errorMessage = nil
        } catch {
            errorMessage = "The transaction could not be saved."
        }
    }
}

struct TimerCard: View {
    let elapsed: TimeInterval
    let limitMinutes: Int

    private var remaining: TimeInterval {
        max(TimeInterval(limitMinutes * 60) - elapsed, 0)
    }

    private var display: String {
        let total = Int(remaining)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    var body: some View {
        GlassCard {
            VStack(spacing: 12) {
                Image(systemName: "clock")
                    .font(.system(size: 46))
                    .foregroundStyle(AppTheme.cyan)
                Text(display)
                    .font(.system(size: 54, weight: .medium, design: .monospaced))
                Text(remaining > 0 ? "\(limitMinutes) minute limit" : "Time is up. Record your result.")
                    .foregroundStyle(remaining > 0 ? AppTheme.secondaryText : AppTheme.coral)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct SessionCompletionView: View {
    @Environment(\.modelContext) private var modelContext
    let session: GamingSession
    let onSaved: () -> Void
    @State private var resultText: String
    @State private var reflection: String
    @State private var rating: Int
    @State private var errorMessage: String?

    init(session: GamingSession, onSaved: @escaping () -> Void = {}) {
        self.session = session
        self.onSaved = onSaved
        _resultText = State(initialValue: String(session.transactionResult))
        _reflection = State(initialValue: session.reflectionNotes)
        _rating = State(initialValue: session.disciplineRating ?? 0)
    }

    private var actualMinutes: Int {
        max(Int(Date.now.timeIntervalSince(session.startedAt ?? .now) / 60), 0)
    }

    var body: some View {
        OceanScreen {
            ScrollView {
                VStack(spacing: 22) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 64))
                        .foregroundStyle(AppTheme.gold)
                    Text("Session Complete").font(.largeTitle.bold())

                    GlassCard {
                        VStack(spacing: 12) {
                            Text("Session Result").foregroundStyle(AppTheme.secondaryText)
                            TextField("Result", text: $resultText)
                                .keyboardType(.numbersAndPunctuation)
                                .font(.largeTitle.monospacedDigit())
                                .multilineTextAlignment(.center)
                                .textFieldStyle(OceanTextFieldStyle())
                            Text("Use a negative value for a net loss.")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }

                    HStack(spacing: 16) {
                        MetricTile(
                            title: "Duration",
                            value: "\(actualMinutes)m",
                            symbol: "clock",
                            tint: AppTheme.cyan
                        )
                        MetricTile(
                            title: "Budget",
                            value: AppCurrency.format(session.plannedBudget),
                            symbol: "wallet.bifold",
                            tint: session.followedBudget ? AppTheme.emerald : AppTheme.coral
                        )
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Session Summary").font(.title3.bold())
                            Label(
                                session.followedBudget ? "Followed Budget" : "Exceeded Budget",
                                systemImage: session.followedBudget ? "checkmark" : "xmark"
                            )
                            Label(
                                actualMinutes <= session.plannedDurationMinutes
                                    ? "Followed Time Limit" : "Exceeded Time Limit",
                                systemImage: actualMinutes <= session.plannedDurationMinutes
                                    ? "checkmark" : "xmark"
                            )
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Rate Your Discipline").font(.title3.bold())
                            Text("How well did you stick to your plan?")
                                .foregroundStyle(AppTheme.secondaryText)
                            HStack {
                                ForEach(1...5, id: \.self) { value in
                                    Button {
                                        rating = value
                                    } label: {
                                        Image(systemName: value <= rating ? "star.fill" : "star")
                                            .font(.title)
                                            .foregroundStyle(AppTheme.gold)
                                    }
                                    .accessibilityLabel("\(value) stars")
                                }
                            }
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Reflection Notes").font(.headline)
                            TextField(
                                "What went well? What could be improved?",
                                text: $reflection,
                                axis: .vertical
                            )
                            .lineLimit(4...8)
                            .textFieldStyle(OceanTextFieldStyle())
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(AppTheme.coral)
                    }

                    Button("Save to Archive", action: save)
                        .buttonStyle(PrimaryButtonStyle())
                }
                .padding(20)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("Session Complete")
        .keyboardDismissToolbar()
    }

    private func save() {
        guard let result = Double(resultText) else {
            errorMessage = "Enter a valid final result."
            return
        }
        guard rating > 0 else {
            errorMessage = "Choose a discipline rating from 1 to 5."
            return
        }
        session.finalResult = result
        session.actualDurationMinutes = actualMinutes
        session.reflectionNotes = reflection.trimmingCharacters(in: .whitespacesAndNewlines)
        session.disciplineRating = rating
        session.completedAt = .now
        session.state = .completed
        do {
            try modelContext.save()
            onSaved()
        } catch {
            errorMessage = "The completed session could not be saved."
        }
    }
}
