import Foundation

final class FixturesAnchor {}

enum FixtureError: Error, CustomStringConvertible {
    case notFound(String)

    var description: String {
        switch self {
        case .notFound(let name): "Fixture not found: \(name).json"
        }
    }
}

enum Fixtures {
    static func data(_ name: String) throws -> Data {
        let bundle = Bundle(for: FixturesAnchor.self)
        if let url = bundle.url(forResource: name, withExtension: "json") {
            return try Data(contentsOf: url)
        }
        if let url = bundle.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") {
            return try Data(contentsOf: url)
        }
        throw FixtureError.notFound(name)
    }
}
