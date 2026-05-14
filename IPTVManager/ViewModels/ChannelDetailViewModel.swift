import Foundation
import Observation

@MainActor
@Observable
final class ChannelDetailViewModel {
    private(set) var channel: Channel
    var draft: Channel
    private(set) var rawStreams: [RawStream] = []
    private(set) var upcomingPrograms: [EPGProgram] = []
    private(set) var saveError: String?
    private(set) var isSaving: Bool = false

    @ObservationIgnored private let channelRepo: ChannelRepository
    @ObservationIgnored private let rawStreamRepo: RawStreamRepository
    @ObservationIgnored private let epgRepo: EPGRepository

    init(
        channel: Channel,
        channels: ChannelRepository,
        rawStreams: RawStreamRepository,
        epg: EPGRepository
    ) {
        self.channel = channel
        self.draft = channel
        self.channelRepo = channels
        self.rawStreamRepo = rawStreams
        self.epgRepo = epg
    }

    var hasChanges: Bool {
        draft != channel
    }

    func load() async {
        let allMappings = (try? await channelRepo.mappings(forChannel: channel.id)) ?? []
        let sorted = allMappings.sorted { $0.priority < $1.priority }

        var streams: [RawStream] = []
        for mapping in sorted {
            if let stream = try? await rawStreamRepo.find(id: mapping.rawStreamId) {
                streams.append(stream)
            }
        }
        rawStreams = streams

        if let primaryTvgId = streams.first?.tvgId, !primaryTvgId.isEmpty {
            let now = Date()
            let horizon = now.addingTimeInterval(6 * 3600)
            upcomingPrograms = (try? await epgRepo.programs(
                forTvgId: primaryTvgId,
                from: now,
                to: horizon
            )) ?? []
        } else {
            upcomingPrograms = []
        }
    }

    func save() async {
        guard hasChanges else { return }
        isSaving = true
        saveError = nil
        defer { isSaving = false }
        do {
            try await channelRepo.update(draft)
            channel = draft
        } catch {
            saveError = "\(error)"
        }
    }

    func revert() {
        draft = channel
        saveError = nil
    }
}
