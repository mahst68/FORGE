import Foundation
import GRDB

struct EPGProgram: Identifiable, Codable, Hashable, Sendable, FetchableRecord, MutablePersistableRecord {
    var id: Int64?
    var channelTvgId: String
    var title: String
    var description: String?
    var start: Date
    var stop: Date
    var category: String?

    static let databaseTableName = "epg_programs"
    static let databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy = .convertToSnakeCase
    static let databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy = .convertFromSnakeCase

    init(
        id: Int64? = nil,
        channelTvgId: String,
        title: String,
        description: String? = nil,
        start: Date,
        stop: Date,
        category: String? = nil
    ) {
        self.id = id
        self.channelTvgId = channelTvgId
        self.title = title
        self.description = description
        self.start = start
        self.stop = stop
        self.category = category
    }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}
