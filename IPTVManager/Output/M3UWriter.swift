import Foundation

enum M3UWriter {
    static func writeM3U(
        channels: [Channel],
        mappings: [ChannelMapping],
        rawStreams: [RawStream],
        to url: URL
    ) throws {
        let body = generate(channels: channels, mappings: mappings, rawStreams: rawStreams)
        try body.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Produces the M3U body as a string. Pure function — tests assert on this directly.
    static func generate(
        channels: [Channel],
        mappings: [ChannelMapping],
        rawStreams: [RawStream]
    ) -> String {
        let rawById: [Int64: RawStream] = Dictionary(uniqueKeysWithValues:
            rawStreams.compactMap { stream -> (Int64, RawStream)? in
                guard let id = stream.id, stream.deletedAt == nil else { return nil }
                return (id, stream)
            }
        )

        // priority is a small int and "highest priority" = lowest value.
        let mappingsByChannel: [String: [ChannelMapping]] = Dictionary(grouping: mappings, by: { $0.channelId })

        var out = "#EXTM3U\n"
        for channel in channels where !channel.hidden {
            guard let primary = primaryStream(for: channel, mappings: mappingsByChannel[channel.id] ?? [], rawById: rawById) else {
                continue
            }
            let tvgId = sanitizeAttribute(primary.tvgId ?? "")
            let logo = sanitizeAttribute(channel.customLogoUrl ?? primary.logoUrl ?? "")
            let group = sanitizeAttribute(channel.groupName ?? primary.groupTitle ?? "")
            let displayName = sanitizeDisplayName(channel.displayName)

            out += #"#EXTINF:-1 tvg-id="\#(tvgId)" tvg-logo="\#(logo)" group-title="\#(group)",\#(displayName)"#
            out += "\n"
            out += primary.streamUrl
            out += "\n"
        }
        return out
    }

    private static func primaryStream(
        for channel: Channel,
        mappings: [ChannelMapping],
        rawById: [Int64: RawStream]
    ) -> RawStream? {
        for mapping in mappings.sorted(by: { $0.priority < $1.priority }) {
            if let stream = rawById[mapping.rawStreamId] {
                return stream
            }
        }
        return nil
    }

    /// Strip characters that would break the unquoted/quoted parts of an EXTINF line.
    /// We don't try to "escape" — most clients don't honour escapes, so we just remove.
    private static func sanitizeAttribute(_ s: String) -> String {
        s
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }

    private static func sanitizeDisplayName(_ s: String) -> String {
        s
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }
}
