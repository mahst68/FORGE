import Foundation
import GRDB

struct RawStreamRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    init(_ dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    func all() async throws -> [RawStream] {
        try await dbWriter.read { db in
            try RawStream.order(Column("name")).fetchAll(db)
        }
    }

    func find(id: Int64) async throws -> RawStream? {
        try await dbWriter.read { db in
            try RawStream.fetchOne(db, key: id)
        }
    }

    func find(providerId: String, upstreamId: String) async throws -> RawStream? {
        try await dbWriter.read { db in
            try RawStream
                .filter(Column("provider_id") == providerId
                        && Column("upstream_id") == upstreamId)
                .fetchOne(db)
        }
    }

    func byProvider(_ providerId: String) async throws -> [RawStream] {
        try await dbWriter.read { db in
            try RawStream
                .filter(Column("provider_id") == providerId)
                .order(Column("name"))
                .fetchAll(db)
        }
    }

    @discardableResult
    func insert(_ stream: RawStream) async throws -> RawStream {
        try await dbWriter.write { db in
            var local = stream
            try local.insert(db)
            return local
        }
    }

    func update(_ stream: RawStream) async throws {
        try await dbWriter.write { db in
            try stream.update(db)
        }
    }

    @discardableResult
    func delete(id: Int64) async throws -> Bool {
        try await dbWriter.write { db in
            try RawStream.deleteOne(db, key: id)
        }
    }

    func deleteAll(providerId: String) async throws {
        try await dbWriter.write { db in
            try RawStream
                .filter(Column("provider_id") == providerId)
                .deleteAll(db)
        }
    }

    func observeByProvider(_ providerId: String) -> AsyncValueObservation<[RawStream]> {
        ValueObservation
            .tracking { db in
                try RawStream
                    .filter(Column("provider_id") == providerId)
                    .order(Column("name"))
                    .fetchAll(db)
            }
            .values(in: dbWriter)
    }
}
