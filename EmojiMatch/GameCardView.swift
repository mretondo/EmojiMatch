import SwiftUI

struct GameCardView: View {
    let viewModel: CardGameViewModel
    let index: Int

    var body: some View {
        // Read state in this view's body so lazy containers cannot reuse a
        // card snapshot whose equality only describes matching-pair identity.
        let card = viewModel.cards[index]

        let flipID = viewModel.flipID
        Button {
            viewModel.chooseCard(at: index)
        } label: {
            CardView(
                isFaceUp: card.isFaceUp || card.isTransitioningToFaceUp,
                emoji: viewModel.emoji(for: card),
                faceDownColor: Color(uiColor: viewModel.theme.faceDownColor),
                faceUpColor: Color(uiColor: viewModel.theme.faceUpColor),
                isHidden: viewModel.hiddenCardIndices.contains(index)
            ) {
                viewModel.finishFlip(at: index, id: flipID)
            }
            .accessibilityHidden(true)
        }
        .buttonStyle(CardButtonStyle())
        .disabled(viewModel.isInteractionDisabled || card.isMatched || card.isFaceUp || card.isTransitioningToFaceUp)
        .accessibilityLabel(card.isFaceUp || card.isTransitioningToFaceUp
            ? Text("Card \(index + 1), \(viewModel.emoji(for: card))")
            : Text("Card \(index + 1), face down"))
        .accessibilityHidden(card.isMatched && viewModel.hiddenCardIndices.contains(index))
    }
}
