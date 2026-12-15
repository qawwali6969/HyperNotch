import XCTest
import HyperNotchCore

final class ClipboardHistoryTests: XCTestCase {
    func testSecretsInsideSnippets() {
        let examples = [
            "export DEMO_API_KEY = 'synthetic'", "curl -H 'Authorization: Bearer synthetic-value'",
            "{ \"password\": \"fake\" }", "stub ghp_XXXXXXXX tail", "Bearer placeholder",
            "demo\neyJhello.world.sample", "-----BEGIN ENCRYPTED PRIVATE KEY-----",
            "https://dummy:example@example.invalid", "-----BEGIN CERTIFICATE-----", "sk-test",
            "0123456789abcdef0123456789abcdef.fake", "xoxb-stub", "BOT_TOKEN=placeholder"
        ]
        var history = ClipboardHistory()
        examples.forEach { history.capture($0) }
        XCTAssertTrue(history.items.isEmpty)
        XCTAssertFalse(SensitiveText.matches("let tokenizer = 'hello'"))
        XCTAssertFalse(SensitiveText.matches("https://example.invalid/docs?topic=deploy"))
    }

    func testDeadlineNeverRecordsTheLastSkippedEntry() {
        var history = ClipboardHistory()
        let now = Date(timeIntervalSince1970: 10_000)
        history.capture("before")
        history.pauseForQuarterHour(at: now)
        XCTAssertEqual(history.resumeAt, now.addingTimeInterval(900))
        history.capture("during")
        XCTAssertFalse(history.resumeIfDue(at: now.addingTimeInterval(899.99)))
        XCTAssertTrue(history.isPaused)
        XCTAssertTrue(history.resumeIfDue(at: now.addingTimeInterval(900)))
        XCTAssertNil(history.resumeAt)
        XCTAssertFalse(history.isPaused)
        history.capture("after")
        XCTAssertEqual(history.items.map(\.content), ["after", "before"])
    }

    func testManualResumeAndNewPausesInvalidateOldDeadlines() {
        let now = Date(timeIntervalSince1970: 10_000)
        var history = ClipboardHistory()
        history.pauseForQuarterHour(at: now)
        history.setPaused(false)
        history.setPaused(true)
        XCTAssertFalse(history.resumeIfDue(at: now.addingTimeInterval(910)))
        XCTAssertTrue(history.isPaused)
        XCTAssertNil(history.resumeAt)
        history.pauseForQuarterHour(at: now.addingTimeInterval(400))
        XCTAssertFalse(history.resumeIfDue(at: now.addingTimeInterval(905)))
        XCTAssertTrue(history.resumeIfDue(at: now.addingTimeInterval(10_000)))
    }

    func testPauseAndSizeLimits() {
        var history = ClipboardHistory()
        history.setPaused(true)
        history.capture("private")
        history.setPaused(false)
        history.capture(" \n")
        history.capture(String(repeating: "A", count: 256 * 1024 + 1))
        history.capture("  visible")
        XCTAssertEqual(history.items.map(\.content), ["  visible"])
    }

    func testPinnedDedupSearchAndClear() throws {
        var history = ClipboardHistory()
        let code = "  func test() {\n    return\n  }"
        history.capture(code)
        let originalID = try XCTUnwrap(history.items.first?.id)
        history.togglePin(originalID)
        history.capture("simple text")
        history.capture(code)
        XCTAssertEqual(history.items.count, 2)
        XCTAssertEqual(history.filtered(by: .code, query: "TEST").map(\.id), [originalID])
        XCTAssertEqual(history.filtered(by: .pinned, query: "").map(\.content), [code])
        XCTAssertTrue(history.filtered(by: .pinned, query: "simple").isEmpty)
        history.clearUnpinned()
        XCTAssertEqual(history.items.map(\.id), [originalID])
        history.clearAll()
        XCTAssertTrue(history.items.isEmpty)
    }

    func testBoundedHistoryNeverEvictsPins() throws {
        var history = ClipboardHistory()
        for i in 0..<50 {
            history.capture("item \(i)")
            history.togglePin(try XCTUnwrap(history.items.first?.id))
        }
        history.capture("not added")
        XCTAssertEqual(history.items.count, 50)
        XCTAssertTrue(history.items.allSatisfy(\.isPinned))
        let id = try XCTUnwrap(history.items.last?.id)
        history.togglePin(id)
        history.capture("now fits")
        XCTAssertEqual(history.items.first?.content, "now fits")
        XCTAssertFalse(history.items.contains { $0.id == id })
    }
}
