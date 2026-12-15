import SwiftUI
import HyperNotchCore

@MainActor
struct ClipboardView: View {
    @ObservedObject var quickAI = QuickAIEngine.shared
    @ObservedObject var manager = ClipboardManager.shared
    @ObservedObject var localization = LocalizationManager.shared
    @State private var copiedId: UUID?

    var body: some View {
        let items = manager.filteredItems
        ZStack {
            VStack(spacing: 8) {
                V2ModuleHeader(tab: .clipboard, statusText: manager.isPaused
                    ? loc("Capture paused", "Запись на паузе")
                    : loc("\(items.count) shown · in memory", "Показано: \(items.count) · в памяти")) {
                    pauseControls
                    V2GlassButton(title: loc("Clear unpinned", "Убрать незакреплённые"), icon: "trash") {
                        manager.clearUnpinned()
                    }
                    .disabled(!manager.history.contains { !$0.isPinned })
                }

                controls
                if items.isEmpty {
                    emptyState
                } else {
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(spacing: 6) {
                            ForEach(items) { item in
                                ClipboardRowView(item: item, copiedId: $copiedId)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                    }
                }
            }

            if quickAI.isPresented {
                Color.black.opacity(0.48)
                    .ignoresSafeArea()
                    .onTapGesture { quickAI.isPresented = false }
                AIResultModalView().padding(.horizontal, 20).padding(.vertical, 10)
            }
        }
    }

    @ViewBuilder
    private var pauseControls: some View {
        if let deadline = manager.resumeAt {
            Label {
                Text(deadline, style: .timer).monospacedDigit()
            } icon: {
                Image(systemName: "timer")
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(V2Colors.amber)
            .accessibilityLabel(loc("History resumes at ", "Запись возобновится в ") +
                                deadline.formatted(date: .omitted, time: .standard))
            .help(loc("Resumes at ", "Запись возобновится в ") +
                  deadline.formatted(date: .omitted, time: .standard))
        }
        if !manager.isPaused {
            V2GlassButton(title: loc("15 min", "15 мин"), icon: "timer") {
                manager.pauseForQuarterHour()
            }
            .keyboardShortcut("p", modifiers: [.command, .option])
            .accessibilityIdentifier("clipboard.pause15")
            .accessibilityLabel(loc("Pause clipboard history for 15 minutes", "Приостановить запись истории на 15 минут"))
            .help(loc("Pause history for 15 minutes (⌥⌘P)", "Приостановить запись истории на 15 минут (⌥⌘P)"))
        }
        V2GlassButton(title: manager.isPaused ? loc("Resume", "Продолжить") : loc("Pause", "Пауза"),
                      icon: manager.isPaused ? "play.fill" : "pause.fill",
                      isKey: manager.isPaused) {
            manager.setPaused(!manager.isPaused)
        }
        .keyboardShortcut("p", modifiers: [.command, .shift])
        .accessibilityIdentifier("clipboard.pause")
        .accessibilityLabel(manager.isPaused ? loc("Resume clipboard history", "Возобновить запись истории")
            : loc("Pause history until resumed or app restart", "Приостановить запись до возобновления или перезапуска"))
        .help(manager.isPaused ? loc("Resume history (⇧⌘P)", "Возобновить запись (⇧⌘P)")
            : loc("Pause history until resumed or app restart (⇧⌘P)",
                  "Остановить запись до возобновления или перезапуска (⇧⌘P)"))
    }

    private var controls: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(V2Colors.dim)
                TextField(loc("Search history", "Поиск в истории"), text: $manager.searchQuery)
                    .accessibilityIdentifier("clipboard.search")
                if !manager.searchQuery.isEmpty {
                    Button { manager.searchQuery = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(V2Colors.dim)
                    }
                    .buttonStyle(.plain).accessibilityLabel(loc("Clear search", "Сбросить поиск"))
                }
            }
            .padding(.horizontal, 9).frame(height: 29).heroInputBox(cornerRadius: 9)

            Picker(loc("Filter", "Фильтр"), selection: $manager.filter) {
                Text(loc("All", "Все")).tag(ClipboardFilter.all)
                Text(loc("Pinned", "Закреплённые")).tag(ClipboardFilter.pinned)
                Text(loc("Code", "Код")).tag(ClipboardFilter.code)
            }
            .labelsHidden().pickerStyle(.segmented).frame(width: 240)
            .accessibilityIdentifier("clipboard.filter")

            HStack(spacing: 6) {
                Image(systemName: "sparkles").foregroundStyle(V2Colors.ice1)
                TextField(loc("Ask AI…", "Спросить ИИ…"), text: $quickAI.quickPromptQuery)
                    .onSubmit { quickAI.submitQuickPrompt() }
                Button { quickAI.submitQuickPrompt() } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 17)).foregroundStyle(V2Colors.ice1)
                }
                .buttonStyle(.plain)
                .disabled(quickAI.quickPromptQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || quickAI.isGenerating)
                .accessibilityLabel(loc("Send to AI", "Отправить ИИ"))
            }
            .padding(.horizontal, 9).frame(width: 212, height: 29)
            .heroInputBox(cornerRadius: 9)
        }
        .padding(.horizontal, 16)
        .font(.system(size: 12))
        .foregroundStyle(V2Colors.milk)
        .textFieldStyle(.plain)
    }

    private var emptyState: some View {
        let filtered = !manager.searchQuery.isEmpty || manager.filter != .all
        return VStack(spacing: 8) {
            Image(systemName: filtered ? "text.magnifyingglass" : (manager.isPaused ? "pause.circle" : "doc.on.clipboard"))
                .font(.system(size: 26, weight: .medium)).foregroundStyle(V2Colors.ice1)
            if filtered {
                Text(loc("No matches", "Совпадений нет"))
                V2GlassButton(title: loc("Reset filters", "Сбросить фильтры"), icon: "arrow.counterclockwise") {
                    manager.searchQuery = ""
                    manager.filter = .all
                }
            } else if manager.isPaused {
                Text(loc("New copies won’t enter history", "Новые записи не попадают в историю"))
            } else {
                Text(loc("Copy text or code to start", "Скопируйте текст или код"))
                Text(loc("Up to 50 items · 256 KiB each · suspected secrets skipped",
                         "До 50 записей по 256 КиБ · возможные секреты пропускаются"))
                    .font(.system(size: 11)).foregroundStyle(V2Colors.dim)
            }
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(V2Colors.milk)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 12)
    }
}

@MainActor
struct ClipboardRowView: View {
    let item: ClipboardItem
    @Binding var copiedId: UUID?
    @ObservedObject var manager = ClipboardManager.shared
    @ObservedObject var localization = LocalizationManager.shared
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: item.isCodeSnippet ? "curlybraces" : "text.alignleft")
                .font(.system(size: 13, weight: .medium))
                .frame(width: 28, height: 28)
                .background(Circle().fill(V2Colors.ice.opacity(0.10)))
                .foregroundStyle(V2Colors.ice1)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.preview)
                    .font(.system(size: 12, design: item.isCodeSnippet ? .monospaced : .default))
                    .lineLimit(2)
                    .foregroundStyle(V2Colors.milk)
                Text(item.timestamp, style: .time)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(V2Colors.dim)
            }

            Spacer(minLength: 6)
            HStack(spacing: 6) {
                Menu {
                    ForEach([AIActionType.explain, .summarize, .translate, .fix]) { action in
                        Button { QuickAIEngine.shared.executeAction(action, on: item.content) } label: {
                            Label(action.localizedTitle, systemImage: action.icon)
                        }
                    }
                } label: {
                    Label(loc("AI", "ИИ"), systemImage: "sparkles")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(V2Colors.ice1)
                }
                .menuStyle(.borderlessButton).fixedSize()
                .help(loc("Send this item to your AI provider", "Отправить эту запись вашему ИИ-провайдеру"))

                actionButton("note.text.badge.plus", loc("Save to Notes", "Сохранить в Заметки")) {
                    let first = item.content.prefix(45).prefix { !$0.isNewline }
                    AppleNotesManager.shared.createNote(title: String(first), content: item.content)
                }
                actionButton(item.isPinned ? "pin.fill" : "pin",
                             item.isPinned ? loc("Unpin", "Открепить") : loc("Pin", "Закрепить"),
                             highlighted: item.isPinned) {
                    manager.togglePin(item: item)
                }
                V2GlassButton(title: copiedId == item.id ? loc("Copied", "Готово") : loc("Copy", "Копировать"),
                              icon: copiedId == item.id ? "checkmark" : "doc.on.doc") {
                    if manager.copyToPasteboard(item: item) {
                        copiedId = item.id
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                            if copiedId == item.id { copiedId = nil }
                        }
                    }
                }
                actionButton("xmark", loc("Remove", "Убрать")) { manager.remove(item: item) }
            }
            .fixedSize()
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .heroGlassCard(cornerRadius: 12, isHovered: isHovered)
        .onHover { isHovered = $0 }
    }

    private func actionButton(_ symbol: String, _ title: String, highlighted: Bool = false,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .foregroundStyle(highlighted ? V2Colors.amber : V2Colors.dim)
                .frame(width: 25, height: 25)
                .background(Circle().fill(Color.white.opacity(0.06)))
        }
        .buttonStyle(.plain).help(title).accessibilityLabel(title)
    }
}
