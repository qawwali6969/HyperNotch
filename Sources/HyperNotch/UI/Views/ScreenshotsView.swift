import SwiftUI
import AppKit

@MainActor
struct ScreenshotsView: View {
    @ObservedObject private var theme = ThemeManager.shared
    @ObservedObject private var ocr = ScreenOCRManager.shared
    @ObservedObject var manager = ScreenshotManager.shared
    @ObservedObject var localization = LocalizationManager.shared
    
    var body: some View {
        VStack(spacing: 8) {
            // V2 Module Header
            V2ModuleHeader(
                tab: .screenshots,
                statusText: manager.errorMessage ?? ocr.statusMessage ?? loc("Recent images · On-device OCR", "Недавние изображения · OCR на устройстве")
            ) {
                OrbitalIconButton(symbol: "arrow.clockwise", title: loc("Refresh screenshots", "Обновить снимки")) {
                    manager.refresh()
                }

                V2GlassButton(
                    title: loc("Capture", "Снимок"),
                    icon: "camera.viewfinder"
                ) {
                    manager.captureArea()
                }
                
                V2GlassButton(
                    title: loc("Text (OCR)", "Текст (OCR)"),
                    icon: "text.viewfinder",
                    isKey: true
                ) {
                    ocr.captureScreenAreaAndRecognize()
                }
                .disabled(ocr.isRecognizing)
            }
            
            // Content
            if manager.items.isEmpty {
                emptyStateView
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(manager.items) { item in
                            ScreenshotCardView(item: item)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                }
            }
        }
    }
    
    private var emptyStateView: some View {
        HStack(spacing: 22) {
            if theme.currentTheme.illustrated {
                SkinHint(theme: theme.currentTheme, mark: .camera)
            }
            VStack(spacing: 8) {
                if !theme.currentTheme.illustrated {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 28))
                        .foregroundStyle(V2Colors.ice.opacity(0.5))
                        .shadow(color: V2Colors.ice.opacity(0.2), radius: 6)

                }
                Text(loc("Screenshots will appear here automatically", "Снимки экрана появятся здесь автоматически"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(V2Colors.milk)

                Text(loc("Take screenshots via ⌘⇧4 or the button above • Drag directly into chats", "Делайте скриншоты через ⌘⇧4 или кнопку выше • Перетаскивайте прямо в чаты"))
                    .font(.system(size: 12))
                    .foregroundStyle(V2Colors.faint)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                V2GlassButton(
                    title: loc("Capture screen area", "Сделать снимок области"),
                    icon: "crop",
                    isKey: true
                ) {
                    manager.captureArea()
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: theme.currentTheme.illustrated ? 460 : .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: theme.currentTheme.radius(13))
                .strokeBorder(Color.white.opacity(theme.currentTheme.illustrated ? 0 : 0.12), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                .background(
                    RoundedRectangle(cornerRadius: theme.currentTheme.radius(13))
                        .fill(theme.currentTheme.illustrated ? V2Colors.ink : Color.white.opacity(0.02))
                )
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }
}

@MainActor
struct ScreenshotCardView: View {
    @State private var confirmingTrash = false
    let item: ScreenshotItem
    @ObservedObject var manager = ScreenshotManager.shared
    @State private var isHovering = false
    
    private var isCopied: Bool {
        manager.copiedItemId == item.id
    }
    
    private var formattedDate: String {
        let formatter = DateFormatter()
        if Calendar.current.isDateInToday(item.creationDate) {
            formatter.dateFormat = loc("'Today', HH:mm", "'Сегодня', HH:mm")
        } else {
            formatter.dateFormat = "d MMM, HH:mm"
        }
        return formatter.string(from: item.creationDate)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Thumbnail Preview Container
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.black.opacity(0.6))
                
                if let thumb = item.thumbnail {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .cornerRadius(6)
                } else {
                    Image(systemName: "photo.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.white.opacity(0.3))
                }
            }
            .frame(height: 98)
            .frame(maxWidth: .infinity)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(isHovering ? 0.25 : 0.08), lineWidth: 1)
            )
            .contentShape(Rectangle())
            .help(loc("Double-click to open, or drag into another app", "Откройте двойным кликом или перетащите в другое приложение"))
            .onTapGesture(count: 2) {
                manager.open(item: item)
            }
            
            // Metadata
            VStack(alignment: .leading, spacing: 2) {
                Text(item.filename)
                    .font(.system(size: 12, weight: .semibold))
                    .help(item.filename)
                    .foregroundStyle(V2Colors.milk)
                    .lineLimit(1)
                    .truncationMode(.middle)
                
                HStack(spacing: 4) {
                    Text(formattedDate)
                        .font(.system(size: 10.5)).monospacedDigit().lineLimit(1)
                        .foregroundStyle(V2Colors.faint)
                    
                    Text("•")
                        .font(.system(size: 8))
                        .foregroundStyle(V2Colors.faint)
                    
                    if let dims = item.dimensions {
                        Text("\(Int(dims.width))×\(Int(dims.height))")
                            .font(.system(size: 10.5)).monospacedDigit().lineLimit(1)
                            .foregroundStyle(V2Colors.faint)
                        
                        Text("•")
                            .font(.system(size: 8))
                            .foregroundStyle(V2Colors.faint)
                    }
                    
                    Text(item.fileSizeString)
                        .font(.system(size: 10.5)).monospacedDigit().lineLimit(1)
                        .foregroundStyle(V2Colors.faint)
                }
            }
            
            HStack(spacing: 6) {
                OrbitalIconButton(symbol: "eye", title: loc("Open", "Открыть"), size: 26) { manager.open(item: item) }
                OrbitalIconButton(symbol: "pencil", title: loc("Edit", "Править"), size: 26) { manager.edit(item: item) }
                OrbitalIconButton(symbol: isCopied ? "checkmark" : "doc.on.clipboard",
                                  title: isCopied ? loc("Copied", "Скопировано") : loc("Copy image", "Копировать изображение"),
                                  selected: isCopied, size: 26) { manager.copyImage(item: item) }
                V2GlassButton(title: "OCR", icon: "text.viewfinder") {
                    ScreenOCRManager.shared.recognizeFromScreenshot(url: item.url)
                }
                .help(loc("Recognize text to clipboard", "Распознать текст в буфер обмена"))
                Spacer()
                OrbitalIconButton(symbol: "trash", title: loc("Move to Trash…", "В Корзину…"), size: 26) {
                    confirmingTrash = true
                }
                .alert(loc("Move this file to Trash?", "Переместить файл в Корзину?"), isPresented: $confirmingTrash) {
                    Button(loc("Cancel", "Отмена"), role: .cancel) {}
                    Button(loc("Move to Trash", "В Корзину"), role: .destructive) { manager.delete(item: item) }
                } message: {
                    Text(verbatim: item.filename)
                }
            }
        }
        .padding(9)
        .frame(width: 245, height: 189)
        .heroGlassCard(cornerRadius: 12, isHovered: isHovering)
        // Native macOS Drag-out to Telegram, Figma, Claude, etc.
        .onDrag {
            NSItemProvider(object: item.url as NSURL)
        }
        .onHover { isHovering = $0 }
    }
}
