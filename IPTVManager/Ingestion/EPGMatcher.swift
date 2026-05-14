import Foundation

enum EPGMatcher {
    static let fuzzyThreshold: Double = 0.92

    /// Resolves each channel's `tvg_id` against the set of XMLTV channel IDs.
    ///
    /// Primary path: each channel's *primary* raw stream (lowest-priority mapping)
    /// already carries a `tvg_id` — if it appears in `epgChannelIds` it wins outright.
    ///
    /// Fallback: Jaro-Winkler similarity ≥ `fuzzyThreshold` between the normalised
    /// channel display name and a normalised EPG id. No match leaves the channel
    /// absent from the result (the caller treats absence as nil).
    static func match(
        channels: [Channel],
        rawStreams: [RawStream],
        mappings: [ChannelMapping],
        epgChannelIds: Set<String>
    ) -> [Channel.ID: String] {
        var rawStreamById: [Int64: RawStream] = [:]
        for stream in rawStreams {
            if let id = stream.id { rawStreamById[id] = stream }
        }

        var primaryMappingByChannel: [String: ChannelMapping] = [:]
        for mapping in mappings {
            if let existing = primaryMappingByChannel[mapping.channelId] {
                if mapping.priority < existing.priority {
                    primaryMappingByChannel[mapping.channelId] = mapping
                }
            } else {
                primaryMappingByChannel[mapping.channelId] = mapping
            }
        }

        let normalisedEpgIds: [(original: String, normalised: String)] =
            epgChannelIds.map { ($0, normalise($0)) }

        var result: [String: String] = [:]
        for channel in channels {
            if let mapping = primaryMappingByChannel[channel.id],
               let raw = rawStreamById[mapping.rawStreamId],
               let tvgId = raw.tvgId,
               !tvgId.isEmpty,
               epgChannelIds.contains(tvgId)
            {
                result[channel.id] = tvgId
                continue
            }

            let target = normalise(channel.displayName)
            var bestScore: Double = 0
            var bestId: String?
            for candidate in normalisedEpgIds {
                let score = JaroWinkler.similarity(target, candidate.normalised)
                if score > bestScore {
                    bestScore = score
                    bestId = candidate.original
                }
            }
            if bestScore >= fuzzyThreshold, let bestId {
                result[channel.id] = bestId
            }
        }
        return result
    }

    private static func normalise(_ s: String) -> String {
        let lowered = s.lowercased()
        let separators: Set<Character> = [".", "-", "_", "/", "|"]
        let mapped = String(lowered.map { separators.contains($0) ? " " : $0 })
        let parts = mapped.split(separator: " ", omittingEmptySubsequences: true)
        return parts.joined(separator: " ")
    }
}

// MARK: - Jaro-Winkler

enum JaroWinkler {
    static func similarity(_ s1: String, _ s2: String) -> Double {
        let a = Array(s1)
        let b = Array(s2)
        let lenA = a.count
        let lenB = b.count
        if lenA == 0 && lenB == 0 { return 1.0 }
        if lenA == 0 || lenB == 0 { return 0.0 }

        let matchDistance = max(max(lenA, lenB) / 2 - 1, 0)
        var aMatches = [Bool](repeating: false, count: lenA)
        var bMatches = [Bool](repeating: false, count: lenB)
        var matches = 0

        for i in 0..<lenA {
            let start = max(0, i - matchDistance)
            let end = min(lenB - 1, i + matchDistance)
            if start > end { continue }
            for j in start...end {
                if bMatches[j] { continue }
                if a[i] != b[j] { continue }
                aMatches[i] = true
                bMatches[j] = true
                matches += 1
                break
            }
        }

        if matches == 0 { return 0.0 }

        var transpositions = 0
        var k = 0
        for i in 0..<lenA where aMatches[i] {
            while !bMatches[k] { k += 1 }
            if a[i] != b[k] { transpositions += 1 }
            k += 1
        }

        let m = Double(matches)
        let t = Double(transpositions) / 2.0
        let jaro = (m / Double(lenA) + m / Double(lenB) + (m - t) / m) / 3.0

        var prefix = 0
        let maxPrefix = min(4, min(lenA, lenB))
        for i in 0..<maxPrefix {
            if a[i] == b[i] { prefix += 1 } else { break }
        }
        return jaro + Double(prefix) * 0.1 * (1.0 - jaro)
    }
}
