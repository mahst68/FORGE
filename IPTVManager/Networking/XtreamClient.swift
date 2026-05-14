import Foundation

// MARK: - Credentials

struct XtreamCredentials: Hashable, Sendable {
    let host: String
    let port: Int
    let username: String
    let password: String

    var baseURL: URL {
        var components = URLComponents()
        components.scheme = "http"
        components.host = host
        components.port = port
        guard let url = components.url else {
            preconditionFailure("Invalid Xtream credentials: cannot build base URL from host=\(host) port=\(port)")
        }
        return url
    }
}

// MARK: - Errors

enum XtreamError: Error, Sendable {
    case authenticationFailed(message: String?)
    case invalidResponse
    case httpError(statusCode: Int)
    case decodingFailed(any Error)
}

// MARK: - M3U output type

enum M3UType: String, Sendable, CaseIterable {
    case m3u
    case m3uPlus = "m3u_plus"
}

enum M3UOutput: String, Sendable, CaseIterable {
    case ts
    case mpegts
    case hls
}

// MARK: - Default session

extension URLSession {
    static let xtreamDefault: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()
}

// MARK: - Client

actor XtreamClient {
    nonisolated let credentials: XtreamCredentials
    private let session: URLSession
    private let decoder: JSONDecoder

    init(credentials: XtreamCredentials, session: URLSession = .xtreamDefault) {
        self.credentials = credentials
        self.session = session
        self.decoder = JSONDecoder()
    }

    // MARK: Player API

    func authenticate() async throws -> XtreamUserInfo {
        let data = try await fetch(playerAPIURL(action: nil))
        let response: XtreamAuthResponse
        do {
            response = try decoder.decode(XtreamAuthResponse.self, from: data)
        } catch {
            throw XtreamError.decodingFailed(error)
        }
        guard response.userInfo.auth == 1 else {
            throw XtreamError.authenticationFailed(message: response.userInfo.message)
        }
        return response.userInfo
    }

    func getLiveCategories() async throws -> [XtreamCategory] {
        try await getList(action: "get_live_categories")
    }

    func getLiveStreams(categoryID: String? = nil) async throws -> [XtreamLiveStream] {
        try await getList(action: "get_live_streams", categoryID: categoryID)
    }

    func getVODCategories() async throws -> [XtreamCategory] {
        try await getList(action: "get_vod_categories")
    }

    func getVODStreams(categoryID: String? = nil) async throws -> [XtreamVODStream] {
        try await getList(action: "get_vod_streams", categoryID: categoryID)
    }

    func getSeriesCategories() async throws -> [XtreamCategory] {
        try await getList(action: "get_series_categories")
    }

    func getSeries(categoryID: String? = nil) async throws -> [XtreamSeries] {
        try await getList(action: "get_series", categoryID: categoryID)
    }

    // MARK: Output URL helpers

    nonisolated func xmltvURL() -> URL {
        var components = baseComponents(path: "xmltv.php")
        components.queryItems = credentialQueryItems()
        guard let url = components.url else {
            preconditionFailure("Failed to build XMLTV URL")
        }
        return url
    }

    nonisolated func m3uURL(type: M3UType = .m3uPlus, output: M3UOutput = .ts) -> URL {
        var components = baseComponents(path: "get.php")
        var items = credentialQueryItems()
        items.append(URLQueryItem(name: "type", value: type.rawValue))
        items.append(URLQueryItem(name: "output", value: output.rawValue))
        components.queryItems = items
        guard let url = components.url else {
            preconditionFailure("Failed to build M3U URL")
        }
        return url
    }

    // MARK: Internals

    private func getList<T: Decodable>(action: String, categoryID: String? = nil) async throws -> [T] {
        let url = playerAPIURL(action: action, categoryID: categoryID)
        let data = try await fetch(url)
        do {
            return try decoder.decode([T].self, from: data)
        } catch {
            throw XtreamError.decodingFailed(error)
        }
    }

    private func fetch(_ url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else {
            throw XtreamError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw XtreamError.httpError(statusCode: http.statusCode)
        }
        return data
    }

    nonisolated private func playerAPIURL(action: String?, categoryID: String? = nil) -> URL {
        var components = baseComponents(path: "player_api.php")
        var items = credentialQueryItems()
        if let action {
            items.append(URLQueryItem(name: "action", value: action))
        }
        if let categoryID {
            items.append(URLQueryItem(name: "category_id", value: categoryID))
        }
        components.queryItems = items
        guard let url = components.url else {
            preconditionFailure("Failed to build player_api URL")
        }
        return url
    }

    nonisolated private func baseComponents(path: String) -> URLComponents {
        let baseURL = credentials.baseURL.appendingPathComponent(path)
        guard let components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            preconditionFailure("Failed to build URL components for \(path)")
        }
        return components
    }

    nonisolated private func credentialQueryItems() -> [URLQueryItem] {
        [
            URLQueryItem(name: "username", value: credentials.username),
            URLQueryItem(name: "password", value: credentials.password),
        ]
    }
}
