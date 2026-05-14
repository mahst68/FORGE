import Foundation
import GRDB

// MARK: - Public types

struct SyncReport: Hashable, Sendable {
    var rawStreamsAdded: Int = 0
    var rawStreamsUpdated: Int = 0
    var rawStreamsSoftDeleted: Int = 0
    var channelsCreated: Int = 0
    var errors: [SyncStreamError] = []
}

struct SyncStreamError: Hashable, Sendable {
    let upstreamId: String
    let message: String
}

enum SyncProgress: Hashable, Sendable {
    case authenticating
    case fetchingLive(count: Int)
    case fetchingVOD(count: Int)
    case fetchingSeries(count: Int)
    case writing
    case done(SyncReport)
}

enum ProviderSyncError: Error, Sendable {
    case providerDisabled
    case authenticationFailed(String?)
    case underlying(any Error)
}

// MARK: - Actor

actor ProviderSync {
    private let dbWriter: any DatabaseWriter
    private let clientFactory: XtreamClientFactory
    private let providers: ProviderRepository
    private let rawStreams: RawStreamRepository
    private let channels: ChannelRepository

    init(
        dbWriter: any DatabaseWriter,
        clientFactory: @escaping XtreamClientFactory = XtreamClientFactories.default,
        providers: ProviderRepository,
        rawStreams: RawStreamRepository,
        channels: ChannelRepository
    ) {
        self.dbWriter = dbWriter
        self.clientFactory = clientFactory
        self.providers = providers
        self.rawStreams = rawStreams
        self.channels = channels
    }

    // MARK: Public entry points

    func sync(provider: Provider) async throws -> SyncReport {
        try await sync(provider: provider, progress: nil)
    }

    /// Returns a task running the sync and an AsyncStream emitting progress events.
    nonisolated func syncStreaming(provider: Provider) -> (task: Task<SyncReport, any Error>, progress: AsyncStream<SyncProgress>) {
        let (stream, continuation) = AsyncStream<SyncProgress>.makeStream()
        let task = Task { [self] in
            try await sync(provider: provider, progress: continuation)
        }
        return (task, stream)
    }

    // MARK: Core algorithm

    private func sync(
        provider: Provider,
        progress: AsyncStream<SyncProgress>.Continuation?
    ) async throws -> SyncReport {
        guard provider.enabled else {
            progress?.finish()
            throw ProviderSyncError.providerDisabled
        }

        progress?.yield(.authenticating)

        let credentials = XtreamCredentials(
            host: provider.host,
            port: provider.port,
            username: provider.username,
            password: provider.password
        )
        let client = clientFactory(credentials)

        do {
            _ = try await client.authenticate()
        } catch let XtreamError.authenticationFailed(message) {
            progress?.finish()
            throw ProviderSyncError.authenticationFailed(message)
        } catch {
            progress?.finish()
            throw ProviderSyncError.underlying(error)
        }

        async let liveCategoriesTask = client.getLiveCategories()
        async let liveStreamsTask = client.getLiveStreams(categoryID: nil)
        async let vodCategoriesTask = client.getVODCategories()
        async let vodStreamsTask = client.getVODStreams(categoryID: nil)
        async let seriesCategoriesTask = client.getSeriesCategories()
        async let seriesTask = client.getSeries(categoryID: nil)

        let liveCategories: [XtreamCategory]
        let liveStreams: [XtreamLiveStream]
        let vodCategories: [XtreamCategory]
        let vodStreams: [XtreamVODStream]
        let seriesCategories: [XtreamCategory]
        let seriesList: [XtreamSeries]
        do {
            liveCategories = try await liveCategoriesTask
            liveStreams = try await liveStreamsTask
            vodCategories = try await vodCategoriesTask
            vodStreams = try await vodStreamsTask
            seriesCategories = try await seriesCategoriesTask
            seriesList = try await seriesTask
        } catch {
            progress?.finish()
            throw ProviderSyncError.underlying(error)
        }

        progress?.yield(.fetchingLive(count: liveStreams.count))
        progress?.yield(.fetchingVOD(count: vodStreams.count))
        progress?.yield(.fetchingSeries(count: seriesList.count))

        let incoming = Self.buildIncomingRawStreams(
            provider: provider,
            credentials: credentials,
            liveCategories: liveCategories,
            liveStreams: liveStreams,
            vodCategories: vodCategories,
            vodStreams: vodStreams,
            seriesCategories: seriesCategories,
            series: seriesList
        )

        progress?.yield(.writing)

        let report: SyncReport
        do {
            report = try await applyToDatabase(provider: provider, incoming: incoming)
        } catch {
            progress?.finish()
            throw ProviderSyncError.underlying(error)
        }

        progress?.yield(.done(report))
        progress?.finish()
        return report
    }

    // MARK: Translation: upstream payloads → RawStream rows

    private static func buildIncomingRawStreams(
        provider: Provider,
        credentials: XtreamCredentials,
        liveCategories: [XtreamCategory],
        liveStreams: [XtreamLiveStream],
        vodCategories: [XtreamCategory],
        vodStreams: [XtreamVODStream],
        seriesCategories: [XtreamCategory],
        series: [XtreamSeries]
    ) -> [RawStream] {
        let liveLookup = nameLookup(liveCategories)
        let vodLookup = nameLookup(vodCategories)
        let seriesLookup = nameLookup(seriesCategories)

        var out: [RawStream] = []
        out.reserveCapacity(liveStreams.count + vodStreams.count + series.count)

        for live in liveStreams {
            out.append(RawStream(
                providerId: provider.id,
                upstreamId: "live:\(live.streamId)",
                name: live.name,
                groupTitle: live.categoryId.flatMap { liveLookup[$0] },
                logoUrl: live.streamIcon,
                streamUrl: liveStreamURL(credentials: credentials, streamId: live.streamId),
                tvgId: live.epgChannelId,
                streamType: .live
            ))
        }

        for vod in vodStreams {
            out.append(RawStream(
                providerId: provider.id,
                upstreamId: "vod:\(vod.streamId)",
                name: vod.name,
                groupTitle: vod.categoryId.flatMap { vodLookup[$0] },
                logoUrl: vod.streamIcon,
                streamUrl: vodStreamURL(
                    credentials: credentials,
                    streamId: vod.streamId,
                    containerExtension: vod.containerExtension
                ),
                tvgId: nil,
                streamType: .vod
            ))
        }

        for show in series {
            out.append(RawStream(
                providerId: provider.id,
                upstreamId: "series:\(show.seriesId)",
                name: show.name,
                groupTitle: show.categoryId.flatMap { seriesLookup[$0] },
                logoUrl: show.cover,
                streamUrl: seriesSentinelURL(credentials: credentials, seriesId: show.seriesId),
                tvgId: nil,
                streamType: .series
            ))
        }

        return out
    }

    private static func nameLookup(_ categories: [XtreamCategory]) -> [String: String] {
        Dictionary(
            categories.map { ($0.categoryId, $0.categoryName) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private static func liveStreamURL(credentials: XtreamCredentials, streamId: String) -> String {
        "\(credentials.baseURL.absoluteString)/live/\(credentials.username)/\(credentials.password)/\(streamId).ts"
    }

    private static func vodStreamURL(
        credentials: XtreamCredentials,
        streamId: String,
        containerExtension: String?
    ) -> String {
        let ext = containerExtension?.isEmpty == false ? containerExtension! : "mp4"
        return "\(credentials.baseURL.absoluteString)/movie/\(credentials.username)/\(credentials.password)/\(streamId).\(ext)"
    }

    private static func seriesSentinelURL(credentials: XtreamCredentials, seriesId: String) -> String {
        "xtream-series://\(credentials.host):\(credentials.port)/\(seriesId)"
    }

    // MARK: DB write

    private func applyToDatabase(provider: Provider, incoming: [RawStream]) async throws -> SyncReport {
        try await dbWriter.write { db in
            var report = SyncReport()
            let now = Date()

            let existing = try RawStream
                .filter(Column("provider_id") == provider.id)
                .fetchAll(db)
            let existingByUpstream = Dictionary(
                existing.map { ($0.upstreamId, $0) },
                uniquingKeysWith: { first, _ in first }
            )

            var seen: Set<String> = []
            var newlyInsertedIds: [Int64] = []

            for var row in incoming {
                seen.insert(row.upstreamId)
                if let prior = existingByUpstream[row.upstreamId] {
                    row.id = prior.id
                    row.createdAt = prior.createdAt
                    row.updatedAt = now
                    row.deletedAt = nil
                    try row.update(db)
                    report.rawStreamsUpdated += 1
                } else {
                    row.createdAt = now
                    row.updatedAt = now
                    row.deletedAt = nil
                    try row.insert(db)
                    if let id = row.id {
                        newlyInsertedIds.append(id)
                    }
                    report.rawStreamsAdded += 1
                }
            }

            for prior in existing where !seen.contains(prior.upstreamId) && prior.deletedAt == nil {
                var soft = prior
                soft.deletedAt = now
                soft.updatedAt = now
                try soft.update(db)
                report.rawStreamsSoftDeleted += 1
            }

            for rawStreamId in newlyInsertedIds {
                guard let rs = try RawStream.fetchOne(db, key: rawStreamId) else { continue }
                let existingMappingCount = try ChannelMapping
                    .filter(Column("raw_stream_id") == rawStreamId)
                    .fetchCount(db)
                guard existingMappingCount == 0 else { continue }

                let channel = Channel(
                    displayName: rs.name,
                    groupName: rs.groupTitle
                )
                try channel.insert(db)

                var mapping = ChannelMapping(
                    channelId: channel.id,
                    rawStreamId: rawStreamId,
                    priority: 0
                )
                try mapping.insert(db)

                report.channelsCreated += 1
            }

            var updatedProvider = provider
            updatedProvider.lastSyncedAt = now
            try updatedProvider.update(db)

            return report
        }
    }
}
