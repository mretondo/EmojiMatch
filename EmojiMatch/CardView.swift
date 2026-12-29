//
//  CardView.swift
//

import SwiftUI

struct CardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isFaceUp: Bool
    let emoji: String
    let faceDownColor: Color
    let faceUpColor: Color
    let onFaceDown: () -> Void

    // Avoid exactly ±90° — rotation3DEffect produces a singular projection matrix at 90°,
    // which logs "ignoring singular matrix" warnings on every flip.
    @State private var backRotation  = 0.0
    @State private var frontRotation = -89.9

    // Keeps the front face invisible while it sits at -89.9°, preventing the
    // sub-pixel-wide rectangle that anti-aliasing renders as a visible line.
    @State private var frontVisible  = false

    // Lifts the card off the table before flipping, then settles it back down
    // after — mirrors liftCardUp/flipCardOver/lowerCardDown from the UIKit version.
    @State private var scale: CGFloat = 1.0

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(faceDownColor)
                // perspective: 0 = orthographic projection; avoids the foreshortening
                // artifact that made the near-90° sliver bright/visible.
                .rotation3DEffect(.degrees(backRotation), axis: (x: 0, y: 1, z: 0), perspective: 0)

            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(faceUpColor)
                // Only build the emoji while the front face is showing, so a face-down
                // card never exposes its emoji to VoiceOver or UI tests.
                if frontVisible {
                    GeometryReader { proxy in
                        let size = max(1, min(47, min(proxy.size.width, proxy.size.height) * 0.74))
                        Text(emoji)
                            .font(.system(size: size))
                            .lineLimit(1)
                            .minimumScaleFactor(0.1)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .opacity(frontVisible ? 1 : 0)
            .rotation3DEffect(.degrees(frontRotation), axis: (x: 0, y: 1, z: 0), perspective: 0)
        }
        .scaleEffect(scale)
        .onAppear { synchronizeAppearance() }
        .onChange(of: reduceMotion) { _, _ in synchronizeAppearance() }
        .onChange(of: isFaceUp) { _, newValue in
            if reduceMotion {
                synchronizeAppearance()
                return
            }
            if newValue {
                // card is currently face down so flip it to show emoji

                // Phase 1: lift the card up off the table (easeIn)
                withAnimation(.easeIn(duration: 0.2), completionCriteria: .logicallyComplete) {
                    // scale card bigger to simulate lifting from table
                    scale = 1.09
                } completion: {
                    // Phase 2: rotate back face to near-90° (easeIn)
                    withAnimation(.easeIn(duration: 0.3), completionCriteria: .logicallyComplete) {
                        backRotation = 89.9
                    } completion: {
                        // Phase 3: make front face visible and rotate it into view (easeOut).
                        // Reset frontRotation first (no animation) so it starts at -89.9°,
                        // then reveal it the instant the outward rotation begins.
                        frontRotation = -89.9
                        frontVisible = true
                        withAnimation(.easeOut(duration: 0.3), completionCriteria: .logicallyComplete) {
                            frontRotation = 0
                        } completion: {
                            // Phase 4: lower the card back down onto the table (easeOut)
                            withAnimation(.easeOut(duration: 0.2)) { scale = 1.0 }
                        }
                    }
                }
            } else {
                // card is currently face up so flip it to hide emoji

                // Phase 1: lift the card up off the table (easeIn)
                withAnimation(.easeIn(duration: 0.2), completionCriteria: .logicallyComplete) {
                    // scale card slightly bigger (so both cards don't touch durring flipping) to simulate lifting from table
                    scale = 1.08
                } completion: {
                    // Phase 2: rotate front face back to near-90° (easeIn)
                    withAnimation(.easeIn(duration: 0.3), completionCriteria: .logicallyComplete) {
                        frontRotation = -89.9
                    } completion: {
                        // Phase 3: hide front face before rotating back face into view,
                        // so the invisible face never shows the anti-aliased line.
                        frontVisible = false
                        withAnimation(.easeOut(duration: 0.3), completionCriteria: .logicallyComplete) {
                            backRotation = 0
                        } completion: {
                            // Phase 4: lower the card back down onto the table (easeOut)
                            withAnimation(.easeOut(duration: 0.2)) {
                                scale = 1
                            } completion: {
                                onFaceDown()
                            }
                        }
                    }
                }
            }
        }
    }

    private func synchronizeAppearance() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            backRotation = isFaceUp ? 89.9 : 0
            frontRotation = isFaceUp ? 0 : -89.9
            frontVisible = isFaceUp
            scale = 1
        }
        if !isFaceUp { onFaceDown() }
    }
}
