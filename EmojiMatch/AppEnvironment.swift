//
//  AppEnvironment.swift
//

import Foundation
import Observation
import GameKit
import OSLog

let leaderboardID = "com.mretondo.EmojiMatch27_V1"

@Observable
@MainActor
final class AppEnvironment {
    static let shared = AppEnvironment()

    private(set) var playerID: String?
    struct ScoreOffer {
        let playerID: String
        let displayName: String
        let score: Int64
    }

    private(set) var scoreOffer: ScoreOffer?

    func resolveScoreOffer(_ offer: ScoreOffer, accept: Bool) throws {
        guard offer.playerID == currentPlayerID, offer.playerID == playerID,
              scoreOffer?.playerID == offer.playerID else { return }
        if accept {
            try Score.updateHighScore(offer.score, for: offer.playerID)
        }
        LegacyHighScore.finish()
        scoreOffer = nil
    }

    var gameCenterSignIn: GameCenterSignIn?
    var gameCenterError: String?
    private var startedAuthentication = false

    var currentPlayerID: String? {
        let player = GKLocalPlayer.local
        return player.isAuthenticated ? player.gamePlayerID : nil
    }

    func authenticateGameCenter() {
        guard !startedAuthentication else { return }
        startedAuthentication = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] controller, error in
            Task { @MainActor in
                guard let self else { return }
                self.scoreOffer = nil
                self.gameCenterSignIn = controller.map { GameCenterSignIn(controller: $0) }
                self.playerID = self.currentPlayerID
                if let error {
                    Logger.gameCenter.error("Authentication failed: \(error.localizedDescription)")
                    if Self.shouldReport(error) { self.gameCenterError = error.localizedDescription }
                }
                guard controller == nil, let id = self.playerID else { return }
                await self.restoreHighScore(for: id)
                guard self.currentPlayerID == id, self.playerID == id else { return }
                do {
                    let scores = try self.coreDataStack.moc.fetch(Score.fetchRequest())
                    let best = scores.filter { $0.playerID == id }.map(\.highScore).max()
                    if let score = LegacyHighScore.candidate(above: best) {
                        self.scoreOffer = ScoreOffer(playerID: id, displayName: GKLocalPlayer.local.displayName, score: score)
                    }
                } catch {
                    // Background check only: without it the player just isn't offered the
                    // legacy score this launch, so log rather than alert (and it isn't a
                    // Game Center failure, so it must not use the Game Center alert).
                    Logger.persistence.error("Could not check legacy high score: \(error.localizedDescription)")
                }
            }
        }
    }

    private func restoreHighScore(for id: String) async {
        do {
            let boards = try await GKLeaderboard.loadLeaderboards(IDs: [leaderboardID])
            guard let board = boards.first, currentPlayerID == id else { return }
            let (entry, _) = try await board.loadEntries(for: [GKLocalPlayer.local], timeScope: .allTime)
            guard currentPlayerID == id, let entry else { return }
            try Score.updateHighScore(Int64(entry.score), for: id)
        } catch {
            // Background sync only: a failure (e.g. offline at launch) just leaves the local
            // high score as is, so log it instead of interrupting the player with an alert.
            Logger.gameCenter.error("Could not restore high score from Game Center: \(error.localizedDescription)")
        }
    }

    /// Errors that mean the player chose not to use Game Center are expected on every
    /// launch, so they should not be shown as an alert.
    private static func shouldReport(_ error: Error) -> Bool {
        guard let gkError = error as? GKError else { return true }
        switch gkError.code {
        case .cancelled, .userDenied, .notAuthenticated:
            return false
        default:
            return true
        }
    }

    var easyScoringMode: Bool {
        didSet { UserDefaults.standard.set(easyScoringMode, forKey: "easyScoringMode") }
    }

    @ObservationIgnored lazy var coreDataStack = CoreDataStack(name: "Model")

    private init() {
        let previouslyLaunched = UserDefaults.standard.bool(forKey: "previouslyLaunched")
        easyScoringMode = previouslyLaunched
            ? UserDefaults.standard.bool(forKey: "easyScoringMode")
            : false
    }
}
