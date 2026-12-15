import Foundation
import XCTest
import HyperNotchCore

final class QuotaEvidenceTests: XCTestCase {
    func testConnectionDoesNotImplyUnusedQuota() {
        XCTAssertNil(QuotaEvidence.remaining(used: nil, remaining: nil))
        XCTAssertNil(QuotaEvidence.remaining(used: .infinity, remaining: nil))
        XCTAssertNil(QuotaEvidence.remaining(used: nil, remaining: 101))
        XCTAssertEqual(QuotaEvidence.remaining(used: 57, remaining: nil), 43)
        XCTAssertEqual(QuotaEvidence.remaining(used: nil, remaining: 0), 0)
    }

    func testOnlyExplicitFutureDatesCanScheduleAlarms() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(QuotaEvidence.earliestReset([], now: now))
        XCTAssertNil(QuotaEvidence.earliestReset([now, now.addingTimeInterval(-1)], now: now))
        let first = now.addingTimeInterval(44)
        XCTAssertEqual(QuotaEvidence.earliestReset([now, now.addingTimeInterval(55), first], now: now), first)
        XCTAssertNil(QuotaEvidence.resetDate("Pacific"))
        XCTAssertNil(QuotaEvidence.resetDate("11:15"))
        XCTAssertNil(QuotaEvidence.resetDate("PT"))
        XCTAssertNil(QuotaEvidence.resetDate("NaN"))
    }

    func testParseResetKeepsFullDateAndTimeZone() {
        let instant = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(QuotaEvidence.resetDate(1_800_000_000), instant)
        XCTAssertEqual(QuotaEvidence.resetDate("1800000000000"), instant)
        XCTAssertEqual(QuotaEvidence.resetDate("2027-01-15T17:00:00+09:00"), instant)
        XCTAssertEqual(QuotaEvidence.resetDate("2027-01-15T08:00:00.000Z"), instant)
        XCTAssertEqual(QuotaEvidence.resetDate("2027-01-15 08:00:00"), instant)
    }

    func testIncompleteWindowDoesNotProduceZeroOrFull() {
        XCTAssertNil(QuotaEvidence.window(limit: 400, consumed: nil, remaining: nil, usedPercent: nil))
        XCTAssertNil(QuotaEvidence.window(limit: 0, consumed: nil, remaining: nil, usedPercent: nil))
        XCTAssertEqual(QuotaEvidence.window(limit: 400, consumed: 100, remaining: nil, usedPercent: nil)?.percent, 75)
        XCTAssertEqual(QuotaEvidence.window(limit: 400, consumed: nil, remaining: 0, usedPercent: nil)?.percent, 0)
        XCTAssertEqual(QuotaEvidence.window(limit: nil, consumed: nil, remaining: nil, usedPercent: 44)?.percent, 56)
        XCTAssertNil(QuotaEvidence.fraction(nil))
        XCTAssertNil(QuotaEvidence.fraction("NaN"))
        XCTAssertNil(QuotaEvidence.fraction("1.5"))
        XCTAssertEqual(QuotaEvidence.fraction("0.25"), 0.25)
    }
}
