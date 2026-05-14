import Foundation
import GRDB

enum ProviderKind: String, Codable, CaseIterable, DatabaseValueConvertible, Sendable {
    case xtream
    case m3u
    case xmltv
}

struct Provider: Identifiable, Codable, Hashable, Sendable, FetchableRecord, PersistableRecord {
    var id: String
    var name: String
    var host: String
    var port: Int
    var username: String
    var password: String
    var kind: ProviderKind
    var enabled: Bool
    var lastSyncedAt: Date?

    static let databaseTableName = "providers"
    static let databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy = .convertToSnakeCase
    static let databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy = .convertFromSnakeCase

    init(
        id: String = UUID().uuidString,
        name: String,
        host: String,
        port: Int,
        username: String = "",
        password: String = "",
        kind: ProviderKind,
        enabled: Bool = true,
        lastSyncedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.username = username
        self.password = password
        self.kind = kind
        self.enabled = enabled
        self.lastSyncedAt = lastSyncedAt
    }
}
