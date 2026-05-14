import Foundation
import GRDB

enum Migrations {
    static func makeMigrator() -> DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1.createBaseSchema") { db in
            try db.create(table: "providers") { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("host", .text).notNull()
                t.column("port", .integer).notNull()
                t.column("username", .text).notNull().defaults(to: "")
                t.column("password", .text).notNull().defaults(to: "")
                t.column("kind", .text).notNull()
                t.column("enabled", .boolean).notNull().defaults(to: true)
                t.column("last_synced_at", .datetime)
            }

            try db.create(table: "raw_streams") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("provider_id", .text)
                    .notNull()
                    .references("providers", onDelete: .cascade)
                t.column("upstream_id", .text).notNull()
                t.column("name", .text).notNull()
                t.column("group_title", .text)
                t.column("logo_url", .text)
                t.column("stream_url", .text).notNull()
                t.column("tvg_id", .text)
                t.column("stream_type", .text).notNull()
                t.column("created_at", .datetime).notNull()
                t.column("updated_at", .datetime).notNull()
            }
            try db.create(
                index: "idx_raw_streams_provider_upstream",
                on: "raw_streams",
                columns: ["provider_id", "upstream_id"],
                options: .unique
            )

            try db.create(table: "channels") { t in
                t.primaryKey("id", .text)
                t.column("display_name", .text).notNull()
                t.column("custom_logo_url", .text)
                t.column("hidden", .boolean).notNull().defaults(to: false)
                t.column("sort_order", .integer).notNull().defaults(to: 0)
                t.column("group_name", .text)
                t.column("notes", .text)
            }

            try db.create(table: "channel_mappings") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("channel_id", .text)
                    .notNull()
                    .references("channels", onDelete: .cascade)
                t.column("raw_stream_id", .integer)
                    .notNull()
                    .references("raw_streams", onDelete: .cascade)
                t.column("priority", .integer).notNull().defaults(to: 0)
            }
            try db.create(
                index: "idx_channel_mappings_channel_raw",
                on: "channel_mappings",
                columns: ["channel_id", "raw_stream_id"],
                options: .unique
            )

            try db.create(table: "epg_programs") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("channel_tvg_id", .text).notNull()
                t.column("title", .text).notNull()
                t.column("description", .text)
                t.column("start", .datetime).notNull()
                t.column("stop", .datetime).notNull()
                t.column("category", .text)
            }
            try db.create(
                index: "idx_epg_programs_channel_start",
                on: "epg_programs",
                columns: ["channel_tvg_id", "start"]
            )
        }

        migrator.registerMigration("v2.addRawStreamsDeletedAt") { db in
            try db.alter(table: "raw_streams") { t in
                t.add(column: "deleted_at", .datetime)
            }
            try db.create(
                index: "idx_raw_streams_provider_deleted_at",
                on: "raw_streams",
                columns: ["provider_id", "deleted_at"]
            )
        }

        return migrator
    }
}
