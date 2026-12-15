import SwiftUI

@MainActor
struct SettingsView: View {
    @ObservedObject private var clipboard = ClipboardManager.shared
    @ObservedObject private var web = WebToolsManager.shared
    @ObservedObject private var coordinator = NotchStateCoordinator.shared
    @ObservedObject private var ai = QuickAIEngine.shared
    @ObservedObject private var tracker = LLMTrackerManager.shared
    @ObservedObject private var localization = LocalizationManager.shared
    @ObservedObject private var updater = UpdateManager.shared
    @ObservedObject private var theme = ThemeManager.shared

    private enum SectionID: String, CaseIterable {
        case appearance, integrations, shortcuts, updates

        @MainActor var title: String {
            switch self {
            case .appearance: return loc("Appearance", "Оформление")
            case .integrations: return loc("Quick AI", "Быстрый AI")
            case .shortcuts: return loc("Controls & data", "Управление")
            case .updates: return loc("Updates", "Обновления")
            }
        }

        var symbol: String {
            switch self {
            case .appearance: return "paintpalette"
            case .integrations: return "sparkles"
            case .shortcuts: return "keyboard"
            case .updates: return "arrow.down.circle"
            }
        }
    }

    @State private var section: SectionID = .appearance
    @State private var confirmClear = false
    @State private var geminiKey = ""
    @State private var zaiKey = ""

    private var accent: Color { theme.currentTheme == .engineeringV2 ? V2Colors.ice1 : .white }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(NotchTab.settings.localizedTitle)
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text("v\(updater.currentVersion)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(V2Colors.dim)
                }
                .padding(.horizontal, 9)
                .frame(height: 29)
                ForEach(SectionID.allCases, id: \.self) { item in
                    sidebarButton(item)
                }
            }
            .frame(width: 168)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch section {
                    case .appearance: appearance
                    case .integrations: integrations
                    case .shortcuts: shortcuts
                    case .updates: updates
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            }
            .id(section)
            .heroGlassCard(cornerRadius: 15)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
        .font(.system(size: 12))
        .foregroundStyle(V2Colors.milk)
        .onAppear {
            if updater.updateAvailable || updater.isChecking || updater.errorMessage != nil { section = .updates }
        }
        .onChange(of: updater.isChecking) { _, checking in
            if checking { section = .updates }
        }
    }

    private func sidebarButton(_ item: SectionID) -> some View {
        let active = item == section
        return Button(action: { section = item }) {
            HStack(spacing: 8) {
                Image(systemName: item.symbol).frame(width: 17)
                Text(item.title)
                Spacer()
                if item == .updates && (updater.updateAvailable || updater.errorMessage != nil) {
                    Image(systemName: updater.errorMessage == nil ? "arrow.down" : "exclamationmark.triangle")
                        .foregroundStyle(updater.errorMessage == nil ? V2Colors.lime : V2Colors.amber)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(active ? accent : V2Colors.dim)
            .padding(.horizontal, 8)
            .frame(height: 33)
            .background(active ? accent.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("settings.\(item.rawValue)")
    }

    private var appearance: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ForEach(AppTheme.allCases) { option in
                    themePreview(option)
                }
            }
            HStack {
                Text(loc("Language", "Язык"))
                Spacer()
                Picker(loc("Language", "Язык"), selection: Binding(
                    get: { localization.currentLanguage },
                    set: { localization.setLanguage($0) }
                )) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.displayName).tag(language)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 208)
            }
            Divider()
            HStack(spacing: 8) {
                Text(loc("Open links in", "Открывать ссылки"))
                Spacer()
                Picker(loc("Browser", "Браузер"), selection: $web.selectedBrowser) {
                    ForEach(TargetBrowser.allCases) { browser in
                        Text(browser == .defaultBrowser ? loc("System default", "По умолчанию") : browser.rawValue)
                            .tag(browser)
                    }
                }
                .labelsHidden()
                .frame(width: 148)
                Picker(loc("Open mode", "Режим открытия"), selection: $web.openMode) {
                    ForEach(OpenTargetMode.allCases) { mode in Text(mode.localizedTitle).tag(mode) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 180)
            }
        }
    }

    private func themePreview(_ option: AppTheme) -> some View {
        let selected = option == theme.currentTheme
        let orbit = option == .engineeringV2
        let tint = orbit ? V2Colors.ice1 : Color.white
        return Button(action: { theme.setTheme(option) }) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    OrbitalMark(tint: tint)
                    Text(option.displayName).font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? tint : V2Colors.faint)
                }
                Text(option.subtitle).font(.system(size: 11)).foregroundStyle(V2Colors.dim).lineLimit(1)
                HStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { index in
                        let palette = orbit ? [V2Colors.ice, V2Colors.ice2, V2Colors.violet, V2Colors.lime]
                            : [Color.white, Color(white: 0.8), Color(white: 0.65), Color(white: 0.45)]
                        Capsule().fill(palette[index]).frame(height: 4)
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(11)
            .frame(maxWidth: .infinity)
            .background(orbit ? Color(hex: "121F2D") : Color(white: 0.07), in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(selected ? tint : V2Colors.edge, lineWidth: 1.5) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.displayName)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings.theme.\(option.rawValue)")
    }

    private var integrations: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(loc("Quick AI provider", "Провайдер AI")).font(.headline)
                Spacer()
                Picker(loc("Provider", "Провайдер"), selection: $ai.selectedProvider) {
                    ForEach(QuickAIProvider.allCases) { provider in Text(provider.localizedName).tag(provider) }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 326)
            }
            Text(loc("Quick AI sends your selected text to a provider. Auto may try Gemini, then Z.ai. Charges depend on your plan.",
                     "Быстрый AI отправляет выбранный текст провайдеру. В авторежиме после Gemini возможен запрос к Z.ai. Стоимость зависит от тарифа."))
                .foregroundStyle(V2Colors.dim)
                .fixedSize(horizontal: false, vertical: true)
            keyRow("Google Gemini", draft: $geminiKey, stored: $tracker.geminiApiKey)
            keyRow("Z.ai", draft: $zaiKey, stored: $tracker.zaiApiKey)
            V2GlassButton(title: loc("Providers and AI quotas", "Провайдеры и квоты AI"), icon: "arrow.right") {
                coordinator.select(.aiQuota)
            }
        }
    }

    private func keyRow(_ name: String, draft: Binding<String>, stored: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Text(name).frame(width: 105, alignment: .leading)
            SecureField(stored.wrappedValue.isEmpty ? "API key" : loc("Replace saved key", "Заменить ключ"), text: draft)
                .textFieldStyle(.plain)
                .padding(7)
                .heroInputBox()
                .accessibilityLabel("\(name) API key")
            if !stored.wrappedValue.isEmpty {
                V2Chip(loc("Saved", "Сохранён"), style: .ice, icon: "checkmark")
            }
            V2GlassButton(title: loc("Save", "Сохранить"), icon: "checkmark") {
                let value = draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else { return }
                stored.wrappedValue = value
                draft.wrappedValue = ""
            }
            .disabled(draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var shortcuts: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(loc("With HyperNotch focused", "Когда панель активна")).font(.headline)
            shortcut("⌘K", loc("Find actions and web apps", "Поиск команд и сайтов"))
            shortcut("⌘1–8", loc("Switch tabs", "Выбрать вкладку"))
            shortcut("⌘P", loc("Pin or unpin the panel", "Закрепить или открепить панель"))
            shortcut("Esc", loc("Clear command search, dismiss or collapse", "Сбросить поиск команд, закрыть или свернуть"))
            Divider()
            HStack(spacing: 8) {
                Text(loc("Clipboard history", "История буфера"))
                Spacer()
                V2GlassButton(title: loc("Clear history…", "Очистить историю…"), icon: "trash") {
                    confirmClear = true
                }
                .disabled(clipboard.history.isEmpty)
                .alert(loc("Clear clipboard history?", "Очистить историю буфера?"), isPresented: $confirmClear) {
                    Button(loc("Cancel", "Отмена"), role: .cancel) {}
                    Button(loc("Clear all", "Удалить всё"), role: .destructive) { clipboard.clearAll() }
                } message: {
                    Text(loc("This removes all saved snippets, including pins.", "Все записи, в том числе закреплённые, будут удалены."))
                }
            }
        }
    }

    private func shortcut(_ keys: String, _ title: String) -> some View {
        HStack {
            Text(title).foregroundStyle(V2Colors.dim)
            Spacer()
            Text(keys).font(.system(size: 12, weight: .semibold, design: .monospaced))
        }
    }

    private var updates: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("HyperNotch \(updater.currentVersion)").font(.headline)
                Spacer()
                if updater.updateAvailable {
                    V2Chip("→ \(updater.latestVersion)", style: .ice)
                }
                V2GlassButton(title: updater.isChecking ? loc("Checking…", "Проверка…") : loc("Check for updates", "Проверить обновления"),
                              icon: "arrow.clockwise") {
                    Task { await updater.checkForUpdates(silent: false) }
                }
                .disabled(updater.isChecking || updater.isDownloading)
                .accessibilityIdentifier("settings.updates.check")
            }
            if let error = updater.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(V2Colors.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let status = updater.statusMessage {
                Text(status).foregroundStyle(updater.isUpToDate ? V2Colors.lime : V2Colors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if updater.isDownloading {
                ProgressView(value: min(1, max(0, updater.downloadProgress))) {
                    Text(loc("Downloading update…", "Загрузка обновления…"))
                }
            } else if updater.updateAvailable {
                V2GlassButton(title: loc("Update & relaunch", "Обновить и перезапустить"), icon: "arrow.down.circle", isKey: true) {
                    Task { await updater.installUpdate() }
                }
                .disabled(updater.isChecking)
                .accessibilityIdentifier("settings.updates.install")
            }
            if updater.updateAvailable && !updater.releaseNotes.isEmpty {
                Divider()
                Text(verbatim: updater.releaseNotes).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(V2Colors.dim)
            }
        }
    }
}
