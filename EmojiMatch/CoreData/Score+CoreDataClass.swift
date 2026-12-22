//
//  Score+CoreDataClass.swift
//  Match Emojis
//
//  Created by Mike Retondo on 8/24/19.
//

import CoreData

// Snapshot once, before any new signed-out games can change the device high score.
enum LegacyHighScore {
    private static let key = "legacyHighScoreOfferV1"

    static func prepare(defaults: UserDefaults = .standard, read: () throws -> Int64?) rethrows {
        guard defaults.object(forKey: key) == nil else { return }
        if let score = try read() {
            defaults.set(String(score), forKey: key)
        } else {
            finish(defaults: defaults)
        }
    }

    static func candidate(above best: Int64?, defaults: UserDefaults = .standard) -> Int64? {
        guard let value = defaults.string(forKey: key), let score = Int64(value),
              best.map({ score > $0 }) ?? true else { return nil }
        return score
    }

    static func finish(defaults: UserDefaults = .standard) {
        defaults.set("finished", forKey: key)
    }
}

@MainActor
class Score: NSManagedObject
{
    // A nil owner represents legacy and signed-out games, never a Game Center account.
    static func updateHighScore(_ newValue: Int64, for playerID: String?) throws {
        let stack = AppEnvironment.shared.coreDataStack
        let request: NSFetchRequest<Score> = Score.fetchRequest()
        let scores = try stack.moc.fetch(request).filter { $0.playerID == playerID }
        if let best = scores.max(by: { $0.highScore < $1.highScore }) {
            best.highScore = max(best.highScore, newValue)
            for duplicate in scores where duplicate !== best {
                stack.moc.delete(duplicate)
            }
        } else {
            let score = Score(context: stack.moc)
            score.playerID = playerID
            score.highScore = newValue
        }
        do {
            try stack.saveMoc()
        } catch {
            stack.moc.rollback()
            throw error
        }
    }

    public static func printScoreTableStats() {
        #if DEBUG
        // Asynchronously performs the Closure on the context’s queue, in this case the main thread
        let moc = AppEnvironment.shared.coreDataStack.moc

        moc.perform {
            let request = NSFetchRequest<Score>(entityName: "Score")
            // no data is retrieved, the database only retrieves the record count
            if let count = try? moc.count(for: request) {
                print ("\(count) Score\n")
            } else {
                print ("No Score\n")
            }
        }
        #endif
    }
}
