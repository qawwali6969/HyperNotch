import AppKit
import SwiftUI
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

        // The CI second pass is a new XCTest process with a new ThemeManager.
        // No theme setter or launch override is used on this path.
        if env["HYPERNOTCH_CHECK_RESTORE"] == "1" {
            XCTAssertEqual(ThemeManager.shared.currentTheme, .matrix)
            state.open(tab: .shelf)
            try await capture(host, output, "skin-matrix-restored")
            return
        }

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

        LocalizationManager.shared.currentLanguage = .russian
        state.open(tab: .shelf)
        try await exerciseSkins(in: panel, host: host, output: output)
        try await verifyMotion(output: output)
        shelf.clearAll()
        for ms in [0, 600] { shelf.addFile(url: output.appendingPathComponent("eye-animated-\(ms).png")) }
        XCTAssertEqual(shelf.items.filter(\.isImage).count, 2)
        try await capture(host, output, "skin-image-pair")
        if env["HYPERNOTCH_MOTION_STRIP"] == "1" {
            try await captureMotionStrip(output.appendingPathComponent("skin-motion"))
        }
    }

    @MainActor
    private func exerciseSkins(in panel: NotchWindow, host: NSView, output: URL) async throws {
        let state = NotchStateCoordinator.shared
        let shelf = ShelfManager.shared
        let files = shelf.items.reversed().map(\.url)
        XCTAssertEqual(files.count, 4)
        XCTAssertEqual(Set(AppTheme.allCases.map(\.rawValue)),
                       ["engineering_v2", "classic_v1", "redline", "blueprint", "acid", "matrix"])
        for skin in [AppTheme.redline, .blueprint, .acid, .matrix] {
            try press(",", 43, in: panel)
            XCTAssertEqual(state.selectedTab, .settings)
            try await choose(skin, in: panel, host: host)
            for _ in 0..<20 where ThemeManager.shared.currentTheme != skin {
                try await Task.sleep(for: .milliseconds(50))
            }
            XCTAssertEqual(ThemeManager.shared.currentTheme, skin)
            XCTAssertEqual(UserDefaults.standard.string(forKey: "hypernotch_selected_theme"), skin.rawValue)
            if skin == .redline { try await capture(host, output, "skin-gallery") }

            try press("1", 18, in: panel)
            XCTAssertEqual(state.selectedTab, .shelf)
            XCTAssertEqual(shelf.items.count, files.count)
            try await capture(host, output, "skin-\(skin.rawValue)-files")
            shelf.clearAll()
            try await capture(host, output, "skin-\(skin.rawValue)-empty")
            XCTAssertTrue(shelf.items.isEmpty)
            if skin == .matrix {
                shelf.isTargeted = true
                try await capture(host, output, "skin-matrix-drop")
                shelf.isTargeted = false
            }
            try press("3", 20, in: panel)
            XCTAssertEqual(state.selectedTab, .screenshots)
            try await capture(host, output, "skin-\(skin.rawValue)-shots")
            if skin == .matrix {
                try press("7", 26, in: panel)
                XCTAssertEqual(state.selectedTab, .aiQuota)
                try await capture(host, output, "skin-matrix-quota")
            }
            try press("1", 18, in: panel)
            XCTAssertEqual(state.selectedTab, .shelf)
            try press("k", 40, in: panel)
            XCTAssertTrue(state.isPalettePresented)
            try press("k", 40, in: panel)
            XCTAssertFalse(state.isPalettePresented)
            XCTAssertEqual(ThemeManager.shared.currentTheme, skin)
            for file in files { shelf.addFile(url: file) }
        }
    }

    /// SwiftUI's accessibility tree may be empty without an external AX client.
    /// Send real in-process pointer events at the sidebar and card text strips.
    /// All points are in AppKit window space, never desktop or bitmap pixels.
    @MainActor
    private func choose(_ skin: AppTheme, in panel: NotchWindow, host: NSView) async throws {
        panel.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .milliseconds(550))
        host.layoutSubtreeIfNeeded()
        let hud = NotchStateCoordinator.shared.openSize
        let left = (host.bounds.width - hud.width) / 2
        let top = host.bounds.height - hud.height + 250 // module's top edge
        let sidebar = NSRect(x: left + 16, y: top - 29 - 4 - 33, width: 168, height: 33)
        try click(NSPoint(x: sidebar.midX, y: sidebar.midY), in: panel)
        try await Task.sleep(for: .milliseconds(250))
        host.layoutSubtreeIfNeeded()

        // Use the live scroll clip when AppKit exposes one. SwiftUI can also
        // draw the scroller directly, in which case use the same layout insets.
        let start = sidebar.maxX + 14 + 1 + 14
        let gallery = settingsViewport(host)
            ?? NSRect(x: start, y: top - 236, width: left + hud.width - 16 - start, height: 236)
        let index = try XCTUnwrap(AppTheme.allCases.firstIndex(of: skin))
        let grid = gallery.insetBy(dx: 12, dy: 12)
        let cardWidth = (grid.width - 16) / 3
        let x = grid.minX + CGFloat(index % 3) * (cardWidth + 8) + cardWidth / 2
        let y = grid.maxY - CGFloat(index / 3) * (58 + 25 + 8) - 58 - 12.5
        print("HUD click settings.theme.\(skin.rawValue) at \(x),\(y); viewport: \(gallery)")
        try click(NSPoint(x: x, y: y), in: panel)
    }

    @MainActor
    private func settingsViewport(_ view: NSView) -> NSRect? {
        if let scroll = view as? NSScrollView {
            let clip = scroll.contentView
            let rect = clip.convert(clip.bounds, to: nil)
            if rect.width > 450, rect.height > 175 { return rect }
        }
        for child in view.subviews {
            if let rect = settingsViewport(child) { return rect }
        }
        return nil
    }

    @MainActor
    private func click(_ point: NSPoint, in panel: NotchWindow) throws {
        let time = ProcessInfo.processInfo.systemUptime
        func event(_ type: NSEvent.EventType) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: time,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
        }
        // Some AppKit controls consume the up synchronously during mouseDown.
        // If SwiftUI leaves it queued, dispatch it through NSApplication here.
        let down = try event(.leftMouseDown)
        NSApp.postEvent(try event(.leftMouseUp), atStart: true)
        NSApp.sendEvent(down)
        if let up = NSApp.nextEvent(matching: .leftMouseUp, until: .distantPast,
                                    inMode: .default, dequeue: true) {
            NSApp.sendEvent(up)
        }
    }

    /// Drive the same Canvas used by the live eye, not a wall-clock timer. This
    /// checks rendered animation states, not refresh rate or macOS preferences.
    @MainActor
    private func verifyMotion(output: URL) async throws {
        let rect = NSRect(x: 0, y: 0, width: 320, height: 180)
        let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        defer { panel.orderOut(nil) }
        let eye = HyperSkinArtwork(theme: .blueprint, active: true)
        for reduced in [false, true] {
            let mode = reduced ? "reduced" : "animated"
            var frames = [[Int]]()
            for milliseconds in [0, 600] {
                let content = eye.frameAt(Double(milliseconds) / 1000, reduceMotion: reduced)
                    .frame(width: rect.width, height: rect.height)
                    .background(AppTheme.blueprint.palette.background)
                let host = NSHostingView(rootView: content)
                panel.contentView = host
                panel.orderFrontRegardless()
                try await Task.sleep(for: .milliseconds(300))
                host.layoutSubtreeIfNeeded()
                host.displayIfNeeded()
                let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: rect))
                host.cacheDisplay(in: rect, to: bitmap)
                let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                try png.write(to: output.appendingPathComponent("eye-\(mode)-\(milliseconds).png"), options: .atomic)
                XCTAssertGreaterThan(sample(bitmap).bright, 20, "Blank \(mode) Canvas")
                var pixels = [Int]()
                for y in stride(from: 0, to: bitmap.pixelsHigh, by: 3) {
                    for x in stride(from: 0, to: bitmap.pixelsWide, by: 3) {
                        let color = try XCTUnwrap(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
                        pixels.append(Int(color.brightnessComponent * 255))
                    }
                }
                frames.append(pixels)
            }
            XCTAssertEqual(frames[0].count, frames[1].count)
            let changed = zip(frames[0], frames[1]).filter { abs($0.0 - $0.1) > 12 }.count
            print("Blueprint \(mode) 0 → 600 ms: \(changed)/\(frames[0].count) changed samples")
            if reduced { XCTAssertEqual(changed, 0) }
            else { XCTAssertGreaterThan(changed, 20) }
        }
    }

    @MainActor
    private func captureMotionStrip(_ directory: URL) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let rect = NSRect(x: 0, y: 0, width: 720, height: 440)
        let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: SkinMotionBoard(time: 0))
        panel.contentView = host
        panel.orderFrontRegardless()
        defer { panel.orderOut(nil) }
        for index in 0..<36 {
            host.rootView = SkinMotionBoard(time: Double(index) / 12)
            try await Task.sleep(for: .milliseconds(index == 0 ? 350 : 100))
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: rect))
            host.cacheDisplay(in: rect, to: bitmap)
            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            let file = directory.appendingPathComponent(String(format: "%03d.png", index))
            try png.write(to: file, options: .atomic)
        }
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

/// A deterministic comparison chart of the four real Canvases, not a screen recording.
@MainActor
private struct SkinMotionBoard: View {
    let time: TimeInterval
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) { tile(.redline); tile(.blueprint) }
            HStack(spacing: 0) { tile(.acid); tile(.matrix) }
        }
    }

    private func tile(_ theme: AppTheme) -> some View {
        VStack(spacing: 0) {
            HyperSkinArtwork(theme: theme, active: true)
                .frameAt(time, reduceMotion: false)
                .frame(width: 360, height: 188)
                .clipped()
            Text(theme.displayName)
                .font(theme.heading(15))
                .foregroundStyle(theme.palette.accent)
                .frame(width: 360, height: 32)
                .background(theme.palette.upper)
        }
        .background(theme.palette.background)
    }
}
