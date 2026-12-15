import SwiftUI
import Foundation
import WebKit
import HyperNotchCore

/// Metrics endpoints are explicit, so redirects require updating the profile.
private final class DashboardSessionDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct DynamicMetricItem: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let displayTitle: String
    let value: String
    let icon: String
    let color: Color
}

struct DynamicStatusItem: Identifiable, Equatable {
    var id: String
    let name: String
    let statusText: String
    let statusColor: Color
    let detail: String?
}

struct DashboardSiteProfile: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var baseUrl: String
    var loginPath: String
    var statsApiPath: String
}

// Standard Dashboard Structures
struct DashboardUsersStats: Codable, Equatable {
    var totalUsers: Int = 0
    var newUsers7d: Int = 0
    var activeUsers7d: Int = 0
    var analyses7d: Int = 0
    var marksTotal: Int = 0
}

struct DashboardSourceItem: Codable, Identifiable, Equatable {
    var id: String { source }
    var source: String
    var last_ok: String?
    var last_fail: String?
    var fail_streak: Int = 0
    var calls: Int = 0
    var oks: Int = 0
    
    var statusText: String {
        if fail_streak >= 5 { return "Умер" }
        if fail_streak >= 2 || calls == 0 { return "Сбоит" }
        return "Работает"
    }
    
    var statusColor: Color {
        if fail_streak >= 5 { return .red }
        if fail_streak >= 2 || calls == 0 { return .orange }
        return .green
    }
}

struct DashboardStatsResponse: Codable {
    var users: DashboardUsersStats?
    var sources: [DashboardSourceItem]?
}

@MainActor
class DashboardManager: ObservableObject {
    static let shared = DashboardManager()
    
    // Multi-site profiles
    @Published var profiles: [DashboardSiteProfile] = []
    @Published var currentProfileId: String = ""
    
    // Website connection configuration
    @Published var baseUrl: String = {
        UserDefaults.standard.string(forKey: "DashboardBaseUrl") ?? "https://example.com"
    }() {
        didSet {
            UserDefaults.standard.set(baseUrl, forKey: "DashboardBaseUrl")
        }
    }
    
    @Published var loginPath: String = {
        UserDefaults.standard.string(forKey: "DashboardLoginPath") ?? "/login"
    }() {
        didSet {
            UserDefaults.standard.set(loginPath, forKey: "DashboardLoginPath")
        }
    }
    
    @Published var statsApiPath: String = {
        UserDefaults.standard.string(forKey: "DashboardStatsApiPath") ?? "/api/admin/stats"
    }() {
        didSet {
            UserDefaults.standard.set(statsApiPath, forKey: "DashboardStatsApiPath")
        }
    }
    
    @Published private(set) var isLoggedIn = false
    private var sessionGeneration = UUID()
    private var manualCookie = ""
    private var signedOut = false
    private var scope: DashboardScope? {
        DashboardScope(profileID: currentProfileId, baseURL: baseUrl)
    }
    var canConnectManually: Bool { scope?.keychainKey != nil }
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        return URLSession(configuration: configuration, delegate: DashboardSessionDelegate(), delegateQueue: nil)
    }()

    func connectManually(_ value: String) {
        let secret = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let key = scope?.keychainKey, !secret.isEmpty,
              !secret.contains("\r"), !secret.contains("\n") else { return }
        guard KeychainHelper.save(key: key, value: secret) else {
            errorMessage = loc("Could not save this connection in Keychain.", "Связка ключей не сохранила данные входа.")
            return
        }
        manualCookie = secret
        signedOut = false
        invalidateSession()
        checkInitialSession()
    }

    private func invalidateSession() {
        sessionGeneration = UUID()
        isLoading = false
        isLoggedIn = false
        usersStats = DashboardUsersStats()
        sourcesList = []
        metricsList = []
        statusChipsList = []
        isOnline = false
        lastUpdated = nil
        errorMessage = nil
    }

    // Dynamic parsed metrics & statuses (Works for ANY site!)
    @Published var metricsList: [DynamicMetricItem] = []
    @Published var statusChipsList: [DynamicStatusItem] = []
    
    // Standard metrics
    @Published var usersStats: DashboardUsersStats = DashboardUsersStats()
    @Published var sourcesList: [DashboardSourceItem] = []
    
    @Published var isOnline: Bool = false
    @Published var isLoading: Bool = false
    @Published var lastUpdated: Date? = nil
    @Published var errorMessage: String? = nil
    
    private var refreshTimer: Timer?
    
    init() {
        // The original unscoped entry had no reliable origin. Never read,
        // migrate, delete or attach it; a manual connection must be renewed.
        loadProfiles()
        startTimer()
        checkInitialSession()
    }
    
    func loadProfiles() {
        if let data = UserDefaults.standard.data(forKey: "DashboardProfiles"),
           let decoded = try? JSONDecoder().decode([DashboardSiteProfile].self, from: data),
           !decoded.isEmpty {
            self.profiles = decoded
        } else {
            let defaultProfile = DashboardSiteProfile(
                id: "default",
                name: loc("My project", "Мой проект"),
                baseUrl: baseUrl.isEmpty ? "https://example.com" : baseUrl,
                loginPath: loginPath.isEmpty ? "/login" : loginPath,
                statsApiPath: statsApiPath.isEmpty ? "/api/admin/stats" : statsApiPath
            )
            self.profiles = [defaultProfile]
            saveProfiles()
        }
        
        let savedActiveId = UserDefaults.standard.string(forKey: "DashboardCurrentProfileId") ?? ""
        if let active = profiles.first(where: { $0.id == savedActiveId }) {
            currentProfileId = active.id
            applyProfile(active)
        } else if let first = profiles.first {
            currentProfileId = first.id
            applyProfile(first)
        }
    }
    
    func saveProfiles() {
        if let data = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(data, forKey: "DashboardProfiles")
        }
    }
    
    func selectProfile(id: String) {
        guard let p = profiles.first(where: { $0.id == id }) else { return }
        currentProfileId = p.id
        UserDefaults.standard.set(p.id, forKey: "DashboardCurrentProfileId")
        applyProfile(p)
        checkInitialSession()
    }
    
    func applyProfile(_ p: DashboardSiteProfile) {
        invalidateSession()
        signedOut = false
        self.baseUrl = p.baseUrl
        self.loginPath = p.loginPath
        self.statsApiPath = p.statsApiPath
        manualCookie = scope?.keychainKey.flatMap { KeychainHelper.load(key: $0) } ?? ""
    }
    
    func addNewProfile(name: String, baseUrl: String, loginPath: String = "/login", statsApiPath: String = "/api/admin/stats") {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUrl = baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        let newP = DashboardSiteProfile(
            id: UUID().uuidString,
            name: cleanName.isEmpty ? "Сайт \(profiles.count + 1)" : cleanName,
            baseUrl: cleanUrl.isEmpty ? "https://mysite.com" : cleanUrl,
            loginPath: loginPath,
            statsApiPath: statsApiPath
        )
        profiles.append(newP)
        saveProfiles()
        selectProfile(id: newP.id)
    }
    
    func removeProfile(id: String) {
        guard profiles.count > 1 else { return }
        if let p = profiles.first(where: { $0.id == id }),
           let key = DashboardScope(profileID: p.id, baseURL: p.baseUrl)?.keychainKey {
            KeychainHelper.delete(key: key)
        }
        profiles.removeAll { $0.id == id }
        saveProfiles()
        if let first = profiles.first {
            selectProfile(id: first.id)
        }
    }
    
    func startTimer() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.fetchStats()
            }
        }
    }
    
    func getNormalizedBaseUrl() -> String { scope?.base.absoluteString ?? "" }

    func checkInitialSession() {
        guard scope != nil else { return }
        Task { [weak self] in await self?.fetchStats() }
    }

    func startLoginFlow() {
        guard let url = scope?.endpoint(loginPath), url.scheme?.lowercased() == "https" else {
            errorMessage = loc("Sign-in requires an HTTPS URL.", "Для входа нужен адрес HTTPS.")
            return
        }
        let generation = sessionGeneration
        WebAuthManager.shared.presentLoginWindow(url: url) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, generation == self.sessionGeneration else { return }
                // Verify the browser connection before retiring a previous
                // manual login. Closing a login window is not proof of auth.
                let previous = self.manualCookie
                self.manualCookie = ""
                self.signedOut = false
                self.invalidateSession()
                let verification = self.sessionGeneration
                await self.fetchStats()
                guard verification == self.sessionGeneration, !previous.isEmpty else { return }
                if self.isOnline, let key = self.scope?.keychainKey {
                    KeychainHelper.delete(key: key)
                } else {
                    self.manualCookie = previous
                }
            }
        }
    }

    func logout() {
        signedOut = true
        if let key = scope?.keychainKey { KeychainHelper.delete(key: key) }
        manualCookie = ""
        if let host = scope?.base.host { WebAuthManager.shared.logout(domain: host) }
        invalidateSession()
    }

    func refreshRequested() async {
        signedOut = false
        await fetchStats()
    }

    func fetchStats() async {
        guard !isLoading, !signedOut, let scope else { return }
        guard let url = scope.endpoint(statsApiPath) else {
            errorMessage = loc("Check the metrics path.", "Проверьте путь к метрикам.")
            isOnline = false
            return
        }
        let generation = sessionGeneration
        isLoading = true
        defer { if generation == sessionGeneration { isLoading = false } }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if scope.keychainKey != nil {
            // Manual and browser sessions are alternatives, never merged.
            if !manualCookie.isEmpty {
                request.setValue(manualCookie, forHTTPHeaderField: "Cookie")
            } else {
                let cookies: [HTTPCookie] = await withCheckedContinuation { continuation in
                    WKWebsiteDataStore.default().httpCookieStore.getAllCookies { all in
                        continuation.resume(returning: all.filter {
                            DashboardScope.accepts(domain: $0.domain, path: $0.path, expires: $0.expiresDate, for: url)
                        })
                    }
                }
                guard generation == sessionGeneration else { return }
                if !cookies.isEmpty {
                    let fields = HTTPCookie.requestHeaderFields(with: cookies)
                    request.setValue(fields["Cookie"], forHTTPHeaderField: "Cookie")
                }
            }
        }
        do {
            let (data, response) = try await session.data(for: request)
            guard generation == sessionGeneration, let http = response as? HTTPURLResponse else { return }
            guard http.statusCode == 200 else {
                isOnline = false
                let code = http.statusCode
                if code == 401 || code == 403 {
                    isLoggedIn = false
                    metricsList = []
                    statusChipsList = []
                    lastUpdated = nil
                    errorMessage = loc("Sign in again (HTTP \(code)).", "Войдите снова (HTTP \(code)).")
                } else {
                    errorMessage = loc("Check the metrics endpoint (HTTP \(code)).", "Проверьте адрес метрик (HTTP \(code)).")
                }
                return
            }
            guard (try? JSONSerialization.jsonObject(with: data)) is [String: Any] else {
                isOnline = false
                isLoggedIn = false
                metricsList = []
                statusChipsList = []
                lastUpdated = nil
                errorMessage = loc("Expected a JSON object. Check the path or sign in.", "Ожидается объект JSON. Проверьте путь или войдите.")
                return
            }
            let decoded = try? JSONDecoder().decode(DashboardStatsResponse.self, from: data)
            usersStats = decoded?.users ?? DashboardUsersStats()
            sourcesList = decoded?.sources ?? []
            let parsed = parseJsonMetrics(from: data)
            metricsList = parsed.metrics
            statusChipsList = parsed.statuses
            isOnline = true
            isLoggedIn = true
            lastUpdated = Date()
            errorMessage = nil
        } catch {
            guard generation == sessionGeneration else { return }
            errorMessage = loc("Service unavailable. Check the address and connection.", "Сервис недоступен. Проверьте адрес и подключение.")
            isOnline = false
        }
    }

    // MARK: - Universal Dynamic JSON Auto-Parser
    func parseJsonMetrics(from data: Data) -> (metrics: [DynamicMetricItem], statuses: [DynamicStatusItem]) {
        guard let jsonObject = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = jsonObject as? [String: Any] else {
            return ([], [])
        }
        
        var metrics: [DynamicMetricItem] = []
        var statuses: [DynamicStatusItem] = []
        
        // Recursive helper to traverse dictionary
        func traverse(_ d: [String: Any], prefix: String = "", depth: Int = 0) {
            guard depth < 3 else { return }
            
            for key in d.keys.sorted() {
                guard let val = d[key] else { continue }
                let normalized = key.lowercased().filter { $0.isLetter }
                if ["cookie", "token", "secret", "password", "apikey", "authorization"].contains(where: { normalized.contains($0) }) { continue }
                let fullKey = prefix.isEmpty ? key : "\(prefix).\(key)"
                
                if let num = val as? NSNumber {
                    let (title, icon, color) = analyzeKey(key)
                    let formattedVal = formatDynamicValue(num)
                    metrics.append(DynamicMetricItem(
                        key: fullKey,
                        displayTitle: title,
                        value: formattedVal,
                        icon: icon,
                        color: color
                    ))
                } else if let str = val as? String {
                    // Only concise strings can be KPI cards (e.g. "$1,200", "99.9%", "Online")
                    if str.count <= 24 && !str.hasPrefix("http") && !str.contains("\n") && !str.contains("{") {
                        let (title, icon, color) = analyzeKey(key)
                        metrics.append(DynamicMetricItem(
                            key: fullKey,
                            displayTitle: title,
                            value: str,
                            icon: icon,
                            color: color
                        ))
                    }
                } else if let subDict = val as? [String: Any] {
                    // Sub-object like "users": { "totalUsers": ... } or "metrics": { ... }
                    traverse(subDict, prefix: fullKey, depth: depth + 1)
                } else if let array = val as? [[String: Any]] {
                    // Array of items (e.g. "sources", "services", "servers", "workers")
                    for (index, itemDict) in array.enumerated() {
                        if let statusItem = parseStatusDict(itemDict, defaultId: "\(fullKey)_\(index)") {
                            statuses.append(statusItem)
                        }
                    }
                }
            }
        }
        
        traverse(dict)
        
        // Limit metrics to 8 to fit nicely in the notch
        let finalMetrics = Array(metrics.prefix(8))
        return (finalMetrics, statuses)
    }
    
    private func analyzeKey(_ key: String) -> (title: String, icon: String, color: Color) {
        let title = friendlyTitle(for: key)
        let (icon, color) = iconAndColor(for: key)
        return (title, icon, color)
    }
    
    private func friendlyTitle(for key: String) -> String {
        let lower = key.lowercased()
        switch lower {
        case "totalusers", "total_users", "users_total", "userstotal":
            return loc("Users", "Пользователи")
        case "newusers", "new_users":
            return loc("New users", "Новые пользователи")
        case "newusers7d", "new_users_7d":
            return loc("New · 7 days", "Новые · 7 дней")
        case "activeusers", "active_users":
            return loc("Active users", "Активные пользователи")
        case "activeusers7d", "active_users_7d":
            return loc("Active · 7 days", "Активные · 7 дней")
        case "analyses":
            return loc("Analyses", "Анализы")
        case "requests_total":
            return loc("Requests", "Запросы")
        case "analyses7d", "analyses_7d":
            return loc("Analyses · 7 days", "Анализы · 7 дней")
        case "markstotal", "marks_total", "ratings_total", "scores_total", "reviews":
            return loc("Ratings", "Оценки")
        case "revenue", "total_revenue", "mrr", "income":
            return loc("Revenue", "Выручка")
        case "orders", "orders_count", "total_orders":
            return loc("Orders", "Заказы")
        case "sales", "total_sales":
            return loc("Sales", "Продажи")
        case "conversion", "conversion_rate":
            return loc("Conversion", "Конверсия")
        case "latency", "ping":
            return loc("Latency", "Пинг")
        case "cpu", "cpu_usage", "cpuload":
            return "CPU"
        case "memory", "ram", "ram_usage":
            return loc("Memory", "Память")
        case "uptime":
            return loc("Uptime", "Время работы")
        default:
            return formatCamelOrSnakeCase(key)
        }
    }
    
    private func formatCamelOrSnakeCase(_ key: String) -> String {
        var result = ""
        for char in key {
            if char.isUppercase {
                result.append(" ")
                result.append(char)
            } else if char == "_" || char == "-" {
                result.append(" ")
            } else {
                result.append(char)
            }
        }
        let cleaned = result.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "7d", with: " (7D)", options: .caseInsensitive)
            .replacingOccurrences(of: "30d", with: " (30D)", options: .caseInsensitive)
            .replacingOccurrences(of: "24h", with: " (24H)", options: .caseInsensitive)
        return cleaned.uppercased()
    }
    
    private func iconAndColor(for key: String) -> (icon: String, color: Color) {
        let lower = key.lowercased()
        if lower.contains("user") || lower.contains("member") || lower.contains("client") || lower.contains("cust") {
            if lower.contains("new") || lower.contains("reg") || lower.contains("plus") {
                return ("person.badge.plus.fill", .green)
            }
            return ("person.2.fill", .blue)
        }
        if lower.contains("active") || lower.contains("live") || lower.contains("speed") || lower.contains("load") || lower.contains("cpu") {
            return ("bolt.fill", .orange)
        }
        if lower.contains("analys") || lower.contains("magic") || lower.contains("ai") || lower.contains("pred") {
            return ("sparkles", .purple)
        }
        if lower.contains("mark") || lower.contains("score") || lower.contains("star") || lower.contains("rating") || lower.contains("review") {
            return ("star.fill", .yellow)
        }
        if lower.contains("money") || lower.contains("rev") || lower.contains("mrr") || lower.contains("sale") || lower.contains("pay") || lower.contains("price") || lower.contains("income") {
            return ("dollarsign.circle.fill", .green)
        }
        if lower.contains("order") || lower.contains("cart") || lower.contains("checkout") {
            return ("cart.fill", .cyan)
        }
        if lower.contains("fail") || lower.contains("err") || lower.contains("warn") || lower.contains("drop") {
            return ("exclamationmark.triangle.fill", .red)
        }
        if lower.contains("req") || lower.contains("hit") || lower.contains("call") || lower.contains("traffic") || lower.contains("ping") || lower.contains("lat") {
            return ("waveform.path.ecg", .indigo)
        }
        if lower.contains("server") || lower.contains("node") || lower.contains("host") || lower.contains("mem") || lower.contains("ram") || lower.contains("db") || lower.contains("disk") {
            return ("server.rack", .teal)
        }
        if lower.contains("time") || lower.contains("hour") || lower.contains("dur") || lower.contains("clock") {
            return ("clock.fill", .mint)
        }
        return ("chart.bar.fill", .cyan)
    }
    
    private func formatDynamicValue(_ num: NSNumber) -> String {
        if CFGetTypeID(num) == CFBooleanGetTypeID() {
            return num.boolValue ? loc("Yes", "Да") : loc("No", "Нет")
        }
        let d = num.doubleValue
        if d.rounded() == d {
            let intVal = num.intValue
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.groupingSeparator = " "
            return formatter.string(from: NSNumber(value: intVal)) ?? "\(intVal)"
        } else {
            return String(format: "%.1f", d)
        }
    }
    
    private func parseStatusDict(_ dict: [String: Any], defaultId: String) -> DynamicStatusItem? {
        let nameCandidates = ["source", "name", "service", "server", "worker", "queue", "title", "id", "label", "host"]
        var foundName: String? = nil
        for cand in nameCandidates {
            if let val = dict[cand] as? String, !val.isEmpty {
                foundName = val
                break
            }
        }
        guard let name = foundName else { return nil }
        
        var statusText = loc("Unknown", "Нет статуса")
        var statusColor = Color.secondary
        
        if let failStreak = dict["fail_streak"] as? Int {
            if failStreak >= 5 {
                statusText = loc("Down", "Не работает")
                statusColor = .red
            } else if failStreak >= 2 || (dict["calls"] as? Int == 0) {
                statusText = loc("Degraded", "Сбоит")
                statusColor = .orange
            } else {
                statusText = loc("Online", "Работает")
                statusColor = .green
            }
        } else if let statusStr = (dict["status"] ?? dict["state"] ?? dict["health"]) as? String {
            let low = statusStr.lowercased()
            if ["ok", "online", "up", "healthy", "pass", "passing", "working", "active", "operational"].contains(low) {
                statusText = statusStr.capitalized
                statusColor = .green
            } else if low.contains("deg") || low.contains("warn") || low.contains("slow") || low.contains("retry") {
                statusText = statusStr.capitalized
                statusColor = .orange
            } else {
                statusText = statusStr.capitalized
                statusColor = .red
            }
        } else if let boolOk = (dict["is_ok"] ?? dict["ok"] ?? dict["healthy"] ?? dict["active"]) as? Bool {
            statusText = boolOk ? loc("Online", "Работает") : loc("Down", "Сбой")
            statusColor = boolOk ? .green : .red
        }
        
        var detail: String? = nil
        if let calls = dict["calls"] as? Int {
            detail = "(\(calls) req)"
        } else if let latency = (dict["latency"] ?? dict["ping"] ?? dict["response_time"]) as? NSNumber {
            detail = "(\(latency) ms)"
        } else if let count = (dict["count"] ?? dict["total"]) as? NSNumber {
            detail = "(\(count))"
        } else if let uptime = dict["uptime"] as? String {
            detail = "(\(uptime))"
        }
        
        return DynamicStatusItem(
            id: defaultId,
            name: name,
            statusText: statusText,
            statusColor: statusColor,
            detail: detail
        )
    }
}
