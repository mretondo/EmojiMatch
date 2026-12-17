import SwiftUI

struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        // CardView owns the visual feedback. Preserve its colors while the
        // button is disabled during flips and pair resolution.
        configuration.label
    }
}
