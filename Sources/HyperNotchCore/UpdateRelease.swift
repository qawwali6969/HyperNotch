import Foundation

/// Contract shared with the packaged GitHub release. Never fall back to the first ZIP.
package struct UpdateRelease: Sendable {
    package static let latest = URL(string: "https://api.github.com/repos/qawwali6969/HyperNotch/releases/latest")!
    package static let archiveName = "HyperNotch-macOS.zip"

    package let version: String
    package let notes: String
    package let url: URL
    package let size: Int64
    package let sha256: String

    private struct Metadata: Decodable {
        let tag_name: String
        let body: String?
        let prerelease: Bool
        let draft: Bool
        let assets: [Asset]

        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
            let size: Int64
            let state: String
            let digest: String?
        }
    }

    package enum Invalid: Error { case version, asset, checksum }

    /// nil is a genuine no-update result; a missing or incomplete asset is an error.
    package static func available(in data: Data, current: String) throws -> UpdateRelease? {
        let metadata = try JSONDecoder().decode(Metadata.self, from: data)
        let tag = metadata.tag_name
        guard !metadata.draft, !metadata.prerelease, tag.hasPrefix("v") else {
            throw Invalid.version
        }
        let version = String(tag.dropFirst())
        let local = try components(current)
        let remote = try components(version)
        guard local.lexicographicallyPrecedes(remote) else { return nil }

        let assets = metadata.assets.filter { $0.name == archiveName }
        let urlString = "https://github.com/qawwali6969/HyperNotch/releases/download/\(tag)/\(archiveName)"
        guard assets.count == 1, let asset = assets.first, asset.state == "uploaded",
              asset.size > 0, asset.browser_download_url == urlString,
              let url = URL(string: urlString) else { throw Invalid.asset }
        guard let digest = asset.digest, digest.hasPrefix("sha256:"),
              digest.utf8.count == 71,
              digest.dropFirst(7).allSatisfy({ $0.isASCII && $0.isHexDigit }) else {
            throw Invalid.checksum
        }
        return UpdateRelease(version: version, notes: metadata.body ?? "", url: url,
                             size: asset.size, sha256: digest.dropFirst(7).lowercased())
    }

    private static func components(_ version: String) throws -> [Int] {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { throw Invalid.version }
        return try parts.map {
            guard let number = Int($0), number >= 0, String(number) == $0 else {
                throw Invalid.version
            }
            return number
        }
    }
}
