import Foundation
import GRDB

struct ChannelRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    init(_ dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    // MARK: - Channels

    func all() async throws -> [Channel] {
        try await dbWriter.read { db in
            try Channel
                .order(Column("sort_order"), Column("display_name"))
                .fetchAll(db)
        }
    }

    func find(id: String) async throws -> Channel? {
        try await dbWriter.read { db in
            try Channel.fetchOne(db, key: id)
        }
    }

    @discardableResult
    func insert(_ channel: Channel) async throws -> Channel {
        try await dbWriter.write { db in
            try channel.inserted(db)
        }
    }

    func update(_ channel: Channel) async throws {
        try await dbWriter.write { db in
            try channel.update(db)
        }
    }

    @discardableResult
    func delete(id: String) async throws -> Bool {
        try await dbWriter.write { db in
            try Channel.deleteOne(db, key: id)
        }
    }

    func observeAll() -> AsyncValueObservation<[Channel]> {
        ValueObservation
            .tracking { db in
                try Channel
                    .order(Column("sort_order"), Column("display_name"))
                    .fetchAll(db)
            }
            .values(in: dbWriter)
    }

    func observeByGroup(_ groupName: String) -> AsyncValueObservation<[Channel]> {
        ValueObservation
            .tracking { db in
                try Channel
                    .filter(Column("group_name") == groupName)
                    .order(Column("sort_order"), Column("display_name"))
                    .fetchAll(db)
            }
            .values(in: dbWriter)
    }

    /// Channels that have at least one mapping pointing at a raw_stream from the
    /// given provider. Hits three tables — re-observation triggers on any of them.
    func observeByProvider(_ providerId: String) -> AsyncValueObservation<[Channel]> {
        ValueObservation
            .tracking { db in
                try Channel.fetchAll(db, sql: """
                    SELECT DISTINCT channels.*
                    FROM channels
                    JOIN channel_mappings ON channel_mappings.channel_id = channels.id
                    JOIN raw_streams ON raw_streams.id = channel_mappings.raw_stream_id
                    WHERE raw_streams.provider_id = ?
                    ORDER BY channels.sort_order, channels.display_name
                    """, arguments: [providerId])
            }
            .values(in: dbWriter)
    }

    // MARK: - Mappings

    func mappings(forChannel channelId: String) async throws -> [ChannelMapping] {
        try await dbWriter.read { db in
            try ChannelMapping
                .filter(Column("channel_id") == channelId)
                .order(Column("priority"))
                .fetchAll(db)
        }
    }

    @discardableResult
    func addMapping(_ mapping: ChannelMapping) async throws -> ChannelMapping {
        try await dbWriter.write { db in
            var local = mapping
            try local.insert(db)
            return local
        }
    }

    func updateMapping(_ mapping: ChannelMapping) async throws {
        try await dbWriter.write { db in
            try mapping.update(db)
        }
    }

    @discardableResult
    func deleteMapping(id: Int64) async throws -> Bool {
        try await dbWriter.write { db in
            try ChannelMapping.deleteOne(db, key: id)
        }
    }

    func deleteMappings(forChannel channelId: String) async throws {
        try await dbWriter.write { db in
            try ChannelMapping
                .filter(Column("channel_id") == channelId)
                .deleteAll(db)
        }
    }

    func observeMappings(forChannel channelId: String) -> AsyncValueObservation<[ChannelMapping]> {
        ValueObservation
            .tracking { db in
                try ChannelMapping
                    .filter(Column("channel_id") == channelId)
                    .order(Column("priority"))
                    .fetchAll(db)
            }
            .values(in: dbWriter)
    }
}
