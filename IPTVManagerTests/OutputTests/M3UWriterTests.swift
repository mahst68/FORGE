import Testing
import Foundation
@testable import IPTVManager

@Suite("M3UWriter")
struct M3UWriterTests {

    @Test("emits #EXTM3U header followed by EXTINF + URL per visible channel")
    func basicFormat() {
        let channel = Channel(id: "c1", displayName: "BBC One", groupName: "UK | FTA")
        let raw = RawStream(
            id: 100, providerId: "p", upstreamId: "live:1",
            name: "BBC One HD", logoUrl: "https://logo/bbc1.png",
            streamUrl: "http://x.tv:80/live/u/p/1.ts",
            tvgId: "bbc1.uk", streamType: .live
        )
        let mapping = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)

        let out = M3UWriter.generate(channels: [channel], mappings: [mapping], rawStreams: [raw])

        let lines = out.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        #expect(lines[0] == "#EXTM3U")
        #expect(lines[1] == #"#EXTINF:-1 tvg-id="bbc1.uk" tvg-logo="https://logo/bbc1.png" group-title="UK | FTA",BBC One"#)
        #expect(lines[2] == "http://x.tv:80/live/u/p/1.ts")
    }

    @Test("hidden channels are omitted")
    func skipsHidden() {
        let visible = Channel(id: "c1", displayName: "Visible")
        let hidden = Channel(id: "c2", displayName: "Hidden", hidden: true)
        let raw1 = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                             name: "V", streamUrl: "http://v", streamType: .live)
        let raw2 = RawStream(id: 101, providerId: "p", upstreamId: "live:2",
                             name: "H", streamUrl: "http://h", streamType: .live)
        let m1 = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)
        let m2 = ChannelMapping(id: 2, channelId: "c2", rawStreamId: 101, priority: 0)

        let out = M3UWriter.generate(channels: [visible, hidden], mappings: [m1, m2], rawStreams: [raw1, raw2])

        #expect(out.contains("http://v"))
        #expect(!out.contains("http://h"))
        #expect(!out.contains("Hidden"))
    }

    @Test("highest-priority mapping (lowest priority value) wins")
    func picksHighestPriority() {
        let channel = Channel(id: "c1", displayName: "Channel")
        let sd = RawStream(id: 100, providerId: "p", upstreamId: "live:sd",
                           name: "SD", streamUrl: "http://sd", tvgId: "ch.sd", streamType: .live)
        let hd = RawStream(id: 101, providerId: "p", upstreamId: "live:hd",
                           name: "HD", streamUrl: "http://hd", tvgId: "ch.hd", streamType: .live)
        let mSD = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 5)
        let mHD = ChannelMapping(id: 2, channelId: "c1", rawStreamId: 101, priority: 0)

        let out = M3UWriter.generate(channels: [channel], mappings: [mSD, mHD], rawStreams: [sd, hd])

        #expect(out.contains("http://hd"))
        #expect(!out.contains("http://sd"))
        #expect(out.contains(#"tvg-id="ch.hd""#))
    }

    @Test("custom logo URL overrides the raw stream's logo")
    func customLogoWins() {
        let channel = Channel(
            id: "c1", displayName: "X",
            customLogoUrl: "https://user/custom.png"
        )
        let raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "X", logoUrl: "https://upstream/raw.png",
                            streamUrl: "http://x", streamType: .live)
        let mapping = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)

        let out = M3UWriter.generate(channels: [channel], mappings: [mapping], rawStreams: [raw])
        #expect(out.contains("https://user/custom.png"))
        #expect(!out.contains("https://upstream/raw.png"))
    }

    @Test("soft-deleted raw streams are skipped")
    func softDeletedSkipped() {
        let channel = Channel(id: "c1", displayName: "X")
        var raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "X", streamUrl: "http://x", streamType: .live)
        raw.deletedAt = Date()
        let mapping = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)

        let out = M3UWriter.generate(channels: [channel], mappings: [mapping], rawStreams: [raw])
        // Only the EXTM3U header line remains; channel got skipped because its
        // only mapping pointed at a soft-deleted raw stream.
        #expect(out == "#EXTM3U\n")
    }

    @Test("channels with no mapping at all are skipped")
    func unmappedSkipped() {
        let channel = Channel(id: "c1", displayName: "Orphan")
        let out = M3UWriter.generate(channels: [channel], mappings: [], rawStreams: [])
        #expect(out == "#EXTM3U\n")
    }

    @Test("attribute values are sanitised to keep EXTINF parseable")
    func sanitisesAttributes() {
        let channel = Channel(id: "c1", displayName: "Some, Channel\nName", groupName: #"Quoted "Bad" Group"#)
        let raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "X", streamUrl: "http://x",
                            tvgId: #"weird"id"#, streamType: .live)
        let mapping = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)

        let out = M3UWriter.generate(channels: [channel], mappings: [mapping], rawStreams: [raw])
        // No raw double-quotes in attribute slots, no newlines in display name.
        #expect(!out.contains(#"weird"id"#))
        #expect(out.contains(#"tvg-id="weirdid""#))
        #expect(out.contains(#"group-title="Quoted Bad Group""#))
        #expect(out.contains("Some  Channel Name"))
    }
}
