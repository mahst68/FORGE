import Testing
import GRDB
@testable import IPTVManager

@Suite("Migrations")
struct MigrationsTests {
    @Test("v1 creates all base tables")
    func v1CreatesBaseTables() async throws {
        let dbQueue = try DatabaseQueue()
        try Migrations.makeMigrator().migrate(dbQueue)

        let expected: Set<String> = [
            "providers",
            "raw_streams",
            "channels",
            "channel_mappings",
            "epg_programs",
        ]

        let present = try await dbQueue.read { db -> Set<String> in
            var found: Set<String> = []
            for table in expected where try db.tableExists(table) {
                found.insert(table)
            }
            return found
        }

        #expect(present == expected)
    }

    @Test("v1 creates expected indexes")
    func v1CreatesIndexes() async throws {
        let dbQueue = try DatabaseQueue()
        try Migrations.makeMigrator().migrate(dbQueue)

        let indexNames = try await dbQueue.read { db -> Set<String> in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT name FROM sqlite_master WHERE type = 'index'"
            )
            return Set(rows.compactMap { $0["name"] as String? })
        }

        #expect(indexNames.contains("idx_raw_streams_provider_upstream"))
        #expect(indexNames.contains("idx_channel_mappings_channel_raw"))
        #expect(indexNames.contains("idx_epg_programs_channel_start"))
    }

    @Test("migrator is idempotent")
    func migratorIsIdempotent() async throws {
        let dbQueue = try DatabaseQueue()
        try Migrations.makeMigrator().migrate(dbQueue)
        try Migrations.makeMigrator().migrate(dbQueue)

        let exists = try await dbQueue.read { db in
            try db.tableExists("providers")
        }
        #expect(exists)
    }
}
