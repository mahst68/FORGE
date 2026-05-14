import Foundation
import GRDB

struct ChannelMapping: Identifiable, Codable, Hashable, Sendable, FetchableRecord, MutablePersistableRecord {
    var id: Int64?
    var channelId: String
    var rawStreamId: Int64
    var priority: Int

    static let databaseTableName = "channel_mappings"
    static let databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy = .convertToSnakeCase
    static let databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy = .convertFromSnakeCase

    init(
        id: Int64? = nil,
        channelId: String,
        rawStreamId: Int64,
        priority: Int = 0
    ) {
        self.id = id
        self.channelId = channelId
        self.rawStreamId = rawStreamId
        self.priority = priority
    }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}
