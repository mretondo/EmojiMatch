import SwiftUI

struct GameCardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let viewModel: CardGameViewModel
    let index: Int

    var body: some View {
        // Read state in this view's body so lazy containers cannot reuse a
        // card snapshot whose equality only describes matching-pair identity.
        let card = viewModel.cards[index]

        if card.isMatched && viewModel.hiddenCardIndices.contains(index) {
            // A matched pair has been removed from the board. Keep an empty slot so the
            // grid doesn't reflow, but render no button so VoiceOver can't reach it.
            Color.clear
                .accessibilityHidden(true)
        } else {
            let flipID = viewModel.flipID
            Button {
                viewModel.chooseCard(at: index)
            } label: {
                CardView(
                    isFaceUp: card.isFaceUp,
                    emoji: viewModel.emoji(for: card),
                    faceDownColor: Color(uiColor: viewModel.theme.faceDownColor),
                    faceUpColor: Color(uiColor: viewModel.theme.faceUpColor)
                ) {
                    viewModel.finishFlip(at: index, id: flipID)
                }
                .accessibilityHidden(true)
            }
            .buttonStyle(CardButtonStyle())
            .disabled(viewModel.isInteractionDisabled || card.isMatched || card.isFaceUp)
            .accessibilityLabel(accessibilityLabel(for: card))
            // Shrink and fade out when a matched pair is removed (animated by the view model).
            .transition(reduceMotion ? .opacity : .scale(scale: 0.1).combined(with: .opacity))
        }
    }

    /// Matched cards are reset to face down once they disappear, so check `isMatched` first.
    private func accessibilityLabel(for card: Card) -> Text {
        if card.isMatched {
            Text("Card \(index + 1), \(viewModel.emoji(for: card)), matched")
        } else if card.isFaceUp {
            Text("Card \(index + 1), \(viewModel.emoji(for: card))")
        } else {
            Text("Card \(index + 1), face down")
        }
    }
}
