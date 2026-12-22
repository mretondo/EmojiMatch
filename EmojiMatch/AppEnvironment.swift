//
//  AppEnvironment.swift
//

import Foundation
import Observation
import GameKit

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
                if let error { self.gameCenterError = error.localizedDescription }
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
                    self.gameCenterError = error.localizedDescription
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
            if currentPlayerID == id { gameCenterError = error.localizedDescription }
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
