import SwiftUI
import AppKit
import UniformTypeIdentifiers
import HyperNotchCore

struct ShelfItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let name: String
    let sizeString: String
    let tokenEstimate: Int
    let icon: NSImage
    
    var isImage: Bool {
        let ext = url.pathExtension.lowercased()
        return ["png", "jpg", "jpeg", "heic", "webp", "gif", "tiff", "bmp", "svg"].contains(ext)
    }
    
    init(url: URL) {
        self.id = UUID()
        self.url = url
        self.name = url.lastPathComponent
        
        let fileManager = FileManager.default
        let attributes = try? fileManager.attributesOfItem(atPath: url.path)
        let fileSize = (attributes?[.size] as? Int64) ?? 0
        
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useAll]
        formatter.countStyle = .file
        self.sizeString = formatter.string(fromByteCount: fileSize)
        
        // Never materialize file contents on the main thread during drag and drop.
        let textTypes = ["txt", "md", "swift", "js", "ts", "tsx", "jsx", "css", "html", "py",
                         "go", "rs", "sh", "json", "yaml", "yml", "toml", "csv", "sql", "xml"]
        self.tokenEstimate = textTypes.contains(url.pathExtension.lowercased())
            ? ShelfContext.estimate(bytes: max(0, Int(clamping: fileSize))) : 0

        self.icon = NSWorkspace.shared.icon(forFile: url.path)
    }
    
    static func == (lhs: ShelfItem, rhs: ShelfItem) -> Bool {
        lhs.id == rhs.id
    }
}

@MainActor
class ShelfManager: ObservableObject {
    static let shared = ShelfManager()
    
    @Published var items: [ShelfItem] = []
    @Published var isTargeted: Bool = false
    @Published var statusMessage: String? = nil
    
    @Published private(set) var isCopying = false
    @Published private(set) var lastContextSummary: String?
    private let pasteboard: NSPasteboard
    private var messageTask: Task<Void, Never>?

    init(pasteboard: NSPasteboard = .general) { self.pasteboard = pasteboard }
    
    func addFile(url: URL) {
        guard url.isFileURL, (url.host ?? "").isEmpty || url.host == "localhost" else { return }
        let url = url.standardizedFileURL
        if !items.contains(where: { $0.url.path == url.path }) {
            let item = ShelfItem(url: url)
            lastContextSummary = nil
            items.insert(item, at: 0)
        }
    }
    
    func remove(id: UUID) {
        lastContextSummary = nil
        items.removeAll { $0.id == id }
    }
    
    func clearAll() {
        lastContextSummary = nil
        items.removeAll()
    }
    
    private func write(_ text: String, transient: Bool = false) -> Bool {
        let item = NSPasteboardItem()
        guard item.setString(text, forType: .string) else { return false }
        if transient && !item.setData(Data(), forType: .init("org.nspasteboard.TransientType")) {
            return false
        }
        pasteboard.clearContents()
        return pasteboard.writeObjects([item])
    }

    private var copyError: String { loc("Copy failed", "Не удалось скопировать") }

    func copyPath(for item: ShelfItem) {
        guard !isCopying else { return }
        showNotification(write(item.url.path) ? loc("Path copied", "Путь скопирован") : copyError)
    }

    func copyContent(for item: ShelfItem) async {
        guard !isCopying else { return }
        isCopying = true
        defer { isCopying = false }
        let change = pasteboard.changeCount
        let url = item.url
        let data = await Task.detached(priority: .userInitiated) {
            ShelfContext.read(url, maximum: 2 * 1024 * 1024)
        }.value
        guard change == pasteboard.changeCount, items.contains(item) else {
            showNotification(loc("Copy cancelled", "Копирование отменено")); return
        }
        guard case .success(let bytes) = data, !bytes.contains(0),
              let text = String(data: bytes, encoding: .utf8) else {
            showNotification(loc("Need UTF-8 text ≤ 2 MiB", "Нужен текст UTF-8 до 2 МиБ")); return
        }
        showNotification(write(text, transient: true) ? loc("Text copied", "Текст скопирован") : copyError)
    }

    func copyBase64(for item: ShelfItem) async {
        guard !isCopying else { return }
        isCopying = true
        defer { isCopying = false }
        let change = pasteboard.changeCount
        let url = item.url
        let uri = await Task.detached(priority: .userInitiated) {
            ShelfConverter.generateDataURI(for: url)
        }.value
        guard change == pasteboard.changeCount, items.contains(item) else {
            showNotification(loc("Copy cancelled", "Копирование отменено")); return
        }
        guard let uri else {
            showNotification(loc("Cannot read image (max 12 MiB)", "Ошибка чтения (до 12 МиБ)")); return
        }
        showNotification(write(uri, transient: true) ? loc("Data URI copied", "Data URI скопирован") : copyError)
    }

    func copyContext() async {
        guard !isCopying, !items.isEmpty else { return }
        isCopying = true
        defer { isCopying = false }
        let ids = items.map(\.id)
        let urls = items.map(\.url)
        let change = pasteboard.changeCount
        let context = await Task.detached(priority: .userInitiated) {
            ShelfContext(urls: urls)
        }.value
        // Never overwrite a newer copy or include an item removed while reading.
        guard !Task.isCancelled, ids == items.map(\.id), change == pasteboard.changeCount else {
            showNotification(loc("Copy cancelled", "Копирование отменено")); return
        }
        let blocked = context.skipped.filter { $0 == .privateData }.count
        let skipped = context.skipped.count
        let limits = context.skipped.filter { $0 == .limit || $0 == .tooLarge }.count
        guard context.included == 0 || write(context.markdown, transient: true) else {
            showNotification(copyError); return
        }
        let result = context.included == 0
            ? loc("Nothing copied", "Ничего не скопировано")
            : loc("Copied \(context.included) · ~\(context.tokenEstimate) tok",
                  "Скопировано: \(context.included) · ~\(context.tokenEstimate) ток.")
        let detail = skipped == 0 ? "" :
            loc("  /  \(skipped) skipped: \(blocked) private · \(limits) limit · \(skipped - blocked - limits) not readable text",
                "  /  Пропущено: \(skipped). Защита: \(blocked) · Лимит: \(limits) · Нет текста: \(skipped - blocked - limits)")
        lastContextSummary = result + detail
        showNotification(result)
    }

    func convertImage(item: ShelfItem, to format: ImageTargetFormat) {
        Task {
            showNotification(loc("Converting to \(format.rawValue)…", "Конвертация в \(format.rawValue)…"))
            if let convertedURL = await ShelfConverter.convertImage(at: item.url, to: format) {
                self.addFile(url: convertedURL)
                self.showNotification(loc("Ready: \(convertedURL.lastPathComponent)", "Готово: \(convertedURL.lastPathComponent)"))
            } else {
                self.showNotification(loc("Conversion failed", "Ошибка конвертации"))
            }
        }
    }
    
    func shareAirDrop(for item: ShelfItem) {
        if let airdrop = NSSharingService(named: .sendViaAirDrop), airdrop.canPerform(withItems: [item.url]) {
            airdrop.perform(withItems: [item.url])
        } else {
            let picker = NSSharingServicePicker(items: [item.url])
            if let window = NSApp.keyWindow, let contentView = window.contentView {
                picker.show(relativeTo: contentView.bounds, of: contentView, preferredEdge: .minY)
            }
        }
    }
    
    func revealInFinder(for item: ShelfItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }
    
    func showNotification(_ message: String) {
        messageTask?.cancel()
        statusMessage = message
        messageTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { self?.statusMessage = nil }
        }
    }

    func handleDrop(providers: [NSItemProvider]) -> Bool {
        var didLoadAny = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                didLoadAny = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { [weak self] item, _ in
                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else {
                        if let url = item as? URL {
                            Task { @MainActor [weak self] in
                                self?.addFile(url: url)
                            }
                        }
                        return
                    }
                    Task { @MainActor [weak self] in
                        self?.addFile(url: url)
                    }
                }
            }
        }
        return didLoadAny
    }
}
