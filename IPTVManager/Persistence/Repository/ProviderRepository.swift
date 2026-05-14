import Foundation
import GRDB

struct ProviderRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    init(_ dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    func all() async throws -> [Provider] {
        try await dbWriter.read { db in
            try Provider.order(Column("name")).fetchAll(db)
        }
    }

    func find(id: String) async throws -> Provider? {
        try await dbWriter.read { db in
            try Provider.fetchOne(db, key: id)
        }
    }

    @discardableResult
    func insert(_ provider: Provider) async throws -> Provider {
        try await dbWriter.write { db in
            try provider.inserted(db)
        }
    }

    func update(_ provider: Provider) async throws {
        try await dbWriter.write { db in
            try provider.update(db)
        }
    }

    @discardableResult
    func delete(id: String) async throws -> Bool {
        try await dbWriter.write { db in
            try Provider.deleteOne(db, key: id)
        }
    }

    func observeAll() -> AsyncValueObservation<[Provider]> {
        ValueObservation
            .tracking { db in
                try Provider.order(Column("name")).fetchAll(db)
            }
            .values(in: dbWriter)
    }
}
