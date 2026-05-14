import Testing
import Foundation
import GRDB
@testable import IPTVManager

@Suite("ProviderSync")
struct ProviderSyncTests {

    @Test("full sync from empty DB creates raw_streams, channels, and mappings")
    func fullInitialSync() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providerRepo = ProviderRepository(dbQueue)
        let rawRepo = RawStreamRepository(dbQueue)
        let channelRepo = ChannelRepository(dbQueue)

        let provider = try await providerRepo.insert(TestSupport.makeProvider(
            name: "Acme",
            host: "acme.tv",
            port: 8080
        ))

        let stub = StubXtreamClient(
            liveCategories: [
                XtreamCategory(categoryId: "1", categoryName: "UK"),
                XtreamCategory(categoryId: "2", categoryName: "US"),
            ],
            liveStreams: [
                XtreamLiveStream(streamId: "100", name: "BBC One",
                                 streamIcon: "https://logos/bbc1.png",
                                 epgChannelId: "bbc1.uk",
                                 categoryId: "1"),
                XtreamLiveStream(streamId: "101", name: "BBC Two", categoryId: "1"),
                XtreamLiveStream(streamId: "200", name: "ESPN", categoryId: "2"),
            ]
        )

        let sync = ProviderSync(
            dbWriter: dbQueue,
            clientFactory: { _ in stub },
            providers: providerRepo,
            rawStreams: rawRepo,
            channels: channelRepo
        )

        let report = try await sync.sync(provider: provider)

        #expect(report.rawStreamsAdded == 3)
        #expect(report.rawStreamsUpdated == 0)
        #expect(report.rawStreamsSoftDeleted == 0)
        #expect(report.channelsCreated == 3)

        let rawStreams = try await rawRepo.byProvider(provider.id)
        #expect(rawStreams.count == 3)
        #expect(rawStreams.allSatisfy { $0.deletedAt == nil })

        let bbcOne = try await rawRepo.find(providerId: provider.id, upstreamId: "live:100")
        #expect(bbcOne?.name == "BBC One")
        #expect(bbcOne?.groupTitle == "UK")
        #expect(bbcOne?.tvgId == "bbc1.uk")
        #expect(bbcOne?.logoUrl == "https://logos/bbc1.png")
        #expect(bbcOne?.streamUrl == "http://acme.tv:8080/live/user/pass/100.ts")
        #expect(bbcOne?.streamType == .live)

        let channels = try await channelRepo.all()
        #expect(channels.count == 3)
        #expect(channels.contains(where: { $0.displayName == "BBC One" && $0.groupName == "UK" }))
        #expect(channels.contains(where: { $0.displayName == "BBC Two" }))
        #expect(channels.contains(where: { $0.displayName == "ESPN" && $0.groupName == "US" }))

        // Each channel should have exactly one mapping
        for channel in channels {
            let mappings = try await channelRepo.mappings(forChannel: channel.id)
            #expect(mappings.count == 1)
            #expect(mappings.first?.priority == 0)
        }

        let updated = try await providerRepo.find(id: provider.id)
        #expect(updated?.lastSyncedAt != nil)
    }

    @Test("re-sync with renamed upstream updates raw_stream but preserves user's channel name")
    func resyncPreservesUserOverrides() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providerRepo = ProviderRepository(dbQueue)
        let rawRepo = RawStreamRepository(dbQueue)
        let channelRepo = ChannelRepository(dbQueue)

        let provider = try await providerRepo.insert(TestSupport.makeProvider())

        let firstStub = StubXtreamClient(
            liveCategories: [XtreamCategory(categoryId: "1", categoryName: "UK")],
            liveStreams: [
                XtreamLiveStream(streamId: "100", name: "BBC One", categoryId: "1"),
            ]
        )
        let firstSync = ProviderSync(
            dbWriter: dbQueue,
            clientFactory: { _ in firstStub },
            providers: providerRepo,
            rawStreams: rawRepo,
            channels: channelRepo
        )
        _ = try await firstSync.sync(provider: provider)

        // User curates the channel locally.
        var userChannel = try await channelRepo.all().first!
        userChannel.displayName = "British Broadcasting"
        userChannel.groupName = "Favourites"
        userChannel.notes = "Primary feed"
        try await channelRepo.update(userChannel)

        // Upstream renames the stream and moves it to a different category.
        let secondStub = StubXtreamClient(
            liveCategories: [XtreamCategory(categoryId: "5", categoryName: "Premium UK")],
            liveStreams: [
                XtreamLiveStream(streamId: "100", name: "BBC One HD", categoryId: "5"),
            ]
        )
        let secondSync = ProviderSync(
            dbWriter: dbQueue,
            clientFactory: { _ in secondStub },
            providers: providerRepo,
            rawStreams: rawRepo,
            channels: channelRepo
        )
        let report = try await secondSync.sync(provider: provider)

        #expect(report.rawStreamsAdded == 0)
        #expect(report.rawStreamsUpdated == 1)
        #expect(report.rawStreamsSoftDeleted == 0)
        #expect(report.channelsCreated == 0)

        let raw = try await rawRepo.find(providerId: provider.id, upstreamId: "live:100")
        #expect(raw?.name == "BBC One HD")
        #expect(raw?.groupTitle == "Premium UK")

        let channelAfter = try await channelRepo.find(id: userChannel.id)
        #expect(channelAfter?.displayName == "British Broadcasting")
        #expect(channelAfter?.groupName == "Favourites")
        #expect(channelAfter?.notes == "Primary feed")

        // Total channel count is unchanged.
        #expect(try await channelRepo.all().count == 1)
    }

    @Test("upstream removal soft-deletes raw_stream and leaves the channel intact")
    func resyncSoftDeletesMissingStreams() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providerRepo = ProviderRepository(dbQueue)
        let rawRepo = RawStreamRepository(dbQueue)
        let channelRepo = ChannelRepository(dbQueue)

        let provider = try await providerRepo.insert(TestSupport.makeProvider())

        let firstStub = StubXtreamClient(
            liveStreams: [
                XtreamLiveStream(streamId: "100", name: "BBC One"),
                XtreamLiveStream(streamId: "101", name: "BBC Two"),
            ]
        )
        let firstSync = ProviderSync(
            dbWriter: dbQueue,
            clientFactory: { _ in firstStub },
            providers: providerRepo,
            rawStreams: rawRepo,
            channels: channelRepo
        )
        _ = try await firstSync.sync(provider: provider)

        let bbcTwoChannel = try await channelRepo.all().first(where: { $0.displayName == "BBC Two" })
        #expect(bbcTwoChannel != nil)

        // Second sync: BBC Two disappears upstream.
        let secondStub = StubXtreamClient(
            liveStreams: [
                XtreamLiveStream(streamId: "100", name: "BBC One"),
            ]
        )
        let secondSync = ProviderSync(
            dbWriter: dbQueue,
            clientFactory: { _ in secondStub },
            providers: providerRepo,
            rawStreams: rawRepo,
            channels: channelRepo
        )
        let report = try await secondSync.sync(provider: provider)

        #expect(report.rawStreamsAdded == 0)
        #expect(report.rawStreamsUpdated == 1)
        #expect(report.rawStreamsSoftDeleted == 1)
        #expect(report.channelsCreated == 0)

        let bbcOneRaw = try await rawRepo.find(providerId: provider.id, upstreamId: "live:100")
        #expect(bbcOneRaw?.deletedAt == nil)

        let bbcTwoRaw = try await rawRepo.find(providerId: provider.id, upstreamId: "live:101")
        #expect(bbcTwoRaw != nil)
        #expect(bbcTwoRaw?.deletedAt != nil)

        // Channel for BBC Two is untouched.
        let bbcTwoAfter = try await channelRepo.find(id: bbcTwoChannel!.id)
        #expect(bbcTwoAfter?.displayName == "BBC Two")
        #expect(try await channelRepo.all().count == 2)
    }

    @Test("authentication failure surfaces as ProviderSyncError.authenticationFailed")
    func authenticationFailure() async throws {
        let dbQueue = try TestSupport.makeMigratedDatabase()
        let providerRepo = ProviderRepository(dbQueue)
        let rawRepo = RawStreamRepository(dbQueue)
        let channelRepo = ChannelRepository(dbQueue)

        let provider = try await providerRepo.insert(TestSupport.makeProvider())

        let stub = StubXtreamClient(
            userInfo: XtreamUserInfo(message: "Invalid credentials", auth: 0)
        )
        let sync = ProviderSync(
            dbWriter: dbQueue,
            clientFactory: { _ in stub },
            providers: providerRepo,
            rawStreams: rawRepo,
            channels: channelRepo
        )

        await #expect(throws: ProviderSyncError.self) {
            _ = try await sync.sync(provider: provider)
        }
    }
}
