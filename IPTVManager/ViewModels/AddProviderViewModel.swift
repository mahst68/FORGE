import Foundation
import Observation

@MainActor
@Observable
final class AddProviderViewModel {
    var kind: ProviderKind = .xtream
    var name: String = ""
    var host: String = ""
    var port: Int = 80
    var username: String = ""
    var password: String = ""

    private(set) var isWorking: Bool = false
    private(set) var status: Status?

    enum Status: Hashable, Sendable {
        case success(String)
        case failure(String)
    }

    @ObservationIgnored private let providers: ProviderRepository
    @ObservationIgnored private let clientFactory: XtreamClientFactory

    init(
        providers: ProviderRepository,
        clientFactory: @escaping XtreamClientFactory = XtreamClientFactories.default
    ) {
        self.providers = providers
        self.clientFactory = clientFactory
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !host.trimmingCharacters(in: .whitespaces).isEmpty &&
        !username.isEmpty &&
        !password.isEmpty &&
        port > 0
    }

    /// Tests credentials against the provider, and on success persists a new Provider row.
    /// Returns true if the row was saved (caller can dismiss the sheet).
    func testAndSave() async -> Bool {
        guard isValid, !isWorking else { return false }
        isWorking = true
        status = nil
        defer { isWorking = false }

        let credentials = XtreamCredentials(
            host: host.trimmingCharacters(in: .whitespaces),
            port: port,
            username: username,
            password: password
        )
        let client = clientFactory(credentials)

        let userInfo: XtreamUserInfo
        do {
            userInfo = try await client.authenticate()
        } catch let XtreamError.authenticationFailed(message) {
            status = .failure("Auth failed: \(message ?? "no message")")
            return false
        } catch {
            status = .failure("Connection error: \(error.localizedDescription)")
            return false
        }

        let provider = Provider(
            name: name.trimmingCharacters(in: .whitespaces),
            host: host.trimmingCharacters(in: .whitespaces),
            port: port,
            username: username,
            password: password,
            kind: kind
        )
        do {
            _ = try await providers.insert(provider)
            status = .success("Saved as \(provider.name) — status: \(userInfo.status ?? "ok")")
            return true
        } catch {
            status = .failure("Save failed: \(error.localizedDescription)")
            return false
        }
    }
}
