import Foundation
import GRDB

enum StreamType: String, Codable, CaseIterable, DatabaseValueConvertible, Sendable {
    case live
    case vod
    case series
}

struct RawStream: Identifiable, Codable, Hashable, Sendable, FetchableRecord, MutablePersistableRecord {
    var id: Int64?
    var providerId: String
    var upstreamId: String
    var name: String
    var groupTitle: String?
    var logoUrl: String?
    var streamUrl: String
    var tvgId: String?
    var streamType: StreamType
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    static let databaseTableName = "raw_streams"
    static let databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy = .convertToSnakeCase
    static let databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy = .convertFromSnakeCase

    init(
        id: Int64? = nil,
        providerId: String,
        upstreamId: String,
        name: String,
        groupTitle: String? = nil,
        logoUrl: String? = nil,
        streamUrl: String,
        tvgId: String? = nil,
        streamType: StreamType,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.providerId = providerId
        self.upstreamId = upstreamId
        self.name = name
        self.groupTitle = groupTitle
        self.logoUrl = logoUrl
        self.streamUrl = streamUrl
        self.tvgId = tvgId
        self.streamType = streamType
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}
