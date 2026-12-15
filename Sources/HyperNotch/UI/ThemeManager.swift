import SwiftUI

@MainActor
public enum AppTheme: String, CaseIterable, Identifiable {
    // Preserve both IDs: an update must not override a user's selection.
    case engineeringV2 = "engineering_v2"
    case classicV1 = "classic_v1"
    case redline, blueprint, acid, matrix

    nonisolated public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .engineeringV2: return "Orbital"
        case .classicV1: return loc("Monochrome", "Монохром")
        case .redline: return "Redline"
        case .blueprint: return "Blueprint"
        case .acid: return "Acid"
        case .matrix: return "Matrix"
        }
    }

    public var subtitle: String {
        switch self {
        case .engineeringV2: return loc("Graphite, cyan and lime", "Графит, голубой свет и лайм")
        case .classicV1: return loc("Black and white", "Чёрный и белый")
        case .redline: return loc("Arcade pixels and red ink", "Аркадные пиксели и красная тушь")
        case .blueprint: return loc("CRT phosphor and circuit traces", "Люминофор и дорожки микросхем")
        case .acid: return loc("Lime, steel and brutalist type", "Лайм, сталь и бруталистская типографика")
        case .matrix: return loc("Ivory dots and amber signals", "Светлые точки и янтарные сигналы")
        }
    }

    public var icon: String {
        switch self {
        case .engineeringV2: return "circle.hexagongrid"
        case .classicV1: return "circle.lefthalf.filled"
        case .redline: return "heart.fill"
        case .blueprint: return "eye"
        case .acid: return "cube"
        case .matrix: return "circle.grid.3x3.fill"
        }
    }

    var illustrated: Bool { self != .engineeringV2 && self != .classicV1 }
    var palette: SkinPalette {
        switch self {
        case .engineeringV2: return .orbital
        case .classicV1: return .mono
        case .redline: return .redline
        case .blueprint: return .blueprint
        case .acid: return .acid
        case .matrix: return .matrix
        }
    }

    func radius(_ standard: CGFloat) -> CGFloat {
        switch self {
        case .redline: return min(8, standard)
        case .acid: return min(5, standard)
        case .blueprint: return min(10, standard)
        case .matrix: return min(14, standard + 2)
        default: return standard
        }
    }

    func heading(_ size: CGFloat) -> Font {
        switch self {
        case .redline: return .system(size: size, weight: .semibold, design: .monospaced)
        case .blueprint: return .system(size: size, weight: .medium, design: .monospaced)
        case .acid: return .system(size: size, weight: .bold).width(.condensed)
        case .matrix: return .system(size: size, weight: .medium, design: .monospaced)
        default: return .system(size: size, weight: .semibold)
        }
    }
}

/// Quiet skins reserve saturated signal ink for selection, interaction and data.
/// Their larger surfaces and ordinary labels stay close to neutral.
struct SkinPalette {
    let background, lower, upper, text, secondary, quiet: Color
    let signal, accent, line, auxiliary, positive: Color

    private init(_ background: String, _ lower: String, _ upper: String,
                 _ text: String, _ secondary: String, _ quiet: String,
                 _ signal: String, _ accent: String, _ line: String,
                 _ auxiliary: String, _ positive: String) {
        self.background = Color(hex: background)
        self.lower = Color(hex: lower)
        self.upper = Color(hex: upper)
        self.text = Color(hex: text)
        self.secondary = Color(hex: secondary)
        self.quiet = Color(hex: quiet)
        self.signal = Color(hex: signal)
        self.accent = Color(hex: accent)
        self.line = Color(hex: line)
        self.auxiliary = Color(hex: auxiliary)
        self.positive = Color(hex: positive)
    }

    static let orbital = SkinPalette("090D14", "0D121B", "141C28", "F4F8FF", "B0BDCA", "8B9AAB",
                                     "69DFFB", "A4EDFF", "68B7FF", "B2A0FF", "BBF588")
    static let mono = SkinPalette("000000", "171717", "242424", "FFFFFF", "CACACA", "A6A6A6",
                                  "D7D7D7", "FFFFFF", "ABABAB", "EFEFEF", "FFFFFF")
    static let redline = SkinPalette("100E0F", "181516", "221F20", "FFF3EF", "D1C8C6", "B2A7A6",
                                     "FF5D54", "FFBCAC", "FE655A", "FF9082", "FFD1B2")
    static let blueprint = SkinPalette("0C1015", "111821", "1A222B", "F0F6FD", "BCCAD8", "9FADBC",
                                       "72B9FF", "ABD9FF", "6AA6E6", "9EBBFA", "ACEEFF")
    static let acid = SkinPalette("0E100E", "141614", "20221F", "F6F8F0", "CDD1C8", "A9AFA4",
                                  "C3EB49", "D2F782", "AACF3E", "E3E9CF", "C7EA73")
    static let matrix = SkinPalette("0E0E0E", "171717", "202020", "F9F5EC", "C9C7BF", "AFAEA9",
                                    "FF633B", "F5EDDC", "FF6E45", "F39873", "F8E9CB")
}

// Keep the original semantic call sites of all eight modules.
@MainActor
public struct V2Colors {
    private static var palette: SkinPalette { ThemeManager.shared.currentTheme.palette }
    public static let void = Color(hex: "05070A")
    public static var bg: Color { palette.background }
    public static var ink: Color { palette.lower }
    public static var ink2: Color { palette.upper }
    public static var milk: Color { palette.text }
    public static var dim: Color { palette.secondary }
    public static var faint: Color { palette.quiet }
    public static var ice: Color { palette.signal }
    public static var ice1: Color { palette.accent }
    public static var ice2: Color { palette.line }
    public static var violet: Color { palette.auxiliary }
    public static var lime: Color { palette.positive }
    public static let amber = Color(hex: "FFC176")
    public static let red = Color(hex: "FF9393")
    public static let edge = Color.white.opacity(0.09)
    public static let edge2 = Color.white.opacity(0.16)
    public static let line = Color.white.opacity(0.06)

    public static var livingIceGradient: LinearGradient {
        LinearGradient(colors: [ice1, ice2], startPoint: .top, endPoint: .bottom)
    }
    
    public static var livingIceHGradient: LinearGradient {
        LinearGradient(colors: [ice1, ice2], startPoint: .leading, endPoint: .trailing)
    }
    
    public static var panelGradient: LinearGradient {
        LinearGradient(colors: [ink, ink2], startPoint: .top, endPoint: .bottom)
    }
}

@MainActor
public class ThemeManager: ObservableObject {
    public static let shared = ThemeManager()
    
    private let themeKey = "hypernotch_selected_theme"
    
    @Published public var currentTheme: AppTheme {
        didSet {
            UserDefaults.standard.set(currentTheme.rawValue, forKey: themeKey)
        }
    }
    
    private init() {
        if let saved = UserDefaults.standard.string(forKey: themeKey),
           let theme = AppTheme(rawValue: saved) {
            self.currentTheme = theme
        } else {
            self.currentTheme = .engineeringV2
        }
    }
    
    public func setTheme(_ theme: AppTheme) {
        currentTheme = theme
    }
}

// MARK: - Color Hex Initializer
extension Color {
    public init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
