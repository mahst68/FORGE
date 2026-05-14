import Testing
import Foundation
@testable import IPTVManager

@Suite("EPGMatcher")
struct EPGMatcherTests {

    @Test("exact tvg_id on primary raw_stream wins")
    func exactMatchByPrimaryRawStream() {
        let channel = Channel(id: "ch-1", displayName: "BBC One")
        let raw = RawStream(
            id: 100, providerId: "p", upstreamId: "live:1",
            name: "BBC One HD", streamUrl: "x",
            tvgId: "bbc1.uk", streamType: .live
        )
        let mapping = ChannelMapping(id: 1, channelId: "ch-1", rawStreamId: 100, priority: 0)

        let result = EPGMatcher.match(
            channels: [channel],
            rawStreams: [raw],
            mappings: [mapping],
            epgChannelIds: ["bbc1.uk", "itv.uk"]
        )
        #expect(result["ch-1"] == "bbc1.uk")
    }

    @Test("lowest-priority mapping is chosen as primary when multiple exist")
    func primaryIsLowestPriorityMapping() {
        let channel = Channel(id: "ch-1", displayName: "BBC One")
        let hd = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                           name: "BBC One HD", streamUrl: "x",
                           tvgId: "bbc1.uk.hd", streamType: .live)
        let sd = RawStream(id: 101, providerId: "p", upstreamId: "live:2",
                           name: "BBC One SD", streamUrl: "x",
                           tvgId: "bbc1.uk", streamType: .live)
        let mappingHD = ChannelMapping(id: 1, channelId: "ch-1", rawStreamId: 100, priority: 1)
        let mappingSD = ChannelMapping(id: 2, channelId: "ch-1", rawStreamId: 101, priority: 0)

        let result = EPGMatcher.match(
            channels: [channel],
            rawStreams: [hd, sd],
            mappings: [mappingHD, mappingSD],
            epgChannelIds: ["bbc1.uk", "bbc1.uk.hd"]
        )
        #expect(result["ch-1"] == "bbc1.uk")
    }

    @Test("fuzzy match falls back when no exact tvg_id is available")
    func fuzzyMatch() {
        let channel = Channel(id: "ch-1", displayName: "BBC One HD")
        let raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "BBC One HD", streamUrl: "x",
                            tvgId: nil, streamType: .live)
        let mapping = ChannelMapping(id: 1, channelId: "ch-1", rawStreamId: 100, priority: 0)

        let result = EPGMatcher.match(
            channels: [channel],
            rawStreams: [raw],
            mappings: [mapping],
            epgChannelIds: ["BBC.One.uk", "ITV.uk", "Channel.4.uk"]
        )
        #expect(result["ch-1"] == "BBC.One.uk")
    }

    @Test("no match leaves the channel absent from the result")
    func noMatch() {
        let channel = Channel(id: "ch-1", displayName: "Local Public Access Channel 13")
        let raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "Local 13", streamUrl: "x",
                            tvgId: nil, streamType: .live)
        let mapping = ChannelMapping(id: 1, channelId: "ch-1", rawStreamId: 100, priority: 0)

        let result = EPGMatcher.match(
            channels: [channel],
            rawStreams: [raw],
            mappings: [mapping],
            epgChannelIds: ["bbc1.uk", "cnn.us", "espn.us"]
        )
        #expect(result["ch-1"] == nil)
    }

    @Test("fuzzy match is skipped when primary already matched")
    func primaryShadowsFuzzy() {
        let channel = Channel(id: "ch-1", displayName: "BBC One HD")
        let raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "BBC One HD", streamUrl: "x",
                            tvgId: "alt.bbc1", streamType: .live)
        let mapping = ChannelMapping(id: 1, channelId: "ch-1", rawStreamId: 100, priority: 0)

        let result = EPGMatcher.match(
            channels: [channel],
            rawStreams: [raw],
            mappings: [mapping],
            epgChannelIds: ["alt.bbc1", "BBC.One.uk"]
        )
        #expect(result["ch-1"] == "alt.bbc1")
    }

    @Test("identical strings yield JW similarity of 1.0")
    func jaroWinklerIdentical() {
        #expect(JaroWinkler.similarity("foo", "foo") == 1.0)
        #expect(JaroWinkler.similarity("", "") == 1.0)
    }

    @Test("disjoint strings yield JW similarity of 0")
    func jaroWinklerDisjoint() {
        #expect(JaroWinkler.similarity("abc", "xyz") == 0.0)
        #expect(JaroWinkler.similarity("", "anything") == 0.0)
    }

    @Test("BBC One HD vs BBC.One.uk crosses the 0.92 threshold")
    func jaroWinklerBBC() {
        let a = "bbc one hd"
        let b = "bbc one uk"
        let score = JaroWinkler.similarity(a, b)
        #expect(score >= 0.92)
    }
}
