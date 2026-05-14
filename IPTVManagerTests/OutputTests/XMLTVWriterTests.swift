import Testing
import Foundation
@testable import IPTVManager

@Suite("XMLTVWriter")
struct XMLTVWriterTests {

    private func utc(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        var c = DateComponents()
        c.year = y; c.month = mo; c.day = d; c.hour = h; c.minute = mi; c.second = 0
        c.timeZone = TimeZone(secondsFromGMT: 0)
        return cal.date(from: c)!
    }

    @Test("emits visible channels and only their programmes")
    func basicFormat() {
        let visible = Channel(id: "c1", displayName: "BBC One")
        let hidden = Channel(id: "c2", displayName: "Hidden", hidden: true)
        let bbc1 = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                             name: "BBC One HD", logoUrl: "https://logo/bbc1.png",
                             streamUrl: "http://x", tvgId: "bbc1.uk", streamType: .live)
        let hiddenRaw = RawStream(id: 101, providerId: "p", upstreamId: "live:2",
                                  name: "H", streamUrl: "http://x",
                                  tvgId: "hidden.uk", streamType: .live)
        let m1 = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)
        let m2 = ChannelMapping(id: 2, channelId: "c2", rawStreamId: 101, priority: 0)

        let visibleProgram = EPGProgram(
            channelTvgId: "bbc1.uk", title: "News",
            start: utc(2026, 5, 12, 18, 30), stop: utc(2026, 5, 12, 19, 0)
        )
        let hiddenProgram = EPGProgram(
            channelTvgId: "hidden.uk", title: "Should not appear",
            start: utc(2026, 5, 12, 18, 30), stop: utc(2026, 5, 12, 19, 0)
        )
        let orphanProgram = EPGProgram(
            channelTvgId: "no-such-channel", title: "Orphan",
            start: utc(2026, 5, 12, 18, 30), stop: utc(2026, 5, 12, 19, 0)
        )

        let out = XMLTVWriter.generate(
            channels: [visible, hidden],
            mappings: [m1, m2],
            rawStreams: [bbc1, hiddenRaw],
            programs: [visibleProgram, hiddenProgram, orphanProgram]
        )

        #expect(out.contains(#"<channel id="bbc1.uk">"#))
        #expect(!out.contains(#"<channel id="hidden.uk">"#))
        #expect(out.contains("<display-name>BBC One</display-name>"))
        #expect(out.contains(#"<icon src="https://logo/bbc1.png"/>"#))
        #expect(out.contains(#"<programme start="20260512183000 +0000" stop="20260512190000 +0000" channel="bbc1.uk">"#))
        #expect(out.contains("<title>News</title>"))
        #expect(!out.contains("Should not appear"))
        #expect(!out.contains("Orphan"))
    }

    @Test("channels without a tvg-id are omitted")
    func channelsWithoutTvgIdSkipped() {
        let channel = Channel(id: "c1", displayName: "No EPG Channel")
        let raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "X", streamUrl: "http://x", tvgId: nil, streamType: .live)
        let mapping = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)

        let out = XMLTVWriter.generate(
            channels: [channel], mappings: [mapping], rawStreams: [raw], programs: []
        )
        #expect(!out.contains("<channel"))
        // Still well-formed: header and root open/close are present.
        #expect(out.contains("<tv generator-info-name=\"IPTVManager\">"))
        #expect(out.hasSuffix("</tv>\n"))
    }

    @Test("XML special characters are escaped")
    func xmlEscaping() {
        let channel = Channel(id: "c1", displayName: #"News & "Weather" <Live>"#)
        let raw = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                            name: "X", streamUrl: "http://x", tvgId: "amp&one", streamType: .live)
        let mapping = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)
        let program = EPGProgram(
            channelTvgId: "amp&one", title: "Tom & Jerry",
            description: "1 < 2 & 3 > 2",
            start: utc(2026, 5, 12, 18, 30), stop: utc(2026, 5, 12, 19, 0)
        )

        let out = XMLTVWriter.generate(
            channels: [channel], mappings: [mapping], rawStreams: [raw], programs: [program]
        )

        // Channel id and display-name escapes
        #expect(out.contains(#"<channel id="amp&amp;one">"#))
        #expect(out.contains("News &amp; &quot;Weather&quot; &lt;Live&gt;"))
        // Programme title + description escapes
        #expect(out.contains("<title>Tom &amp; Jerry</title>"))
        #expect(out.contains("<desc>1 &lt; 2 &amp; 3 &gt; 2</desc>"))
    }

    @Test("highest-priority mapping with a non-empty tvg-id wins")
    func picksMappingWithTvgId() {
        let channel = Channel(id: "c1", displayName: "Channel")
        let untagged = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                                 name: "A", streamUrl: "http://a",
                                 tvgId: nil, streamType: .live)
        let tagged = RawStream(id: 101, providerId: "p", upstreamId: "live:2",
                               name: "B", streamUrl: "http://b",
                               tvgId: "ch.tagged", streamType: .live)
        let mPrimary = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)
        let mFallback = ChannelMapping(id: 2, channelId: "c1", rawStreamId: 101, priority: 1)

        let out = XMLTVWriter.generate(
            channels: [channel],
            mappings: [mPrimary, mFallback],
            rawStreams: [untagged, tagged],
            programs: []
        )
        #expect(out.contains(#"<channel id="ch.tagged">"#))
    }

    @Test("duplicate tvg-id across channels — first visible wins, others dropped")
    func duplicateTvgIdsCollapse() {
        let c1 = Channel(id: "c1", displayName: "Primary", sortOrder: 0)
        let c2 = Channel(id: "c2", displayName: "Duplicate", sortOrder: 1)
        let raw1 = RawStream(id: 100, providerId: "p", upstreamId: "live:1",
                             name: "A", streamUrl: "http://a", tvgId: "same.uk", streamType: .live)
        let raw2 = RawStream(id: 101, providerId: "p", upstreamId: "live:2",
                             name: "B", streamUrl: "http://b", tvgId: "same.uk", streamType: .live)
        let m1 = ChannelMapping(id: 1, channelId: "c1", rawStreamId: 100, priority: 0)
        let m2 = ChannelMapping(id: 2, channelId: "c2", rawStreamId: 101, priority: 0)

        let out = XMLTVWriter.generate(
            channels: [c1, c2], mappings: [m1, m2], rawStreams: [raw1, raw2], programs: []
        )

        // Only one <channel> element emitted for "same.uk"
        let occurrences = out.components(separatedBy: #"<channel id="same.uk">"#).count - 1
        #expect(occurrences == 1)
        #expect(out.contains("<display-name>Primary</display-name>"))
        #expect(!out.contains("<display-name>Duplicate</display-name>"))
    }
}
