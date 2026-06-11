//
//  Bankroll_Architect_KeeperApp.swift
//  Bankroll Architect Keeper
//
//  Created by User on 09.06.2026.
//

import SwiftUI
import SwiftData

struct Bankroll_Architect_KeeperApp: View {
    var body: some View {
        ContentView()
            .modelContainer(for: [
                MonthlyBudget.self,
                GamingSession.self,
                SessionTransaction.self,
                UserProfile.self
            ])
    }
}
