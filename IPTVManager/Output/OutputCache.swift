import Foundation
import GRDB

/// On-disk cache for the generated playlist + EPG files.
///
/// The mtime of each file on disk is the cache-freshness signal — no in-memory
/// state, which means staleness survives process restarts and the same logic
/// works whether the file was written by this process or a previous launch.
actor OutputCache {
    let directory: URL
    let staleAfter: TimeInterval

    @ObservationIgnored private let dbWriter: any DatabaseWriter

    init(
        dbWriter: any DatabaseWriter,
        directory: URL,
        staleAfter: TimeInterval = 5 * 60
    ) throws {
        self.dbWriter = dbWriter
        self.directory = directory
        self.staleAfter = staleAfter
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    static func defaultDirectory() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return appSupport
            .appendingPathComponent("IPTVManager", isDirectory: true)
            .appendingPathComponent("output", isDirectory: true)
    }

    var playlistURL: URL { directory.appendingPathComponent("playlist.m3u") }
    var epgURL: URL { directory.appendingPathComponent("epg.xml") }

    func playlistFile() async throws -> URL {
        if !isFresh(playlistURL) { try await regeneratePlaylist() }
        return playlistURL
    }

    func epgFile() async throws -> URL {
        if !isFresh(epgURL) { try await regenerateEPG() }
        return epgURL
    }

    func regenerateAll() async throws {
        try await regeneratePlaylist()
        try await regenerateEPG()
    }

    func regeneratePlaylist() async throws {
        let snapshot = try await dbWriter.read { db -> PlaylistSnapshot in
            let channels = try Channel
                .order(Column("sort_order"), Column("display_name"))
                .fetchAll(db)
            let mappings = try ChannelMapping.fetchAll(db)
            let rawStreams = try RawStream.fetchAll(db)
            return PlaylistSnapshot(channels: channels, mappings: mappings, rawStreams: rawStreams)
        }
        try M3UWriter.writeM3U(
            channels: snapshot.channels,
            mappings: snapshot.mappings,
            rawStreams: snapshot.rawStreams,
            to: playlistURL
        )
    }

    func regenerateEPG() async throws {
        let now = Date()
        let horizon = now.addingTimeInterval(7 * 24 * 3600)
        let snapshot = try await dbWriter.read { db -> EPGSnapshot in
            let channels = try Channel
                .order(Column("sort_order"), Column("display_name"))
                .fetchAll(db)
            let mappings = try ChannelMapping.fetchAll(db)
            let rawStreams = try RawStream.fetchAll(db)
            let programs = try EPGProgram
                .filter(Column("stop") > now && Column("start") < horizon)
                .order(Column("channel_tvg_id"), Column("start"))
                .fetchAll(db)
            return EPGSnapshot(
                channels: channels,
                mappings: mappings,
                rawStreams: rawStreams,
                programs: programs
            )
        }
        try XMLTVWriter.writeXMLTV(
            channels: snapshot.channels,
            mappings: snapshot.mappings,
            rawStreams: snapshot.rawStreams,
            programs: snapshot.programs,
            to: epgURL
        )
    }

    private func isFresh(_ url: URL) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let mtime = attrs[.modificationDate] as? Date
        else { return false }
        return Date().timeIntervalSince(mtime) < staleAfter
    }
}

private struct PlaylistSnapshot: Sendable {
    let channels: [Channel]
    let mappings: [ChannelMapping]
    let rawStreams: [RawStream]
}

private struct EPGSnapshot: Sendable {
    let channels: [Channel]
    let mappings: [ChannelMapping]
    let rawStreams: [RawStream]
    let programs: [EPGProgram]
}
