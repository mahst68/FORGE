import Testing
import Foundation
@testable import IPTVManager
#if canImport(Darwin)
import Darwin.Mach
#endif

@Suite("XMLTVParser")
struct XMLTVParserTests {

    @Test("parses channels, programmes, and tolerant timezone forms")
    func parsesSampleFixture() async throws {
        let data = try Fixtures.data("sample_epg", ext: "xml")
        var channels: [XMLTVChannel] = []
        var programs: [XMLTVProgram] = []
        for try await event in XMLTVParser.parse(data: data) {
            switch event {
            case .channel(let c): channels.append(c)
            case .program(let p): programs.append(p)
            }
        }

        #expect(channels.count == 3)
        #expect(channels.map(\.id) == ["bbc1.uk", "bbc2.uk", "news24.tv"])
        #expect(channels.first?.displayName == "BBC One")
        #expect(channels.first?.iconURL == "https://logos.example/bbc1.png")
        #expect(channels[2].displayName == "news24.tv") // missing display-name falls back to id

        // 6 valid programmes:
        //  - 2 on bbc1 (News, EastEnders)
        //  - 3 on bbc2 (No-Timezone, EST, ColonTimezone)
        //  - 1 on news24 (News at 6:30)
        // 2 skipped silently (malformed dates, empty channel attr)
        #expect(programs.count == 6)
        #expect(programs.contains(where: { $0.title == "News at Six" }))
        #expect(programs.contains(where: { $0.title == "EastEnders" }))
        #expect(programs.contains(where: { $0.title == "No Timezone Show" }))
        #expect(programs.contains(where: { $0.title == "EST Broadcast" }))
        #expect(programs.contains(where: { $0.title == "Colon Timezone" }))
        #expect(programs.contains(where: { $0.title == "News at 6:30" }))
        #expect(!programs.contains(where: { $0.title == "Should Be Skipped Silently" }))
        #expect(!programs.contains(where: { $0.title == "Empty Channel Attribute" }))

        let news = programs.first(where: { $0.title == "News at Six" })!
        #expect(news.channelId == "bbc1.uk")
        #expect(news.description == "Headlines and weather.")
        #expect(news.category == "News")
    }

    @Test("malformed dates skip just the program, not the whole stream")
    func malformedDatesSkipOnlyThatProgram() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <tv>
          <channel id="a"><display-name>A</display-name></channel>
          <programme start="20260101000000 +0000" stop="20260101010000 +0000" channel="a"><title>Valid 1</title></programme>
          <programme start="WHO_KNOWS" stop="WHO_KNOWS" channel="a"><title>Skipped</title></programme>
          <programme start="20260101010000 +0000" stop="20260101020000 +0000" channel="a"><title>Valid 2</title></programme>
        </tv>
        """
        var titles: [String] = []
        for try await event in XMLTVParser.parse(data: Data(xml.utf8)) {
            if case .program(let p) = event { titles.append(p.title) }
        }
        #expect(titles == ["Valid 1", "Valid 2"])
    }

    @Test("streams a multi-MB file without resident memory ballooning")
    func streamsMultiMBFile() async throws {
        let programCount = 30_000
        let url = try Self.writeLargeXMLTV(programCount: programCount)
        defer { try? FileManager.default.removeItem(at: url) }

        let sizeMB: Double = {
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            return Double(bytes) / 1_048_576
        }()

        let memBefore = Self.residentBytes()
        var channelCount = 0
        var programs = 0
        for try await event in XMLTVParser.parse(contentsOf: url) {
            switch event {
            case .channel: channelCount += 1
            case .program: programs += 1
            }
        }
        let memAfter = Self.residentBytes()

        #expect(channelCount == 50)
        #expect(programs == programCount)

        // Soft check: parsing a ~3MB file shouldn't blow up RSS by orders of magnitude.
        // XMLParser is SAX-streaming and we drain the AsyncThrowingStream in a tight
        // loop, so peak overhead should stay well under 200 MB even on debug builds.
        if memBefore > 0 && memAfter > 0 {
            let growthMB = Double(memAfter - memBefore) / 1_048_576
            #expect(growthMB < 200,
                    "RSS grew by \(growthMB) MB parsing a \(sizeMB) MB file")
        }
    }

    // MARK: - Helpers

    private static func writeLargeXMLTV(programCount: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("xmltv-large-\(UUID().uuidString).xml")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }

        try handle.write(contentsOf: Data(#"<?xml version="1.0" encoding="UTF-8"?>\#n<tv>\#n"#.utf8))
        for i in 0..<50 {
            let chunk = "<channel id=\"ch\(i)\"><display-name>Channel \(i)</display-name></channel>\n"
            try handle.write(contentsOf: Data(chunk.utf8))
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_735_689_600) // 2025-01-01 UTC
        for i in 0..<programCount {
            let start = base.addingTimeInterval(Double(i) * 1800)
            let stop = start.addingTimeInterval(1800)
            let chunk = """
            <programme start="\(format(start, calendar: cal)) +0000" stop="\(format(stop, calendar: cal)) +0000" channel="ch\(i % 50)"><title>Programme \(i)</title></programme>\n
            """
            try handle.write(contentsOf: Data(chunk.utf8))
        }
        try handle.write(contentsOf: Data("</tv>\n".utf8))
        return url
    }

    private static func format(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(
            format: "%04d%02d%02d%02d%02d%02d",
            c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0
        )
    }

    private static func residentBytes() -> Int64 {
        #if canImport(Darwin)
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<mach_task_basic_info>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { infoPtr in
            infoPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { ptr in
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), ptr, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(info.resident_size) : -1
        #else
        return -1
        #endif
    }
}
