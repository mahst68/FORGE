import Testing
import GRDB
@testable import IPTVManager

@Suite("AppEnvironment smoke")
struct AppEnvironmentSmokeTests {
    @Test("Boots against an in-memory database")
    @MainActor
    func bootsInMemory() throws {
        let env = try AppEnvironment.inMemory()

        let one = try env.database.read { db in
            try Int.fetchOne(db, sql: "SELECT 1")
        }
        #expect(one == 1)
    }
}
