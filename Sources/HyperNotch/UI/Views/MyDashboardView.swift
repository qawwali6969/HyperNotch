import SwiftUI
import HyperNotchCore

/// A service is configured in one place, never by typing into a live URL
/// binding. The active service remains unchanged until Save.
@MainActor
struct MyDashboardView: View {
    @ObservedObject private var manager = DashboardManager.shared
    @ObservedObject private var localization = LocalizationManager.shared
    @State private var draft: DashboardSiteProfile?
    @State private var confirmRemoval = false
    @State private var showManual = false
    @State private var secret = ""

    private var name: String {
        manager.profiles.first { $0.id == manager.currentProfileId }?.name ?? loc("Dashboard", "Дашборд")
    }

    private var hint: String {
        if let profile = draft { return profile.id.isEmpty ? loc("New service", "Новый сервис") : loc("Edit service", "Изменение сервиса") }
        if manager.isLoading { return loc("Refreshing…", "Обновляю…") }
        if let stamp = manager.lastUpdated {
            let time = stamp.formatted(date: .omitted, time: .standard)
            return loc("Updated at \(time)", "Обновлено в \(time)")
        }
        return loc("Service metrics", "Метрики сервиса")
    }

    var body: some View {
        VStack(spacing: 8) {
            V2ModuleHeader(tab: .myDashboard, statusText: hint) {
                if draft == nil {
                    profileMenu
                    OrbitalIconButton(symbol: "plus", title: loc("New service", "Добавить сервис")) {
                        draft = DashboardSiteProfile(id: "", name: "", baseUrl: "", loginPath: "/login", statsApiPath: "/api/admin/stats")
                    }
                    OrbitalIconButton(symbol: "slider.horizontal.3", title: loc("Edit service", "Настроить сервис")) {
                        edit()
                    }
                    OrbitalIconButton(symbol: "arrow.clockwise", title: loc("Refresh metrics", "Обновить данные")) {
                        Task { await manager.refreshRequested() }
                    }
                    .disabled(manager.isLoading || unconfigured)
                } else {
                    V2GlassButton(title: loc("Cancel", "Отмена"), icon: "xmark") { draft = nil }
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let draft = Binding($draft) {
                        profileEditor(draft)
                    } else {
                        if let error = manager.errorMessage, !unconfigured {
                            Label(error, systemImage: "exclamationmark.triangle")
                                .foregroundStyle(V2Colors.amber)
                                .font(.system(size: 12))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if unconfigured || !manager.isLoggedIn {
                            login
                        } else {
                            metrics
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
        }
        .onChange(of: manager.currentProfileId) { _, _ in
            resetDraft()
        }
        .onDisappear { resetDraft() }
        .alert(loc("Remove this service?", "Удалить этот сервис?"), isPresented: $confirmRemoval) {
            Button(loc("Cancel", "Отмена"), role: .cancel) { }
            Button(loc("Remove", "Удалить"), role: .destructive) {
                manager.removeProfile(id: manager.currentProfileId)
                resetDraft()
            }
        } message: {
            Text(name)
        }
        .task {
            if !unconfigured && !manager.isLoading { await manager.fetchStats() }
        }
    }

    private var unconfigured: Bool {
        manager.getNormalizedBaseUrl().isEmpty
    }

    private func edit() {
        draft = manager.profiles.first { $0.id == manager.currentProfileId }
        if manager.baseUrl == "https://example.com" { draft?.baseUrl = "" }
        secret = ""
        showManual = false
    }

    private func resetDraft() {
        draft = nil
        secret = ""
        showManual = false
    }

    private var profileMenu: some View {
        Menu {
            ForEach(manager.profiles) { profile in
                Button {
                    if manager.currentProfileId != profile.id { manager.selectProfile(id: profile.id) }
                } label: {
                    if manager.currentProfileId == profile.id { Label(profile.name, systemImage: "checkmark") }
                    else { Text(profile.name) }
                }
            }
        } label: {
            Text(name)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .menuStyle(.borderlessButton)
        .frame(maxWidth: 154)
        .help(name)
    }

    private var login: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: unconfigured ? "chart.xyaxis.line" : "lock.shield")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(V2Colors.ice1)
                    .frame(width: 40, height: 40)
                    .background(V2Colors.ice.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(unconfigured ? loc("Connect a service", "Подключите сервис") : name)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    Text(unconfigured ? loc("Provide a URL and an endpoint that returns JSON.", "Укажите адрес сервиса и путь к JSON с метриками.") : manager.getNormalizedBaseUrl())
                        .font(.system(size: 12))
                        .foregroundStyle(V2Colors.dim)
                        .lineLimit(2)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
                if unconfigured {
                    V2GlassButton(title: loc("Set up", "Настроить"), icon: "slider.horizontal.3", isKey: true) { edit() }
                } else if manager.canConnectManually {
                    V2GlassButton(title: loc("Sign in", "Войти"), icon: "arrow.up.right.square", isKey: true) {
                        manager.startLoginFlow()
                    }
                }
            }
            if manager.canConnectManually {
                DisclosureGroup(loc("Manual connection", "Подключение вручную"), isExpanded: $showManual) {
                    Text(loc("Reconnect older manual sessions. New entries are scoped to this service in Keychain.", "Прежние ручные подключения нужно обновить. Новая запись в Связке ключей привязана к этому сервису."))
                        .font(.system(size: 11))
                        .foregroundStyle(V2Colors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        SecureField(loc("Session cookie", "Cookie сеанса"), text: $secret)
                            .textFieldStyle(.roundedBorder)
                        V2GlassButton(title: loc("Connect", "Подключить"), icon: "link") {
                            let value = secret
                            secret = ""
                            manager.connectManually(value)
                        }
                        .disabled(manager.isLoading || secret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.top, 6)
                }
                .font(.system(size: 12))
                .onChange(of: showManual) { _, visible in if !visible { secret = "" } }
            }
        }
        .padding(15)
        .heroGlassCard(cornerRadius: 16)
    }

    private func profileEditor(_ fields: Binding<DashboardSiteProfile>) -> some View {
        let adding = fields.wrappedValue.id.isEmpty
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                field(loc("Service", "Название"), "My SaaS", fields.name)
                field(loc("Base URL", "Адрес сервиса"), "https://example.com", fields.baseUrl)
            }
            HStack(spacing: 12) {
                field(loc("Sign-in path", "Страница входа"), "/login", fields.loginPath)
                field(loc("Metrics path", "Путь к метрикам"), "/api/stats", fields.statsApiPath)
            }
            HStack {
                if !adding && manager.profiles.count > 1 {
                    OrbitalIconButton(symbol: "trash", title: loc("Remove service", "Удалить сервис")) {
                        confirmRemoval = true
                    }
                }
                if !valid(fields.wrappedValue) {
                    Text(loc("Name, HTTPS URL and two paths required.", "Укажите название, HTTPS-адрес и два пути."))
                        .font(.system(size: 11))
                        .foregroundStyle(V2Colors.dim)
                }
                Spacer()
                V2GlassButton(title: adding ? loc("Add", "Добавить") : loc("Save", "Сохранить"), icon: "checkmark", isKey: true) {
                    save(fields.wrappedValue)
                }
                .disabled(!valid(fields.wrappedValue))
            }
        }
        .padding(14)
        .heroGlassCard(cornerRadius: 16)
    }

    private func field(_ label: String, _ placeholder: String, _ value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(V2Colors.dim)
            TextField(placeholder, text: value)
                .accessibilityLabel(label)
                .textFieldStyle(.roundedBorder)
        }
        .frame(maxWidth: .infinity)
    }

    private func valid(_ profile: DashboardSiteProfile) -> Bool {
        guard !profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let scope = DashboardScope(profileID: profile.id, baseURL: profile.baseUrl) else { return false }
        return scope.endpoint(profile.loginPath) != nil && scope.endpoint(profile.statsApiPath) != nil
    }

    private func save(_ profile: DashboardSiteProfile) {
        guard valid(profile) else { return }
        if profile.id.isEmpty {
            manager.addNewProfile(name: profile.name, baseUrl: profile.baseUrl, loginPath: profile.loginPath, statsApiPath: profile.statsApiPath)
        } else if let idx = manager.profiles.firstIndex(where: { $0.id == profile.id }) {
            manager.profiles[idx] = profile
            manager.saveProfiles()
            manager.selectProfile(id: profile.id)
        }
        resetDraft()
        Task { await manager.fetchStats() }
    }

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(manager.getNormalizedBaseUrl())
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(V2Colors.dim)
                Spacer()
                V2Chip(manager.isOnline ? loc("Online", "Доступен") : loc("No connection", "Нет связи"), style: manager.isOnline ? .ice : .warn)
                V2GlassButton(title: loc("Sign out", "Выйти"), icon: "rectangle.portrait.and.arrow.right") { manager.logout() }
            }
            if manager.metricsList.isEmpty && manager.statusChipsList.isEmpty {
                Text(manager.isLoading ? loc("Loading metrics…", "Загрузка метрик…") : loc("No metrics in the response. Check the API path.", "Сервис не вернул метрик. Проверьте путь к API."))
                    .font(.system(size: 13))
                    .foregroundStyle(V2Colors.dim)
                    .padding(.vertical, 18)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 8)], spacing: 8) {
                ForEach(manager.metricsList) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Label(item.displayTitle, systemImage: item.icon)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(V2Colors.dim)
                            .lineLimit(1)
                        Text(item.value)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .heroGlassCard(cornerRadius: 12)
                    .help("\(item.displayTitle): \(item.value)")
                    .accessibilityElement(children: .combine)
                }
            }
            ForEach(manager.statusChipsList) { item in
                HStack {
                    Text(item.name).fontWeight(.medium)
                    Spacer()
                    if let detail = item.detail { Text(detail).foregroundStyle(V2Colors.dim) }
                    Text(item.statusText).foregroundStyle(item.statusColor)
                }
                .font(.system(size: 12))
                .accessibilityElement(children: .combine)
            }
        }
    }
}
