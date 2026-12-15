import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

/// A local, bounded export. No recursion, absolute paths or network requests.
package struct ShelfContext: Sendable {
    package enum Skip: Error, Equatable, Sendable {
        case privateData, tooLarge, unreadable, notText, empty, limit
    }

    package static let fileLimit = 64 * 1024
    package static let packetLimit = 256 * 1024
    package static let inspectionLimit = 64

    package private(set) var markdown = ""
    package private(set) var included = 0
    package private(set) var skipped = [Skip]()
    package var tokenEstimate: Int { Self.estimate(bytes: markdown.utf8.count) }

    /// A rough byte-based budget, not a model's actual tokenizer or bill.
    package static func estimate(bytes: Int) -> Int {
        bytes / 4 + (bytes % 4 == 0 ? 0 : 1)
    }

    package init(urls: [URL]) {
        // NSItemProvider may complete out of order. Use a stable order for repeat exports.
        let ordered = urls.sorted { $0.path < $1.path }
        for (index, url) in ordered.enumerated() {
            guard index < Self.inspectionLimit else { skipped.append(.limit); continue }
            switch Self.section(url: url, index: included + 1) {
            case .failure(let reason): skipped.append(reason)
            case .success(let section):
                guard markdown.utf8.count + section.utf8.count <= Self.packetLimit else {
                    skipped.append(.limit)
                    continue
                }
                markdown += section
                included += 1
            }
        }
    }

    private static func section(url: URL, index: Int) -> Result<String, Skip> {
        let name = url.lastPathComponent
        let filename = name.lowercased()
        let denyNames = ["credentials", "credentials.json", "tokens.json", "oauth_creds.json",
                         "secrets.json", "id_rsa", "id_ed25519", "id_ecdsa", "id_dsa"]
        let denyExtensions = ["pem", "key", "cert", "p12", "pfx", "jks", "token", "keychain", "kdbx"]
        guard !name.hasPrefix("."), !filename.hasSuffix(".env"), !filename.contains(".env."),
              !denyNames.contains(filename), !denyExtensions.contains(url.pathExtension.lowercased()),
              !url.pathComponents.contains(".ssh"), !url.pathComponents.contains(".aws"),
              name.rangeOfCharacter(from: .controlCharacters) == nil,
              !SensitiveText.matches(name) else { return .failure(.privateData) }

        switch read(url, maximum: fileLimit) {
        case .failure(let reason): return .failure(reason)
        case .success(let data):
            guard !data.contains(0), let text = String(data: data, encoding: .utf8)
            else { return .failure(.notText) }
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return .failure(.empty) }
            guard !SensitiveText.matches(text) else { return .failure(.privateData) }

            // A markdown document can itself contain fenced code. Outgrow every run.
            let tick: Character = "\u{60}"
            var longest = 2
            var run = 0
            for character in text {
                run = character == tick ? run + 1 : 0
                longest = max(run, longest)
            }
            let fence = String(repeating: String(tick), count: longest + 1)
            let title = name.unicodeScalars.map { scalar -> String in
                CharacterSet.alphanumerics.contains(scalar) || scalar == " " || scalar == "."
                    ? String(scalar) : "\\" + String(scalar)
            }.joined()
            let lineBreak = text.hasSuffix("\n") ? "" : "\n"
            return .success("### \(index). \(title)\n\(fence)\n\(text)\(lineBreak)\(fence)\n\n")
        }
    }

    /// Do not block on pipes, follow a dropped symlink, or read an unbounded file
    /// if it changes between metadata inspection and reading.
    package static func read(_ url: URL, maximum: Int) -> Result<Data, Skip> {
        guard url.isFileURL, (url.host ?? "").isEmpty || url.host == "localhost",
              !url.path.utf8.contains(0), maximum > 0, maximum < Int.max else { return .failure(.unreadable) }
        let fd = open(url.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW)
        guard fd >= 0 else { return .failure(.unreadable) }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var metadata = stat()
        guard fstat(fd, &metadata) == 0,
              (metadata.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG)
        else { return .failure(.unreadable) }
        guard metadata.st_size <= maximum else { return .failure(.tooLarge) }
        do {
            var data = Data()
            while let part = try file.read(upToCount: maximum + 1 - data.count), !part.isEmpty {
                data.append(part)
                if data.count > maximum { return .failure(.tooLarge) }
            }
            return .success(data)
        } catch {
            return .failure(.unreadable)
        }
    }
}
