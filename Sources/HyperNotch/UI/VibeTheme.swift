import SwiftUI

// Retain the public call sites while rendering every module from one vocabulary.
@MainActor
private struct OrbitalSurfaceModifier: ViewModifier {
    var radius: CGFloat
    var highlighted = false
    var isField = false

    @ObservedObject private var theme = ThemeManager.shared
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let orbital = theme.currentTheme != .classicV1
        let top = orbital ? V2Colors.ink2 : Color(white: 0.14)
        let bottom = orbital ? V2Colors.ink : Color(white: 0.09)
        let accent = orbital ? V2Colors.ice : Color.white
        let skin = theme.currentTheme
        let shape = RoundedRectangle(cornerRadius: skin.radius(radius), style: .continuous)
        let normal = Color.white.opacity(isField ? 0.20 : (skin.illustrated ? 0.085 : 0.11))
        let border = contrast == .increased ? Color.white.opacity(0.65) : normal
        return content
            .background {
                shape.fill(LinearGradient(
                    colors: isField ? [.black.opacity(0.21), .black.opacity(0.36)] : [top, skin.illustrated ? top : bottom],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                if highlighted { shape.fill(accent.opacity(0.06)) }
            }
            .overlay {
                shape.strokeBorder(highlighted ? accent.opacity(0.85) : border)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    @MainActor func heroGlassCard(cornerRadius: CGFloat = 13, isHovered: Bool = false) -> some View {
        modifier(OrbitalSurfaceModifier(radius: cornerRadius, highlighted: isHovered))
    }

    @MainActor func heroCapsuleBar() -> some View {
        modifier(OrbitalSurfaceModifier(radius: 40))
    }

    @MainActor func heroInputBox(cornerRadius: CGFloat = 8) -> some View {
        modifier(OrbitalSurfaceModifier(radius: cornerRadius, isField: true))
    }
}

@MainActor
struct VibeInteractiveHoverButton: View {
    let text: String
    var leadingIcon: String?
    var icon = "arrow.right"
    var fontSize: CGFloat = 10
    var horizontalPadding: CGFloat = 9
    var verticalPadding: CGFloat = 4
    var minHeight: CGFloat = 22
    var action: () -> Void

    var body: some View {
        V2GlassButton(title: text, icon: leadingIcon ?? (icon.isEmpty ? nil : icon), isKey: true, action: action)
            .frame(minHeight: minHeight)
    }
}

@MainActor
struct V2ModuleHeader<TrailingContent: View>: View {
    let tab: NotchTab
    let statusText: String
    let trailing: TrailingContent
    @ObservedObject private var theme = ThemeManager.shared

    init(tab: NotchTab, statusText: String, @ViewBuilder trailing: () -> TrailingContent) {
        self.tab = tab
        self.statusText = statusText
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 8) {
            let skin = theme.currentTheme
            if skin.illustrated {
                Text(tab.indexString)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(skin.palette.quiet)
                    .accessibilityHidden(true)
            }
            Text(skin.illustrated ? tab.localizedTitle.uppercased() : tab.localizedTitle)
                .font(skin.heading(15))
                .foregroundStyle(V2Colors.milk)
                .accessibilityAddTraits(.isHeader)
                .fixedSize()
            if !statusText.isEmpty {
                Text(statusText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(V2Colors.dim)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(statusText)
                    .layoutPriority(-1)
            }
            Spacer(minLength: 0)
            trailing
        }
        .padding(.horizontal, 16)
        .frame(height: 30)
    }
}

extension V2ModuleHeader where TrailingContent == EmptyView {
    init(tab: NotchTab, statusText: String) {
        self.init(tab: tab, statusText: statusText, trailing: { EmptyView() })
    }
}

@MainActor
struct V2GlassButton: View {
    let title: String
    var icon: String?
    var isKey = false
    var action: () -> Void

    @Environment(\.isEnabled) private var enabled
    @ObservedObject private var theme = ThemeManager.shared
    @State private var hovered = false
    private var accent: Color { theme.currentTheme != .classicV1 ? V2Colors.ice1 : .white }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon, !icon.isEmpty {
                    // Some SF Symbols (e.g. text.viewfinder) otherwise keep a
                    // white layer on light primary buttons in Dark Mode.
                    Image(systemName: icon)
                        .renderingMode(isKey ? .template : nil)
                        .symbolRenderingMode(isKey ? .monochrome : nil)
                        .foregroundStyle(isKey ? V2Colors.void : (hovered ? .white : V2Colors.milk))
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.93)
            }
            .padding(.horizontal, 9)
            .frame(minHeight: 25)
            .foregroundStyle(isKey ? V2Colors.void : (hovered ? .white : V2Colors.milk))
            .background {
                let skin = theme.currentTheme
                let shape = RoundedRectangle(cornerRadius: skin.radius(8), style: .continuous)
                if isKey {
                    shape.fill(hovered ? .white : accent)
                } else {
                    shape.fill(Color.white.opacity(hovered ? 0.16 : 0.065))
                    shape.strokeBorder(Color.white.opacity(hovered ? 0.26 : 0.13))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.52)
        .onHover { hovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}

enum V2ChipStyle { case ice, warn, crit, dim }

@MainActor
struct V2Chip: View {
    let text: String
    var style: V2ChipStyle
    var icon: String?
    @ObservedObject private var theme = ThemeManager.shared

    init(_ text: String, style: V2ChipStyle = .dim, icon: String? = nil) {
        self.text = text
        self.style = style
        self.icon = icon
    }

    private var foreground: Color {
        switch style {
        case .ice: return theme.currentTheme != .classicV1 ? V2Colors.ice1 : .white
        case .warn: return V2Colors.amber
        case .crit: return V2Colors.red
        case .dim: return V2Colors.dim
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 10)) }
            Text(text).font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 7)
        .frame(height: 20)
        .background(foreground.opacity(0.11), in: RoundedRectangle(cornerRadius: theme.currentTheme.radius(10)))
        .help(text)
    }
}

@MainActor
struct V2Gauge: View {
    let progress: Double
    var isWarning: Bool
    var isCritical: Bool
    @ObservedObject private var theme = ThemeManager.shared

    init(progress: Double, isWarning: Bool = false, isCritical: Bool = false) {
        self.progress = progress.isFinite ? max(0, min(1, progress)) : 0
        self.isWarning = isWarning
        self.isCritical = isCritical
    }

    // Reserve empty/full states for exact endpoints, not the nearest segment.
    nonisolated static func litCount(_ progress: Double, steps: Int) -> Int {
        guard steps >= 2, progress.isFinite, progress > 0 else { return 0 }
        if progress >= 1 { return steps }
        return min(steps - 1, max(1, Int((progress * Double(steps)).rounded())))
    }

    private var color: Color {
        if isCritical { return V2Colors.red }
        if isWarning { return V2Colors.amber }
        return theme.currentTheme != .classicV1 ? V2Colors.ice : .white
    }

    var body: some View {
        GeometryReader { geo in
            if theme.currentTheme.illustrated {
                let dotted = theme.currentTheme == .matrix
                let dotCount = max(2, min(128, Int(geo.size.width / 5)))
                let steps = dotted ? dotCount : (theme.currentTheme == .acid ? 20 : 32)
                let displayed = Self.litCount(progress, steps: steps)
                HStack(spacing: 2) {
                    ForEach(0..<steps, id: \.self) { index in
                        let lit = index < displayed
                        if dotted {
                            let highlight = lit && index == displayed - 1
                            let ink = highlight || isCritical || isWarning ? color : V2Colors.milk
                            Circle()
                                .fill(lit ? ink : Color.white.opacity(0.18))
                                .frame(width: 3, height: 3)
                                .frame(maxWidth: .infinity)
                        } else {
                            Rectangle()
                                .fill(lit ? color : Color.white.opacity(0.16))
                                .frame(height: 6)
                        }
                    }
                }
            } else {
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule().fill(color).frame(width: geo.size.width * CGFloat(progress))
                    HStack(spacing: 0) {
                        ForEach(0..<10, id: \.self) { tick in
                            Spacer(minLength: 0)
                            if tick < 9 { Rectangle().fill(V2Colors.ink).frame(width: 1.5) }
                        }
                    }
                }
            }
        }
        .frame(height: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("Remaining", "Осталось"))
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }
}
