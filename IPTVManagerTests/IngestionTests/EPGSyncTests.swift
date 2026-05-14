import Testing
import Foundation
import GRDB
@testable import IPTVManager

@Suite("EPGSync")
struct EPGSyncTests {

    @Test("ingests programmes from a local XMLTV file")
    func ingestsLocalFile() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let epgRepo = EPGRepository(dbQueue)
        let sync = EPGSync(dbWriter: dbQueue, epg: epgRepo, batchSize: 16)

        let fixtureURL = try Fixtures.url("sample_epg", ext: "xml")
        let report = try await sync.sync(from: fixtureURL)

        #expect(report.channelsSeen == 3)
        #expect(report.programsInserted == 6)
        #expect(report.tvgIdsRefreshed == 3) // bbc1.uk, bbc2.uk, news24.tv

        let bbc1Programs = try await epgRepo.programs(forTvgId: "bbc1.uk")
        #expect(bbc1Programs.count == 2)
        #expect(bbc1Programs.contains(where: { $0.title == "News at Six" }))

        let bbc2Programs = try await epgRepo.programs(forTvgId: "bbc2.uk")
        #expect(bbc2Programs.count == 3)
    }

    @Test("re-syncing replaces previous programmes for the same tvg-ids")
    func resyncReplacesProgramsPerTvgId() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let epgRepo = EPGRepository(dbQueue)

        // Seed with stale programmes for bbc1.uk and an unrelated channel.
        let stale = Date(timeIntervalSince1970: 1_500_000_000)
        try await epgRepo.insertMany([
            EPGProgram(channelTvgId: "bbc1.uk", title: "Stale 1", start: stale, stop: stale.addingTimeInterval(1800)),
            EPGProgram(channelTvgId: "bbc1.uk", title: "Stale 2", start: stale, stop: stale.addingTimeInterval(1800)),
            EPGProgram(channelTvgId: "unrelated.tv", title: "Untouched", start: stale, stop: stale.addingTimeInterval(1800)),
        ])

        let sync = EPGSync(dbWriter: dbQueue, epg: epgRepo, batchSize: 4)
        let fixtureURL = try Fixtures.url("sample_epg", ext: "xml")
        _ = try await sync.sync(from: fixtureURL)

        let bbc1 = try await epgRepo.programs(forTvgId: "bbc1.uk")
        #expect(bbc1.count == 2)
        #expect(!bbc1.contains(where: { $0.title.starts(with: "Stale") }))

        // Programs for tvg-ids not appearing in the new feed are left alone.
        let untouched = try await epgRepo.programs(forTvgId: "unrelated.tv")
        #expect(untouched.count == 1)
        #expect(untouched.first?.title == "Untouched")
    }

    @Test("batches inserts across many programmes for one tvg-id without clearing twice")
    func batchingDoesNotDeleteAlreadyClearedTvgIds() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let epgRepo = EPGRepository(dbQueue)

        // Build a synthetic XMLTV with 25 programmes for a single tvg-id and
        // a tiny batch size so the same tvg-id spans multiple flushes.
        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <tv><channel id="ch.tv"><display-name>Channel</display-name></channel>
        """
        for i in 0..<25 {
            let h = String(format: "%02d", i % 24)
            xml += "<programme start=\"20260101\(h)0000 +0000\" stop=\"20260101\(h)3000 +0000\" channel=\"ch.tv\"><title>P\(i)</title></programme>"
        }
        xml += "</tv>"

        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).xml")
        try Data(xml.utf8).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let sync = EPGSync(dbWriter: dbQueue, epg: epgRepo, batchSize: 5)
        let report = try await sync.sync(from: tmp)

        #expect(report.programsInserted == 25)
        #expect(report.tvgIdsRefreshed == 1)

        let stored = try await epgRepo.programs(forTvgId: "ch.tv")
        #expect(stored.count == 25)
    }
}
