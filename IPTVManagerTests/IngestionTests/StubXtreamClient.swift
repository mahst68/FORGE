import Foundation
@testable import IPTVManager

final class StubXtreamClient: XtreamProviderAPI, @unchecked Sendable {
    let userInfo: XtreamUserInfo
    let liveCategories: [XtreamCategory]
    let liveStreams: [XtreamLiveStream]
    let vodCategories: [XtreamCategory]
    let vodStreams: [XtreamVODStream]
    let seriesCategories: [XtreamCategory]
    let series: [XtreamSeries]

    init(
        userInfo: XtreamUserInfo = XtreamUserInfo(auth: 1),
        liveCategories: [XtreamCategory] = [],
        liveStreams: [XtreamLiveStream] = [],
        vodCategories: [XtreamCategory] = [],
        vodStreams: [XtreamVODStream] = [],
        seriesCategories: [XtreamCategory] = [],
        series: [XtreamSeries] = []
    ) {
        self.userInfo = userInfo
        self.liveCategories = liveCategories
        self.liveStreams = liveStreams
        self.vodCategories = vodCategories
        self.vodStreams = vodStreams
        self.seriesCategories = seriesCategories
        self.series = series
    }

    func authenticate() async throws -> XtreamUserInfo {
        guard userInfo.auth == 1 else {
            throw XtreamError.authenticationFailed(message: userInfo.message)
        }
        return userInfo
    }

    func getLiveCategories() async throws -> [XtreamCategory] { liveCategories }
    func getLiveStreams(categoryID: String?) async throws -> [XtreamLiveStream] { liveStreams }
    func getVODCategories() async throws -> [XtreamCategory] { vodCategories }
    func getVODStreams(categoryID: String?) async throws -> [XtreamVODStream] { vodStreams }
    func getSeriesCategories() async throws -> [XtreamCategory] { seriesCategories }
    func getSeries(categoryID: String?) async throws -> [XtreamSeries] { series }
}
