import Foundation

// MARK: - Auth

struct XtreamAuthResponse: Decodable, Hashable, Sendable {
    let userInfo: XtreamUserInfo
    let serverInfo: XtreamServerInfo?

    enum CodingKeys: String, CodingKey {
        case userInfo = "user_info"
        case serverInfo = "server_info"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.userInfo = try c.decode(XtreamUserInfo.self, forKey: .userInfo)
        // Some providers return `[]` instead of `{}` / null for missing server_info.
        self.serverInfo = try? c.decode(XtreamServerInfo.self, forKey: .serverInfo)
    }
}

struct XtreamUserInfo: Decodable, Hashable, Sendable {
    let username: String?
    let password: String?
    let message: String?
    let auth: Int
    let status: String?
    let expDate: String?
    let isTrial: String?
    let activeCons: String?
    let createdAt: String?
    let maxConnections: String?
    let allowedOutputFormats: [String]?

    enum CodingKeys: String, CodingKey {
        case username, password, message, auth, status
        case expDate = "exp_date"
        case isTrial = "is_trial"
        case activeCons = "active_cons"
        case createdAt = "created_at"
        case maxConnections = "max_connections"
        case allowedOutputFormats = "allowed_output_formats"
    }

    init(
        username: String? = nil,
        password: String? = nil,
        message: String? = nil,
        auth: Int = 1,
        status: String? = nil,
        expDate: String? = nil,
        isTrial: String? = nil,
        activeCons: String? = nil,
        createdAt: String? = nil,
        maxConnections: String? = nil,
        allowedOutputFormats: [String]? = nil
    ) {
        self.username = username
        self.password = password
        self.message = message
        self.auth = auth
        self.status = status
        self.expDate = expDate
        self.isTrial = isTrial
        self.activeCons = activeCons
        self.createdAt = createdAt
        self.maxConnections = maxConnections
        self.allowedOutputFormats = allowedOutputFormats
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.username = try c.decodeFlexibleStringIfPresent(forKey: .username)
        self.password = try c.decodeFlexibleStringIfPresent(forKey: .password)
        self.message = try c.decodeFlexibleStringIfPresent(forKey: .message)
        self.auth = (try? c.decodeFlexibleInt(forKey: .auth)) ?? 0
        self.status = try c.decodeFlexibleStringIfPresent(forKey: .status)
        self.expDate = try c.decodeFlexibleStringIfPresent(forKey: .expDate)
        self.isTrial = try c.decodeFlexibleStringIfPresent(forKey: .isTrial)
        self.activeCons = try c.decodeFlexibleStringIfPresent(forKey: .activeCons)
        self.createdAt = try c.decodeFlexibleStringIfPresent(forKey: .createdAt)
        self.maxConnections = try c.decodeFlexibleStringIfPresent(forKey: .maxConnections)
        self.allowedOutputFormats = try c.decodeIfPresent([String].self, forKey: .allowedOutputFormats)
    }
}

struct XtreamServerInfo: Decodable, Hashable, Sendable {
    let url: String?
    let port: String?
    let httpsPort: String?
    let serverProtocol: String?
    let rtmpPort: String?
    let timezone: String?
    let timestampNow: Int?
    let timeNow: String?

    enum CodingKeys: String, CodingKey {
        case url, port, timezone
        case httpsPort = "https_port"
        case serverProtocol = "server_protocol"
        case rtmpPort = "rtmp_port"
        case timestampNow = "timestamp_now"
        case timeNow = "time_now"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.url = try c.decodeFlexibleStringIfPresent(forKey: .url)
        self.port = try c.decodeFlexibleStringIfPresent(forKey: .port)
        self.httpsPort = try c.decodeFlexibleStringIfPresent(forKey: .httpsPort)
        self.serverProtocol = try c.decodeFlexibleStringIfPresent(forKey: .serverProtocol)
        self.rtmpPort = try c.decodeFlexibleStringIfPresent(forKey: .rtmpPort)
        self.timezone = try c.decodeFlexibleStringIfPresent(forKey: .timezone)
        self.timestampNow = try c.decodeFlexibleIntIfPresent(forKey: .timestampNow)
        self.timeNow = try c.decodeFlexibleStringIfPresent(forKey: .timeNow)
    }
}

// MARK: - Category

struct XtreamCategory: Decodable, Hashable, Sendable {
    let categoryId: String
    let categoryName: String
    let parentId: Int

    enum CodingKeys: String, CodingKey {
        case categoryId = "category_id"
        case categoryName = "category_name"
        case parentId = "parent_id"
    }

    init(categoryId: String, categoryName: String, parentId: Int = 0) {
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.parentId = parentId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.categoryId = try c.decodeFlexibleString(forKey: .categoryId)
        self.categoryName = try c.decode(String.self, forKey: .categoryName)
        self.parentId = (try c.decodeFlexibleIntIfPresent(forKey: .parentId)) ?? 0
    }
}

// MARK: - Live

struct XtreamLiveStream: Decodable, Hashable, Sendable {
    let streamId: String
    let name: String
    let streamType: String?
    let streamIcon: String?
    let epgChannelId: String?
    let added: String?
    let categoryId: String?
    let customSid: String?
    let tvArchive: Int
    let directSource: String?
    let tvArchiveDuration: Int
    let num: Int?

    enum CodingKeys: String, CodingKey {
        case num, name, added
        case streamType = "stream_type"
        case streamId = "stream_id"
        case streamIcon = "stream_icon"
        case epgChannelId = "epg_channel_id"
        case categoryId = "category_id"
        case customSid = "custom_sid"
        case tvArchive = "tv_archive"
        case directSource = "direct_source"
        case tvArchiveDuration = "tv_archive_duration"
    }

    init(
        streamId: String,
        name: String,
        streamType: String? = "live",
        streamIcon: String? = nil,
        epgChannelId: String? = nil,
        added: String? = nil,
        categoryId: String? = nil,
        customSid: String? = nil,
        tvArchive: Int = 0,
        directSource: String? = nil,
        tvArchiveDuration: Int = 0,
        num: Int? = nil
    ) {
        self.streamId = streamId
        self.name = name
        self.streamType = streamType
        self.streamIcon = streamIcon
        self.epgChannelId = epgChannelId
        self.added = added
        self.categoryId = categoryId
        self.customSid = customSid
        self.tvArchive = tvArchive
        self.directSource = directSource
        self.tvArchiveDuration = tvArchiveDuration
        self.num = num
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.streamId = try c.decodeFlexibleString(forKey: .streamId)
        self.name = try c.decode(String.self, forKey: .name)
        self.streamType = try c.decodeFlexibleStringIfPresent(forKey: .streamType)
        self.streamIcon = try c.decodeOptionalURL(forKey: .streamIcon)
        self.epgChannelId = try c.decodeFlexibleStringIfPresent(forKey: .epgChannelId)
        self.added = try c.decodeFlexibleStringIfPresent(forKey: .added)
        self.categoryId = try c.decodeFlexibleStringIfPresent(forKey: .categoryId)
        self.customSid = try c.decodeFlexibleStringIfPresent(forKey: .customSid)
        self.tvArchive = (try c.decodeFlexibleIntIfPresent(forKey: .tvArchive)) ?? 0
        self.directSource = try c.decodeFlexibleStringIfPresent(forKey: .directSource)
        self.tvArchiveDuration = (try c.decodeFlexibleIntIfPresent(forKey: .tvArchiveDuration)) ?? 0
        self.num = try c.decodeFlexibleIntIfPresent(forKey: .num)
    }
}

// MARK: - VOD

struct XtreamVODStream: Decodable, Hashable, Sendable {
    let streamId: String
    let name: String
    let streamType: String?
    let streamIcon: String?
    let rating: String?
    let rating5based: Double?
    let added: String?
    let categoryId: String?
    let containerExtension: String?
    let customSid: String?
    let directSource: String?
    let num: Int?

    enum CodingKeys: String, CodingKey {
        case num, name, added, rating
        case streamId = "stream_id"
        case streamType = "stream_type"
        case streamIcon = "stream_icon"
        case rating5based = "rating_5based"
        case categoryId = "category_id"
        case containerExtension = "container_extension"
        case customSid = "custom_sid"
        case directSource = "direct_source"
    }

    init(
        streamId: String,
        name: String,
        streamType: String? = "movie",
        streamIcon: String? = nil,
        rating: String? = nil,
        rating5based: Double? = nil,
        added: String? = nil,
        categoryId: String? = nil,
        containerExtension: String? = nil,
        customSid: String? = nil,
        directSource: String? = nil,
        num: Int? = nil
    ) {
        self.streamId = streamId
        self.name = name
        self.streamType = streamType
        self.streamIcon = streamIcon
        self.rating = rating
        self.rating5based = rating5based
        self.added = added
        self.categoryId = categoryId
        self.containerExtension = containerExtension
        self.customSid = customSid
        self.directSource = directSource
        self.num = num
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.streamId = try c.decodeFlexibleString(forKey: .streamId)
        self.name = try c.decode(String.self, forKey: .name)
        self.streamType = try c.decodeFlexibleStringIfPresent(forKey: .streamType)
        self.streamIcon = try c.decodeOptionalURL(forKey: .streamIcon)
        self.rating = try c.decodeFlexibleStringIfPresent(forKey: .rating)
        self.rating5based = try c.decodeFlexibleDoubleIfPresent(forKey: .rating5based)
        self.added = try c.decodeFlexibleStringIfPresent(forKey: .added)
        self.categoryId = try c.decodeFlexibleStringIfPresent(forKey: .categoryId)
        self.containerExtension = try c.decodeFlexibleStringIfPresent(forKey: .containerExtension)
        self.customSid = try c.decodeFlexibleStringIfPresent(forKey: .customSid)
        self.directSource = try c.decodeFlexibleStringIfPresent(forKey: .directSource)
        self.num = try c.decodeFlexibleIntIfPresent(forKey: .num)
    }
}

// MARK: - Series

struct XtreamSeries: Decodable, Hashable, Sendable {
    let seriesId: String
    let name: String
    let cover: String?
    let plot: String?
    let cast: String?
    let director: String?
    let genre: String?
    let releaseDate: String?
    let lastModified: String?
    let rating: String?
    let rating5based: Double?
    let backdropPath: [String]?
    let youtubeTrailer: String?
    let episodeRunTime: String?
    let categoryId: String?
    let num: Int?

    enum CodingKeys: String, CodingKey {
        case name, cover, plot, cast, director, genre, rating, num
        case seriesId = "series_id"
        case releaseDate = "release_date"
        case lastModified = "last_modified"
        case rating5based = "rating_5based"
        case backdropPath = "backdrop_path"
        case youtubeTrailer = "youtube_trailer"
        case episodeRunTime = "episode_run_time"
        case categoryId = "category_id"
    }

    init(
        seriesId: String,
        name: String,
        cover: String? = nil,
        plot: String? = nil,
        cast: String? = nil,
        director: String? = nil,
        genre: String? = nil,
        releaseDate: String? = nil,
        lastModified: String? = nil,
        rating: String? = nil,
        rating5based: Double? = nil,
        backdropPath: [String]? = nil,
        youtubeTrailer: String? = nil,
        episodeRunTime: String? = nil,
        categoryId: String? = nil,
        num: Int? = nil
    ) {
        self.seriesId = seriesId
        self.name = name
        self.cover = cover
        self.plot = plot
        self.cast = cast
        self.director = director
        self.genre = genre
        self.releaseDate = releaseDate
        self.lastModified = lastModified
        self.rating = rating
        self.rating5based = rating5based
        self.backdropPath = backdropPath
        self.youtubeTrailer = youtubeTrailer
        self.episodeRunTime = episodeRunTime
        self.categoryId = categoryId
        self.num = num
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.seriesId = try c.decodeFlexibleString(forKey: .seriesId)
        self.name = try c.decode(String.self, forKey: .name)
        self.cover = try c.decodeOptionalURL(forKey: .cover)
        self.plot = try c.decodeFlexibleStringIfPresent(forKey: .plot)
        self.cast = try c.decodeFlexibleStringIfPresent(forKey: .cast)
        self.director = try c.decodeFlexibleStringIfPresent(forKey: .director)
        self.genre = try c.decodeFlexibleStringIfPresent(forKey: .genre)
        self.releaseDate = try c.decodeFlexibleStringIfPresent(forKey: .releaseDate)
        self.lastModified = try c.decodeFlexibleStringIfPresent(forKey: .lastModified)
        self.rating = try c.decodeFlexibleStringIfPresent(forKey: .rating)
        self.rating5based = try c.decodeFlexibleDoubleIfPresent(forKey: .rating5based)
        self.backdropPath = try c.decodeIfPresent([String].self, forKey: .backdropPath)
        self.youtubeTrailer = try c.decodeFlexibleStringIfPresent(forKey: .youtubeTrailer)
        self.episodeRunTime = try c.decodeFlexibleStringIfPresent(forKey: .episodeRunTime)
        self.categoryId = try c.decodeFlexibleStringIfPresent(forKey: .categoryId)
        self.num = try c.decodeFlexibleIntIfPresent(forKey: .num)
    }
}
