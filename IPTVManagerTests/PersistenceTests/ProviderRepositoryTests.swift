import Testing
import Foundation
import GRDB
@testable import IPTVManager

@Suite("ProviderRepository")
struct ProviderRepositoryTests {
    @Test("round-trips insert, fetch, update, delete")
    func roundTrip() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let repo = ProviderRepository(dbQueue)

        let provider = TestSupport.makeProvider(name: "Acme IPTV", host: "acme.tv", port: 8080)

        let inserted = try await repo.insert(provider)
        #expect(inserted.id == provider.id)
        #expect(inserted.name == "Acme IPTV")

        let fetched = try await repo.find(id: provider.id)
        #expect(fetched?.id == provider.id)
        #expect(fetched?.host == "acme.tv")
        #expect(fetched?.port == 8080)
        #expect(fetched?.kind == .xtream)
        #expect(fetched?.enabled == true)

        var updated = inserted
        updated.name = "Acme Renamed"
        updated.enabled = false
        updated.lastSyncedAt = Date(timeIntervalSince1970: 1_700_000_000)
        try await repo.update(updated)

        let after = try await repo.find(id: provider.id)
        #expect(after?.name == "Acme Renamed")
        #expect(after?.enabled == false)
        #expect(after?.lastSyncedAt != nil)

        let deleted = try await repo.delete(id: provider.id)
        #expect(deleted)

        let gone = try await repo.find(id: provider.id)
        #expect(gone == nil)
    }

    @Test("all() sorts by name")
    func allSortsByName() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let repo = ProviderRepository(dbQueue)

        try await repo.insert(TestSupport.makeProvider(name: "Charlie"))
        try await repo.insert(TestSupport.makeProvider(name: "Alpha"))
        try await repo.insert(TestSupport.makeProvider(name: "Bravo"))

        let all = try await repo.all()
        #expect(all.map(\.name) == ["Alpha", "Bravo", "Charlie"])
    }
}
