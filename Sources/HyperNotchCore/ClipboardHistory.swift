import Foundation

/// A best-effort local check shared by automatic clipboard capture, explicit
/// imports (OCR, Quick AI) and Shelf's Markdown export. Never log matched text.
package enum SensitiveText {
    private static let prefixes = [
        "sk-", "sk_live_", "sk_test_", "AIzaSy", "AQ.Ab", "ghp_", "gho_",
        "ghu_", "ghs_", "ghr_", "github_pat_", "xoxb-", "xoxp-", "xoxa-",
        "xoxr-", "AKIA", "ASIA", "SG.", "hf_", "npm_", "glpat-"
    ]

    // Match inside snippets too: e.g. a header embedded in a copied curl command.
    private static let markers = [
        #"-----BEGIN (?:[A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?|CERTIFICATE)-----"#,
        #"\beyJ[A-Za-z0-9_-]*\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+"#,
        #"\b[0-9a-fA-F]{32}\."#,
        #"(?i)\b(?:bearer|authorization\s*:\s*basic)\s+\S+"#,
        #"(?i)(?:api[_-]?key|secret[_-]?key|private[_-]?key|access[_-]?token|refresh[_-]?token|client[_-]?secret|password|passwd|auth[_-]?token|\btoken|[_-]token|[_-]secret)\b["']?\s*[:=]\s*["']?[^\s"',;]+"#,
        #"(?i)\b[a-z][a-z0-9+.-]{0,24}://[^\s/:@]+:[^\s/@]+@"#,
        #"(?:^|[^a-zA-Z0-9_])(?:"# +
            prefixes.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|") +
            #")[A-Za-z0-9_-]{6,}"#
    ].map { try! NSRegularExpression(pattern: $0) }

    package static func matches(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if prefixes.contains(where: trimmed.hasPrefix) { return true }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        return markers.contains { $0.firstMatch(in: trimmed, range: range) != nil }
    }
}

package struct ClipboardItem: Identifiable, Equatable, Sendable {
    package let id: UUID
    package let content: String
    package let timestamp: Date
    package var isPinned: Bool

    package var preview: String {
        content.prefix(240).split(maxSplits: 2, whereSeparator: \.isNewline)
            .prefix(2).joined(separator: " ")
    }

    package var isCodeSnippet: Bool {
        (content.contains("{") && content.contains("}")) ||
            ["function ", "def ", "const ", "import ", "class ", "SELECT ", "curl ", "func ", "let ", "var "]
            .contains { content.contains($0) }
    }
}

package enum ClipboardFilter: CaseIterable, Sendable {
    case all, pinned, code
}

/// Session-only; no defaults, disk persistence or networking.
package struct ClipboardHistory {
    package private(set) var items: [ClipboardItem] = []
    package private(set) var isPaused = false
    package private(set) var resumeAt: Date?

    package init() {}

    package mutating func setPaused(_ paused: Bool) {
        isPaused = paused
        resumeAt = nil
    }

    package mutating func pauseForQuarterHour(at now: Date) {
        isPaused = true
        resumeAt = now.addingTimeInterval(15 * 60)
    }

    /// Never resume from an old timer after switching to an indefinite pause.
    @discardableResult
    package mutating func resumeIfDue(at now: Date) -> Bool {
        guard let resumeAt, now >= resumeAt else { return false }
        setPaused(false)
        return true
    }

    package mutating func capture(_ text: String) {
        guard !isPaused, text.utf8.count <= 256 * 1024,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !SensitiveText.matches(text), items.first?.content != text else { return }

        // Preserve original indentation, identity and pin when recopying a snippet.
        let existing = items.firstIndex { $0.content == text }.map { items.remove(at: $0) }
        if items.count >= 50 {
            guard let index = items.lastIndex(where: { !$0.isPinned }) else { return }
            items.remove(at: index)
        }
        items.insert(ClipboardItem(id: existing?.id ?? UUID(), content: text,
                                   timestamp: Date(), isPinned: existing?.isPinned ?? false), at: 0)
    }

    package mutating func togglePin(_ id: UUID) {
        if let index = items.firstIndex(where: { $0.id == id }) {
            items[index].isPinned.toggle()
        }
    }

    package mutating func remove(_ id: UUID) { items.removeAll { $0.id == id } }
    package mutating func clearAll() { items.removeAll() }
    package mutating func clearUnpinned() { items.removeAll { !$0.isPinned } }

    package func filtered(by filter: ClipboardFilter, query: String) -> [ClipboardItem] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            if filter == .pinned && !item.isPinned { return false }
            if filter == .code && !item.isCodeSnippet { return false }
            return term.isEmpty || item.content.localizedCaseInsensitiveContains(term)
        }
    }
}
