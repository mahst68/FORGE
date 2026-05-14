import Foundation
import GRDB

struct EPGRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    init(_ dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    func find(id: Int64) async throws -> EPGProgram? {
        try await dbWriter.read { db in
            try EPGProgram.fetchOne(db, key: id)
        }
    }

    func programs(forTvgId tvgId: String, from: Date, to: Date) async throws -> [EPGProgram] {
        try await dbWriter.read { db in
            try EPGProgram
                .filter(Column("channel_tvg_id") == tvgId
                        && Column("stop") > from
                        && Column("start") < to)
                .order(Column("start"))
                .fetchAll(db)
        }
    }

    func programs(forTvgId tvgId: String) async throws -> [EPGProgram] {
        try await dbWriter.read { db in
            try EPGProgram
                .filter(Column("channel_tvg_id") == tvgId)
                .order(Column("start"))
                .fetchAll(db)
        }
    }

    @discardableResult
    func insert(_ program: EPGProgram) async throws -> EPGProgram {
        try await dbWriter.write { db in
            var local = program
            try local.insert(db)
            return local
        }
    }

    func insertMany(_ programs: [EPGProgram]) async throws {
        try await dbWriter.write { db in
            for program in programs {
                var local = program
                try local.insert(db)
            }
        }
    }

    func update(_ program: EPGProgram) async throws {
        try await dbWriter.write { db in
            try program.update(db)
        }
    }

    @discardableResult
    func delete(id: Int64) async throws -> Bool {
        try await dbWriter.write { db in
            try EPGProgram.deleteOne(db, key: id)
        }
    }

    func deleteAll(forTvgId tvgId: String) async throws {
        try await dbWriter.write { db in
            try EPGProgram
                .filter(Column("channel_tvg_id") == tvgId)
                .deleteAll(db)
        }
    }

    func observePrograms(forTvgId tvgId: String) -> AsyncValueObservation<[EPGProgram]> {
        ValueObservation
            .tracking { db in
                try EPGProgram
                    .filter(Column("channel_tvg_id") == tvgId)
                    .order(Column("start"))
                    .fetchAll(db)
            }
            .values(in: dbWriter)
    }
}
