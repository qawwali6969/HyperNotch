import CryptoKit
import Foundation
import HyperNotchCore
import XCTest
@testable import HyperNotch

final class UpdateTests: XCTestCase {
    private func release(for bytes: Data, version: String) throws -> UpdateRelease {
        let sha = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let base = "https://github.com/qawwali6969/HyperNotch/releases/download/v\(version)"
        let metadata: [String: Any] = [
            "tag_name": "v\(version)", "prerelease": false, "draft": false,
            "assets": [["name": UpdateRelease.archiveName, "state": "uploaded",
                        "size": bytes.count, "digest": "sha256:\(sha)",
                        "browser_download_url": "\(base)/\(UpdateRelease.archiveName)"]]
        ]
        let data = try JSONSerialization.data(withJSONObject: metadata)
        return try XCTUnwrap(UpdateRelease.available(in: data, current: "0.0.0"))
    }

    func testChecksLengthAndDigestBeforeExtraction() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let data = Data("sample data".utf8)
        let expected = try release(for: data, version: "1.0.0")
        try data.write(to: file)
        XCTAssertNoThrow(try AppUpdate.verify(file, release: expected))
        try Data("sample text".utf8).write(to: file)
        XCTAssertThrowsError(try AppUpdate.verify(file, release: expected)) {
            guard case AppUpdate.Failure.checksum = $0 else { return XCTFail("Expected checksum error") }
        }
        try Data("partial".utf8).write(to: file)
        XCTAssertThrowsError(try AppUpdate.verify(file, release: expected)) {
            guard case AppUpdate.Failure.download = $0 else { return XCTFail("Expected size error") }
        }
    }

    /// CI supplies an ad-hoc signed fixture. Nothing in /Applications is opened,
    /// replaced or launched: only the final Launch Services call is substituted.
    func testPackagedUpdateRollsBackOnLaunchFailureAndInstallsOnSuccess() async throws {
        guard let path = ProcessInfo.processInfo.environment["HYPERNOTCH_TEST_ARCHIVE"] else {
            throw XCTSkip("Run with the packaged CI ZIP to check the macOS install transaction.")
        }
        let archive = URL(fileURLWithPath: path)
        let info = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Info.plist")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: info),
                                                               options: [], format: nil) as? [String: Any]
        let version = try XCTUnwrap(plist?["CFBundleShortVersionString"] as? String)
        let bytes = try Data(contentsOf: archive)
        let expected = try release(for: bytes, version: version)
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let target = root.appendingPathComponent("HyperNotch.app", isDirectory: true)
        let marker = target.appendingPathComponent("previous")
        try fm.createDirectory(at: target, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        try Data("previous".utf8).write(to: marker)

        do {
            let wrong = try release(for: bytes, version: "99.99.99")
            try await AppUpdate.install(archive: archive, release: wrong, at: target) { _ in
                XCTFail("Mismatched version must not reach launch")
            }
            XCTFail("Mismatched version must fail")
        } catch AppUpdate.Failure.bundle {}
        XCTAssertTrue(fm.fileExists(atPath: marker.path))

        do {
            try await AppUpdate.install(archive: archive, release: expected, at: target) { app in
                XCTAssertFalse(fm.fileExists(atPath: marker.path))
                XCTAssertTrue(fm.isExecutableFile(atPath: app.appendingPathComponent("Contents/MacOS/HyperNotch").path))
                throw CocoaError(.userCancelled)
            }
            XCTFail("Launch failure must propagate")
        } catch AppUpdate.Failure.launch {}
        XCTAssertEqual(try Data(contentsOf: marker), Data("previous".utf8))

        try await AppUpdate.install(archive: archive, release: expected, at: target) { app in
            XCTAssertEqual(app, target)
        }
        XCTAssertFalse(fm.fileExists(atPath: marker.path))
        XCTAssertTrue(fm.isExecutableFile(atPath: target.appendingPathComponent("Contents/MacOS/HyperNotch").path))
    }
}
