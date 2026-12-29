//
//  Logger+App.swift
//  Match Emojis
//

import Foundation
import OSLog

/// Shared log categories for the app.
///
/// Error-handling conventions used throughout the project:
/// - An error is logged exactly once, in the `catch` that finally handles it
///   (functions that only clean up and rethrow do not log).
/// - Failures of actions the player started are logged *and* shown in an alert.
/// - Failures of background work (Game Center sync, migrations) are only logged.
/// - Programmer errors use `assert` / `precondition`, never `throws`.
extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "EmojiMatch"

    /// Core Data store loading, saving and migrations.
    static let persistence = Logger(subsystem: subsystem, category: "Persistence")
    /// Game Center authentication and leaderboards.
    static let gameCenter = Logger(subsystem: subsystem, category: "Game Center")
    /// Theme color archiving.
    static let themeColors = Logger(subsystem: subsystem, category: "Theme colors")
}
