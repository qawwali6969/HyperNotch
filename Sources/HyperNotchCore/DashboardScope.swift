import Foundation

/// A profile ID on its own is not an origin. Editing a service must never
/// silently move a saved manual credential to a different server.
public struct DashboardScope: Equatable, Sendable {
    public let base: URL
    public let origin: String
    public let profileID: String

    public init?(profileID: String, baseURL: String) {
        var text = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://" + text }
        guard let components = URLComponents(string: text),
              let host = components.host?.lowercased(), !host.isEmpty, host != "example.com",
              components.user == nil, components.password == nil,
              components.fragment == nil, components.query == nil,
              let scheme = components.scheme?.lowercased(),
              scheme == "https" || (scheme == "http" && ["localhost", "127.0.0.1", "[::1]"].contains(host)),
              let base = components.url else { return nil }
        let port = components.port ?? (scheme == "https" ? 443 : 80)
        guard (1...65535).contains(port) else { return nil }
        self.profileID = profileID
        self.base = base
        self.origin = "\(scheme)://\(host):\(port)"
    }

    public var keychainKey: String? {
        guard !profileID.isEmpty, base.scheme?.lowercased() == "https" else { return nil }
        return "DashboardSession.v2.\(profileID.utf8.count):\(profileID).\(origin)"
    }

    public func endpoint(_ path: String) -> URL? {
        let clean = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains("://"), !clean.hasPrefix("//"),
              !clean.contains("#"), !clean.contains("\\") else { return nil }
        var baseString = base.absoluteString
        if baseString.hasSuffix("/") { baseString.removeLast() }
        let suffix = clean.hasPrefix("/") ? clean : "/" + clean
        guard let result = URL(string: baseString + suffix),
              result.host == base.host, result.port == base.port,
              result.scheme == base.scheme, result.user == nil, result.password == nil else { return nil }
        return result
    }

    public static func accepts(domain: String, on host: String) -> Bool {
        let suffix = domain.lowercased()
        let host = host.lowercased()
        guard !host.isEmpty, !suffix.isEmpty else { return false }
        if suffix.hasPrefix(".") {
            let parent = String(suffix.dropFirst())
            return !parent.isEmpty && (host == parent || host.hasSuffix(suffix))
        }
        return host == suffix
    }

    public static func accepts(domain: String, path: String, expires: Date?,
                               for url: URL, now: Date = Date()) -> Bool {
        guard let host = url.host, url.scheme?.lowercased() == "https",
              accepts(domain: domain, on: host), expires.map({ $0 > now }) ?? true else { return false }
        let resourcePath = url.path.isEmpty ? "/" : url.path
        let prefix = path.isEmpty ? "/" : path
        return resourcePath == prefix || resourcePath.hasPrefix(prefix.hasSuffix("/") ? prefix : prefix + "/")
    }
}
