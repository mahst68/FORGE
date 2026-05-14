import Foundation
import GRDB

struct Channel: Identifiable, Codable, Hashable, Sendable, FetchableRecord, PersistableRecord {
    var id: String
    var displayName: String
    var customLogoUrl: String?
    var hidden: Bool
    var sortOrder: Int
    var groupName: String?
    var notes: String?

    static let databaseTableName = "channels"
    static let databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy = .convertToSnakeCase
    static let databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy = .convertFromSnakeCase

    init(
        id: String = UUID().uuidString,
        displayName: String,
        customLogoUrl: String? = nil,
        hidden: Bool = false,
        sortOrder: Int = 0,
        groupName: String? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.customLogoUrl = customLogoUrl
        self.hidden = hidden
        self.sortOrder = sortOrder
        self.groupName = groupName
        self.notes = notes
    }
}
