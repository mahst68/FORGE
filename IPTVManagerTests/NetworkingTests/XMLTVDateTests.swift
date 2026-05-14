import Testing
import Foundation
@testable import IPTVManager

@Suite("XMLTVDate")
struct XMLTVDateTests {

    private func utc(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        var c = DateComponents()
        c.year = y; c.month = mo; c.day = d; c.hour = h; c.minute = mi; c.second = s
        c.timeZone = TimeZone(secondsFromGMT: 0)
        return cal.date(from: c)!
    }

    @Test("UTC with explicit +0000")
    func utcExplicit() {
        let date = XMLTVDate.parse("20260512183000 +0000")
        #expect(date == utc(2026, 5, 12, 18, 30, 0))
    }

    @Test("missing timezone defaults to UTC")
    func missingTimezone() {
        let date = XMLTVDate.parse("20260512183000")
        #expect(date == utc(2026, 5, 12, 18, 30, 0))
    }

    @Test("negative timezone shifts to UTC correctly")
    func negativeTimezone() {
        let date = XMLTVDate.parse("20260512183000 -0500")
        #expect(date == utc(2026, 5, 12, 23, 30, 0))
    }

    @Test("colon-separated timezone is accepted")
    func colonTimezone() {
        let date = XMLTVDate.parse("20260512183000 +05:30")
        #expect(date == utc(2026, 5, 12, 13, 0, 0))
    }

    @Test("Z / UTC / GMT timezone aliases")
    func zUTCGMT() {
        #expect(XMLTVDate.parse("20260512183000 Z") == utc(2026, 5, 12, 18, 30, 0))
        #expect(XMLTVDate.parse("20260512183000 UTC") == utc(2026, 5, 12, 18, 30, 0))
        #expect(XMLTVDate.parse("20260512183000 GMT") == utc(2026, 5, 12, 18, 30, 0))
    }

    @Test("missing seconds defaults to :00")
    func missingSeconds() {
        let date = XMLTVDate.parse("202605121830 +0000")
        #expect(date == utc(2026, 5, 12, 18, 30, 0))
    }

    @Test("date-only string parses at midnight UTC")
    func dateOnly() {
        let date = XMLTVDate.parse("20260512")
        #expect(date == utc(2026, 5, 12, 0, 0, 0))
    }

    @Test("malformed strings return nil instead of throwing")
    func malformed() {
        #expect(XMLTVDate.parse("") == nil)
        #expect(XMLTVDate.parse("NOT_A_DATE") == nil)
        #expect(XMLTVDate.parse("20261312183000 +0000") == nil) // month 13
        #expect(XMLTVDate.parse("20260512256000 +0000") == nil) // hour 25
        #expect(XMLTVDate.parse("20260512183000 +abcd") == nil)
        #expect(XMLTVDate.parse("abcd0512183000 +0000") == nil)
    }
}
