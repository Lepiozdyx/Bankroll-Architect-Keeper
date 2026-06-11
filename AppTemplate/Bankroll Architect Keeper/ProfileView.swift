import PhotosUI
import SwiftData
import SwiftUI

struct ProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query private var budgets: [MonthlyBudget]
    @Query private var sessions: [GamingSession]
    @State private var showEditProfile = false
    @State private var showDeleteConfirmation = false
    @State private var exportURL: URL?
    @State private var errorMessage: String?

    private var profile: UserProfile? { profiles.first }
    private var completed: [GamingSession] { sessions.filter { $0.state == .completed } }

    private var roi: Double {
        let spent = completed.reduce(0) { $0 + $1.accumulatedLosses }
        guard spent > 0 else { return 0 }
        return completed.reduce(0) { $0 + ($1.finalResult ?? 0) } / spent
    }

    private var discipline: Double {
        let values = completed.compactMap(\.disciplineRating)
        guard !values.isEmpty else { return 0 }
        return Double(values.reduce(0, +)) / Double(values.count)
    }

    var body: some View {
        OceanScreen {
            ScrollView {
                VStack(spacing: 22) {
                    GlassCard {
                        HStack(spacing: 16) {
                            ProfileAvatar(profile: profile, size: 82)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(profile?.name ?? "Player").font(.title.bold())
                                Text("@\(profile?.username ?? "player")")
                                    .foregroundStyle(AppTheme.secondaryText)
                                if let date = profile?.memberSince {
                                    Text("Member since \(date.formatted(.dateTime.month(.wide).year()))")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.secondaryText)
                                }
                            }
                        }
                        Button("Edit Profile") { showEditProfile = true }
                            .buttonStyle(.bordered)
                            .tint(AppTheme.cyan)
                            .frame(maxWidth: .infinity)
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Statistics").font(.title3.bold())
                            LazyVGrid(columns: [.init(), .init()], spacing: 12) {
                                MetricTile(title: "Sessions", value: "\(completed.count)", symbol: "calendar")
                                MetricTile(
                                    title: "ROI",
                                    value: roi.formatted(.percent.precision(.fractionLength(1))),
                                    symbol: "target",
                                    tint: roi >= 0 ? AppTheme.emerald : AppTheme.coral
                                )
                                MetricTile(
                                    title: "Discipline",
                                    value: discipline == 0 ? "—" : String(format: "%.1f/5", discipline),
                                    symbol: "medal",
                                    tint: AppTheme.gold
                                )
                                MetricTile(
                                    title: "Missed",
                                    value: "\(sessions.filter { $0.state == .missed }.count)",
                                    symbol: "calendar.badge.exclamationmark",
                                    tint: AppTheme.coral
                                )
                            }
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Settings").font(.title3.bold()).padding(.bottom, 6)
                            NavigationLink {
                                BudgetSettingsView()
                            } label: {
                                SettingsRow(symbol: "gearshape", title: "Budget Settings", color: AppTheme.cyan)
                            }
                            NavigationLink {
                                ResponsibleGamingView()
                            } label: {
                                SettingsRow(symbol: "shield", title: "Responsible Gaming", color: AppTheme.emerald)
                            }
                        }
                    }

                    GlassCard {
                        VStack(spacing: 14) {
                            Text("Data Management")
                                .font(.title3.bold())
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if let exportURL {
                                ShareLink(item: exportURL) {
                                    Label("Share Export", systemImage: "square.and.arrow.up")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .tint(AppTheme.cyan)
                            } else {
                                Button {
                                    createExport()
                                } label: {
                                    Label("Export Data", systemImage: "square.and.arrow.down")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .tint(AppTheme.cyan)
                            }
                            Button(role: .destructive) {
                                showDeleteConfirmation = true
                            } label: {
                                Label("Delete All Data", systemImage: "trash")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.coral)
                        }
                    }

                    Text("Bankroll Architect & Keeper v1.0.0\n18+ Only · Planning tool, not a gambling service")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                        .multilineTextAlignment(.center)

                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(AppTheme.coral)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Profile")
        .sheet(isPresented: $showEditProfile) {
            if let profile {
                NavigationStack { EditProfileView(profile: profile) }
            }
        }
        .alert("Delete All Data?", isPresented: $showDeleteConfirmation) {
            Button("Delete", role: .destructive, action: deleteAllData)
            Button("Cancel", role: .cancel) { showDeleteConfirmation = false }
        } message: {
            Text("Budgets, sessions, transactions, profile details and the profile photo will be permanently deleted.")
        }
    }

    private func createExport() {
        do {
            exportURL = try DataExporter.makeFile(
                profile: profile,
                budgets: budgets,
                sessions: sessions
            )
        } catch {
            errorMessage = "The export file could not be created."
        }
    }

    private func deleteAllData() {
        ProfilePhotoStore.delete(filename: profile?.photoFilename)
        sessions.forEach(modelContext.delete)
        budgets.forEach(modelContext.delete)
        profiles.forEach(modelContext.delete)
        modelContext.insert(UserProfile())
        modelContext.insert(MonthlyBudget(monthStart: .now))
        do {
            try modelContext.save()
            exportURL = nil
        } catch {
            errorMessage = "Some data could not be deleted. Please try again."
        }
    }
}

struct ProfileAvatar: View {
    let profile: UserProfile?
    let size: CGFloat

    var body: some View {
        Group {
            if let image = ProfilePhotoStore.image(filename: profile?.photoFilename) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "person")
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.24)
                    .foregroundStyle(.white)
                    .background(AppTheme.cyan)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityLabel("Profile photo")
    }
}

struct SettingsRow: View {
    let symbol: String
    let title: String
    let color: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).foregroundStyle(color).frame(width: 28)
            Text(title).foregroundStyle(.white)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(AppTheme.secondaryText)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let profile: UserProfile
    @State private var name: String
    @State private var username: String
    @State private var selectedItem: PhotosPickerItem?
    @State private var pendingPhotoData: Data?
    @State private var errorMessage: String?

    init(profile: UserProfile) {
        self.profile = profile
        _name = State(initialValue: profile.name)
        _username = State(initialValue: profile.username)
    }

    var body: some View {
        OceanScreen {
            Form {
                Section {
                    HStack {
                        Spacer()
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            ZStack(alignment: .bottomTrailing) {
                                if let data = pendingPhotoData, let image = UIImage(data: data) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 110, height: 110)
                                        .clipShape(Circle())
                                } else {
                                    ProfileAvatar(profile: profile, size: 110)
                                }
                                Image(systemName: "camera.fill")
                                    .padding(8)
                                    .background(AppTheme.cyan, in: Circle())
                                    .foregroundStyle(.black)
                            }
                        }
                        .accessibilityLabel("Choose profile photo")
                        Spacer()
                    }
                }
                .glassListRow()
                Section("Profile") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Name")
                            .font(.subheadline)
                        TextField("Name", text: $name)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Username")
                            .font(.subheadline)
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .glassListRow()
                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(AppTheme.coral)
                    }
                    .glassListRow()
                }
                Section {
                    Button("Save", action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Edit Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .task(id: selectedItem) {
            pendingPhotoData = try? await selectedItem?.loadTransferable(type: Data.self)
        }
        .keyboardDismissToolbar()
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, !cleanUsername.isEmpty else {
            errorMessage = "Name and username are required."
            return
        }
        profile.name = cleanName
        profile.username = cleanUsername.replacingOccurrences(of: "@", with: "")
        do {
            if let pendingPhotoData {
                profile.photoFilename = try ProfilePhotoStore.save(pendingPhotoData)
            }
            try modelContext.save()
            dismiss()
        } catch {
            errorMessage = "The profile could not be saved."
        }
    }
}
