import Foundation
import Observation
import GRDB

@MainActor
@Observable
final class ChannelsViewModel {
    var channels: [Channel] = [] {
        didSet { applyFilter() }
    }

    var searchQuery: String = "" {
        didSet { applyFilter() }
    }

    private(set) var displayedChannels: [Channel] = []

    @ObservationIgnored private let repository: ChannelRepository

    init(repository: ChannelRepository) {
        self.repository = repository
    }

    func observation(for selection: SidebarSelection?) -> AsyncValueObservation<[Channel]> {
        switch selection {
        case .provider(let id):
            return repository.observeByProvider(id)
        case .group(let name):
            return repository.observeByGroup(name)
        case nil:
            return repository.observeAll()
        }
    }

    private func applyFilter() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if query.isEmpty {
            displayedChannels = channels
        } else {
            displayedChannels = channels.filter { $0.displayName.lowercased().contains(query) }
        }
    }
}
