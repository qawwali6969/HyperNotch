import XCTest
import HyperNotchCore

final class ShelfContextTests: XCTestCase {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    private func file(_ name: String, _ text: String) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url
    }

    func testDeterministicFileOrderAndNestedMarkdownFences() throws {
        let ticks = String(repeating: "\u{60}", count: 3)
        let b = try file("B.swift", "let greeting = \"안녕\"")
        let a = try file("A.md", "\(ticks)\nhello\n\(ticks)\n")
        let result = ShelfContext(urls: [b, a])
        XCTAssertEqual(result.markdown, ShelfContext(urls: [a, b]).markdown)
        XCTAssertTrue(result.markdown.hasPrefix("### 1. A.md\n\(ticks)\u{60}\n"))
        XCTAssertTrue(result.markdown.contains("### 2. B.swift\n\(ticks)\nlet greeting = \"안녕\""))
        XCTAssertFalse(result.markdown.contains(directory.path))
        XCTAssertEqual(result.included, 2)
        XCTAssertEqual(result.skipped.count, 0)
    }

    func testPrivacyAndInvalidInput() throws {
        let safe = try file("note.txt", "visible")
        let link = directory.appendingPathComponent("alias.txt")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: safe)
        let result = ShelfContext(urls: [
            try file(".env", "hidden"), try file("snapshot.env.local", "hidden"),
            try file("key.pem", "hidden"), try file("data.json", "api_key=\"fake\""),
            try file("binary.dat", "abc\0ghi"), try file("empty.txt", "  \n"),
            directory, directory.appendingPathComponent("does-not-exist"), link,
            try XCTUnwrap(URL(string: "https://example.invalid/file.txt")), safe
        ])
        XCTAssertEqual(result.included, 1)
        XCTAssertEqual(result.skipped.count, 10)
        XCTAssertEqual(result.skipped.filter { $0 == .privateData }.count, 4)
        XCTAssertTrue(result.markdown.contains("visible"))
        XCTAssertFalse(result.markdown.contains("hidden"))
        XCTAssertFalse(result.markdown.contains("fake"))
    }

    func testEntireFilesOrNothing() throws {
        let body = String(repeating: "A", count: ShelfContext.fileLimit)
        let over = try file("0.txt", body + "!")
        let urls = try (1...4).map { try file("\($0).txt", body) }
        let result = ShelfContext(urls: [over] + urls)
        XCTAssertEqual(result.included, 3) // 4 full files plus headers exceed packet limit.
        XCTAssertEqual(result.skipped, [.tooLarge, .limit])
        XCTAssertTrue(result.markdown.utf8.count <= ShelfContext.packetLimit)
        XCTAssertTrue(ShelfContext(urls: [over]).markdown.isEmpty)
    }

    func testInspectionLimit() throws {
        let urls = try (0...ShelfContext.inspectionLimit).map { try file("\($0).txt", "test") }
        let result = ShelfContext(urls: urls)
        XCTAssertEqual(result.included, ShelfContext.inspectionLimit)
        XCTAssertEqual(result.skipped, [.limit])
    }
}
