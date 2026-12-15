import CryptoKit
import Darwin
import Foundation
import HyperNotchCore

enum AppUpdate {
    enum Failure: Error {
        case location, download, checksum, extraction, bundle, signature, swap, launch
        case recovery(URL)
    }

    /// Both the download and the GitHub digest come from one provider. An ad-hoc
    /// signature verifies integrity, not the identity of a Developer ID publisher.
    static func verify(_ archive: URL, release: UpdateRelease) throws {
        // URL resource values can cache an earlier size after the file changes.
        let attributes = try FileManager.default.attributesOfItem(atPath: archive.path)
        guard let size = attributes[.size] as? NSNumber, size.int64Value == release.size else {
            throw Failure.download
        }
        let bytes = try Data(contentsOf: archive, options: .mappedIfSafe)
        guard Int64(bytes.count) == release.size else { throw Failure.download }
        let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        guard digest == release.sha256 else { throw Failure.checksum }
    }

    static func extract(_ archive: URL, into stage: URL, release: UpdateRelease) throws -> URL {
        try verify(archive, release: release)
        try run("/usr/bin/ditto", ["-x", "-k", archive.path, stage.path], failure: .extraction)
        let app = stage.appendingPathComponent("HyperNotch.app", isDirectory: true)
        let binary = app.appendingPathComponent("Contents/MacOS/HyperNotch")
        let plist = app.appendingPathComponent("Contents/Info.plist")
        let root = stage.resolvingSymlinksInPath().appendingPathComponent("HyperNotch.app").path
        guard app.resolvingSymlinksInPath().path == root,
              binary.resolvingSymlinksInPath().path == root + "/Contents/MacOS/HyperNotch",
              plist.resolvingSymlinksInPath().path == root + "/Contents/Info.plist",
              FileManager.default.isExecutableFile(atPath: binary.path),
              let bundle = Bundle(url: app), bundle.bundleIdentifier == "dev.hypernotch.app",
              bundle.infoDictionary?["CFBundleExecutable"] as? String == "HyperNotch",
              bundle.infoDictionary?["CFBundlePackageType"] as? String == "APPL",
              bundle.infoDictionary?["CFBundleShortVersionString"] as? String == release.version else {
            throw Failure.bundle
        }
        #if arch(arm64)
        let architecture = CPU_TYPE_ARM64
        #else
        let architecture = CPU_TYPE_X86_64
        #endif
        guard bundle.executableArchitectures?.contains(NSNumber(value: architecture)) == true else {
            throw Failure.bundle
        }
        try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path], failure: .signature)
        return app
    }

    private static func run(_ path: String, _ args: [String], failure: Failure) throws {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = args
        try task.run()
        task.waitUntilExit()
        guard task.terminationReason == .exit, task.terminationStatus == 0 else { throw failure }
    }

    /// Use a private directory on the destination volume. Until a successful
    /// launch the previous app is always present, either in place or in stage.
    static func install(archive: URL, release: UpdateRelease, at target: URL,
                        launch: @MainActor (URL) async throws -> Void) async throws {
        let fm = FileManager.default
        let stage = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask,
                               appropriateFor: target, create: true)
        var preserveBackup = false
        defer { if !preserveBackup { try? fm.removeItem(at: stage) } }

        let replacement = try extract(archive, into: stage, release: release)
        try Task.checkCancellation()
        try exchange(target, replacement)
        do {
            try await launch(target)
        } catch {
            do {
                try exchange(target, replacement)
            } catch {
                preserveBackup = true
                throw Failure.recovery(replacement)
            }
            throw Failure.launch
        }
    }

    private static func exchange(_ a: URL, _ b: URL) throws {
        // Atomic exchange on APFS. Unsupported volumes fail without deleting anything.
        guard renamex_np(a.path, b.path, UInt32(RENAME_SWAP)) == 0 else { throw Failure.swap }
    }
}
