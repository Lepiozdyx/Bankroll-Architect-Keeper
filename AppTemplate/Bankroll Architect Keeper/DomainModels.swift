import Foundation
import SwiftData

enum GameKind: String, Codable, CaseIterable, Identifiable {
    case slots = "Slots"
    case roulette = "Roulette"
    case blackjack = "Blackjack"
    case poker = "Poker"
    case crash = "Crash"
    case other = "Other"

    var id: String { rawValue }
}

enum SessionState: String, Codable, CaseIterable {
    case planned
    case active
    case completed
    case missed
    case cancelled
}

enum TransactionDirection: String, Codable {
    case win
    case loss
}

@Model
final class MonthlyBudget {
    var monthStart: Date
    var bankroll: Double
    var weeklyLimit: Double?
    var dailyLimit: Double?
    var autoReset: Bool

    init(
        monthStart: Date,
        bankroll: Double = 0,
        weeklyLimit: Double? = nil,
        dailyLimit: Double? = nil,
        autoReset: Bool = true
    ) {
        self.monthStart = monthStart.startOfMonth
        self.bankroll = bankroll
        self.weeklyLimit = weeklyLimit
        self.dailyLimit = dailyLimit
        self.autoReset = autoReset
    }
}

@Model
final class GamingSession {
    var createdAt: Date
    var scheduledAt: Date
    var gameRawValue: String
    var platform: String
    var plannedBudget: Double
    var targetResult: Double?
    var plannedDurationMinutes: Int
    var notes: String
    var stateRawValue: String
    var startedAt: Date?
    var completedAt: Date?
    var finalResult: Double?
    var actualDurationMinutes: Int?
    var reflectionNotes: String
    var disciplineRating: Int?
    @Relationship(deleteRule: .cascade, inverse: \SessionTransaction.session)
    var transactions: [SessionTransaction]

    init(
        scheduledAt: Date,
        game: GameKind,
        platform: String,
        plannedBudget: Double,
        targetResult: Double?,
        plannedDurationMinutes: Int,
        notes: String = "",
        state: SessionState = .planned
    ) {
        self.createdAt = .now
        self.scheduledAt = scheduledAt
        self.gameRawValue = game.rawValue
        self.platform = platform
        self.plannedBudget = plannedBudget
        self.targetResult = targetResult
        self.plannedDurationMinutes = plannedDurationMinutes
        self.notes = notes
        self.stateRawValue = state.rawValue
        self.reflectionNotes = ""
        self.transactions = []
    }

    var game: GameKind {
        get { GameKind(rawValue: gameRawValue) ?? .other }
        set { gameRawValue = newValue.rawValue }
    }

    var state: SessionState {
        get { SessionState(rawValue: stateRawValue) ?? .planned }
        set { stateRawValue = newValue.rawValue }
    }

    var accumulatedLosses: Double {
        transactions.filter { $0.direction == .loss }.reduce(0) { $0 + $1.amount }
    }

    var transactionResult: Double {
        transactions.reduce(0) {
            $0 + ($1.direction == .win ? $1.amount : -$1.amount)
        }
    }

    var remainingBudget: Double {
        max(plannedBudget - accumulatedLosses, 0)
    }

    var followedBudget: Bool {
        accumulatedLosses <= plannedBudget
    }

    var followedTimeLimit: Bool {
        guard let actualDurationMinutes else { return true }
        return actualDurationMinutes <= plannedDurationMinutes
    }
}

@Model
final class SessionTransaction {
    var createdAt: Date
    var amount: Double
    var directionRawValue: String
    var session: GamingSession?

    init(amount: Double, direction: TransactionDirection, session: GamingSession) {
        self.createdAt = .now
        self.amount = amount
        self.directionRawValue = direction.rawValue
        self.session = session
    }

    var direction: TransactionDirection {
        TransactionDirection(rawValue: directionRawValue) ?? .loss
    }
}

@Model
final class UserProfile {
    var name: String
    var username: String
    var memberSince: Date
    var photoFilename: String?

    init(
        name: String = "Player",
        username: String = "player",
        memberSince: Date = .now,
        photoFilename: String? = nil
    ) {
        self.name = name
        self.username = username
        self.memberSince = memberSince
        self.photoFilename = photoFilename
    }
}

extension Date {
    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self)) ?? self
    }

    var endOfMonth: Date {
        Calendar.current.date(byAdding: DateComponents(month: 1, second: -1), to: startOfMonth) ?? self
    }

    var startOfDayValue: Date {
        Calendar.current.startOfDay(for: self)
    }

    func isSameDay(as other: Date) -> Bool {
        Calendar.current.isDate(self, inSameDayAs: other)
    }
}
