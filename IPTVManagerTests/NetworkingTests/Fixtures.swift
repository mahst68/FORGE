import Foundation

final class FixturesAnchor {}

enum FixtureError: Error, CustomStringConvertible {
    case notFound(String)

    var description: String {
        switch self {
        case .notFound(let name): "Fixture not found: \(name)"
        }
    }
}

enum Fixtures {
    static func data(_ name: String, ext: String = "json") throws -> Data {
        try Data(contentsOf: url(name, ext: ext))
    }

    static func url(_ name: String, ext: String = "json") throws -> URL {
        let bundle = Bundle(for: FixturesAnchor.self)
        if let url = bundle.url(forResource: name, withExtension: ext) {
            return url
        }
        if let url = bundle.url(forResource: name, withExtension: ext, subdirectory: "Fixtures") {
            return url
        }
        throw FixtureError.notFound("\(name).\(ext)")
    }
}
