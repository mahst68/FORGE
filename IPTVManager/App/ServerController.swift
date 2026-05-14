import Foundation
import Observation

@MainActor
@Observable
final class ServerController {
    private(set) var port: Int
    private(set) var isRunning: Bool = false
    private(set) var lastError: String?
    private(set) var isBusy: Bool = false

    @ObservationIgnored let cache: OutputCache
    @ObservationIgnored let server: LocalServer

    private static let portKey = "iptvmanager.serverPort"
    private static let runningKey = "iptvmanager.serverRunningLastSession"
    private static let defaultPort = 8484

    init(cache: OutputCache, server: LocalServer) {
        self.cache = cache
        self.server = server
        let stored = UserDefaults.standard.integer(forKey: Self.portKey)
        self.port = stored > 0 ? stored : Self.defaultPort
    }

    /// Restart the server if it was running last session. Call once from App startup.
    func bootstrapAtLaunch() async {
        let wasRunning = UserDefaults.standard.bool(forKey: Self.runningKey)
        guard wasRunning else { return }
        await start()
    }

    func start() async {
        guard !isBusy else { return }
        isBusy = true
        lastError = nil
        defer { isBusy = false }
        do {
            try await server.start(port: port)
            isRunning = true
            UserDefaults.standard.set(true, forKey: Self.runningKey)
        } catch {
            isRunning = false
            lastError = "\(error)"
        }
    }

    func stop() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        await server.stop()
        isRunning = false
        UserDefaults.standard.set(false, forKey: Self.runningKey)
    }

    func setPort(_ newPort: Int) async {
        guard newPort > 0, newPort < 65_536, newPort != port else { return }
        port = newPort
        UserDefaults.standard.set(newPort, forKey: Self.portKey)
        if isRunning {
            await stop()
            await start()
        }
    }

    func regenerate() async {
        guard !isBusy else { return }
        isBusy = true
        lastError = nil
        defer { isBusy = false }
        do {
            try await cache.regenerateAll()
        } catch {
            lastError = "Regenerate failed: \(error.localizedDescription)"
        }
    }

    var playlistURL: String { "http://localhost:\(port)/playlist.m3u" }
    var epgURL: String { "http://localhost:\(port)/epg.xml" }
}
