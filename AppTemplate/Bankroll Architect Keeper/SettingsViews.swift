import SwiftData
import SwiftUI

struct BudgetSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var budgets: [MonthlyBudget]
    @Query private var sessions: [GamingSession]
    @State private var bankrollText = ""
    @State private var weeklyText = ""
    @State private var dailyText = ""
    @State private var autoReset = true
    @State private var showResetConfirmation = false
    @State private var message: String?

    private var currentBudget: MonthlyBudget? {
        budgets.first { $0.monthStart.startOfMonth == Date.now.startOfMonth }
    }

    private var snapshot: BudgetSnapshot {
        BudgetCalculator.snapshot(for: .now, budgets: budgets, sessions: sessions)
    }

    var body: some View {
        OceanScreen {
            Form {
                Section("Current Month") {
                    LabeledContent("Month", value: Date.now.formatted(.dateTime.month(.wide).year()))
                    LabeledContent("Bankroll", value: AppCurrency.format(snapshot.bankroll))
                    LabeledContent("Allocated", value: AppCurrency.format(snapshot.allocated))
                    LabeledContent("Spent", value: AppCurrency.format(snapshot.spent))
                }
                .glassListRow()
                Section("Budget Configuration") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Monthly Bankroll")
                            .font(.subheadline)
                        TextField("Monthly Bankroll", text: $bankrollText)
                            .keyboardType(.decimalPad)
                    }
                    TextField("Weekly Limit (Optional)", text: $weeklyText)
                        .keyboardType(.decimalPad)
                    TextField("Daily Limit (Optional)", text: $dailyText)
                        .keyboardType(.decimalPad)
                    Toggle("Auto Reset Monthly", isOn: $autoReset)
                }
                .glassListRow()
                Section("Manual Reset") {
                    Text("Resetting deletes every session in the current month and clears allocated and spent amounts.")
                        .foregroundStyle(AppTheme.secondaryText)
                    Button("Reset Budget Now", role: .destructive) {
                        showResetConfirmation = true
                    }
                }
                .glassListRow()
                if let message {
                    Section { Text(message) }
                        .glassListRow()
                }
                Section {
                    Button("Save Changes", action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Budget Settings")
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDismissToolbar()
        .onAppear(perform: load)
        .alert("Reset Current Month?", isPresented: $showResetConfirmation) {
            Button("Reset", role: .destructive, action: reset)
            Button("Cancel", role: .cancel) { showResetConfirmation = false }
        } message: {
            Text("All sessions scheduled in this month will be permanently deleted.")
        }
    }

    private func load() {
        bankrollText = currentBudget.map { String($0.bankroll) } ?? "0"
        weeklyText = currentBudget?.weeklyLimit.map { String($0) } ?? ""
        dailyText = currentBudget?.dailyLimit.map { String($0) } ?? ""
        autoReset = currentBudget?.autoReset ?? true
    }

    private func save() {
        guard let bankroll = Double(bankrollText), bankroll >= 0 else {
            message = "Enter a valid monthly bankroll."
            return
        }
        guard bankroll >= snapshot.allocated + snapshot.spent else {
            message = "The bankroll cannot be lower than the amount already allocated and spent."
            return
        }
        let budget = currentBudget ?? MonthlyBudget(monthStart: .now)
        if currentBudget == nil { modelContext.insert(budget) }
        budget.bankroll = bankroll
        budget.weeklyLimit = weeklyText.isEmpty ? nil : Double(weeklyText)
        budget.dailyLimit = dailyText.isEmpty ? nil : Double(dailyText)
        budget.autoReset = autoReset
        do {
            try modelContext.save()
            message = "Budget settings saved."
        } catch {
            message = "Budget settings could not be saved."
        }
    }

    private func reset() {
        sessions
            .filter { $0.scheduledAt >= Date.now.startOfMonth && $0.scheduledAt <= Date.now.endOfMonth }
            .forEach(modelContext.delete)
        currentBudget?.bankroll = 0
        currentBudget?.weeklyLimit = nil
        currentBudget?.dailyLimit = nil
        try? modelContext.save()
        load()
        message = "The current month was reset."
    }
}

struct ResponsibleGamingView: View {
    var body: some View {
        OceanScreen {
            ScrollView {
                VStack(spacing: 22) {
                    GlassCard {
                        VStack(spacing: 14) {
                            Image(systemName: "shield")
                                .font(.system(size: 54))
                                .foregroundStyle(AppTheme.cyan)
                            Text("Play Responsibly").font(.title2.bold())
                            Text("This application helps you plan and track entertainment spending with discipline.")
                                .foregroundStyle(AppTheme.secondaryText)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    AdviceCard(
                        symbol: "clock",
                        title: "Set Limits",
                        color: AppTheme.cyan,
                        points: [
                            "Decide on a budget before each session",
                            "Set time limits and take breaks",
                            "Never chase losses",
                            "Only spend what you can afford to lose"
                        ]
                    )
                    AdviceCard(
                        symbol: "heart",
                        title: "Take Breaks",
                        color: AppTheme.emerald,
                        points: [
                            "Step away during sessions",
                            "Reflect on your goals regularly",
                            "Do not play when stressed or emotional"
                        ]
                    )
                    AdviceCard(
                        symbol: "exclamationmark.circle",
                        title: "Self Reflection",
                        color: AppTheme.gold,
                        points: [
                            "Review your discipline ratings",
                            "Track how often you exceed budgets",
                            "Identify patterns in your behavior"
                        ]
                    )
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Resources").font(.title3.bold())
                            Text("If you or someone you know needs help with problem gambling:")
                                .foregroundStyle(AppTheme.secondaryText)
                            Link(
                                "National Council on Problem Gambling",
                                destination: URL(string: "https://www.ncpgambling.org")!
                            )
                            Link("Call 1-800-522-4700", destination: URL(string: "tel:18005224700")!)
                        }
                    }
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Important Disclaimer").font(.title3.bold())
                            Text("18+ Only. Gambling involves risk and may result in financial loss. Never spend more than you can afford to lose.")
                                .bold()
                            Text("This application is a planning and budgeting tool only. It is not a casino, does not provide gambling services, and does not guarantee winnings.")
                            Text("The app is not intended for collecting sensitive personal information or securing financial data.")
                        }
                        .foregroundStyle(AppTheme.secondaryText)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Responsible Gaming")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AdviceCard: View {
    let symbol: String
    let title: String
    let color: Color
    let points: [String]

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                Label(title, systemImage: symbol)
                    .font(.title3.bold())
                    .foregroundStyle(color)
                ForEach(points, id: \.self) { point in
                    Label(point, systemImage: "circle.fill")
                        .labelStyle(SmallBulletLabelStyle())
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
        }
    }
}

struct SmallBulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            configuration.icon.font(.system(size: 5))
            configuration.title
        }
    }
}
