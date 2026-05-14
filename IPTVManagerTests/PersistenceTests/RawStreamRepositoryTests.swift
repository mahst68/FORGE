import Testing
import Foundation
import GRDB
@testable import IPTVManager

@Suite("RawStreamRepository")
struct RawStreamRepositoryTests {
    @Test("round-trips insert, fetch, update, delete")
    func roundTrip() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providers = ProviderRepository(dbQueue)
        let streams = RawStreamRepository(dbQueue)

        let provider = try await providers.insert(TestSupport.makeProvider())

        let stream = RawStream(
            providerId: provider.id,
            upstreamId: "ch-100",
            name: "BBC One",
            groupTitle: "UK | Entertainment",
            logoUrl: "https://logos.example/bbc1.png",
            streamUrl: "http://acme.tv/live/u/p/100.ts",
            tvgId: "bbc1.uk",
            streamType: .live
        )

        let inserted = try await streams.insert(stream)
        #expect(inserted.id != nil)
        #expect(inserted.name == "BBC One")

        let fetched = try await streams.find(id: inserted.id!)
        #expect(fetched?.upstreamId == "ch-100")
        #expect(fetched?.streamType == .live)

        let lookup = try await streams.find(providerId: provider.id, upstreamId: "ch-100")
        #expect(lookup?.id == inserted.id)

        var updated = fetched!
        updated.name = "BBC One HD"
        updated.updatedAt = Date()
        try await streams.update(updated)

        let after = try await streams.find(id: inserted.id!)
        #expect(after?.name == "BBC One HD")

        let byProvider = try await streams.byProvider(provider.id)
        #expect(byProvider.count == 1)

        let deleted = try await streams.delete(id: inserted.id!)
        #expect(deleted)
        let gone = try await streams.find(id: inserted.id!)
        #expect(gone == nil)
    }

    @Test("unique index rejects duplicate (provider_id, upstream_id)")
    func uniqueIndex() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providers = ProviderRepository(dbQueue)
        let streams = RawStreamRepository(dbQueue)

        let provider = try await providers.insert(TestSupport.makeProvider())

        let s = RawStream(
            providerId: provider.id,
            upstreamId: "dup",
            name: "A",
            streamUrl: "http://x",
            streamType: .live
        )
        try await streams.insert(s)

        await #expect(throws: (any Error).self) {
            try await streams.insert(s)
        }
    }

    @Test("deleteAll(providerId:) clears that provider only")
    func deleteAllByProvider() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providers = ProviderRepository(dbQueue)
        let streams = RawStreamRepository(dbQueue)

        let p1 = try await providers.insert(TestSupport.makeProvider(name: "P1"))
        let p2 = try await providers.insert(TestSupport.makeProvider(name: "P2"))

        try await streams.insert(RawStream(providerId: p1.id, upstreamId: "1", name: "A",
                                           streamUrl: "x", streamType: .live))
        try await streams.insert(RawStream(providerId: p2.id, upstreamId: "1", name: "B",
                                           streamUrl: "x", streamType: .live))

        try await streams.deleteAll(providerId: p1.id)

        #expect(try await streams.byProvider(p1.id).isEmpty)
        #expect(try await streams.byProvider(p2.id).count == 1)
    }
}
