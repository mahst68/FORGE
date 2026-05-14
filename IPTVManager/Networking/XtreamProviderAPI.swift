import Foundation

protocol XtreamProviderAPI: Sendable {
    func authenticate() async throws -> XtreamUserInfo
    func getLiveCategories() async throws -> [XtreamCategory]
    func getLiveStreams(categoryID: String?) async throws -> [XtreamLiveStream]
    func getVODCategories() async throws -> [XtreamCategory]
    func getVODStreams(categoryID: String?) async throws -> [XtreamVODStream]
    func getSeriesCategories() async throws -> [XtreamCategory]
    func getSeries(categoryID: String?) async throws -> [XtreamSeries]
}

extension XtreamClient: XtreamProviderAPI {}

typealias XtreamClientFactory = @Sendable (XtreamCredentials) -> any XtreamProviderAPI

enum XtreamClientFactories {
    static let `default`: XtreamClientFactory = { credentials in
        XtreamClient(credentials: credentials)
    }
}
