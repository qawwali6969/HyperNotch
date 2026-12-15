import Foundation
import XCTest
@testable import HyperNotchCore

final class DashboardScopeTests: XCTestCase {
    func testEquivalentOriginsKeepTheSameKey() throws {
        let team = try XCTUnwrap(DashboardScope(profileID: "one", baseURL: "Metrics.example.org/"))
        let same = try XCTUnwrap(DashboardScope(profileID: "one", baseURL: "https://metrics.example.org:443"))
        XCTAssertNotNil(team.keychainKey)
        XCTAssertEqual(team.keychainKey, same.keychainKey)
        XCTAssertEqual(team.endpoint("/stats")?.path, "/stats")
    }

    func testDistinctProfilesAndOriginsAreIsolated() throws {
        let original = try XCTUnwrap(DashboardScope(profileID: "one", baseURL: "https://one.example.org"))
        for (id, base) in [("two", "one.example.org"), ("one", "two.example.org"), ("one", "one.example.org:8443")] {
            let other = try XCTUnwrap(DashboardScope(profileID: id, baseURL: base))
            XCTAssertNotEqual(original.keychainKey, other.keychainKey)
        }
    }

    func testOnlyLocalMetricsCanUseHTTPAndNeverWithManualAuth() throws {
        let local = try XCTUnwrap(DashboardScope(profileID: "local", baseURL: "http://localhost:8080"))
        XCTAssertNil(local.keychainKey)
        XCTAssertNotNil(local.endpoint("stats"))
        XCTAssertNil(DashboardScope(profileID: "remote", baseURL: "http://metrics.example.org"))
        XCTAssertNil(DashboardScope(profileID: "default", baseURL: "https://example.com"))
    }

    func testDomainPathAndExpiryAreRespected() throws {
        let report = try XCTUnwrap(URL(string: "https://metrics.example.org/data/report"))
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(DashboardScope.accepts(domain: ".example.org", path: "/data", expires: nil, for: report, now: now))
        XCTAssertTrue(DashboardScope.accepts(domain: "metrics.example.org", path: "/", expires: now.addingTimeInterval(5), for: report, now: now))
        XCTAssertFalse(DashboardScope.accepts(domain: "example.org", path: "/", expires: nil, for: report, now: now))
        XCTAssertFalse(DashboardScope.accepts(domain: ".example.org", path: "/reports", expires: nil, for: report, now: now))
        XCTAssertFalse(DashboardScope.accepts(domain: ".example.org", path: "/", expires: now, for: report, now: now))
    }
}
