import Foundation
import XCTest
@testable import HyperNotchCore

final class UpdateReleaseTests: XCTestCase {
    private let zip = "HyperNotch-macOS.zip"
    private let sha = String(repeating: "ab", count: 32)

    private func release(tag: String = "v1.10.0", name: String = "HyperNotch-macOS.zip",
                         state: String = "uploaded", url: String? = nil, digest: String? = nil,
                         prerelease: Bool = false, current: String = "1.9.0") throws -> UpdateRelease? {
        let base = "https://github.com/qawwali6969/HyperNotch/releases/download/\(tag)"
        let metadata: [String: Any] = [
            "tag_name": tag, "body": "What's new", "draft": false, "prerelease": prerelease,
            "assets": [
                ["name": "Other.zip", "size": 1, "state": "uploaded", "browser_download_url": "\(base)/Other.zip"],
                ["name": name, "size": 2026, "state": state, "digest": digest ?? "sha256:\(sha)",
                 "browser_download_url": url ?? "\(base)/\(name)"]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: metadata)
        return try UpdateRelease.available(in: data, current: current)
    }

    func testFindsTheApplicationZIPByExactNameWithNumericVersionOrder() throws {
        let candidate = try XCTUnwrap(release())
        XCTAssertEqual(candidate.url.lastPathComponent, zip)
        XCTAssertEqual(candidate.version, "1.10.0")
        XCTAssertEqual(candidate.notes, "What's new")
        XCTAssertEqual(candidate.size, 2026)
        XCTAssertEqual(candidate.sha256, sha)
        XCTAssertNil(try release(current: "1.10.0"))
        XCTAssertNil(try release(current: "2.0.0"))
    }

    func testRejectsIncompleteReleasesRatherThanSayingUpToDate() {
        XCTAssertThrowsError(try release(name: "Legacy.zip"))
        XCTAssertThrowsError(try release(state: "starter"))
        XCTAssertThrowsError(try release(url: "https://example.org/\(zip)"))
        XCTAssertThrowsError(try release(digest: "sha256:"))
        XCTAssertThrowsError(try release(digest: "sha256:" + String(repeating: "z", count: 64)))
    }

    func testOnlyAcceptsStableVersionTags() {
        XCTAssertThrowsError(try release(tag: "v1.10.0-rc"))
        XCTAssertThrowsError(try release(tag: "v1..0"))
        XCTAssertThrowsError(try release(prerelease: true))
    }
}
