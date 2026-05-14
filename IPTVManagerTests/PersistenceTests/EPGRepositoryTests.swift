import Testing
import Foundation
import GRDB
@testable import IPTVManager

@Suite("EPGRepository")
struct EPGRepositoryTests {
    @Test("round-trips insert, fetch, update, delete")
    func roundTrip() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let repo = EPGRepository(dbQueue)

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let stop = start.addingTimeInterval(1800)

        let program = EPGProgram(
            channelTvgId: "bbc1.uk",
            title: "News at Ten",
            description: "Headlines",
            start: start,
            stop: stop,
            category: "News"
        )

        let inserted = try await repo.insert(program)
        #expect(inserted.id != nil)

        let fetched = try await repo.find(id: inserted.id!)
        #expect(fetched?.title == "News at Ten")
        #expect(fetched?.channelTvgId == "bbc1.uk")

        var updated = fetched!
        updated.title = "News at Ten (Late)"
        try await repo.update(updated)

        let after = try await repo.find(id: inserted.id!)
        #expect(after?.title == "News at Ten (Late)")

        let deleted = try await repo.delete(id: inserted.id!)
        #expect(deleted)
        #expect(try await repo.find(id: inserted.id!) == nil)
    }

    @Test("programs(forTvgId:from:to:) filters by overlap and orders by start")
    func filteringAndOrdering() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let repo = EPGRepository(dbQueue)

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        let programs = [
            EPGProgram(channelTvgId: "x", title: "A",
                       start: t0, stop: t0.addingTimeInterval(3600)),
            EPGProgram(channelTvgId: "x", title: "B",
                       start: t0.addingTimeInterval(3600), stop: t0.addingTimeInterval(7200)),
            EPGProgram(channelTvgId: "x", title: "C",
                       start: t0.addingTimeInterval(7200), stop: t0.addingTimeInterval(10800)),
            EPGProgram(channelTvgId: "y", title: "Y1",
                       start: t0, stop: t0.addingTimeInterval(3600)),
        ]
        try await repo.insertMany(programs)

        let windowed = try await repo.programs(
            forTvgId: "x",
            from: t0.addingTimeInterval(1800),
            to: t0.addingTimeInterval(5400)
        )
        #expect(windowed.map(\.title) == ["A", "B"])

        let onlyY = try await repo.programs(forTvgId: "y")
        #expect(onlyY.count == 1)
    }

    @Test("deleteAll(forTvgId:) clears only that channel")
    func deleteAllForTvgId() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let repo = EPGRepository(dbQueue)

        let t = Date()
        try await repo.insert(EPGProgram(channelTvgId: "a", title: "X", start: t, stop: t))
        try await repo.insert(EPGProgram(channelTvgId: "b", title: "Y", start: t, stop: t))

        try await repo.deleteAll(forTvgId: "a")
        #expect(try await repo.programs(forTvgId: "a").isEmpty)
        #expect(try await repo.programs(forTvgId: "b").count == 1)
    }
}
