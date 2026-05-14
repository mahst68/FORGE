import Foundation
import Hummingbird
import HTTPTypes
import NIOCore

enum LocalServerError: Error, Sendable {
    case alreadyRunning
}

/// Hummingbird-backed HTTP server exposing playlist.m3u / epg.xml / healthz.
/// Files are served from the OutputCache, which regenerates lazily when the
/// on-disk copy is older than its staleAfter window (5 minutes by default).
actor LocalServer {
    private let cache: OutputCache
    private var serverTask: Task<Void, any Error>?
    private(set) var currentPort: Int?

    init(cache: OutputCache) {
        self.cache = cache
    }

    var isRunning: Bool { serverTask != nil }

    func start(port: Int) async throws {
        if serverTask != nil {
            await stop()
        }
        let cache = self.cache
        let task = Task {
            let router = Router()
            router.get("/healthz") { _, _ -> Response in
                Response(
                    status: .ok,
                    headers: [.contentType: "text/plain; charset=utf-8"],
                    body: ResponseBody(byteBuffer: ByteBuffer(string: "ok"))
                )
            }
            router.get("/playlist.m3u") { _, _ -> Response in
                let url = try await cache.playlistFile()
                return try Self.fileResponse(at: url, contentType: "application/vnd.apple.mpegurl")
            }
            router.get("/epg.xml") { _, _ -> Response in
                let url = try await cache.epgFile()
                return try Self.fileResponse(at: url, contentType: "application/xml; charset=utf-8")
            }

            let app = Application(
                router: router,
                configuration: ApplicationConfiguration(
                    address: .hostname("127.0.0.1", port: port),
                    serverName: "IPTVManager"
                )
            )
            try await app.runService()
        }
        serverTask = task
        currentPort = port
    }

    func stop() async {
        serverTask?.cancel()
        _ = try? await serverTask?.value
        serverTask = nil
        currentPort = nil
    }

    private static func fileResponse(at url: URL, contentType: String) throws -> Response {
        let data = try Data(contentsOf: url)
        return Response(
            status: .ok,
            headers: [
                .contentType: contentType,
                .contentLength: "\(data.count)",
            ],
            body: ResponseBody(byteBuffer: ByteBuffer(data: data))
        )
    }
}
