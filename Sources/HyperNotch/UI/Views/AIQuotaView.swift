import SwiftUI

enum AIPresetType: String, CaseIterable, Identifiable {
    case gemini = "Gemini"
    case claude = "Claude"
    case codex = "Codex / OpenAI"
    case grok = "Grok (xAI)"
    case zai = "Z.ai (GLM)"
    case openRouter = "OpenRouter"
    case deepSeek = "DeepSeek"
    case ollama = "Ollama"
    case custom = "+ Кастомный / Jev"
    
    var id: String { rawValue }
    
    @MainActor
    var localizedTitle: String {
        switch self {
        case .custom: return loc("+ Custom / Jev", "+ Кастомный / Jev")
        default: return rawValue
        }
    }
    
    var icon: String {
        switch self {
        case .gemini: return "sparkles"
        case .claude: return "bubble.left.and.bubble.right.fill"
        case .codex: return "chevron.left.forwardslash.chevron.right"
        case .grok: return "bolt.fill"
        case .zai: return "network"
        case .openRouter: return "arrow.triangle.branch"
        case .deepSeek: return "brain.head.profile"
        case .ollama: return "desktopcomputer"
        case .custom: return "slider.horizontal.3"
        }
    }
}

struct AIQuotaView: View {
    @ObservedObject private var theme = ThemeManager.shared
    @ObservedObject var tracker = LLMTrackerManager.shared
    @ObservedObject var coordinator = NotchStateCoordinator.shared
    @ObservedObject var localization = LocalizationManager.shared
    @State private var isManaging = false
    
    var body: some View {
        VStack(spacing: 8) {
            // V2 Module Header
            V2ModuleHeader(
                tab: .aiQuota,
                statusText: tracker.isRefreshing ? loc("Refreshing…", "Обновление…")
                    : loc("Providers: \(tracker.activeQuotas.count)", "Провайдеры: \(tracker.activeQuotas.count)")
            ) {
                V2GlassButton(
                    title: isManaging ? loc("Done", "Готово") : loc("Add", "Добавить"),
                    icon: isManaging ? "checkmark" : "plus",
                    isKey: isManaging
                ) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        isManaging.toggle()
                    }
                    if !isManaging {
                        Task {
                            await tracker.refreshAll()
                        }
                    }
                }
                
                OrbitalIconButton(symbol: "arrow.clockwise", title: loc("Refresh quotas", "Обновить квоты")) {
                    Task { await tracker.refreshAll() }
                }
                .disabled(tracker.isRefreshing)
            }
            
            // Content
            if isManaging {
                AIProviderManagerView(onDone: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        isManaging = false
                    }
                })
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                if tracker.activeQuotas.isEmpty && tracker.isRefreshing {
                    ProgressView(loc("Checking providers…", "Проверка провайдеров…"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if tracker.activeQuotas.isEmpty {
                    emptyStateView
                } else {
                    quotaListView
                }
            }
        }
    }
    
    private var emptyStateView: some View {
        HStack(spacing: 22) {
            if theme.currentTheme.illustrated {
                SkinHint(theme: theme.currentTheme, mark: .connect)
            }
            VStack(spacing: 8) {
                if !theme.currentTheme.illustrated {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(V2Colors.ice1)
                        .frame(width: 52, height: 52)
                        .background(V2Colors.ice.opacity(0.08), in: .circle)

                }
                Text(loc("No AI providers connected", "Нет подключенных нейросетей"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)

                Text(loc("Connect Gemini, Claude, Codex, Grok, Z.ai or custom proxy endpoints", "Подключите Gemini, Claude, Codex, Grok, Z.ai или кастомный провайдер (Jev, прокси)"))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                VibeInteractiveHoverButton(
                    text: loc("Add AI Provider", "Добавить нейросеть"),
                    leadingIcon: "plus",
                    icon: "arrow.right",
                    fontSize: 10,
                    horizontalPadding: 12,
                    verticalPadding: 5,
                    minHeight: 26
                ) {
                    withAnimation(.spring) {
                        isManaging = true
                    }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: theme.currentTheme.illustrated ? 460 : .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 8)
    }
    
    private var quotaListView: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(tracker.activeQuotas) { quota in
                    QuotaCard(quota: quota)
                }
                
                // Add More Card
                Button(action: {
                    withAnimation(.spring) {
                        isManaging = true
                    }
                }) {
                    VStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(loc("Add", "Добавить"))
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .frame(width: 90, height: 187)
                    .heroGlassCard(cornerRadius: 13)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }
}

// MARK: - In-Tab AI Provider Manager (Add / Configure Models directly here)
struct AIProviderManagerView: View {
    @ObservedObject var tracker = LLMTrackerManager.shared
    @ObservedObject var localization = LocalizationManager.shared
    var onDone: () -> Void
    
    @State private var selectedTab: AIPresetType = .gemini
    @State private var savedNotice = false
    
    var body: some View {
        VStack(spacing: 8) {
            // Preset Selection Bar
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(AIPresetType.allCases) { preset in
                        let isSelected = selectedTab == preset
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                selectedTab = preset
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: preset.icon)
                                    .font(.system(size: 11))
                                Text(preset.localizedTitle)
                                    .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .monospaced))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.6))
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.white.opacity(0.2) : Color.white.opacity(0.06))
                            )
                            .overlay(
                                Capsule().stroke(isSelected ? Color.white.opacity(0.35) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            
            // Detail Configuration Card for Selected Preset
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 8) {
                    switch selectedTab {
                    case .gemini:
                        Toggle(loc("Enable Google Gemini", "Включить Google Gemini"), isOn: $tracker.enableGemini)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Google AI Studio API Key (AIzaSy...):")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            SecureField("AIzaSy...", text: $tracker.geminiApiKey)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        Text(loc("The API verifies your key. Quota windows require data from Antigravity.", "API проверяет ключ. Данные о квотах поступают из Antigravity."))
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                        
                    case .claude:
                        Toggle(loc("Enable Claude", "Включить Claude"), isOn: $tracker.enableClaude)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text(loc("Session token (optional, saved only):", "Сессионный токен (необязательно, только хранение):"))
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            SecureField("sessionKey...", text: $tracker.claudeSessionToken)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        Text(loc("Usage comes from local Claude Code or Antigravity data, when available.", "Данные о расходе берутся из локального кеша Claude Code или Antigravity, если они есть."))
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                        
                    case .codex:
                        Toggle(loc("Enable Codex / OpenAI", "Включить Codex / OpenAI"), isOn: $tracker.enableCodex)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("OpenAI API Key (sk-...):")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            SecureField("sk-...", text: $tracker.codexApiKey)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        
                    case .grok:
                        Toggle(loc("Enable Grok (xAI)", "Включить Grok (xAI)"), isOn: $tracker.enableGrok)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("xAI API Key (xai-...):")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            SecureField("xai-...", text: $tracker.grokApiKey)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        
                    case .zai:
                        Toggle(loc("Enable Z.ai (Zhipu / GLM)", "Включить Z.ai (Zhipu / GLM)"), isOn: $tracker.enableZai)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Z.ai API Key:")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            SecureField("API Key...", text: $tracker.zaiApiKey)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        
                    case .openRouter:
                        Toggle(loc("Enable OpenRouter", "Включить OpenRouter"), isOn: $tracker.enableOpenRouter)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("OpenRouter API Key (sk-or-v1-...):")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            SecureField("sk-or-v1-...", text: $tracker.openRouterApiKey)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        
                    case .deepSeek:
                        Toggle(loc("Enable DeepSeek", "Включить DeepSeek"), isOn: $tracker.enableDeepSeek)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("DeepSeek API Key (sk-...):")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            SecureField("sk-...", text: $tracker.deepSeekApiKey)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        
                    case .ollama:
                        Toggle(loc("Enable Ollama Local", "Включить Ollama Local"), isOn: $tracker.enableOllama)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Ollama Host URL:")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            TextField("http://127.0.0.1:11434", text: $tracker.ollamaHost)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(5)
                                .heroInputBox(cornerRadius: 6)
                        }
                        
                    case .custom:
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(loc("Custom providers:", "Кастомные провайдеры (Jev, прокси, Mistral и др.):"))
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white)
                                
                                Spacer()
                                
                                Button(action: {
                                    tracker.addCustomProvider()
                                }) {
                                    HStack(spacing: 3) {
                                        Image(systemName: "plus")
                                        Text(loc("Add", "Добавить"))
                                    }
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2.5)
                                    .background(Color.white.opacity(0.12))
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            
                            if tracker.customProviders.isEmpty {
                                Text(loc("Choose Add to set up an OpenAI-compatible endpoint.", "Нажмите «Добавить», чтобы настроить любой OpenAI-совместимый эндпоинт."))
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 4)
                            } else {
                                ForEach($tracker.customProviders) { $item in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Toggle(loc("Enable provider", "Включить провайдера"), isOn: $item.isEnabled)
                                                .toggleStyle(.checkbox)
                                                .labelsHidden()
                                            
                                            TextField(loc("Name (e.g. Jev)", "Название (например, Jev)"), text: $item.name)
                                                .textFieldStyle(.plain)
                                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                                .foregroundStyle(.white)
                                                .padding(3)
                                                .heroInputBox(cornerRadius: 5)
                                                .frame(width: 120)
                                            
                                            Spacer()
                                            
                                            Button(action: {
                                                tracker.removeCustomProvider(id: item.id)
                                            }) {
                                                Image(systemName: "trash")
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(.red.opacity(0.8))
                                                    .padding(3)
                                                    .background(Color.red.opacity(0.12))
                                                    .clipShape(Circle())
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel(loc("Remove provider", "Удалить провайдера"))
                                        }
                                        
                                        HStack(spacing: 6) {
                                            TextField("Base URL (e.g. https://api.z.ai/v1)", text: $item.baseUrl)
                                                .textFieldStyle(.plain)
                                                .font(.system(size: 11.5, design: .monospaced))
                                                .foregroundStyle(.white)
                                                .padding(3)
                                                .heroInputBox(cornerRadius: 5)
                                            
                                            SecureField("API Key", text: $item.apiKey)
                                                .textFieldStyle(.plain)
                                                .font(.system(size: 11.5, design: .monospaced))
                                                .foregroundStyle(.white)
                                                .padding(3)
                                                .heroInputBox(cornerRadius: 5)
                                        }
                                    }
                                    .padding(6)
                                    .background(Color.white.opacity(0.04))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                            }
                        }
                    }
                    
                    // Action Buttons Row
                    HStack {
                        VibeInteractiveHoverButton(
                            text: savedNotice ? loc("Checked", "Проверено") : loc("Connect & refresh", "Подключить и обновить"),
                            leadingIcon: savedNotice ? "checkmark" : "arrow.triangle.2.circlepath",
                            icon: "arrow.right",
                            fontSize: 9.5,
                            horizontalPadding: 10,
                            verticalPadding: 4,
                            minHeight: 24
                        ) {
                            Task {
                                await tracker.refreshAll()
                                savedNotice = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                    savedNotice = false
                                }
                            }
                        }
                        
                        Spacer()
                    }
                    .padding(.top, 4)
                }
                .padding(10)
                .heroGlassCard(cornerRadius: 12)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Measured windows and provider status
@MainActor
struct QuotaWindowRow: View {
    let window: LLMQuotaWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(window.title)
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(2)
                    .foregroundStyle(V2Colors.dim)
                    .help(window.title)
                Spacer(minLength: 0)
                Text(window.usageText)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(V2Colors.milk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .help(window.usageText)
                    .layoutPriority(1)
            }
            if let remaining = window.effectiveRemaining {
                V2Gauge(progress: remaining / 100, isWarning: remaining <= 35, isCritical: remaining <= 15)
                    .help(loc("Remaining: \(Int(remaining))%", "Осталось: \(Int(remaining))%"))
            }
            if let date = window.resetDate {
                Text(loc("Reset: ", "Сброс: ") + date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 11))
                    .foregroundStyle(V2Colors.dim)
            } else if let detail = window.resetDescription {
                Text(detail).font(.system(size: 11)).foregroundStyle(V2Colors.dim)
            }
        }
        .padding(.vertical, 3)
    }
}

@MainActor
struct QuotaCard: View {
    let quota: LLMQuotaInfo
    @ObservedObject private var tracker = LLMTrackerManager.shared

    private var name: String { quota.providerName }
    private var alarmDate: Date? { tracker.activeAlarms[name].flatMap { $0 > Date() ? $0 : nil } }
    private var pending: Bool { tracker.schedulingAlarms.contains(name) }
    private var status: (String, V2ChipStyle) {
        if quota.isError { return (loc("Error", "Ошибка"), .crit) }
        guard let lowest = quota.effectiveLowestRemaining else { return (loc("Info", "Сведения"), .dim) }
        if lowest <= 15 { return (loc("Critical", "Предел"), .crit) }
        if lowest <= 35 { return (loc("Low", "Мало"), .warn) }
        return (loc("Normal", "Норма"), .ice)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.system(size: 14, weight: .semibold)).foregroundStyle(V2Colors.milk)
                    Text(quota.planName).font(.system(size: 11)).foregroundStyle(V2Colors.dim)
                }
                .lineLimit(1)
                .help("\(name) · \(quota.planName)")
                Spacer(minLength: 2)
                V2Chip(status.0, style: status.1)
            }
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if quota.windows.isEmpty || quota.isError {
                        Text(quota.resetTimeDescription)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(quota.isError ? V2Colors.red : V2Colors.milk)
                        Text(quota.detailText)
                            .font(.system(size: 11.5))
                            .foregroundStyle(V2Colors.dim)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(quota.windows) { window in QuotaWindowRow(window: window) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let message = tracker.alarmErrors[name] {
                Text(message).foregroundStyle(V2Colors.amber)
                    .font(.system(size: 11))
                    .lineLimit(2).help(message)
            }
            reminder
        }
        .padding(12)
        .frame(width: 249, height: 187)
        .heroGlassCard(cornerRadius: 15)
    }

    @ViewBuilder private var reminder: some View {
        if pending {
            HStack {
                ProgressView().controlSize(.small)
                Text(loc("Scheduling…", "Установка…")).font(.system(size: 11.5))
            }
        } else if let date = alarmDate ?? quota.nextReportedReset {
            let scheduled = alarmDate != nil
            HStack {
                Label(date.formatted(date: .omitted, time: .shortened), systemImage: scheduled ? "bell.fill" : "clock")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(scheduled ? V2Colors.lime : V2Colors.dim)
                    .help(date.formatted())
                Spacer(minLength: 1)
                V2GlassButton(title: scheduled ? loc("Cancel alert", "Отменить") : loc("Notify me", "Напомнить"),
                              icon: scheduled ? "bell.slash" : "bell") {
                    tracker.toggleAlarmForReset(quota: quota)
                }
            }
        } else {
            Text(loc("No upcoming reset reported", "Нет данных о следующем сбросе"))
                .font(.system(size: 11)).foregroundStyle(V2Colors.faint)
        }
    }
}
