//
//  Score+CoreDataClass.swift
//  Match Emojis
//
//  Created by Mike Retondo on 8/24/19.
//

import CoreData

@MainActor
class Score: NSManagedObject
{
    public static var highScore: Int64? {
        get {
            let moc = AppEnvironment.shared.coreDataStack.moc
            let request = fetchRequest()

            do {
                let scores = try moc.fetch(request)
                assert(scores.count <= 1, "highScore - scores count isn't <= 1")

                if scores.count == 1 {
                    return scores[0].highScore
                } else {
                    return nil
                }
            } catch {
                return nil
            }
        }

    }

    public static func updateHighScore(_ newValue: Int64) throws {
        let stack = AppEnvironment.shared.coreDataStack
        let request: NSFetchRequest<Score> = Score.fetchRequest()
        let scores = try stack.moc.fetch(request)
        if let existing = scores.max(by: { $0.highScore < $1.highScore }) {
            guard newValue > existing.highScore else { return }
            existing.highScore = newValue
        } else {
            let score = Score(context: stack.moc)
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
