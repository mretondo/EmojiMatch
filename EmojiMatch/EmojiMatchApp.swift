import SwiftUI

@main
@MainActor
struct EmojiMatchApp: App {
    private let stack = AppEnvironment.shared.coreDataStack

    var body: some Scene {
        WindowGroup {
            if let error = stack.startupError {
                ContentUnavailableView {
                    Label("Could not open saved games", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text(error)
                } actions: {
                    Button("Retry") { stack.loadStore() }
                }
            } else {
                EmojiThemesView()
                    .environment(\.managedObjectContext, stack.moc)
                    .environment(AppEnvironment.shared)
            }
        }
    }
}
