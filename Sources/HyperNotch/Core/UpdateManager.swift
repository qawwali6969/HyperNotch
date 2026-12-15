import AppKit
import Combine
import HyperNotchCore

@MainActor
final class UpdateManager: ObservableObject {
    static let shared = UpdateManager()

    @Published private(set) var isChecking = false
    @Published private(set) var isDownloading = false
    @Published private(set) var downloadProgress = 0.0
    @Published private(set) var updateAvailable = false
    @Published private(set) var latestVersion = ""
    @Published private(set) var releaseNotes = ""
    @Published private(set) var statusMessage: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isUpToDate = false

    private var release: UpdateRelease?
    private var clearStatus: Task<Void, Never>?

    var currentVersion: String {
        // SwiftPM development and XCTest can inherit host-tool metadata.
        guard Bundle.main.bundleIdentifier == "dev.hypernotch.app" else { return "1.8.0" }
        return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.8.0"
    }

    func checkForUpdates(silent: Bool = false) async {
        guard !isChecking, !isDownloading else { return }
        isChecking = true
        defer { isChecking = false }
        clearStatus?.cancel()
        isUpToDate = false
        errorMessage = nil
        statusMessage = silent ? nil : loc("Checking GitHub…", "Проверка на GitHub…")

        var request = URLRequest(url: UpdateRelease.latest, cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("HyperNotch-App", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.url == UpdateRelease.latest else { throw URLError(.badServerResponse) }
            release = try UpdateRelease.available(in: data, current: currentVersion)
            updateAvailable = release != nil
            latestVersion = release.map { "v" + $0.version } ?? ""
            releaseNotes = release?.notes ?? ""
            if updateAvailable {
                statusMessage = loc("Update available: \(latestVersion)", "Доступно обновление \(latestVersion)")
            } else if !silent {
                isUpToDate = true
                statusMessage = loc("You’re up to date (v\(currentVersion))",
                                    "Установлена последняя версия (v\(currentVersion))")
                clearStatus = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(4)) } catch { return }
                    self?.isUpToDate = false
                    self?.statusMessage = nil
                }
            }
        } catch {
            statusMessage = nil
            if !silent {
                errorMessage = error is UpdateRelease.Invalid || error is DecodingError
                    ? loc("Incomplete release. Check again later.", "Релиз неполный. Проверьте позже.")
                    : loc("GitHub check failed: ", "Ошибка проверки GitHub: ") + error.localizedDescription
            }
        }
    }

    func installUpdate() async {
        guard let release, !isChecking, !isDownloading else { return }
        isDownloading = true
        downloadProgress = 0
        errorMessage = nil
        statusMessage = loc("Downloading…", "Загрузка…")
        do {
            let target = Bundle.main.bundleURL
            guard target.pathExtension == "app", Bundle.main.bundleIdentifier == "dev.hypernotch.app",
                  FileManager.default.isWritableFile(atPath: target.deletingLastPathComponent().path)
            else { throw AppUpdate.Failure.location }

            let progress = DownloadProgress(size: release.size) { [weak self] value in
                guard let self, self.isDownloading else { return }
                self.downloadProgress = max(self.downloadProgress, 0.9 * value)
            }
            let (archive, response) = try await URLSession.shared.download(from: release.url, delegate: progress)
            defer { try? FileManager.default.removeItem(at: archive) }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.url?.scheme == "https" else { throw AppUpdate.Failure.download }

            statusMessage = loc("Verifying update…", "Проверка обновления…")
            downloadProgress = 0.94
            try await AppUpdate.install(archive: archive, release: release, at: target) { app in
                self.statusMessage = loc("Relaunching…", "Перезапуск…")
                self.downloadProgress = 1
                let config = NSWorkspace.OpenConfiguration()
                config.createsNewApplicationInstance = true
                let launched = try await NSWorkspace.shared.openApplication(at: app, configuration: config)
                guard launched.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                      !launched.isTerminated else { throw AppUpdate.Failure.launch }
            }
            NSApplication.shared.terminate(nil)
        } catch {
            isDownloading = false
            downloadProgress = 0
            statusMessage = nil
            errorMessage = failureDescription(error)
        }
    }

    private func failureDescription(_ error: Error) -> String {
        guard let failure = error as? AppUpdate.Failure else { return error.localizedDescription }
        switch failure {
        case .location, .swap:
            return loc("Move HyperNotch to a writable Applications folder and retry.",
                       "Перенесите HyperNotch в доступную для записи папку «Программы» и повторите.")
        case .download, .checksum:
            return loc("Download failed verification. Retry.", "Проверка загруженного файла не пройдена. Повторите.")
        case .extraction, .bundle, .signature:
            return loc("The update is invalid or incompatible with this Mac.",
                       "Обновление повреждено или несовместимо с этим Mac.")
        case .launch:
            return loc("Relaunch failed. Previous version restored.",
                       "Не удалось запустить обновление. Прежняя версия восстановлена.")
        case .recovery(let backup):
            NSWorkspace.shared.activateFileViewerSelecting([backup])
            return loc("Restore the previous app from: ", "Восстановите прежнюю версию из: ") + backup.path
        }
    }
}

private final class DownloadProgress: NSObject, URLSessionDownloadDelegate {
    let size: Int64
    let report: @MainActor @Sendable (Double) -> Void

    init(size: Int64, report: @escaping @MainActor @Sendable (Double) -> Void) {
        self.size = size
        self.report = report
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard totalBytesWritten <= size else { downloadTask.cancel(); return }
        Task { @MainActor in self.report(Double(totalBytesWritten) / Double(self.size)) }
    }

    // The async download API returns its own unique temporary URL to the caller.
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {}
}
