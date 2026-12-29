//
//  EmojiThemesView.swift
//

import SwiftUI
import UIKit
import CoreData
import GameKit
import OSLog

struct EmojiThemesView: View {
    @Environment(\.managedObjectContext) private var moc
    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @FetchRequest(sortDescriptors: [SortDescriptor(\Theme.name, comparator: .localizedStandard)])
    private var themes: FetchedResults<Theme>

    @FetchRequest(sortDescriptors: [])
    private var scores: FetchedResults<Score>

    @State private var showAddTheme = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private var highScore: Int64? {
        let owner = appEnvironment.playerID
        return scores.filter { $0.playerID == owner }.map(\.highScore).max()
    }

    var body: some View {
        @Bindable var appEnvironment = appEnvironment
        NavigationStack {
            List {
                if let offer = appEnvironment.scoreOffer {
                    Section("Previous High Score") {
                        Text("Add this device’s previous high score of \(offer.score) to \(offer.displayName)’s profile in Match Emojis? The higher score wins. You can submit it to Game Center using Score.")
                        Button("Add to My Profile") {
                            resolveScoreOffer(offer, accept: true)
                        }
                        Button("Keep on Device Only") {
                            resolveScoreOffer(offer, accept: false)
                        }
                    }
                }
                ForEach(themes) { theme in
                    if let item = ThemeItem(from: theme) {
                        NavigationLink(value: item) {
                            ThemeRow(theme: theme)
                        }
                    }
                }
                .onDelete(perform: deleteThemes)
            }
            .listStyle(.plain)
            .navigationTitle("Emoji Themes")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: ThemeItem.self) { item in
                CardGameView(theme: item)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Toggle(isOn: $appEnvironment.easyScoringMode) {
                        Text("Easy Scoring").font(.footnote)
                    }
                    .toggleStyle(.switch)
                    .fixedSize()
                    .padding(.trailing, 3)
                }
                ToolbarItem(placement: .principal) {
                    let scoreText = highScore.map { "High Score: \($0)" } ?? "High Score: --"
                    if verticalSizeClass == .compact {
                        HStack {
                            Text("Emoji Themes")
                                .font(.headline)
                                .padding(.horizontal, 40)
                            Text(scoreText)
                                .font(.caption)
                                .foregroundStyle(.tint)
                        }
                    } else {
                        Text(scoreText)
                            .font(.caption)
                            .foregroundStyle(.tint)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add Theme", systemImage: "plus") { showAddTheme = true }
                        .labelStyle(.iconOnly)
                }
            }

            // needed to stop runtime error message: Adding 'UIKitToolbar' as a subview of UIHostingController.view is not supported...
            .safeAreaInset(edge: .bottom) {
                GlassEffectContainer {
                    HStack(spacing: 0) {
                        Button {
                            GKAccessPoint.shared.trigger(leaderboardID: leaderboardID,
                                                         playerScope: .global,
                                                         timeScope: .allTime) {}
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: "list.number")
                                Text("Leaderboard")
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 10)
                        }
                        .disabled(appEnvironment.playerID == nil)

                        Divider()
                            .frame(height: 30)

                        Button { submitScore() } label: {
                            VStack(spacing: 2) {
                                Image("trophy.badge.arrow.up")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 22, height: 22)
                                Text("Score")
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 10)
                        }
                        .disabled(appEnvironment.playerID == nil || highScore == nil)
                    }
                    .glassEffect(in: .capsule)
                    .tint(.primary)
                }
            }

            .sheet(item: $appEnvironment.gameCenterSignIn) { presentation in
                presentation
            }
            .sheet(isPresented: $showAddTheme) {
                AddThemeSheet()
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK") {}
            } message: {
                Text(alertMessage)
            }
        }
        .task { appEnvironment.authenticateGameCenter() }
        .onChange(of: appEnvironment.gameCenterError) { _, message in
            guard let message else { return }
            show(title: "Game Center unavailable", message: message)
            appEnvironment.gameCenterError = nil
        }
    }

    // MARK: - Private

    private func resolveScoreOffer(_ offer: AppEnvironment.ScoreOffer, accept: Bool) {
        do {
            try appEnvironment.resolveScoreOffer(offer, accept: accept)
        } catch {
            Logger.persistence.error("Could not save offered high score: \(error.localizedDescription)")
            show(title: "Could not save high score", message: error.localizedDescription)
        }
    }

    private func deleteThemes(at offsets: IndexSet) {
        for index in offsets {
            moc.delete(themes[index])
        }
        do {
            try appEnvironment.coreDataStack.saveMoc()  // rolls back on failure
        } catch {
            Logger.persistence.error("Could not delete themes: \(error.localizedDescription)")
            show(title: "Could not delete themes", message: error.localizedDescription)
        }
    }

    private func submitScore() {
        guard let id = appEnvironment.playerID, id == appEnvironment.currentPlayerID,
              let highestScore = highScore else { return }
        Task { @MainActor in
            do {
                let leaderboards = try await GKLeaderboard.loadLeaderboards(IDs: [leaderboardID])
                if let leaderboard = leaderboards.first {
                    let (entry, _) = try await leaderboard.loadEntries(for: [GKLocalPlayer.local], timeScope: .allTime)
                    if let existing = entry?.score, existing >= Int(highestScore) {
                        show(title: "Your leaderboard score is already the best.")
                        return
                    }
                }
                guard id == appEnvironment.currentPlayerID else { return }
                try await GKLeaderboard.submitScore(
                    Int(highestScore), context: 0,
                    player: GKLocalPlayer.local,
                    leaderboardIDs: [leaderboardID]
                )
                show(title: "Success", message: String(localized: "Your score was added to the Leaderboard."))
            } catch {
                Logger.gameCenter.error("Could not submit score: \(error.localizedDescription)")
                show(title: "Score could not be submitted.", message: error.localizedDescription)
            }
        }
    }

    private func show(title: LocalizedStringResource, message: String = "") {
        alertTitle = String(localized: title)
        alertMessage = message
        showAlert = true
    }
}

// MARK: - Theme row

private struct ThemeRow: View {
    let theme: Theme
    @State private var selectedEmoji = "?"
    @ScaledMetric(relativeTo: .title) private var emojiSize = 40

    var body: some View {
        HStack(spacing: 12) {
            Text(selectedEmoji)
                .font(.system(size: emojiSize))
            Text(theme.name ?? "")
                .font(.largeTitle)
        }
        .task(id: theme.emojis) {
            selectedEmoji = pickRandom(from: theme.emojis ?? "")
        }
    }

    private func pickRandom(from emojis: String) -> String {
        guard !emojis.isEmpty else { return "?" }
        let offset = emojis.count.random
        let index = emojis.index(emojis.startIndex, offsetBy: offset)
        return String(emojis[index])
    }
}

// MARK: - Add Theme sheet

private struct AddThemeSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var characters = ""
    @State private var saveError: String?

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isValid: Bool {
        !trimmedName.isEmpty && ThemeItem.distinctCharacters(characters).count >= 10
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("Characters", text: $characters)
                        .onChange(of: characters) { _, newValue in
                            let filtered = ThemeItem.distinctCharacters(newValue)
                            if filtered != newValue { characters = filtered }
                        }
                } header: {
                    Text("Enter at least 10 distinct visible characters")
                }
            }
            .errorAlert("Could not save theme", message: $saveError)
            .navigationTitle("Create your own Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .disabled(!isValid)
                }
            }
        }
    }

    private func save() {
        let item = ThemeItem(
            name: trimmedName,
            emojis: characters,
            backgroundColor: .white,
            faceDownColor: UIColor(red: 0.017, green: 0.198, blue: 1, alpha: 1),
            faceUpColor: UIColor(red: 0.804, green: 0.804, blue: 0.804, alpha: 1)
        )
        do {
            try AppEnvironment.shared.coreDataStack.insertTheme(from: item)
            dismiss()
        } catch {
            // insertTheme only touches the context via saveMoc(), which rolls back on failure.
            Logger.persistence.error("Could not save theme: \(error.localizedDescription)")
            saveError = error.localizedDescription
        }
    }
}

