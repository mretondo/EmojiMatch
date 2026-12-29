import Foundation
import CoreData
import UIKit
import Observation
import OSLog

@MainActor
@Observable
final class CoreDataStack {
    private let name: String
    let persistentContainer: NSPersistentContainer
    private(set) var startupError: String?

    var moc: NSManagedObjectContext { persistentContainer.viewContext }

    init(name: String) {
        self.name = name
        UIColorValueTransformer.register()
        persistentContainer = NSPersistentContainer(name: name)
        loadStore()
    }

    func loadStore() {
        startupError = nil
        do {
            if persistentContainer.persistentStoreCoordinator.persistentStores.isEmpty {
                try seedStoreIfNeeded()
                // Loading is synchronous so no fetch can run before the store is ready.
                for description in persistentContainer.persistentStoreDescriptions {
                    description.shouldAddStoreAsynchronously = false
                }
                var loadingError: Error?
                persistentContainer.loadPersistentStores { _, error in
                    loadingError = error
                }
                if let loadingError { throw loadingError }
            }
            moc.mergePolicy = NSMergePolicy.error
            try refreshDefaultColorsIfNeeded()
            try LegacyHighScore.prepare {
                let request: NSFetchRequest<Score> = Score.fetchRequest()
                request.predicate = NSPredicate(format: "playerID == nil")
                return try moc.fetch(request).map(\.highScore).max()
            }
            UserDefaults.standard.set(true, forKey: "previouslyLaunched")
        } catch {
            Logger.persistence.error("Could not load the store: \(error.localizedDescription)")
            startupError = error.localizedDescription
        }
    }

    func insertTheme(from item: ThemeItem) throws {
        let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let characters = ThemeItem.distinctCharacters(item.emojis)
        guard !name.isEmpty, characters.count >= 10 else { throw ThemeError.invalid }
        let request: NSFetchRequest<Theme> = Theme.fetchRequest()
        guard try !moc.fetch(request).contains(where: {
            $0.name?.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(name) == .orderedSame
        }) else { throw ThemeError.duplicate }
        let theme = Theme(context: moc)
        theme.name = name
        theme.emojis = characters
        theme.backgroundColor = item.backgroundColor
        theme.faceDownColor = item.faceDownColor
        theme.faceUpColor = item.faceUpColor
        try saveMoc()
    }

    /// The single save path for the app. On failure the context is rolled back so no
    /// half-applied changes linger, and the error is rethrown for the caller to report.
    func saveMoc() throws {
        guard moc.hasChanges else { return }
        do {
            try moc.save()
        } catch {
            moc.rollback()
            throw error
        }
    }

    private func seedStoreIfNeeded() throws {
        let directory = NSPersistentContainer.defaultDirectoryURL()
        let destination = directory.appending(path: name + ".sqlite")
        // Never overwrite a user's store based on a preferences flag.
        guard !FileManager.default.fileExists(atPath: destination.path) else { return }
        guard let source = Bundle.main.url(forResource: name, withExtension: "sqlite") else {
            throw CocoaError(.fileNoSuchFile)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Core Data copies the store together with its SQLite journal safely.
        try persistentContainer.persistentStoreCoordinator.replacePersistentStore(
            at: destination,
            withPersistentStoreFrom: source,
            type: .sqlite
        )
    }

    private func refreshDefaultColorsIfNeeded() throws {
        let migrationKey = "colorComponentsMigrationV2"
        guard !UserDefaults.standard.bool(forKey: migrationKey) else { return }
        let request: NSFetchRequest<Theme> = Theme.fetchRequest()
        request.predicate = NSPredicate(format: "name IN %@", Set(Theme.defaultThemes.map { $0.name }))
        let existing = try moc.fetch(request)
        // Only refresh known original content. Never recreate deletions or replace custom decks.
        for theme in existing {
            guard let item = Theme.defaultThemes.first(where: {
                $0.name == theme.name && $0.emojis == theme.emojis
            }) else { continue }
            theme.backgroundColor = item.backgroundColor
            theme.faceDownColor = item.faceDownColor
            theme.faceUpColor = item.faceUpColor
        }
        try saveMoc()  // rolls back on failure
        UserDefaults.standard.set(true, forKey: migrationKey)
    }
}

private enum ThemeError: LocalizedError {
    case invalid, duplicate

    var errorDescription: String? {
        switch self {
        case .invalid:
            String(localized: "Enter a name and at least 10 distinct visible characters.")
        case .duplicate:
            String(localized: "A theme with this name already exists. Choose another name.")
        }
    }
}
