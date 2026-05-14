import Foundation
import Observation
import GRDB

@MainActor
@Observable
final class AppEnvironment {
    let database: DatabaseQueue
    let providerSync: ProviderSync
    let outputCache: OutputCache
    let serverController: ServerController

    init(database: DatabaseQueue, outputDirectory: URL? = nil) throws {
        self.database = database
        try Migrations.makeMigrator().migrate(database)
        self.providerSync = ProviderSync(
            dbWriter: database,
            clientFactory: XtreamClientFactories.default,
            providers: ProviderRepository(database),
            rawStreams: RawStreamRepository(database),
            channels: ChannelRepository(database)
        )
        let outputDir = try outputDirectory ?? OutputCache.defaultDirectory()
        let cache = try OutputCache(dbWriter: database, directory: outputDir)
        self.outputCache = cache
        self.serverController = ServerController(cache: cache, server: LocalServer(cache: cache))
    }

    // MARK: Repository factories

    func providerRepository() -> ProviderRepository { ProviderRepository(database) }
    func channelRepository() -> ChannelRepository { ChannelRepository(database) }
    func rawStreamRepository() -> RawStreamRepository { RawStreamRepository(database) }
    func epgRepository() -> EPGRepository { EPGRepository(database) }

    // MARK: Lifecycle

    static func makeDefault() throws -> AppEnvironment {
        let url = try defaultDatabaseURL()
        let queue = try DatabaseQueue(path: url.path)
        return try AppEnvironment(database: queue)
    }

    static func inMemory() throws -> AppEnvironment {
        let queue = try DatabaseQueue()
        // Each in-memory environment gets its own temp output directory so concurrent
        // tests don't clobber each other's cached files.
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("iptv-test-output-\(UUID().uuidString)", isDirectory: true)
        return try AppEnvironment(database: queue, outputDirectory: tmp)
    }

    static func defaultDatabaseURL() throws -> URL {
        let fm = FileManager.default
        let appSupport = try fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = appSupport.appendingPathComponent("IPTVManager", isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("iptv.sqlite")
    }
}
