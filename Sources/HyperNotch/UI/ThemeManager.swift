import SwiftUI

@MainActor
public enum AppTheme: String, CaseIterable, Identifiable {
    case engineeringV2 = "engineering_v2"
    case classicV1 = "classic_v1"
    
    nonisolated public var id: String { rawValue }
    
    public var displayName: String {
        switch self {
        case .engineeringV2:
            return LocalizationManager.shared.currentLanguage == .russian
                ? "Orbital"
                : "Orbital"
        case .classicV1:
            return LocalizationManager.shared.currentLanguage == .russian
                ? "Монохром"
                : "Monochrome"
        }
    }
    
    public var subtitle: String {
        switch self {
        case .engineeringV2:
            return LocalizationManager.shared.currentLanguage == .russian
                ? "Графит, голубой свет и лайм"
                : "Graphite, cyan and lime"
        case .classicV1:
            return LocalizationManager.shared.currentLanguage == .russian
                ? "Чёрный и белый"
                : "Black and white"
        }
    }
    
    public var icon: String {
        switch self {
        case .engineeringV2: return "circle.hexagongrid"
        case .classicV1: return "circle.lefthalf.filled"
        }
    }
}

// MARK: - Orbital palette. Keep the persisted engineering_v2 ID for existing installs.
public struct V2Colors {
    public static let void = Color(hex: "05070A")
    public static let bg = Color(hex: "090D14")
    public static let ink = Color(hex: "0D121B")
    public static let ink2 = Color(hex: "141C28")
    public static let milk = Color(hex: "F4F8FF")
    public static let dim = Color(hex: "B0BDCA")
    public static let faint = Color(hex: "8B9AAB")
    public static let ice = Color(hex: "69DFFB")
    public static let ice1 = Color(hex: "A4EDFF")
    public static let ice2 = Color(hex: "68B7FF")
    public static let violet = Color(hex: "B2A0FF")
    public static let lime = Color(hex: "BBF588")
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
