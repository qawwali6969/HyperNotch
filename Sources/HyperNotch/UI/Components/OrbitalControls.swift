import SwiftUI

/// Matte background; only the rim and the controls catch light.
struct OrbitalSurface: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.black, V2Colors.bg, V2Colors.ink],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [V2Colors.ice.opacity(0.065), .clear],
                           center: .bottomLeading, startRadius: 5, endRadius: 330)
            RadialGradient(colors: [V2Colors.violet.opacity(0.055), .clear],
                           center: .topTrailing, startRadius: 12, endRadius: 340)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct OrbitalMark: View {
    let tint: Color

    var body: some View {
        ZStack {
            Circle().fill(tint).frame(width: 8, height: 8)
            Ellipse().stroke(tint, lineWidth: 1.4)
                .frame(width: 23, height: 10)
                .rotationEffect(.degrees(-32))
            Circle().fill(.white).frame(width: 3.5, height: 3.5).offset(x: 7, y: -7)
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

@MainActor
struct OrbitalIconButton: View {
    let symbol: String
    let title: String
    var shortcut = ""
    var selected = false
    var size: CGFloat = 28
    var action: () -> Void
    @State private var hovered = false
    @ObservedObject private var theme = ThemeManager.shared
    private var accent: Color { theme.currentTheme != .classicV1 ? V2Colors.ice1 : .white }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size >= 28 ? 12 : 11, weight: .semibold))
                .foregroundStyle(selected ? accent : (hovered ? .white : V2Colors.dim))
                .frame(width: size, height: size)
                .background(
                    selected ? accent.opacity(0.16) : Color.white.opacity(hovered ? 0.14 : 0.05),
                    in: RoundedRectangle(cornerRadius: theme.currentTheme.radius(8))
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(shortcut.isEmpty ? title : "\(title)   \(shortcut)")
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Only display real counts. A configured provider is not necessarily reachable:
/// failed reports use a separate symbol and expose their count.
@MainActor
struct OrbitalTelemetry: View {
    @ObservedObject private var shelf = ShelfManager.shared
    @ObservedObject private var tracker = LLMTrackerManager.shared
    @ObservedObject private var coordinator = NotchStateCoordinator.shared
    @ObservedObject private var theme = ThemeManager.shared
    private var failures: Int { tracker.activeQuotas.filter(\.isError).count }

    var body: some View {
        HStack(spacing: 14) {
            metric(.shelf, "tray.fill", "\(shelf.items.count)", V2Colors.ice1)
            if failures > 0 {
                metric(.aiQuota, "exclamationmark.triangle", "\(failures)", V2Colors.amber,
                       detail: loc("Provider errors", "Ошибки провайдеров"))
            } else {
                metric(.aiQuota, "sparkles", "\(tracker.activeQuotas.count)", V2Colors.violet,
                       detail: loc("AI providers", "Провайдеры AI"))
            }
        }
        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
        .monospacedDigit()
    }

    private func metric(_ tab: NotchTab, _ icon: String, _ value: String, _ color: Color, detail: String? = nil) -> some View {
        Button(action: { coordinator.select(tab) }) {
            HStack(spacing: 5) {
                Image(systemName: icon).foregroundStyle(theme.currentTheme != .classicV1 ? color : .white)
                Text(value).foregroundStyle(V2Colors.milk)
            }
            .frame(minWidth: 34, minHeight: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(detail ?? tab.localizedTitle)
        .accessibilityValue(value)
        .help("\(detail ?? tab.localizedTitle): \(value)")
    }
}

extension Notification.Name {
    static let stepThroughCommands = Notification.Name("HyperNotch.stepThroughCommands")
}

@MainActor
struct OrbitalCommandPalette: View {
    private struct Entry: Identifiable {
        let id: String
        let symbol: String
        let title: String
        let hint: String
        let keywords: String
        let perform: () -> Void
    }

    @ObservedObject private var coordinator = NotchStateCoordinator.shared
    @ObservedObject private var timer = NotchTimerManager.shared
    @ObservedObject private var web = WebToolsManager.shared
    @ObservedObject private var shelf = ShelfManager.shared
    @ObservedObject private var theme = ThemeManager.shared
    @FocusState private var searchFocused: Bool
    @State private var selection = 0
    private var accent: Color { theme.currentTheme != .classicV1 ? V2Colors.ice1 : .white }

    private var matches: [Entry] {
        var options = NotchTab.allCases.map { tab in
            Entry(id: tab.id, symbol: tab.icon, title: tab.localizedTitle, hint: "⌘\(tab.indexString.suffix(1))",
                  keywords: "\(tab.rawValue) \(tabKeywords(tab))") { coordinator.select(tab) }
        }
        if !shelf.items.isEmpty && !shelf.isCopying {
            options.append(Entry(id: "copyContext", symbol: "doc.on.doc",
                                 title: loc("Copy shelf context", "Скопировать контекст полки"),
                                 hint: "Markdown", keywords: "copy context markdown контекст файлы") {
                coordinator.select(.shelf)
                Task { await shelf.copyContext() }
            })
        }
        options.append(Entry(id: "captureText", symbol: "text.viewfinder",
                             title: loc("Copy text from the screen", "Скопировать текст с экрана"),
                             hint: "OCR", keywords: "ocr распознать текст область") {
            coordinator.select(.screenshots)
            ScreenOCRManager.shared.captureScreenAreaAndRecognize()
        })
        options.append(Entry(id: "capture", symbol: "camera.viewfinder",
                             title: loc("Capture an area", "Сделать снимок области"),
                             hint: loc("Screen", "Экран"), keywords: "скриншот screenshot screen") {
            coordinator.select(.screenshots)
            ScreenshotManager.shared.captureArea()
        })
        let focusTitle = timer.isRunning
            ? (timer.isPaused ? loc("Resume timer", "Продолжить таймер") : loc("Pause timer", "Приостановить таймер"))
            : loc("Start focus timer", "Начать фокус-сессию")
        options.append(Entry(id: "focus", symbol: "timer", title: focusTitle,
                             hint: timer.isRunning ? timer.timeString : "25:00",
                             keywords: "timer start focus pomodoro таймер фокус") {
            if !timer.isRunning { timer.start(minutes: 25, label: loc("Focus", "Фокус")) }
            else if timer.isPaused { timer.resume() }
            else { timer.pause() }
        })
        options.append(Entry(id: "pin", symbol: "pin",
                             title: coordinator.isPinned ? loc("Unpin panel", "Открепить панель") : loc("Pin panel", "Закрепить панель"),
                             hint: "⌘P", keywords: "pin закрепить") { coordinator.isPinned.toggle() })
        for item in web.items {
            options.append(Entry(id: item.id.uuidString, symbol: item.iconName, title: item.title,
                                 hint: loc("Open in browser", "Открыть в браузере"), keywords: "web веб") {
                web.open(item: item)
            })
        }
        let terms = coordinator.commandQuery.split(whereSeparator: \.isWhitespace)
        return options.filter { item in
            let text = item.title + " " + item.keywords
            return terms.allSatisfy { text.localizedCaseInsensitiveContains(String($0)) }
        }
    }

    private func tabKeywords(_ tab: NotchTab) -> String {
        switch tab {
        case .shelf: return "files полка файлы"
        case .clipboard: return "буфер clipboard текст snippets quick ai"
        case .screenshots: return "screenshots снимки скриншоты"
        case .devTools: return "developer ports tokens costs цена токены порты localhost"
        case .webTools: return "web apps bookmarks ссылки сайты"
        case .myDashboard: return "metrics stats метрики дашборд"
        case .aiQuota: return "providers limits квоты провайдеры"
        case .settings: return "updates appearance language настройки обновления тема язык"
        }
    }

    private func run(_ entry: Entry) {
        coordinator.isPalettePresented = false
        entry.perform()
    }

    var body: some View {
        let entries = matches
        return VStack(spacing: 7) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(accent)
                let searchTitle = loc("Find a tool, action or web app", "Найти инструмент, команду или сайт")
                TextField("", text: $coordinator.commandQuery)
                    .textFieldStyle(.plain)
                    .accessibilityLabel(searchTitle)
                    .background(alignment: .leading) {
                        if coordinator.commandQuery.isEmpty {
                            Text(searchTitle)
                                .font(.system(size: 15))
                                .foregroundStyle(V2Colors.dim)
                                .padding(.leading, 2)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .font(.system(size: 15))
                    .focused($searchFocused)
                    .accessibilityIdentifier("hud.commands.query")
                    .onSubmit {
                        if entries.indices.contains(selection) { run(entries[selection]) }
                    }
                if !coordinator.commandQuery.isEmpty {
                    OrbitalIconButton(symbol: "xmark.circle.fill", title: loc("Clear search", "Очистить поиск"), size: 24) {
                        coordinator.commandQuery = ""
                        searchFocused = true
                    }
                }
                Button(loc("Close", "Закрыть")) { coordinator.isPalettePresented = false }
                    .buttonStyle(.plain)
                    .foregroundStyle(V2Colors.dim)
                    .accessibilityIdentifier("hud.commands.close")
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .heroInputBox(cornerRadius: 10)
            .overlay {
                RoundedRectangle(cornerRadius: theme.currentTheme.radius(10)).strokeBorder(searchFocused ? accent : .clear, lineWidth: 1.5)
                    .allowsHitTesting(false)
            }

            if entries.isEmpty {
                Text(loc("No matching commands. Try “timer” or “files”.", "Ничего не найдено. Попробуйте «таймер» или «файлы»."))
                    .font(.system(size: 13))
                    .foregroundStyle(V2Colors.dim)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list(entries)
            }

            HStack(spacing: 18) {
                Text(loc("↑ ↓  Select", "↑ ↓  Выбор"))
                Text(loc("↩  Run", "↩  Запустить"))
                Text(coordinator.commandQuery.isEmpty ? loc("Esc  Close", "Esc  Закрыть") : loc("Esc  Clear", "Esc  Сбросить"))
                Spacer()
                Text("\(entries.count)").monospacedDigit()
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(V2Colors.dim)
            .padding(.horizontal, 6)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .onAppear { searchFocused = true }
        .onChange(of: coordinator.commandQuery) { _, _ in selection = 0 }
        .onReceive(NotificationCenter.default.publisher(for: .stepThroughCommands)) { note in
            guard let step = note.object as? Int, !entries.isEmpty else { return }
            selection = (selection + step + entries.count) % entries.count
        }
    }

    private func list(_ entries: [Entry]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(entries.indices, id: \.self) { index in
                        let entry = entries[index]
                        let selected = selection == index
                        Button(action: { run(entry) }) {
                            HStack(spacing: 10) {
                                Image(systemName: entry.symbol).frame(width: 20)
                                Text(entry.title).lineLimit(1)
                                Spacer()
                                Text(entry.hint).font(.system(size: 11, design: .monospaced))
                            }
                            .font(.system(size: 13, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? accent : V2Colors.milk)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(selected ? accent.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: theme.currentTheme.radius(8)))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("hud.command.\(entry.id)")
                        .id(index)
                    }
                }
            }
            .onChange(of: selection) { _, next in proxy.scrollTo(next) }
            .onChange(of: coordinator.commandQuery) { _, _ in proxy.scrollTo(0, anchor: .top) }
        }
    }
}
