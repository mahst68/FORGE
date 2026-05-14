import Foundation
import Observation
import GRDB

@MainActor
@Observable
final class ProvidersViewModel {
    var providers: [Provider] = []

    @ObservationIgnored private let repository: ProviderRepository

    init(repository: ProviderRepository) {
        self.repository = repository
    }

    func observation() -> AsyncValueObservation<[Provider]> {
        repository.observeAll()
    }
}
