import Foundation
import HyperNotchCore

enum ImageTargetFormat: String, CaseIterable {
    case webp = "WebP"
    case png = "PNG"
    case jpeg = "JPEG"
    
    var fileExtension: String {
        switch self {
        case .webp: return "webp"
        case .png: return "png"
        case .jpeg: return "jpg"
        }
    }
}

enum ShelfConverter {
    private static let cwebp = ["/opt/homebrew/bin/cwebp", "/usr/local/bin/cwebp"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }
    static var supportsWebP: Bool { cwebp != nil }

    /// Never convert in place, overwrite an earlier export, or silently substitute PNG for WebP.
    static func convertImage(at sourceURL: URL, to format: ImageTargetFormat) async -> URL? {
        guard sourceURL.isFileURL else { return nil }
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: false,
                                   attributes: [.posixPermissions: 0o700])
            defer { try? fm.removeItem(at: folder) }
            let output = folder.appendingPathComponent("image").appendingPathExtension(format.fileExtension)
            let proc = Process()
            if format == .webp {
                guard let cwebp else { return nil }
                proc.executableURL = URL(fileURLWithPath: cwebp)
                proc.arguments = ["-q", "85", sourceURL.path, "-o", output.path]
            } else {
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
                proc.arguments = ["-s", "format", format == .jpeg ? "jpeg" : "png", sourceURL.path, "--out", output.path]
            }
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            try proc.run()
            proc.waitUntilExit()
            guard proc.terminationStatus == 0, fm.fileExists(atPath: output.path) else { return nil }
            let base = sourceURL.deletingPathExtension().lastPathComponent
            for suffix in 0..<1000 {
                let name = suffix == 0 ? base : "\(base)-\(suffix)"
                let target = sourceURL.deletingLastPathComponent()
                    .appendingPathComponent(name).appendingPathExtension(format.fileExtension)
                if fm.fileExists(atPath: target.path) { continue }
                do {
                    try fm.copyItem(at: output, to: target)
                    return target
                } catch CocoaError.fileWriteFileExists { continue }
            }
        } catch { return nil }
        return nil
    }

    /// Generates a Data URI base64 string from an image file
    static func generateDataURI(for fileURL: URL) -> String? {
        guard case .success(let data) = ShelfContext.read(fileURL, maximum: 12 * 1024 * 1024) else { return nil }
        let ext = fileURL.pathExtension.lowercased()
        let mimeType: String
        switch ext {
        case "png": mimeType = "image/png"
        case "jpg", "jpeg": mimeType = "image/jpeg"
        case "webp": mimeType = "image/webp"
        case "gif": mimeType = "image/gif"
        case "svg": mimeType = "image/svg+xml"
        case "tif", "tiff": mimeType = "image/tiff"
        case "bmp": mimeType = "image/bmp"
        case "heic": mimeType = "image/heic"
        default: mimeType = "application/octet-stream"
        }
        return "data:\(mimeType);base64,\(data.base64EncodedString())"
    }
}
