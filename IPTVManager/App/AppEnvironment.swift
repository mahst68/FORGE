import Foundation
import Observation
import GRDB

@MainActor
@Observable
final class AppEnvironment {
    let database: DatabaseQueue

    init(database: DatabaseQueue) throws {
        self.database = database
        try Migrations.makeMigrator().migrate(database)
    }

    static func makeDefault() throws -> AppEnvironment {
        let url = try defaultDatabaseURL()
        let queue = try DatabaseQueue(path: url.path)
        return try AppEnvironment(database: queue)
    }

    static func inMemory() throws -> AppEnvironment {
        let queue = try DatabaseQueue()
        return try AppEnvironment(database: queue)
    }

    static func defaultDatabaseURL() throws -> URL {
        let fm = FileManager.default
        let appSupport = try fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = appSupport.appendingPathComponent("IPTVManager", isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("iptv.sqlite")
    }
}
