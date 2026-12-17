import SwiftUI

enum YogiThemePreset: String, CaseIterable, Codable, Identifiable {
    case crimsonDark = "YogiTube Crimson"
    case neonCyber = "Neon Cyber"
    case sunsetCoral = "Sunset Coral"
    case royalViolet = "Royal Violet"
    case amoledBlack = "AMOLED Pure Black"
    case midnightOcean = "Midnight Ocean"
    case emeraldFocus = "Emerald Focus"
    case dynamicYou = "Dynamic Accent"
    case cleanLight = "Clean Light"

    var id: String { rawValue }

    var primary: Color {
        switch self {
        case .crimsonDark: return Color(hex: 0xFF0033)
        case .neonCyber: return Color(hex: 0x00E5FF)
        case .sunsetCoral: return Color(hex: 0xFF6B6B)
        case .royalViolet: return Color(hex: 0x8B5CF6)
        case .amoledBlack: return Color(hex: 0xFF2E54)
        case .midnightOcean: return Color(hex: 0x38BDF8)
        case .emeraldFocus: return Color(hex: 0x10B981)
        case .dynamicYou: return Color(hex: 0xF59E0B)
        case .cleanLight: return Color(hex: 0xE11D48)
        }
    }

    var secondary: Color {
        switch self {
        case .crimsonDark: return Color(hex: 0xFF4D6D)
        case .neonCyber: return Color(hex: 0xA855F7)
        case .sunsetCoral: return Color(hex: 0xF59E0B)
        case .royalViolet: return Color(hex: 0xEC4899)
        case .amoledBlack: return Color(hex: 0x38BDF8)
        case .midnightOcean: return Color(hex: 0x6366F1)
        case .emeraldFocus: return Color(hex: 0x34D399)
        case .dynamicYou: return Color(hex: 0xEF4444)
        case .cleanLight: return Color(hex: 0xFB7185)
        }
    }

    var background: Color {
        switch self {
        case .amoledBlack: return .black
        case .cleanLight: return Color(hex: 0xF8FAFC)
        default: return Color(hex: 0x090D16)
        }
    }

    var surface: Color {
        switch self {
        case .amoledBlack: return Color(hex: 0x0B0F17)
        case .cleanLight: return .white
        default: return Color(hex: 0x111827)
        }
    }

    var isLight: Bool { self == .cleanLight }
    var onBackground: Color { isLight ? Color(hex: 0x0F172A) : .white }
    var onSurfaceSecondary: Color { isLight ? Color(hex: 0x475569) : .gray }

    var primaryHex: String {
        switch self {
        case .crimsonDark: return "#FF0033"
        case .neonCyber: return "#00E5FF"
        case .sunsetCoral: return "#FF6B6B"
        case .royalViolet: return "#8B5CF6"
        case .amoledBlack: return "#FF2E54"
        case .midnightOcean: return "#38BDF8"
        case .emeraldFocus: return "#10B981"
        case .dynamicYou: return "#F59E0B"
        case .cleanLight: return "#E11D48"
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
