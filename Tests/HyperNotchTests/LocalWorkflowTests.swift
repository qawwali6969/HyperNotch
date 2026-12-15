import AppKit
import XCTest
import HyperNotchCore
@testable import HyperNotch

/// Exercise the same action handlers as the HUD on isolated, named pasteboards.
/// No reads from the user's general pasteboard and no AI service or API calls.
final class LocalWorkflowTests: XCTestCase {
    @MainActor
    func testCopyContextIntoTransientPasteboard() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let shelf = ShelfManager(pasteboard: board)
        let clipboard = ClipboardManager(pasteboard: board, monitor: false)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = directory.appendingPathComponent("Fixture.swift")
        let b = directory.appendingPathComponent(".env")
        try Data("let value = 5".utf8).write(to: a)
        try Data("hidden".utf8).write(to: b)

        board.clearContents()
        XCTAssertTrue(board.setString("unchanged", forType: .string))
        shelf.addFile(url: b)
        await shelf.copyContext()
        XCTAssertEqual(board.string(forType: .string), "unchanged")
        XCTAssertNotNil(shelf.lastContextSummary)
        shelf.addFile(url: a)
        shelf.addFile(url: a)
        XCTAssertEqual(shelf.items.count, 2)
        await shelf.copyContext()
        let text = try XCTUnwrap(board.string(forType: .string))
        XCTAssertTrue(text.contains("let value = 5"))
        XCTAssertFalse(text.contains("hidden"))
        XCTAssertFalse(text.contains(directory.path))
        XCTAssertTrue(board.types?.contains(.init("org.nspasteboard.TransientType")) == true)
        clipboard.checkPasteboard()
        XCTAssertTrue(clipboard.history.isEmpty)
        XCTAssertFalse(shelf.isCopying)
        shelf.clearAll()
        XCTAssertNil(shelf.lastContextSummary)
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "let value = 5")
    }

    @MainActor
    func testCaptureManualAndPasteboard() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let manager = ClipboardManager(pasteboard: board, monitor: false)
        manager.addManualEntry(text: "Authorization: Bearer synthetic-value")
        XCTAssertTrue(manager.history.isEmpty)

        let concealed = NSPasteboardItem()
        XCTAssertTrue(concealed.setData(Data(), forType: .init("org.nspasteboard.ConcealedType")))
        XCTAssertTrue(concealed.setString("concealed", forType: .string))
        board.clearContents()
        XCTAssertTrue(board.writeObjects([concealed]))
        manager.checkPasteboard()
        XCTAssertTrue(manager.history.isEmpty)

        manager.setPaused(true)
        board.clearContents()
        XCTAssertTrue(board.setString("during pause", forType: .string))
        manager.addManualEntry(text: "also during pause")
        manager.setPaused(false)
        defer { manager.setPaused(true) }
        manager.checkPasteboard()
        XCTAssertTrue(manager.history.isEmpty)
        board.clearContents()
        XCTAssertTrue(board.setString("let text = 1", forType: .string))
        manager.checkPasteboard()
        let item = try XCTUnwrap(manager.history.first)
        manager.togglePin(item: item)
        manager.addManualEntry(text: "text")
        manager.filter = .pinned
        XCTAssertEqual(manager.filteredItems.map(\.content), ["let text = 1"])
        XCTAssertTrue(manager.copyToPasteboard(item: item))
        manager.checkPasteboard()
        XCTAssertEqual(manager.history.count, 2)
    }

    @MainActor
    func testTimedPauseSkipsLastCopyEvenAfterLateWake() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let manager = ClipboardManager(pasteboard: board, monitor: false)
        let start = Date(timeIntervalSince1970: 123)
        manager.pauseForQuarterHour(at: start)
        board.clearContents()
        XCTAssertTrue(board.setString("never import", forType: .string))
        manager.resumeIfDue(at: start.addingTimeInterval(3600))
        XCTAssertFalse(manager.isPaused)
        manager.checkPasteboard()
        XCTAssertTrue(manager.history.isEmpty)
        board.clearContents()
        XCTAssertTrue(board.setString("fresh", forType: .string))
        manager.checkPasteboard()
        XCTAssertEqual(manager.history.map(\.content), ["fresh"])
    }

    func testPNGConversionNeverOverwritesOriginalOrPreviousExport() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let original = directory.appendingPathComponent("fixture.png")
        let previous = directory.appendingPathComponent("fixture-1.png")
        let png = try XCTUnwrap(Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="))
        try png.write(to: original)
        try Data("do not replace".utf8).write(to: previous)
        let result = await ShelfConverter.convertImage(at: original, to: .png)
        let output = try XCTUnwrap(result)
        XCTAssertEqual(output.lastPathComponent, "fixture-2.png")
        XCTAssertEqual(try Data(contentsOf: original), png)
        XCTAssertEqual(try Data(contentsOf: previous), Data("do not replace".utf8))
        XCTAssertEqual(try Data(contentsOf: output).prefix(8), png.prefix(8))
    }
}
