import AppKit
import XCTest
@testable import HyperNotch

/// Real AppKit, not an HTML reconstruction. Only run on disposable hosted runners:
/// starting the HUD starts its normal local services, including clipboard monitoring.
final class NativeHUDTests: XCTestCase {
    @MainActor
    func testNativePanel() async throws {
        let env = ProcessInfo.processInfo.environment
        guard env["GITHUB_ACTIONS"] == "true", env["RUNNER_ENVIRONMENT"] == "github-hosted",
              let path = env["HYPERNOTCH_SNAPSHOTS"] else {
            throw XCTSkip("Native snapshots require an ephemeral GitHub-hosted macOS desktop.")
        }
        let output = URL(fileURLWithPath: path, isDirectory: true)
        let files = FileManager.default
        try files.createDirectory(at: output, withIntermediateDirectories: true)
        let fixtures = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: fixtures, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: fixtures) }

        // These switches are persisted in the disposable CI account only.
        for key in ["EnableZai", "EnableGemini"] { UserDefaults.standard.set(false, forKey: key) }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification, object: app))
        DragDetector.shared.stopMonitoring() // Don't let an arbitrary runner pointer dismiss the panel.
        let panel = try XCTUnwrap(delegate.window)
        let host = try XCTUnwrap(panel.contentView)
        let state = NotchStateCoordinator.shared
        defer {
            panel.orderOut(nil)
            if let item = delegate.statusItem { NSStatusBar.system.removeStatusItem(item) }
        }
        XCTAssertTrue(panel.isVisible)
        XCTAssertNotNil(delegate.statusItem?.button)
        XCTAssertFalse(state.isExpanded)
        XCTAssertLessThanOrEqual(state.openSize.width, host.bounds.width)
        XCTAssertLessThanOrEqual(state.openSize.height, host.bounds.height)
        XCTAssertNil(host.hitTest(NSPoint(x: 1, y: 1)))
        XCTAssertNotNil(host.hitTest(NSPoint(x: host.bounds.midX, y: host.bounds.maxY - 10)))

        LocalizationManager.shared.currentLanguage = .russian
        ThemeManager.shared.currentTheme = .engineeringV2
        try await capture(host, output, "00-closed")
        let shelf = ShelfManager.shared
        for name in ["notch.swift", "design-tokens.json", "Roadmap.md", "telemetry.csv"] {
            let url = fixtures.appendingPathComponent(name)
            try String(repeating: "HyperNotch fixture\n", count: 80)
                .write(to: url, atomically: true, encoding: .utf8)
            shelf.addFile(url: url)
            shelf.addFile(url: url)
        }
        XCTAssertEqual(shelf.items.count, 4)
        let clipboard = ClipboardManager.shared
        clipboard.addManualEntry(text: "https://developer.apple.com/design/")
        clipboard.addManualEntry(text: "swift build -c release")
        clipboard.addManualEntry(text: "import SwiftUI\nstruct AppHUD: View { var body: some View { Text(\"Hello\") } }")
        XCTAssertEqual(clipboard.history.count, 3)

        state.open(tab: .shelf)
        XCTAssertTrue(state.isExpanded)
        try press("p", 35, in: panel)
        XCTAssertTrue(state.isPinned)
        state.close()
        XCTAssertTrue(state.isExpanded, "Pinned HUD should stay open")
        try press("p", 35, in: panel)
        XCTAssertFalse(state.isPinned)

        let keyCodes: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28]
        XCTAssertEqual(NotchTab.allCases.count, keyCodes.count)
        for (index, tab) in NotchTab.allCases.enumerated() {
            try press(String(index + 1), keyCodes[index], in: panel)
            XCTAssertEqual(state.selectedTab, tab)
            let name = tab.indexString + "-" + tab.rawValue.replacingOccurrences(of: " ", with: "-")
            try await capture(host, output, name)
            if tab == .shelf {
                await shelf.copyContext()
                XCTAssertNotNil(shelf.lastContextSummary)
                XCTAssertTrue(NSPasteboard.general.string(forType: .string)?.contains("HyperNotch fixture") == true)
                try await capture(host, output, "13-shelf-context")
                XCTAssertEqual(clipboard.history.count, 3, "Transient context leaked into clipboard history")
            }
            if tab == .clipboard {
                try press("p", 35, in: panel, modifiers: [.command, .option])
                XCTAssertTrue(clipboard.isPaused)
                XCTAssertNotNil(clipboard.resumeAt)
                try await capture(host, output, "14-clipboard-paused")
                try press("P", 35, in: panel, modifiers: [.command, .shift])
                XCTAssertFalse(clipboard.isPaused)
                XCTAssertNil(clipboard.resumeAt)
            }
        }

        try press("1", 18, in: panel)
        try press("k", 40, in: panel)
        XCTAssertTrue(state.isPalettePresented)
        try await capture(host, output, "11-command-palette")
        state.commandQuery = "dev"
        try press("\u{1B}", 53, in: panel, modifiers: [])
        XCTAssertEqual(state.commandQuery, "")
        XCTAssertTrue(state.isPalettePresented)
        try press("\u{1B}", 53, in: panel, modifiers: [])
        XCTAssertFalse(state.isPalettePresented)
        XCTAssertTrue(state.isExpanded)
        try press(",", 43, in: panel)
        XCTAssertEqual(state.selectedTab, .settings)
        LocalizationManager.shared.currentLanguage = .english
        try press("1", 18, in: panel)
        try await capture(host, output, "09-shelf-en")
        ThemeManager.shared.currentTheme = .classicV1
        try await capture(host, output, "10-classic")
        panel.makeFirstResponder(nil)
        try press("\u{1B}", 53, in: panel, modifiers: [])
        XCTAssertFalse(state.isExpanded)
        try await capture(host, output, "12-closed-with-files")
    }

    @MainActor
    private func press(_ key: String, _ code: UInt16, in panel: NotchWindow,
                       modifiers: NSEvent.ModifierFlags = .command) throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
            context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false,
            keyCode: code
        ))
        panel.sendEvent(event)
    }

    @MainActor
    private func capture(_ view: NSView, _ output: URL, _ name: String) async throws {
        let state = NotchStateCoordinator.shared
        let expected = state.isExpanded ? state.openSize : state.currentClosedSize
        // First-time icon decoding can delay the very first animation on Intel.
        // Check the actual rendered area, not just the published SwiftUI state.
        for attempt in 0...10 {
            try await Task.sleep(nanoseconds: attempt == 0 ? 800_000_000 : 250_000_000)
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
            let rect = view.bounds
            let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: rect))
            view.cacheDisplay(in: rect, to: bitmap)
            let samples = sample(bitmap)
            let scale = CGFloat(bitmap.pixelsWide * bitmap.pixelsHigh) / (rect.width * rect.height)
            let expectedArea = expected.width * expected.height * scale / 25
            let areaRatio = CGFloat(samples.opaque) / expectedArea
            let settled = (0.92...1.08).contains(areaRatio)
            let controls = !state.isExpanded || samples.bright > 20
            if attempt < 10 && !(settled && controls) { continue }

            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: output.appendingPathComponent(name + ".png"), options: .atomic)
            print("HUD \(name) \(bitmap.pixelsWide)×\(bitmap.pixelsHigh), opaque: \(samples.opaque), bright: \(samples.bright), retries: \(attempt)")
            XCTAssertGreaterThanOrEqual(bitmap.pixelsWide, Int(rect.width))
            XCTAssertGreaterThanOrEqual(bitmap.pixelsHigh, Int(rect.height))
            XCTAssertTrue(settled, "\(name) did not settle at the expected size: \(areaRatio)")
            XCTAssertTrue(controls, "\(name) rendered without visible controls")
            return
        }
    }

    @MainActor
    private func sample(_ bitmap: NSBitmapImageRep) -> (opaque: Int, bright: Int) {
        var opaque = 0
        var bright = 0
        for x in stride(from: 0, to: bitmap.pixelsWide, by: 5) {
            for y in stride(from: 0, to: bitmap.pixelsHigh, by: 5) {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                      color.alphaComponent > 0.7 else { continue }
                opaque += 1
                if color.brightnessComponent > 0.45 { bright += 1 }
            }
        }
        return (opaque, bright)
    }
}
