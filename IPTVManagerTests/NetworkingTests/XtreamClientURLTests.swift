import Testing
import Foundation
@testable import IPTVManager

@Suite("Xtream URL construction")
struct XtreamClientURLTests {
    private let credentials = XtreamCredentials(
        host: "iptv.example.com",
        port: 8080,
        username: "alice",
        password: "s3cret"
    )

    @Test("credentials.baseURL is http://host:port")
    func baseURL() {
        #expect(credentials.baseURL.absoluteString == "http://iptv.example.com:8080")
    }

    @Test("xmltvURL embeds creds against xmltv.php")
    func xmltvURL() {
        let client = XtreamClient(credentials: credentials)
        let url = client.xmltvURL()
        #expect(url.absoluteString == "http://iptv.example.com:8080/xmltv.php?username=alice&password=s3cret")
    }

    @Test("m3uURL defaults to m3u_plus / ts and includes type+output query")
    func m3uURLDefaults() {
        let client = XtreamClient(credentials: credentials)
        let url = client.m3uURL(type: .m3uPlus)
        #expect(url.absoluteString == "http://iptv.example.com:8080/get.php?username=alice&password=s3cret&type=m3u_plus&output=ts")
    }

    @Test("m3uURL respects requested type/output")
    func m3uURLExplicit() {
        let client = XtreamClient(credentials: credentials)
        let url = client.m3uURL(type: .m3u, output: .hls)
        #expect(url.absoluteString == "http://iptv.example.com:8080/get.php?username=alice&password=s3cret&type=m3u&output=hls")
    }
}
