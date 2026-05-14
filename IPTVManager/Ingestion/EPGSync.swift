import Foundation
import GRDB

struct EPGSyncReport: Hashable, Sendable {
    var channelsSeen: Int = 0
    var programsInserted: Int = 0
    var tvgIdsRefreshed: Int = 0
}

enum EPGSyncError: Error, Sendable {
    case downloadFailed(statusCode: Int)
    case underlying(any Error)
}

actor EPGSync {
    private let dbWriter: any DatabaseWriter
    private let epg: EPGRepository
    private let session: URLSession
    private let batchSize: Int

    init(
        dbWriter: any DatabaseWriter,
        epg: EPGRepository,
        session: URLSession = .xtreamDefault,
        batchSize: Int = 500
    ) {
        self.dbWriter = dbWriter
        self.epg = epg
        self.session = session
        self.batchSize = batchSize
    }

    /// Downloads `url` to a temp file (so parse retries don't refetch), then streams
    /// XMLTV through `XMLTVParser` and batches inserts. For each tvg-id encountered
    /// during this sync the *first* batch containing it deletes any existing rows
    /// for that tvg-id, so re-syncs don't accumulate stale programs forever.
    @discardableResult
    func sync(from url: URL) async throws -> EPGSyncReport {
        let localFile: URL
        let weOwnTheFile: Bool
        if url.isFileURL {
            localFile = url
            weOwnTheFile = false
        } else {
            localFile = try await downloadToTempFile(url)
            weOwnTheFile = true
        }
        defer {
            if weOwnTheFile {
                try? FileManager.default.removeItem(at: localFile)
            }
        }

        return try await parseAndStore(localFile: localFile)
    }

    private func parseAndStore(localFile: URL) async throws -> EPGSyncReport {
        var report = EPGSyncReport()
        var tvgIdsCleared: Set<String> = []
        var batch: [EPGProgram] = []
        batch.reserveCapacity(batchSize)

        for try await event in XMLTVParser.parse(contentsOf: localFile) {
            switch event {
            case .channel:
                report.channelsSeen += 1
            case .program(let p):
                batch.append(EPGProgram(
                    channelTvgId: p.channelId,
                    title: p.title,
                    description: p.description,
                    start: p.start,
                    stop: p.stop,
                    category: p.category
                ))
                if batch.count >= batchSize {
                    let newlyCleared = try await flush(batch, alreadyCleared: tvgIdsCleared)
                    tvgIdsCleared.formUnion(newlyCleared)
                    report.programsInserted += batch.count
                    batch.removeAll(keepingCapacity: true)
                }
            }
        }

        if !batch.isEmpty {
            let newlyCleared = try await flush(batch, alreadyCleared: tvgIdsCleared)
            tvgIdsCleared.formUnion(newlyCleared)
            report.programsInserted += batch.count
            batch.removeAll(keepingCapacity: true)
        }

        report.tvgIdsRefreshed = tvgIdsCleared.count
        return report
    }

    private func flush(_ batch: [EPGProgram], alreadyCleared: Set<String>) async throws -> Set<String> {
        try await dbWriter.write { db in
            var newlyCleared: Set<String> = []
            for program in batch {
                let tvgId = program.channelTvgId
                if !alreadyCleared.contains(tvgId) && !newlyCleared.contains(tvgId) {
                    try EPGProgram
                        .filter(Column("channel_tvg_id") == tvgId)
                        .deleteAll(db)
                    newlyCleared.insert(tvgId)
                }
                var local = program
                try local.insert(db)
            }
            return newlyCleared
        }
    }

    private func downloadToTempFile(_ url: URL) async throws -> URL {
        let (tempURL, response) = try await session.download(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            try? FileManager.default.removeItem(at: tempURL)
            throw EPGSyncError.downloadFailed(statusCode: http.statusCode)
        }
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("epg-\(UUID().uuidString).xml")
        try FileManager.default.moveItem(at: tempURL, to: dest)
        return dest
    }
}
