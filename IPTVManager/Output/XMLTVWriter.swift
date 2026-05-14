import Foundation

enum XMLTVWriter {
    static func writeXMLTV(
        channels: [Channel],
        mappings: [ChannelMapping],
        rawStreams: [RawStream],
        programs: [EPGProgram],
        to url: URL
    ) throws {
        let body = generate(channels: channels, mappings: mappings, rawStreams: rawStreams, programs: programs)
        try body.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Produces XMLTV as a string. Pure function — tests assert on this directly.
    static func generate(
        channels: [Channel],
        mappings: [ChannelMapping],
        rawStreams: [RawStream],
        programs: [EPGProgram]
    ) -> String {
        let rawById: [Int64: RawStream] = Dictionary(uniqueKeysWithValues:
            rawStreams.compactMap { stream -> (Int64, RawStream)? in
                guard let id = stream.id, stream.deletedAt == nil else { return nil }
                return (id, stream)
            }
        )
        let mappingsByChannel: [String: [ChannelMapping]] = Dictionary(grouping: mappings, by: { $0.channelId })

        struct Emit { let tvgId: String; let displayName: String; let iconUrl: String? }
        var emits: [Emit] = []
        var emittedIds: Set<String> = []

        for channel in channels where !channel.hidden {
            let candidates = (mappingsByChannel[channel.id] ?? []).sorted { $0.priority < $1.priority }
            for mapping in candidates {
                guard let raw = rawById[mapping.rawStreamId],
                      let tvgId = raw.tvgId,
                      !tvgId.isEmpty
                else { continue }
                // First visible channel "wins" a given tvg-id; downstream channels
                // that would emit the same id are silently dropped so EPG readers
                // don't see duplicate <channel> declarations.
                if emittedIds.insert(tvgId).inserted {
                    emits.append(Emit(
                        tvgId: tvgId,
                        displayName: channel.displayName,
                        iconUrl: channel.customLogoUrl ?? raw.logoUrl
                    ))
                }
                break
            }
        }

        let programsForVisible = programs.filter { emittedIds.contains($0.channelTvgId) }

        var out = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        out += "<tv generator-info-name=\"IPTVManager\">\n"
        for emit in emits {
            out += "  <channel id=\"\(xmlEscape(emit.tvgId))\">\n"
            out += "    <display-name>\(xmlEscape(emit.displayName))</display-name>\n"
            if let icon = emit.iconUrl, !icon.isEmpty {
                out += "    <icon src=\"\(xmlEscape(icon))\"/>\n"
            }
            out += "  </channel>\n"
        }
        for program in programsForVisible {
            let start = formatXMLTVDate(program.start)
            let stop = formatXMLTVDate(program.stop)
            out += "  <programme start=\"\(start)\" stop=\"\(stop)\" channel=\"\(xmlEscape(program.channelTvgId))\">\n"
            out += "    <title>\(xmlEscape(program.title))</title>\n"
            if let desc = program.description, !desc.isEmpty {
                out += "    <desc>\(xmlEscape(desc))</desc>\n"
            }
            if let category = program.category, !category.isEmpty {
                out += "    <category>\(xmlEscape(category))</category>\n"
            }
            out += "  </programme>\n"
        }
        out += "</tv>\n"
        return out
    }

    /// Order matters: ampersand first so we don't re-escape the escapes.
    private static func xmlEscape(_ s: String) -> String {
        s
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private static func formatXMLTVDate(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let c = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(
            format: "%04d%02d%02d%02d%02d%02d +0000",
            c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0
        )
    }
}
