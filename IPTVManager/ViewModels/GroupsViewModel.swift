import Foundation
import Observation
import GRDB

struct ChannelGroupSummary: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let count: Int
}

@MainActor
@Observable
final class GroupsViewModel {
    var groups: [ChannelGroupSummary] = []

    @ObservationIgnored private let repository: ChannelRepository

    init(repository: ChannelRepository) {
        self.repository = repository
    }

    /// Derives group summaries from the same observation that powers the channel
    /// list, avoiding a second tracked query. With 50k channels this rebuild costs
    /// a single linear pass plus a Dictionary group-by, which is well under 16ms.
    func observation() -> AsyncValueObservation<[Channel]> {
        repository.observeAll()
    }

    func update(from channels: [Channel]) {
        let buckets = Dictionary(grouping: channels.compactMap(\.groupName), by: { $0 })
        groups = buckets
            .map { ChannelGroupSummary(name: $0.key, count: $0.value.count) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
