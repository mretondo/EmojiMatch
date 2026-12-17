//
//  EmojiThemesView.swift
//

import SwiftUI
import UIKit
import CoreData
import GameKit

private let leaderboardID = "com.mretondo.EmojiMatch27_V1"

struct EmojiThemesView: View {
    @Environment(\.managedObjectContext) private var moc
    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @FetchRequest(sortDescriptors: [SortDescriptor(\Theme.name, comparator: .localizedStandard)])
    private var themes: FetchedResults<Theme>

    @FetchRequest(sortDescriptors: [])
    private var scores: FetchedResults<Score>

    @State private var showAddTheme = false
    @State private var isGCAuthenticated = false
    @State private var gameCenterSignIn: GameCenterSignIn?
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private var highScore: Int64? {
        scores.first?.highScore
    }

    var body: some View {
        @Bindable var appEnvironment = appEnvironment
        NavigationStack {
            List {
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
                        .disabled(!isGCAuthenticated)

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
                        .disabled(!isGCAuthenticated)
                    }
                    .glassEffect(in: .capsule)
                    .tint(.primary)
                }
            }

            .sheet(item: $gameCenterSignIn) { presentation in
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
        .onAppear { authenticateGameCenter() }
    }

    // MARK: - Private

    private func deleteThemes(at offsets: IndexSet) {
        for index in offsets {
            moc.delete(themes[index])
        }
        do {
            try moc.save()
        } catch {
            moc.rollback()
            show(title: "Could not delete themes", message: error.localizedDescription)
        }
    }

    private func authenticateGameCenter() {
        GKLocalPlayer.local.authenticateHandler = { controller, error in
            Task { @MainActor in
                if let controller {
                    self.gameCenterSignIn = GameCenterSignIn(controller: controller)
                    return
                }
                self.gameCenterSignIn = nil
                if let error {
                    self.show(title: "Game Center unavailable", message: error.localizedDescription)
                }
                self.isGCAuthenticated = GKLocalPlayer.local.isAuthenticated
                if self.isGCAuthenticated && self.highScore == nil {
                    await self.updateScoreFromLeaderboard()
                }
            }
        }
    }

    private func submitScore() {
        guard let highestScore = highScore else { return }
        Task { @MainActor in
            do {
                let leaderboards = try await GKLeaderboard.loadLeaderboards(IDs: [leaderboardID])
                if let leaderboard = leaderboards.first {
                    let (entry, _) = try await leaderboard.loadEntries(for: [GKLocalPlayer.local], timeScope: .allTime)
                    if let existing = entry?.score, existing >= Int(highestScore) {
                        show(title: "Your leaderboard score is already the best.", message: "")
                        return
                    }
                }
                try await GKLeaderboard.submitScore(
                    Int(highestScore), context: 0,
                    player: GKLocalPlayer.local,
                    leaderboardIDs: [leaderboardID]
                )
                show(title: "Success", message: "Your score was added to the Leaderboard.")
            } catch {
                show(title: "Score could not be submitted.", message: error.localizedDescription)
            }
        }
    }

    @MainActor
    private func updateScoreFromLeaderboard() async {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        do {
            let leaderboards = try await GKLeaderboard.loadLeaderboards(IDs: [leaderboardID])
            if let leaderboard = leaderboards.first {
                let (entry, _) = try await leaderboard.loadEntries(for: [GKLocalPlayer.local], timeScope: .allTime)
                if let gcScore = entry?.score {
                    try Score.updateHighScore(Int64(gcScore))
                }
            }
        } catch {
            show(title: "Could not restore high score", message: error.localizedDescription)
        }
    }

    private func show(title: String, message: String) {
        alertTitle = title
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
    @Environment(\.managedObjectContext) private var moc

    @State private var name = ""
    @State private var characters = ""
    @State private var saveError = ""
    @State private var showSaveError = false

    private var isValid: Bool { !name.isEmpty && characters.count >= 10 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("Characters", text: $characters)
                        .onChange(of: characters) { _, newValue in
                            // Strip whitespace and duplicates, enforce single-char input
                            let filtered = newValue
                                .filter { !$0.isWhitespace }
                                .reduce(into: "") { result, ch in
                                    if !result.contains(ch) { result.append(ch) }
                                }
                            if filtered != newValue { characters = filtered }
                        }
                } header: {
                    Text("Must contain 10 or more characters")
                }
            }
            .alert("Could not save theme", isPresented: $showSaveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError)
            }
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
            name: name,
            emojis: characters,
            backgroundColor: .white,
            faceDownColor: UIColor(red: 0.017, green: 0.198, blue: 1, alpha: 1),
            faceUpColor: UIColor(red: 0.804, green: 0.804, blue: 0.804, alpha: 1)
        )
        do {
            try AppEnvironment.shared.coreDataStack.insertTheme(from: item)
            dismiss()
        } catch {
            moc.rollback()
            saveError = error.localizedDescription
            showSaveError = true
        }
    }
}

