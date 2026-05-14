import Testing
import Foundation
import GRDB
@testable import IPTVManager

@Suite("ChannelRepository")
struct ChannelRepositoryTests {
    @Test("round-trips insert, fetch, update, delete")
    func roundTrip() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let repo = ChannelRepository(dbQueue)

        let channel = Channel(
            displayName: "BBC One",
            customLogoUrl: "https://x/logo.png",
            sortOrder: 10,
            groupName: "UK Free-to-Air",
            notes: "Primary feed"
        )

        let inserted = try await repo.insert(channel)
        #expect(inserted.id == channel.id)

        let fetched = try await repo.find(id: channel.id)
        #expect(fetched?.displayName == "BBC One")
        #expect(fetched?.hidden == false)
        #expect(fetched?.sortOrder == 10)

        var updated = inserted
        updated.displayName = "BBC One HD"
        updated.hidden = true
        updated.sortOrder = 5
        try await repo.update(updated)

        let after = try await repo.find(id: channel.id)
        #expect(after?.displayName == "BBC One HD")
        #expect(after?.hidden == true)
        #expect(after?.sortOrder == 5)

        let deleted = try await repo.delete(id: channel.id)
        #expect(deleted)
        #expect(try await repo.find(id: channel.id) == nil)
    }

    @Test("all() sorts by sort_order then display_name")
    func allOrdering() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let repo = ChannelRepository(dbQueue)

        try await repo.insert(Channel(displayName: "Z", sortOrder: 0))
        try await repo.insert(Channel(displayName: "A", sortOrder: 5))
        try await repo.insert(Channel(displayName: "M", sortOrder: 0))

        let all = try await repo.all()
        #expect(all.map(\.displayName) == ["M", "Z", "A"])
    }

    @Test("mapping CRUD round-trips and respects priority ordering")
    func mappingRoundTrip() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providers = ProviderRepository(dbQueue)
        let streams = RawStreamRepository(dbQueue)
        let channels = ChannelRepository(dbQueue)

        let provider = try await providers.insert(TestSupport.makeProvider())
        let hd = try await streams.insert(RawStream(providerId: provider.id, upstreamId: "hd",
                                                    name: "HD", streamUrl: "x", streamType: .live))
        let sd = try await streams.insert(RawStream(providerId: provider.id, upstreamId: "sd",
                                                    name: "SD", streamUrl: "x", streamType: .live))

        let channel = try await channels.insert(Channel(displayName: "BBC One"))

        let m1 = try await channels.addMapping(ChannelMapping(
            channelId: channel.id, rawStreamId: hd.id!, priority: 0
        ))
        let m2 = try await channels.addMapping(ChannelMapping(
            channelId: channel.id, rawStreamId: sd.id!, priority: 1
        ))

        let listed = try await channels.mappings(forChannel: channel.id)
        #expect(listed.map(\.rawStreamId) == [hd.id!, sd.id!])
        #expect(listed.map(\.priority) == [0, 1])

        var bumped = m2
        bumped.priority = -1
        try await channels.updateMapping(bumped)

        let reordered = try await channels.mappings(forChannel: channel.id)
        #expect(reordered.first?.id == m2.id)

        let removed = try await channels.deleteMapping(id: m1.id!)
        #expect(removed)

        try await channels.deleteMappings(forChannel: channel.id)
        #expect(try await channels.mappings(forChannel: channel.id).isEmpty)
    }

    @Test("deleting a channel cascades to its mappings")
    func deleteCascadesMappings() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providers = ProviderRepository(dbQueue)
        let streams = RawStreamRepository(dbQueue)
        let channels = ChannelRepository(dbQueue)

        let provider = try await providers.insert(TestSupport.makeProvider())
        let stream = try await streams.insert(RawStream(providerId: provider.id, upstreamId: "u",
                                                        name: "S", streamUrl: "x", streamType: .live))
        let channel = try await channels.insert(Channel(displayName: "Ch"))
        _ = try await channels.addMapping(ChannelMapping(
            channelId: channel.id, rawStreamId: stream.id!
        ))

        _ = try await channels.delete(id: channel.id)

        #expect(try await channels.mappings(forChannel: channel.id).isEmpty)
    }
}
