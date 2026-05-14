import Testing
import Foundation
@testable import IPTVManager

@Suite("Xtream JSON decoding")
struct XtreamDecodingTests {

    // MARK: Auth

    @Test("auth=1 user_info parses with server_info")
    func userInfoSuccess() throws {
        let data = try Fixtures.data("user_info")
        let response = try JSONDecoder().decode(XtreamAuthResponse.self, from: data)

        #expect(response.userInfo.auth == 1)
        #expect(response.userInfo.username == "user1")
        #expect(response.userInfo.status == "Active")
        #expect(response.userInfo.expDate == "1893456000")
        #expect(response.userInfo.allowedOutputFormats == ["m3u8", "ts", "rtmp"])

        #expect(response.serverInfo?.timezone == "Europe/London")
        #expect(response.serverInfo?.timestampNow == 1_700_000_000)
        #expect(response.serverInfo?.httpsPort == "443")
    }

    @Test("auth=0 user_info parses and server_info=[] decodes as nil")
    func userInfoFailureWithArrayServerInfo() throws {
        let data = try Fixtures.data("user_info_failed")
        let response = try JSONDecoder().decode(XtreamAuthResponse.self, from: data)

        #expect(response.userInfo.auth == 0)
        #expect(response.userInfo.message == "Invalid credentials")
        #expect(response.serverInfo == nil)
    }

    // MARK: Categories

    @Test("live categories tolerate int and string category_id and missing parent_id")
    func liveCategories() throws {
        let data = try Fixtures.data("live_categories")
        let categories = try JSONDecoder().decode([XtreamCategory].self, from: data)

        #expect(categories.count == 3)
        #expect(categories.map(\.categoryId) == ["1", "2", "12"])
        #expect(categories[0].categoryName == "UK | Entertainment")
        #expect(categories.allSatisfy { $0.parentId == 0 })
    }

    @Test("VOD categories")
    func vodCategories() throws {
        let data = try Fixtures.data("vod_categories")
        let categories = try JSONDecoder().decode([XtreamCategory].self, from: data)
        #expect(categories.count == 2)
        #expect(categories.map(\.categoryId) == ["100", "101"])
    }

    @Test("series categories")
    func seriesCategories() throws {
        let data = try Fixtures.data("series_categories")
        let categories = try JSONDecoder().decode([XtreamCategory].self, from: data)
        #expect(categories.count == 2)
        #expect(categories.map(\.categoryId) == ["20", "21"])
    }

    // MARK: Live streams

    @Test("live streams tolerate int/string stream_id, normalise empty/zero URLs")
    func liveStreams() throws {
        let data = try Fixtures.data("live_streams")
        let streams = try JSONDecoder().decode([XtreamLiveStream].self, from: data)

        #expect(streams.count == 3)

        // streams[0]: int stream_id, string category_id, well-formed icon
        #expect(streams[0].streamId == "12345")
        #expect(streams[0].streamIcon == "https://logos.example/bbc1.png")
        #expect(streams[0].epgChannelId == "bbc1.uk")
        #expect(streams[0].categoryId == "1")
        #expect(streams[0].tvArchive == 1)
        #expect(streams[0].tvArchiveDuration == 7)
        #expect(streams[0].num == 1)

        // streams[1]: string stream_id, int category_id, "" icon, null epg, "2" num
        #expect(streams[1].streamId == "67890")
        #expect(streams[1].streamIcon == nil)
        #expect(streams[1].epgChannelId == nil)
        #expect(streams[1].categoryId == "2")
        #expect(streams[1].tvArchive == 0)
        #expect(streams[1].tvArchiveDuration == 0)
        #expect(streams[1].num == 2)

        // streams[2]: alphanumeric stream_id, "0" icon, missing epg, "0" archive duration
        #expect(streams[2].streamId == "ESPN-XYZ")
        #expect(streams[2].streamIcon == nil)
        #expect(streams[2].epgChannelId == nil)
        #expect(streams[2].tvArchiveDuration == 0)
    }

    // MARK: VOD streams

    @Test("VOD streams tolerate string/double rating_5based and missing fields")
    func vodStreams() throws {
        let data = try Fixtures.data("vod_streams")
        let streams = try JSONDecoder().decode([XtreamVODStream].self, from: data)

        #expect(streams.count == 3)

        #expect(streams[0].streamId == "555")
        #expect(streams[0].rating == "8.8")
        #expect(streams[0].rating5based == 4.4)
        #expect(streams[0].containerExtension == "mkv")

        #expect(streams[1].streamId == "556")
        #expect(streams[1].streamIcon == nil)
        #expect(streams[1].rating == nil)
        #expect(streams[1].rating5based == 4.3)
        #expect(streams[1].categoryId == "10")

        #expect(streams[2].streamId == "557")
        #expect(streams[2].streamIcon == nil)
        #expect(streams[2].rating == "")
        #expect(streams[2].rating5based == nil)
        #expect(streams[2].categoryId == nil)
    }

    // MARK: Series

    @Test("series tolerate int/string series_id and string/double rating_5based")
    func series() throws {
        let data = try Fixtures.data("series")
        let series = try JSONDecoder().decode([XtreamSeries].self, from: data)

        #expect(series.count == 3)

        #expect(series[0].seriesId == "100")
        #expect(series[0].rating5based == 4.75)
        #expect(series[0].backdropPath == ["https://backdrops.example/bb.jpg"])
        #expect(series[0].episodeRunTime == "47")

        #expect(series[1].seriesId == "101")
        #expect(series[1].cover == nil)
        #expect(series[1].plot == nil)
        #expect(series[1].rating5based == 4.5)
        #expect(series[1].episodeRunTime == "45")
        #expect(series[1].backdropPath == [])

        #expect(series[2].seriesId == "PILOT-A")
        #expect(series[2].cover == nil)
        #expect(series[2].rating5based == nil)
        #expect(series[2].categoryId == nil)
    }
}
