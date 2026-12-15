import AppKit
import SwiftUI

@MainActor
struct DevToolsView: View {
    @ObservedObject private var dev = DevToolsManager.shared
    @ObservedObject private var localization = LocalizationManager.shared
    @ObservedObject private var theme = ThemeManager.shared
    @State private var pasteUnavailable = false
    @FocusState private var isEditing: Bool

    private var active: Int { dev.activePorts.filter(\.isOpen).count }
    private var accent: Color { theme.currentTheme == .engineeringV2 ? V2Colors.ice1 : .white }

    var body: some View {
        VStack(spacing: 8) {
            V2ModuleHeader(tab: .devTools, statusText: loc(
                "\(active) of \(dev.activePorts.count) ports open", "Открыто портов: \(active) из \(dev.activePorts.count)"
            )) {
                V2GlassButton(title: loc("Rescan ports", "Проверить порты"), icon: "arrow.clockwise") {
                    dev.scanPorts()
                }
            }
            HStack(spacing: 10) {
                ports.frame(width: 268)
                calculator
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private var ports: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Localhost", systemImage: "terminal").font(.system(size: 13, weight: .semibold))
                Spacer()
                ForEach(dev.activePorts) { port in
                    Capsule().fill(port.isOpen ? V2Colors.lime : V2Colors.edge2).frame(width: 9, height: 4)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 25)
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(dev.activePorts) { port in
                        HStack(spacing: 6) {
                            Text(String(port.id)).font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(port.isOpen ? V2Colors.lime : V2Colors.dim)
                                .frame(width: 44, alignment: .leading)
                            Text(port.serviceName.replacingOccurrences(of: " (\(port.id))", with: ""))
                                .lineLimit(1).font(.system(size: 11.5))
                                .foregroundStyle(port.isOpen ? V2Colors.milk : V2Colors.dim)
                                .help(port.serviceName)
                            Spacer(minLength: 0)
                            if port.isOpen {
                                OrbitalIconButton(symbol: "arrow.up.right", title: loc("Open localhost:\(port.id)", "Открыть localhost:\(port.id)"), size: 24) {
                                    if let url = URL(string: "http://localhost:\(port.id)") { NSWorkspace.shared.open(url) }
                                }
                                .accessibilityValue(loc("Open port", "Порт открыт"))
                            } else {
                                Text(loc("Idle", "Закрыт"))
                                    .font(.system(size: 11)).foregroundStyle(V2Colors.faint)
                            }
                        }
                        .frame(height: 28)
                    }
                }
            }
        }
        .padding(11)
        .heroGlassCard()
    }

    private var calculator: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Text(loc("Prompt estimate", "Оценка промпта")).font(.system(size: 13, weight: .semibold))
                Spacer()
                if dev.isFetchingModels {
                    ProgressView().controlSize(.small)
                        .accessibilityLabel(loc("Refreshing models", "Обновление моделей"))
                } else {
                    OrbitalIconButton(symbol: "arrow.clockwise", title: loc("Refresh models", "Обновить модели"), size: 24) {
                        Task { await dev.fetchLiveModels() }
                    }
                }
                V2GlassButton(title: loc("Paste", "Вставить"), icon: "doc.on.clipboard") {
                    guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
                        pasteUnavailable = true
                        return
                    }
                    pasteUnavailable = false
                    dev.updateTokenEstimate(for: text)
                    isEditing = true
                }
                if !dev.tokenCalcText.isEmpty {
                    OrbitalIconButton(symbol: "xmark", title: loc("Clear prompt", "Очистить текст"), size: 24) {
                        pasteUnavailable = false
                        dev.updateTokenEstimate(for: "")
                    }
                }
            }
            TextField(loc("Type or paste a prompt…", "Введите или вставьте текст…"), text: $dev.tokenCalcText, axis: .vertical)
                .lineLimit(2, reservesSpace: true)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
                .padding(8)
                .heroInputBox()
                .focused($isEditing)
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(isEditing ? accent : .clear).allowsHitTesting(false) }
                .onChange(of: dev.tokenCalcText) { _, value in
                    pasteUnavailable = false
                    dev.updateTokenEstimate(for: value)
                }
                .accessibilityIdentifier("dev.prompt")
            HStack(spacing: 7) {
                Text("≈ \(dev.tokenEstimateCount.formatted())")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .monospacedDigit().foregroundStyle(accent)
                Text(loc("tokens", "токенов"))
                Spacer()
                if pasteUnavailable {
                    Text(loc("No clipboard text", "Нет текста в буфере")).foregroundStyle(V2Colors.amber)
                } else {
                    Text(loc("\(dev.tokenCalcText.count) chars · input only", "Символов: \(dev.tokenCalcText.count) · только ввод"))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(V2Colors.dim)
            .font(.system(size: 11.5))
            .help(loc("Approximation: 4 characters per token. Model pricing may be cached.", "Приблизительно: 4 символа на токен. Тарифы моделей могут быть из кеша."))
            providerStrip
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .heroGlassCard()
    }

    @ViewBuilder private var providerStrip: some View {
        if dev.activeProviders.isEmpty {
            HStack {
                Text(loc("Add a model to compare costs.", "Для сравнения цен добавьте модель."))
                    .font(.system(size: 12)).foregroundStyle(V2Colors.dim)
                Spacer()
                V2GlassButton(title: loc("AI quotas", "Квоты AI"), icon: "arrow.right") {
                    NotchStateCoordinator.shared.select(.aiQuota)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 50)
            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(dev.activeProviders) { provider in
                        ProviderCostColumn(provider: provider, tokens: dev.tokenEstimateCount)
                    }
                }
            }
        }
    }
}

@MainActor
struct ProviderCostColumn: View {
    let provider: DevToolsProvider
    let tokens: Int
    @ObservedObject private var dev = DevToolsManager.shared
    private var model: LLMModelPricing { dev.selectedModel(for: provider.id) }

    var body: some View {
        Menu {
            Section("\(provider.name) · \(loc("Input prices", "Цены ввода"))") {
                ForEach(dev.models(for: provider.id)) { option in
                    Button(action: { dev.selectModel(id: option.id, for: provider.id) }) {
                        Text(option.displayNameWithPrice)
                        if model.id == option.id { Image(systemName: "checkmark") }
                    }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text("\(provider.shortName) · \(model.shortName)").lineLimit(1)
                    Spacer(minLength: 1)
                    Image(systemName: "chevron.down").font(.system(size: 9))
                }
                .foregroundStyle(V2Colors.dim).font(.system(size: 11))
                Text(model.formattedCost(tokens: tokens))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(V2Colors.milk)
            }
            .padding(.horizontal, 9)
            .frame(width: 144, height: 49)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("\(provider.name) · \(model.displayNameWithPrice)")
    }
}
