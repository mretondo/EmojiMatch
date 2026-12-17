import Foundation
import CoreData
import UIKit
import Observation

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
            moc.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
            try reseedDefaultThemesIfNeeded()
            UserDefaults.standard.set(true, forKey: "previouslyLaunched")
        } catch {
            startupError = error.localizedDescription
        }
    }

    func insertTheme(from item: ThemeItem) throws {
        let theme = Theme(context: moc)
        theme.name = item.name
        theme.emojis = item.emojis
        theme.backgroundColor = item.backgroundColor
        theme.faceDownColor = item.faceDownColor
        theme.faceUpColor = item.faceUpColor
        try saveMoc()
    }

    func saveMoc() throws {
        guard moc.hasChanges else { return }
        try moc.save()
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

    private func reseedDefaultThemesIfNeeded() throws {
        let migrationKey = "colorComponentsMigrationV2"
        guard !UserDefaults.standard.bool(forKey: migrationKey) else { return }
        let request: NSFetchRequest<Theme> = Theme.fetchRequest()
        request.predicate = NSPredicate(format: "name IN %@", Set(Theme.defaultThemes.map { $0.name }))
        do {
            let existing = try moc.fetch(request)
            existing.forEach { moc.delete($0) }
            for item in Theme.defaultThemes {
                let theme = Theme(context: moc)
                theme.name = item.name
                theme.emojis = item.emojis
                theme.backgroundColor = item.backgroundColor
                theme.faceDownColor = item.faceDownColor
                theme.faceUpColor = item.faceUpColor
            }
            try saveMoc()
            UserDefaults.standard.set(true, forKey: migrationKey)
        } catch {
            moc.rollback()
            throw error
        }
    }
}
