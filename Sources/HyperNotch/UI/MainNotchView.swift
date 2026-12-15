import SwiftUI
import AppKit

@MainActor
final class NotchStateCoordinator: ObservableObject {
    static let shared = NotchStateCoordinator()

    @Published var isExpanded = false
    @Published var isPinned = false
    @Published var isPalettePresented = false {
        didSet { if !isPalettePresented { commandQuery = "" } }
    }
    @Published var commandQuery = ""
    @Published var selectedTab: NotchTab = .shelf
    @Published var notchSize = CGSize(width: 190, height: 34)

    var openSize: CGSize {
        CGSize(width: 800, height: max(34, notchSize.height) + 308)
    }

    /// Both wings reserve exactly the same space. The optical centre must remain
    /// aligned with the camera, even when just one side has a value to display.
    var wingWidth: CGFloat {
        if NotchTimerManager.shared.isRunning { return 59 }
        if MediaManager.shared.isPlaying || !ShelfManager.shared.items.isEmpty { return 46 }
        return 0
    }

    var currentClosedSize: CGSize {
        CGSize(width: notchSize.width + wingWidth * 2, height: notchSize.height)
    }

    var panel: NotchWindow? { NSApp.windows.compactMap { $0 as? NotchWindow }.first }

    var isInteracting: Bool {
        isPinned || isPalettePresented || (panel?.isKeyWindow == true && panel?.firstResponder is NSTextView)
    }

    func toggleExpand() {
        if isExpanded {
            collapse()
        } else {
            open()
        }
    }

    func select(_ tab: NotchTab) {
        isPalettePresented = false
        selectedTab = tab
    }

    func open(tab: NotchTab? = nil) {
        if let tab { select(tab) }
        isExpanded = true
        panel?.orderFrontRegardless()
    }

    func togglePalette() {
        if !isPalettePresented {
            panel?.makeKeyAndOrderFront(nil)
        }
        isPalettePresented.toggle()
    }

    func collapse() {
        isPinned = false
        close(force: true)
    }

    func close(force: Bool = false) {
        guard force || !isInteracting else { return }
        isPalettePresented = false
        isExpanded = false
        panel?.resignKey()
    }

    // Local to the panel: no global keyboard monitor or Accessibility permission.
    func handleShortcut(_ event: NSEvent) -> Bool {
        guard isExpanded, event.type == .keyDown else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if modifiers.isEmpty && event.keyCode == 53 {
            if (panel?.firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
            if isPalettePresented {
                if commandQuery.isEmpty { isPalettePresented = false }
                else { commandQuery = "" }
            } else if selectedTab == .clipboard && QuickAIEngine.shared.isPresented {
                QuickAIEngine.shared.isPresented = false
            } else if panel?.firstResponder is NSTextView {
                panel?.makeFirstResponder(nil)
            } else {
                collapse()
            }
            return true
        }
        if isPalettePresented && modifiers.isEmpty && (event.keyCode == 125 || event.keyCode == 126) {
            guard let editor = panel?.firstResponder as? NSTextView, !editor.hasMarkedText() else { return false }
            NotificationCenter.default.post(name: .stepThroughCommands, object: event.keyCode == 125 ? 1 : -1)
            return true
        }
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if selectedTab == .clipboard && !isPalettePresented && !QuickAIEngine.shared.isPresented,
           (key == "p" || key == "з"),
           modifiers == [.command, .shift] || modifiers == [.command, .option] {
            if !event.isARepeat {
                let clipboard = ClipboardManager.shared
                if modifiers.contains(.option) { clipboard.pauseForQuarterHour() }
                else { clipboard.setPaused(!clipboard.isPaused) }
            }
            return true
        }
        guard modifiers == .command else { return false }
        if let n = Int(key), (1...NotchTab.allCases.count).contains(n) {
            select(NotchTab.allCases[n - 1])
            return true
        }
        switch key {
        case ",": select(.settings)
        case "k", "л": if !event.isARepeat { togglePalette() }
        case "p", "з": if !event.isARepeat { isPinned.toggle() }
        default: return false
        }
        return true
    }
}

@MainActor
struct MainNotchView: View {
    @ObservedObject private var coordinator = NotchStateCoordinator.shared
    @ObservedObject private var shelf = ShelfManager.shared
    @ObservedObject private var media = MediaManager.shared
    @ObservedObject private var timer = NotchTimerManager.shared
    @ObservedObject private var localization = LocalizationManager.shared
    @ObservedObject private var theme = ThemeManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Namespace private var tabAnimation

    private var orbital: Bool { theme.currentTheme == .engineeringV2 }
    private var skin: AppTheme { theme.currentTheme }
    private var accent: Color { skin.palette.accent }
    private var expanded: Bool { coordinator.isExpanded }
    private var shape: UnevenRoundedRectangle {
        let radius: CGFloat = expanded ? max(6, skin.radius(24)) : 13
        return UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .continuous)
    }

    var body: some View {
        let size = expanded ? coordinator.openSize : coordinator.currentClosedSize
        VStack(spacing: 0) {
            if expanded {
                cameraStrip
                navigation
                ZStack(alignment: .top) {
                    module
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .opacity(coordinator.isPalettePresented ? 0 : 1)
                        .disabled(coordinator.isPalettePresented)
                        .accessibilityHidden(coordinator.isPalettePresented)
                    if coordinator.isPalettePresented {
                        OrbitalCommandPalette()
                            .transition(.opacity)
                    }
                }
                .frame(height: 250)
            } else {
                closedNotch
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .background {
            Color.black
            if expanded && orbital {
                OrbitalSurface()
            } else if expanded && skin.illustrated {
                ZStack {
                    skin.palette.background
                    HyperSkinArtwork(theme: skin, variant: .panel,
                                     active: !reduceMotion && !coordinator.isPalettePresented)
                }
                .frame(width: 800, height: 308)
                .clipped()
                .frame(maxHeight: .infinity, alignment: .bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .clipShape(shape)
        .overlay {
            if expanded {
                shape.strokeBorder(
                    LinearGradient(colors: [.clear, .white.opacity(0.1), accent.opacity(contrast == .increased ? 0.86 : 0.33)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
            }
        }
        .contentShape(shape)
        .onDrop(of: [.fileURL], isTargeted: $shelf.isTargeted) { providers in
            coordinator.open(tab: .shelf)
            return shelf.handleDrop(providers: providers)
        }
        .shadow(color: .black.opacity(expanded ? 0.42 : 0), radius: 14, y: 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .tint(accent)
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.88), value: size)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: coordinator.isPalettePresented)
        .transaction { transaction in
            if reduceMotion {
                transaction.disablesAnimations = true
                transaction.animation = nil
            }
        }
    }

    @ViewBuilder private var module: some View {
        switch coordinator.selectedTab {
        case .shelf: ShelfView()
        case .clipboard: ClipboardView()
        case .screenshots: ScreenshotsView()
        case .devTools: DevToolsView()
        case .webTools: WebToolsView()
        case .myDashboard: MyDashboardView()
        case .aiQuota: AIQuotaView()
        case .settings: SettingsView()
        }
    }

    // A centre cut-out, rather than a full empty row, leaves enough room for
    // controls without losing vertical space to the MacBook camera.
    private var cameraStrip: some View {
        let span = coordinator.notchSize.width
        let side = max(0, (coordinator.openSize.width - span) / 2 - 21)
        return HStack(spacing: 0) {
            HStack(spacing: 10) {
                if skin.illustrated {
                    HyperSkinArtwork(theme: skin, variant: .compact, active: false)
                        .frame(width: 46, height: 24).clipped()
                        .allowsHitTesting(false).accessibilityHidden(true)
                    if side >= 296 || (!timer.isRunning && side >= 248) {
                        SkinWordmark(theme: skin)
                    }
                } else {
                    OrbitalMark(tint: accent)
                    if side >= 230 {
                        Text("HyperNotch")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
                Spacer(minLength: 0)
                CompactTimerHUDView()
            }
            .frame(width: side)
            Color.clear.frame(width: span + 10)
            HStack(spacing: 9) {
                if media.isPlaying || !media.trackTitle.isEmpty {
                    CompactMusicHUDView()
                } else {
                    OrbitalTelemetry()
                }
                Spacer(minLength: 0)
                Button(action: coordinator.togglePalette) {
                    HStack(spacing: 5) {
                        Image(systemName: "magnifyingglass")
                        Text("⌘K").font(.system(size: 11, weight: .semibold, design: .rounded))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .foregroundStyle(coordinator.isPalettePresented ? .black : accent)
                    .background(coordinator.isPalettePresented ? accent : accent.opacity(0.10),
                                in: RoundedRectangle(cornerRadius: skin.radius(12)))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityLabel(loc("Commands", "Команды"))
                .accessibilityIdentifier("hud.commands")
                .help(loc("Search tools and actions  ⌘K", "Найти инструмент или действие  ⌘K"))
            }
            .frame(width: side)
        }
        .frame(height: max(34, coordinator.notchSize.height))
        .background(.black)
    }

    private var navigation: some View {
        HStack(spacing: 4) {
            ForEach(NotchTab.allCases) { tab in
                NotchRailTabButton(
                    tab: tab, isSelected: tab == coordinator.selectedTab && !coordinator.isPalettePresented,
                    namespace: tabAnimation
                ) { coordinator.select(tab) }
            }
            Divider().frame(height: 17).padding(.horizontal, 4)
            OrbitalIconButton(
                symbol: coordinator.isPinned ? "pin.fill" : "pin",
                title: coordinator.isPinned ? loc("Unpin panel", "Открепить панель") : loc("Pin panel", "Закрепить панель"),
                shortcut: "⌘P", selected: coordinator.isPinned
            ) { coordinator.isPinned.toggle() }
            .accessibilityIdentifier("hud.pin")
            OrbitalIconButton(symbol: "chevron.up", title: loc("Collapse", "Свернуть"), shortcut: "Esc") {
                coordinator.collapse()
            }
            .accessibilityIdentifier("hud.collapse")
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(skin.illustrated ? skin.palette.lower.opacity(0.86) : Color.white.opacity(orbital ? 0.022 : 0.06))
        .overlay {
            if skin.illustrated { SkinRegistration(theme: skin, isRail: true) }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(V2Colors.edge).frame(height: 1) }
        .padding(.bottom, 10)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: coordinator.selectedTab)
    }

    private var closedNotch: some View {
        let wing = coordinator.wingWidth
        return Button(action: { coordinator.open() }) {
            HStack(spacing: 0) {
                if wing > 0 {
                    HStack(spacing: 4) {
                        if !shelf.items.isEmpty {
                            Image(systemName: "tray.fill")
                            Text(shelf.items.count > 99 ? "99+" : String(shelf.items.count))
                        } else if timer.isRunning {
                            OrbitProgress(timer: timer, color: skin.palette.positive)
                        } else {
                            Image(systemName: "music.note")
                        }
                    }
                    .frame(width: wing)
                }
                Color.clear.frame(width: coordinator.notchSize.width)
                if wing > 0 {
                    Group {
                        if timer.isRunning {
                            Text(timer.timeString)
                                .foregroundStyle(timer.isPaused ? V2Colors.amber : (skin.palette.positive))
                        } else if media.isPlaying {
                            LiveWaveformView(isPlaying: true, barColor: accent, maxHeight: 13)
                        } else {
                            Image(systemName: "chevron.down")
                        }
                    }
                    .frame(width: wing)
                }
            }
            .foregroundStyle(accent)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("hud.expand")
        .accessibilityLabel(loc("Open HyperNotch", "Открыть HyperNotch"))
        .accessibilityValue(timer.isRunning ? timer.timeString : loc("Shelf: \(shelf.items.count)", "На полке: \(shelf.items.count)"))
    }
}

@MainActor
struct NotchRailTabButton: View {
    let tab: NotchTab
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @ObservedObject private var theme = ThemeManager.shared
    @State private var hovering = false
    private var skin: AppTheme { theme.currentTheme }
    private var accent: Color { skin.palette.accent }
    private var selectedInk: Color {
        switch skin {
        case .acid: return V2Colors.void
        case .redline: return V2Colors.milk
        default: return accent
        }
    }
    private var selectedFill: Color {
        switch skin {
        case .redline: return Color(hex: "89122B")
        case .acid: return accent
        case .matrix: return skin.palette.line.opacity(0.18)
        case .blueprint: return skin.palette.signal.opacity(0.19)
        default: return accent.opacity(0.13)
        }
    }

    // Give the longest labels their intrinsic space before distributing the
    // remaining rail width. At higher text sizes fall back to a single symbol.
    private var minimumColumnWidth: CGFloat {
        switch tab {
        case .settings: return 98
        case .myDashboard: return 91
        case .aiQuota, .webTools, .devTools: return 85
        default: return 0
        }
    }

    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 12, weight: .semibold))
                    Text(tab.localizedTitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                }
                .fixedSize(horizontal: true, vertical: false)
                Image(systemName: tab.icon)
                    .font(.system(size: 12, weight: .semibold))
            }
            .padding(.horizontal, 3)
            .frame(minWidth: minimumColumnWidth, maxWidth: .infinity, minHeight: 32)
            .foregroundStyle(isSelected ? selectedInk : (hovering ? Color.white : V2Colors.dim))
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: skin.radius(9), style: .continuous)
                        .fill(selectedFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: skin.radius(9), style: .continuous)
                                .strokeBorder(skin.illustrated ? skin.palette.line : accent.opacity(0.3))
                        }
                        .matchedGeometryEffect(id: "activeTab", in: namespace)
                } else if hovering {
                    RoundedRectangle(cornerRadius: skin.radius(9)).fill(Color.white.opacity(0.07))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(tab.localizedTitle)
        .accessibilityIdentifier("hud.tab.\(tab.indexString)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help("\(tab.localizedTitle)   ⌘\(tab.indexString.suffix(1))")
    }
}
