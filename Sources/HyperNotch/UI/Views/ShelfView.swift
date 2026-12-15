import SwiftUI
import AppKit

@MainActor
struct ShelfView: View {
    @ObservedObject private var theme = ThemeManager.shared
    @ObservedObject var manager = ShelfManager.shared
    @ObservedObject var localization = LocalizationManager.shared

    var body: some View {
        VStack(spacing: 8) {
            V2ModuleHeader(tab: .shelf, statusText: manager.statusMessage ?? status) {
                if !manager.items.isEmpty {
                    V2GlassButton(title: loc("Copy context", "Копировать контекст"), icon: "doc.on.doc", isKey: true) {
                        Task { await manager.copyContext() }
                    }
                    .disabled(manager.isCopying)
                    .help(loc("Local Markdown · up to 64 UTF-8 files, 64 KiB each, 256 KiB total. Review before sharing.",
                              "Локальный Markdown · до 64 файлов UTF-8, 64 КиБ на файл, всего 256 КиБ. Проверьте перед отправкой."))
                    .accessibilityIdentifier("shelf.copyContext")

                    V2GlassButton(title: loc("Clear", "Очистить"), icon: "xmark") {
                        manager.clearAll()
                    }
                    .help(loc("Remove from shelf, keep originals", "Убрать с полки, не удаляя оригиналы"))
                }
            }

            if manager.items.isEmpty {
                OrbitalDropZone(targeted: manager.isTargeted)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            } else {
                ScrollView(.horizontal, showsIndicators: true) {
                    LazyHStack(spacing: 10) {
                        if theme.currentTheme.illustrated { collectionPlate }
                        ForEach(manager.items) { item in ShelfCardView(item: item) }
                    }
                    .padding(.horizontal, 16)
                }
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield")
                    Text(manager.lastContextSummary ?? loc(
                        "Local Markdown · skips suspected secrets and binary files. Review before sharing.",
                        "Локальный Markdown · пропускаем возможные секреты и бинарные файлы. Проверьте перед отправкой."
                    ))
                    .lineLimit(2)
                    .accessibilityIdentifier("shelf.contextSummary")
                    Spacer()
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(V2Colors.dim)
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
            }
        }
    }

    private var collectionPlate: some View {
        let images = manager.items.filter(\.isImage).count
        // Keep the first two sets of actions visible, even with Convert menus.
        // 800 - 32 side insets - 20 spacing leaves 748pt for the three cards.
        let frontImages = manager.items.prefix(2).filter(\.isImage).count
        let plateWidth: CGFloat = frontImages == 2 ? 144 : (frontImages == 1 ? 164 : 182)
        let estimated = manager.items.reduce(0) { $0 + $1.tokenEstimate }
        return VStack(spacing: 6) {
            SkinIllustration(width: plateWidth - 2, height: 96)
            HStack(spacing: 7) {
                Label("\(manager.items.count)", systemImage: "doc.on.doc")
                    .accessibilityLabel(loc("Files: \(manager.items.count)", "Файлов: \(manager.items.count)"))
                if images > 0 {
                    Label("\(images)", systemImage: "photo")
                        .accessibilityLabel(loc("Images: \(images)", "Изображений: \(images)"))
                }
                Spacer(minLength: 0)
                if estimated > 0 {
                    Text("~\(estimated.formatted()) tok")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .help(loc("Estimated tokens for recognized text files only", "Оценка токенов только для распознанных текстовых файлов"))
                }
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(V2Colors.ice1)
            .padding(.horizontal, 10)
        }
        .padding(.bottom, 7)
        .frame(width: plateWidth, height: 127)
        .heroGlassCard(cornerRadius: 13)
    }

    private var status: String {
        if manager.isCopying { return loc("Reading…", "Чтение…") }
        if manager.items.isEmpty { return loc("Awaiting files", "Ожидание файлов") }
        return loc("Files: \(manager.items.count)", "Файлов: \(manager.items.count)")
    }
}

/// Static orbital illustration or a themed print when selected.
@MainActor
private struct OrbitalDropZone: View {
    @ObservedObject private var theme = ThemeManager.shared
    let targeted: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 28) {
            Group {
                if theme.currentTheme.illustrated {
                    SkinIllustration(width: 250, height: 140)
                } else {
                    ZStack {
                        Circle().fill(RadialGradient(colors: [V2Colors.ice.opacity(0.22), .clear],
                                                       center: .center, startRadius: 3, endRadius: 78))
                        Circle().stroke(V2Colors.ice.opacity(0.2), lineWidth: 1).frame(width: 120, height: 120)
                        Circle().stroke(V2Colors.ice.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
                            .frame(width: 84, height: 84)
                        Ellipse().stroke(V2Colors.ice.opacity(0.42), lineWidth: 1)
                            .frame(width: 170, height: 56).rotationEffect(.degrees(-21))
                        Image(systemName: "tray.and.arrow.down.fill")
                            .font(.system(size: 34, weight: .medium))
                            .foregroundStyle(V2Colors.ice1)
                        satellite("photo", x: -62, y: -25)
                        satellite("doc.text", x: 57, y: 34)
                        satellite("curlybraces", x: 46, y: -45)
                        Circle().fill(V2Colors.ice1).frame(width: 6, height: 6).offset(x: -43, y: 43)
                    }
                    .frame(width: 176, height: 158)
                }
            }
            .scaleEffect(targeted && !reduceMotion ? 1.06 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: targeted)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 10) {
                Text(targeted ? loc("Release to add", "Отпустите файлы") : loc("Drop files here", "Перетащите файлы сюда"))
                    .font(theme.currentTheme.illustrated ? theme.currentTheme.heading(20) : .system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(V2Colors.milk)
                Text(loc("Collect files, drag them to another app or copy your source files as one Markdown document.",
                         "Соберите файлы, перетащите их в другое приложение или скопируйте исходники в один Markdown-документ."))
                    .font(.system(size: 13))
                    .lineSpacing(2)
                    .foregroundStyle(V2Colors.dim)
                    .frame(maxWidth: 375, alignment: .leading)
                Label(loc("Local only · originals stay in place", "Локально · оригиналы остаются на месте"),
                      systemImage: "lock.shield")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(V2Colors.ice1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: theme.currentTheme.radius(17)).fill(V2Colors.ice.opacity(targeted ? 0.10 : 0.035)))
        .overlay(RoundedRectangle(cornerRadius: theme.currentTheme.radius(17))
            .strokeBorder(V2Colors.ice.opacity(targeted ? 0.86 : 0.26), style: StrokeStyle(lineWidth: 1, dash: [5, 5])))
    }

    private func satellite(_ name: String, x: CGFloat, y: CGFloat) -> some View {
        Image(systemName: name)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(V2Colors.ice1)
            .frame(width: 28, height: 28)
            .background(Circle().fill(Color.black))
            .overlay(Circle().stroke(V2Colors.ice.opacity(0.5), lineWidth: 1))
            .offset(x: x, y: y)
    }
}

@MainActor
struct ShelfCardView: View {
    @ObservedObject private var theme = ThemeManager.shared
    let item: ShelfItem
    @ObservedObject var manager = ShelfManager.shared
    @ObservedObject var localization = LocalizationManager.shared
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(nsImage: item.icon).resizable().aspectRatio(contentMode: .fit)
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1).truncationMode(.middle)
                        .foregroundStyle(V2Colors.milk)
                        .help(item.url.path)
                    HStack(spacing: 8) {
                        Text(item.sizeString).foregroundStyle(V2Colors.dim)
                        if item.tokenEstimate > 0 {
                            Text("~\(item.tokenEstimate) tok").foregroundStyle(V2Colors.ice1)
                        }
                    }
                    .font(.system(size: 11, design: .monospaced))
                }
                Spacer(minLength: 0)
                iconButton("xmark", loc("Remove from shelf", "Убрать с полки")) {
                    manager.remove(id: item.id)
                }
            }
            Divider().overlay(V2Colors.ice.opacity(0.13))
            HStack(spacing: 6) {
                if item.isImage {
                    V2GlassButton(title: "Base64", icon: "doc.on.doc") {
                        Task { await manager.copyBase64(for: item) }
                    }
                    .disabled(manager.isCopying)
                    Menu {
                        ForEach(ImageTargetFormat.allCases, id: \.rawValue) { format in
                            Button(format.rawValue) { manager.convertImage(item: item, to: format) }
                                .disabled(format == .webp && !ShelfConverter.supportsWebP)
                        }
                        if !ShelfConverter.supportsWebP {
                            Divider()
                            Text(loc("WebP requires cwebp", "Для WebP нужен cwebp"))
                        }
                    } label: {
                        Label(loc("Convert", "Формат"), systemImage: "arrow.triangle.2.circlepath")
                            .foregroundStyle(V2Colors.ice1)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                } else {
                    V2GlassButton(title: loc("Text", "Текст"), icon: "curlybraces") {
                        Task { await manager.copyContent(for: item) }
                    }
                    .disabled(manager.isCopying)
                    .help(loc("Copy UTF-8 text (≤ 2 MiB)", "Скопировать текст UTF-8 (до 2 МиБ)"))
                    V2GlassButton(title: loc("Path", "Путь"), icon: "link") { manager.copyPath(for: item) }
                        .disabled(manager.isCopying)
                }
                Spacer(minLength: 0)
                iconButton("square.and.arrow.up", "AirDrop") { manager.shareAirDrop(for: item) }
                iconButton("folder", loc("Show in Finder", "Показать в Finder")) {
                    manager.revealInFinder(for: item)
                }
            }
        }
        .padding(13)
        .frame(width: theme.currentTheme.illustrated && !item.isImage ? 280 : 302, height: 127)
        .heroGlassCard(cornerRadius: 15, isHovered: isHovering)
        .onDrag { NSItemProvider(object: item.url as NSURL) }
        .onHover { isHovering = $0 }
    }

    private func iconButton(_ symbol: String, _ description: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .foregroundStyle(V2Colors.dim)
                .frame(width: 25, height: 25)
                .background(RoundedRectangle(cornerRadius: theme.currentTheme.radius(13)).fill(V2Colors.ice.opacity(0.09)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(description)
        .help(description)
    }
}
