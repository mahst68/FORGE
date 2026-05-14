import Foundation
import GRDB
@testable import IPTVManager

enum TestSupport {
    static func makeMigratedDatabase() throws -> DatabaseQueue {
        let dbQueue = try DatabaseQueue()
        try Migrations.makeMigrator().migrate(dbQueue)
        return dbQueue
    }

    static func makeProvider(
        name: String = "Test Provider",
        host: String = "example.com",
        port: Int = 80,
        kind: ProviderKind = .xtream
    ) -> Provider {
        Provider(
            name: name,
            host: host,
            port: port,
            username: "user",
            password: "pass",
            kind: kind
        )
    }
}
