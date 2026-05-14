import Foundation

// MARK: - Event types

struct XMLTVChannel: Hashable, Sendable {
    let id: String
    let displayName: String
    let iconURL: String?
}

struct XMLTVProgram: Hashable, Sendable {
    let channelId: String
    let title: String
    let description: String?
    let start: Date
    let stop: Date
    let category: String?
}

enum XMLTVEvent: Hashable, Sendable {
    case channel(XMLTVChannel)
    case program(XMLTVProgram)
}

enum XMLTVParserError: Error, Sendable {
    case cannotOpenFile(URL)
}

// MARK: - Parser

enum XMLTVParser {
    static func parse(contentsOf url: URL) -> AsyncThrowingStream<XMLTVEvent, any Error> {
        AsyncThrowingStream(bufferingPolicy: .unbounded) { continuation in
            let work = ParseWork(continuation: continuation)
            let task = Task.detached(priority: .utility) {
                guard let parser = XMLParser(contentsOf: url) else {
                    continuation.finish(throwing: XMLTVParserError.cannotOpenFile(url))
                    return
                }
                work.run(parser: parser)
            }
            continuation.onTermination = { _ in
                work.cancel()
                task.cancel()
            }
        }
    }

    static func parse(data: Data) -> AsyncThrowingStream<XMLTVEvent, any Error> {
        AsyncThrowingStream(bufferingPolicy: .unbounded) { continuation in
            let work = ParseWork(continuation: continuation)
            let task = Task.detached(priority: .utility) {
                work.run(parser: XMLParser(data: data))
            }
            continuation.onTermination = { _ in
                work.cancel()
                task.cancel()
            }
        }
    }
}

// MARK: - Internals

private final class ParseWork: @unchecked Sendable {
    private let continuation: AsyncThrowingStream<XMLTVEvent, any Error>.Continuation
    private let lock = NSLock()
    private var parser: XMLParser?

    init(continuation: AsyncThrowingStream<XMLTVEvent, any Error>.Continuation) {
        self.continuation = continuation
    }

    func run(parser: XMLParser) {
        lock.lock()
        self.parser = parser
        lock.unlock()

        parser.shouldProcessNamespaces = false
        let delegate = XMLTVDelegate(continuation: continuation)
        parser.delegate = delegate

        let success = parser.parse()
        if !success, let error = parser.parserError {
            continuation.finish(throwing: error)
        } else {
            continuation.finish()
        }
        _ = delegate // keep alive until parse returns
    }

    func cancel() {
        lock.lock()
        parser?.abortParsing()
        lock.unlock()
    }
}

private final class XMLTVDelegate: NSObject, XMLParserDelegate {
    private let continuation: AsyncThrowingStream<XMLTVEvent, any Error>.Continuation

    private var inChannel = false
    private var currentChannelId: String?
    private var currentChannelDisplayName: String?
    private var currentChannelIconSrc: String?

    private var inProgram = false
    private var currentProgramChannel: String?
    private var currentProgramStart: String?
    private var currentProgramStop: String?
    private var currentProgramTitle: String?
    private var currentProgramDesc: String?
    private var currentProgramCategory: String?

    private var currentText = ""

    init(continuation: AsyncThrowingStream<XMLTVEvent, any Error>.Continuation) {
        self.continuation = continuation
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        switch elementName {
        case "channel":
            inChannel = true
            currentChannelId = attributeDict["id"]
            currentChannelDisplayName = nil
            currentChannelIconSrc = nil
        case "programme":
            inProgram = true
            currentProgramChannel = attributeDict["channel"]
            currentProgramStart = attributeDict["start"]
            currentProgramStop = attributeDict["stop"]
            currentProgramTitle = nil
            currentProgramDesc = nil
            currentProgramCategory = nil
        case "display-name", "title", "desc", "category":
            currentText = ""
        case "icon" where inChannel:
            if currentChannelIconSrc == nil {
                currentChannelIconSrc = attributeDict["src"]
            }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        switch elementName {
        case "display-name" where inChannel:
            if currentChannelDisplayName == nil {
                currentChannelDisplayName = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            currentText = ""
        case "title" where inProgram:
            if currentProgramTitle == nil {
                currentProgramTitle = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            currentText = ""
        case "desc" where inProgram:
            if currentProgramDesc == nil {
                currentProgramDesc = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            currentText = ""
        case "category" where inProgram:
            if currentProgramCategory == nil {
                currentProgramCategory = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            currentText = ""
        case "channel":
            if let id = currentChannelId, !id.isEmpty {
                let channel = XMLTVChannel(
                    id: id,
                    displayName: currentChannelDisplayName ?? id,
                    iconURL: currentChannelIconSrc
                )
                continuation.yield(.channel(channel))
            }
            inChannel = false
            currentChannelId = nil
            currentChannelDisplayName = nil
            currentChannelIconSrc = nil
        case "programme":
            if let channel = currentProgramChannel, !channel.isEmpty,
               let startStr = currentProgramStart,
               let stopStr = currentProgramStop,
               let start = XMLTVDate.parse(startStr),
               let stop = XMLTVDate.parse(stopStr) {
                let program = XMLTVProgram(
                    channelId: channel,
                    title: currentProgramTitle ?? "",
                    description: currentProgramDesc?.isEmpty == false ? currentProgramDesc : nil,
                    start: start,
                    stop: stop,
                    category: currentProgramCategory?.isEmpty == false ? currentProgramCategory : nil
                )
                continuation.yield(.program(program))
            }
            // Malformed programmes (bad dates, missing channel, etc.) are skipped silently
            // rather than aborting the whole stream.
            inProgram = false
            currentProgramChannel = nil
            currentProgramStart = nil
            currentProgramStop = nil
            currentProgramTitle = nil
            currentProgramDesc = nil
            currentProgramCategory = nil
        default:
            break
        }
    }
}

// MARK: - Date parsing

enum XMLTVDate {
    /// XMLTV dates are `YYYYMMDDHHMMSS ±ZZZZ`, optionally without seconds or
    /// without a timezone (assume UTC). ISO8601DateFormatter doesn't handle
    /// this — the timezone has no colon, and seconds may be omitted.
    static func parse(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let split = trimmed.split(separator: " ", maxSplits: 1)
        let datePart = String(split[0])
        let tzPart: String? = split.count > 1 ? String(split[1]).trimmingCharacters(in: .whitespaces) : nil

        let digits = Array(datePart)
        guard digits.count >= 8, digits.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }

        guard let year = Int(String(digits[0..<4])),
              let month = Int(String(digits[4..<6])),
              let day = Int(String(digits[6..<8]))
        else { return nil }

        var hour = 0
        var minute = 0
        var second = 0
        if digits.count >= 10, let h = Int(String(digits[8..<10])) { hour = h }
        if digits.count >= 12, let m = Int(String(digits[10..<12])) { minute = m }
        if digits.count >= 14, let s = Int(String(digits[12..<14])) { second = s }

        guard (1..<10_000).contains(year),
              (1...12).contains(month),
              (1...31).contains(day),
              (0..<24).contains(hour),
              (0..<60).contains(minute),
              (0..<60).contains(second)
        else { return nil }

        let tzSeconds: Int
        if let tzPart, !tzPart.isEmpty {
            guard let parsed = parseTimezone(tzPart) else { return nil }
            tzSeconds = parsed
        } else {
            tzSeconds = 0
        }

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        components.timeZone = TimeZone(secondsFromGMT: tzSeconds)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: components)
    }

    private static func parseTimezone(_ s: String) -> Int? {
        let upper = s.uppercased()
        if upper == "Z" || upper == "UTC" || upper == "GMT" { return 0 }

        var sign = 1
        var body = s
        if body.first == "+" {
            sign = 1
            body = String(body.dropFirst())
        } else if body.first == "-" {
            sign = -1
            body = String(body.dropFirst())
        }
        body = body.replacingOccurrences(of: ":", with: "")
        guard body.count == 4, body.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }
        let chars = Array(body)
        guard let hh = Int(String(chars[0..<2])),
              let mm = Int(String(chars[2..<4]))
        else { return nil }
        return sign * (hh * 3600 + mm * 60)
    }
}
