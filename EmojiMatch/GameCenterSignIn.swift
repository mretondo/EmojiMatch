import SwiftUI
import UIKit

struct GameCenterSignIn: UIViewControllerRepresentable, Identifiable {
    let id = UUID()
    let controller: UIViewController

    func makeUIViewController(context: Context) -> UIViewController {
        controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
