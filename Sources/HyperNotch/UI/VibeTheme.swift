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
        let orbital = theme.currentTheme == .engineeringV2
        let top = orbital ? V2Colors.ink2 : Color(white: 0.14)
        let bottom = orbital ? V2Colors.ink : Color(white: 0.09)
        let accent = orbital ? V2Colors.ice : Color.white
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let border = contrast == .increased ? Color.white.opacity(0.6) : Color.white.opacity(isField ? 0.20 : 0.11)
        return content
            .background {
                shape.fill(LinearGradient(
                    colors: isField ? [.black.opacity(0.21), .black.opacity(0.36)] : [top, bottom],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                if highlighted { shape.fill(accent.opacity(0.06)) }
            }
            .overlay {
                shape.strokeBorder(highlighted ? accent.opacity(0.62) : border)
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
            Text(tab.localizedTitle)
                .font(.system(size: 15, weight: .semibold))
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
    private var accent: Color { theme.currentTheme == .engineeringV2 ? V2Colors.ice1 : .white }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon, !icon.isEmpty {
                    Image(systemName: icon).font(.system(size: 11, weight: .semibold))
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
                let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                if isKey {
                    shape.fill(hovered ? .white : accent)
                } else {
                    shape.fill(Color.white.opacity(hovered ? 0.14 : 0.065))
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
        case .ice: return theme.currentTheme == .engineeringV2 ? V2Colors.ice1 : .white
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
        .background(foreground.opacity(0.11), in: .capsule)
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

    private var color: Color {
        if isCritical { return V2Colors.red }
        if isWarning { return V2Colors.amber }
        return theme.currentTheme == .engineeringV2 ? V2Colors.ice : .white
    }

    var body: some View {
        GeometryReader { geo in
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
        .frame(height: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("Remaining", "Осталось"))
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }
}
