//
//  CardGameViewModel.swift
//

import Observation
import SwiftUI
import OSLog

@MainActor
@Observable
final class CardGameViewModel {
    // Observe the game directly: Card equality compares pair identity, not flip state.
    var cards: [Card] { game.cards }
    var score: Int64 = 0
    var isGameOver = false
    var isInteractionDisabled = false
    var hiddenCardIndices: Set<Int> = []
    var gameID = UUID()  // changing this forces CardView @State reset

    var saveError: String?
    private var playerID: String?
    private var pendingFlips: Set<Int> = []
    private(set) var flipID = UUID()

    let theme: ThemeItem
    private var game: EmojiMatchModel
    private var emojiMap: [Card: String] = [:]
    private var firstTouchedCardIndex: Int?
    @ObservationIgnored private var resolutionTask: Task<Void, Never>?

    init(theme: ThemeItem) {
        self.theme = theme
        let g = EmojiMatchModel(numberOfPairsOfCards: 10)
        game = g
        buildEmojiMap(from: theme.emojis)
    }

    func emoji(for card: Card) -> String {
        emojiMap[card] ?? "?"
    }

    func chooseCard(at index: Int) {
        guard !isInteractionDisabled else { return }
        let card = cards[index]
        guard !card.isFaceUp && !card.isMatched else { return }

        if game.indicesOfFaceUpCards.count == 1 {
            isInteractionDisabled = true
        }

        if !game.cards.contains(where: { $0.hasBeenSeen || $0.isFaceUp }) {
            playerID = AppEnvironment.shared.currentPlayerID
        }
        game.chooseCard(at: index)

        let faceUpIndices = game.indicesOfFaceUpCards
        guard faceUpIndices.count == 2 else {
            firstTouchedCardIndex = index
            return
        }

        // Commit the win before navigation or New Game can cancel the animation.
        let won = game.areAllCardsMatched()
        if won {
            score += 1
            saveHighScore()
        }

        let resolvingGameID = gameID
        resolutionTask = Task {
            do {
                // Wait for the flip-up animation (0.2s lift + 0.3s easeIn + 0.3s easeOut + 0.2s lower = 1.0s total)
                try await Task.sleep(for: .milliseconds(1000))
                guard gameID == resolvingGameID else { return }

                let matched = game.cards[index].isMatched

                if matched {
                    // Congratulations! you found matching cards and get 1 point
                    if !won { score += 1 }

                    try await Task.sleep(for: .milliseconds(800))
                    guard gameID == resolvingGameID else { return }
                    withAnimation(.easeIn(duration: 0.2)) {
                        hiddenCardIndices.insert(faceUpIndices[0])
                        hiddenCardIndices.insert(faceUpIndices[1])
                    }
                    try await Task.sleep(for: .milliseconds(250))
                    guard gameID == resolvingGameID else { return }
                    resetFaceUp(at: faceUpIndices)

                    if game.areAllCardsMatched() {
                        isGameOver = true
                    }
                } else {
                    applyPenalty(for: index)
                    try await Task.sleep(for: .milliseconds(800))
                    guard gameID == resolvingGameID else { return }
                    pendingFlips = Set(faceUpIndices)
                    flipID = UUID()
                    resetFaceUp(at: faceUpIndices)
                    firstTouchedCardIndex = nil
                }

                game.cards[faceUpIndices[0]].hasBeenSeen = true
                game.cards[faceUpIndices[1]].hasBeenSeen = true

                isInteractionDisabled = !pendingFlips.isEmpty

                if !matched {
                    // Safety net: the board normally unlocks when each CardView's flip-down
                    // animation reports completion via finishFlip(at:id:). If a completion is
                    // never delivered (e.g. an interrupted animation), unlock the board anyway
                    // once the 1.0s flip-down animation should long since have finished.
                    let roundFlipID = flipID
                    try await Task.sleep(for: .milliseconds(1500))
                    guard gameID == resolvingGameID, flipID == roundFlipID, !pendingFlips.isEmpty else { return }
                    pendingFlips.removeAll()
                    isInteractionDisabled = false
                }
            } catch {
                // Cancellation ends the old round before it can touch a new board.
                return
            }
        }
    }

    func finishFlip(at index: Int, id: UUID) {
        guard id == flipID, pendingFlips.remove(index) != nil else { return }
        isInteractionDisabled = !pendingFlips.isEmpty
    }

    func saveHighScore() {
        // Game Center sign-in can finish after the first card is tapped (e.g. on a cold launch).
        // Credit a game that started signed out to the player who is signed in when it is won.
        if playerID == nil {
            playerID = AppEnvironment.shared.currentPlayerID
        }
        do {
            try Score.updateHighScore(score, for: playerID)
            saveError = nil
        } catch {
            Logger.persistence.error("Could not save high score: \(error.localizedDescription)")
            saveError = error.localizedDescription
        }
    }

    func newGame() {
        pendingFlips.removeAll()
        saveError = nil
        playerID = nil
        resolutionTask?.cancel()
        resolutionTask = nil
        let g = EmojiMatchModel(numberOfPairsOfCards: 10)
        game = g
        emojiMap = [:]
        buildEmojiMap(from: theme.emojis)
        score = 0
        isGameOver = false
        isInteractionDisabled = false
        firstTouchedCardIndex = nil
        hiddenCardIndices = []
        gameID = UUID()  // forces all CardView @State to reset
    }

    // MARK: - Private

    private func resetFaceUp(at indices: [Int]) {
        for i in indices {
            game.cards[i].isFaceUp = false
        }
    }

    private func buildEmojiMap(from emojiChoices: String) {
        var choices = ThemeItem.distinctCharacters(emojiChoices)
        // Older themes may have fewer than ten usable symbols after normalization.
        for symbol in "0123456789" where choices.count < 10 && !choices.contains(symbol) {
            choices.append(symbol)
        }
        for card in game.cards {
            if emojiMap[card] == nil, !choices.isEmpty {
                let offset = choices.count.random
                let i = choices.index(choices.startIndex, offsetBy: offset)
                emojiMap[card] = String(choices.remove(at: i))
            }
        }
    }

    private func applyPenalty(for touchedIndex: Int) {
        if AppEnvironment.shared.easyScoringMode {
            if let firstIdx = firstTouchedCardIndex, let twinIdx = game.twinCardIndex(of: firstIdx),
               game.hasCardBeenSeen(at: twinIdx) {
                score -= 1
            } else if game.hasCardBeenSeen(at: touchedIndex) {
                score -= 1
            }
            if score < 0 { score = 0 }
        } else {
            if let firstIdx = firstTouchedCardIndex, let twinIdx = game.twinCardIndex(of: firstIdx),
               game.hasCardBeenSeen(at: twinIdx) {
                score -= 2
            } else if game.hasCardBeenSeen(at: touchedIndex) {
                score -= 1
            }
            if score < -100 { score = -100 }
        }
    }
}
