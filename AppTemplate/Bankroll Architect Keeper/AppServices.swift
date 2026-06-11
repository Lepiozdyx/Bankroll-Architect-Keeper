import Foundation
import SwiftData
import UIKit

enum AppCurrency {
    static let code = "USD"

    static func format(_ value: Double, sign: Bool = false) -> String {
        let absoluteValue = abs(value)
        let amount = absoluteValue.formatted(
            .number
                .locale(Locale(identifier: "en_US"))
                .grouping(.automatic)
                .precision(.fractionLength(absoluteValue.rounded() == absoluteValue ? 0 : 2))
        )
        let prefix = value < 0 ? "-$" : (sign && value > 0 ? "+$" : "$")
        return "\(prefix)\(amount)"
    }
}

struct BudgetSnapshot {
    let bankroll: Double
    let allocated: Double
    let spent: Double

    var available: Double { max(bankroll - allocated - spent, 0) }

    var allocationProgress: Double {
        guard bankroll > 0 else { return 0 }
        return min((allocated + spent) / bankroll, 1)
    }
}

enum BudgetCalculator {
    static func snapshot(
        for month: Date,
        budgets: [MonthlyBudget],
        sessions: [GamingSession]
    ) -> BudgetSnapshot {
        let monthStart = month.startOfMonth
        let monthEnd = month.endOfMonth
        let budget = budgets.first { $0.monthStart.startOfMonth == monthStart }?.bankroll ?? 0
        let monthlySessions = sessions.filter {
            $0.scheduledAt >= monthStart && $0.scheduledAt <= monthEnd
        }
        let allocated = monthlySessions
            .filter { $0.state == .planned || $0.state == .active }
            .reduce(0) { $0 + $1.plannedBudget }
        let spent = monthlySessions
            .filter { $0.state == .completed }
            .reduce(0) { $0 + $1.accumulatedLosses }
        return BudgetSnapshot(bankroll: budget, allocated: allocated, spent: spent)
    }
}

@MainActor
enum AppBootstrap {
    static func prepare(context: ModelContext) throws {
        if try context.fetch(FetchDescriptor<UserProfile>()).isEmpty {
            context.insert(UserProfile())
        }
        let budgets = try context.fetch(FetchDescriptor<MonthlyBudget>())
        if !budgets.contains(where: { $0.monthStart.startOfMonth == Date.now.startOfMonth }) {
            context.insert(MonthlyBudget(monthStart: .now))
        }
        try context.save()
    }
}

enum ProfilePhotoStore {
    private static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Profile", isDirectory: true)
    }

    static func save(_ data: Data) throws -> String {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let filename = "profile_photo.jpg"
        let url = directory.appendingPathComponent(filename)
        guard let image = UIImage(data: data),
              let jpeg = image.jpegData(compressionQuality: 0.82) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try jpeg.write(to: url, options: .atomic)
        return filename
    }

    static func image(filename: String?) -> UIImage? {
        guard let filename else { return nil }
        return UIImage(contentsOfFile: directory.appendingPathComponent(filename).path)
    }

    static func delete(filename: String?) {
        guard let filename else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(filename))
    }
}

enum DataExporter {
    struct ExportPayload: Codable {
        let exportedAt: Date
        let profile: ProfilePayload?
        let budgets: [BudgetPayload]
        let sessions: [SessionPayload]
    }

    struct ProfilePayload: Codable {
        let name: String
        let username: String
        let memberSince: Date
    }

    struct BudgetPayload: Codable {
        let monthStart: Date
        let bankroll: Double
        let weeklyLimit: Double?
        let dailyLimit: Double?
        let autoReset: Bool
    }

    struct SessionPayload: Codable {
        let scheduledAt: Date
        let game: String
        let platform: String
        let plannedBudget: Double
        let plannedDurationMinutes: Int
        let status: String
        let finalResult: Double?
        let actualDurationMinutes: Int?
        let disciplineRating: Int?
        let reflectionNotes: String
    }

    static func makeFile(
        profile: UserProfile?,
        budgets: [MonthlyBudget],
        sessions: [GamingSession]
    ) throws -> URL {
        let payload = ExportPayload(
            exportedAt: .now,
            profile: profile.map {
                ProfilePayload(name: $0.name, username: $0.username, memberSince: $0.memberSince)
            },
            budgets: budgets.map {
                BudgetPayload(
                    monthStart: $0.monthStart,
                    bankroll: $0.bankroll,
                    weeklyLimit: $0.weeklyLimit,
                    dailyLimit: $0.dailyLimit,
                    autoReset: $0.autoReset
                )
            },
            sessions: sessions.map {
                SessionPayload(
                    scheduledAt: $0.scheduledAt,
                    game: $0.game.rawValue,
                    platform: $0.platform,
                    plannedBudget: $0.plannedBudget,
                    plannedDurationMinutes: $0.plannedDurationMinutes,
                    status: $0.state.rawValue,
                    finalResult: $0.finalResult,
                    actualDurationMinutes: $0.actualDurationMinutes,
                    disciplineRating: $0.disciplineRating,
                    reflectionNotes: $0.reflectionNotes
                )
            }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("bankroll-architect-export.json")
        try encoder.encode(payload).write(to: url, options: .atomic)
        return url
    }
}
