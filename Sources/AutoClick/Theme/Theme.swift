import SwiftUI
import AppKit

enum ThemeTexture: Equatable {
    case none, scanlines, grid, dots
}

struct Theme: Identifiable, Equatable {
    let id: String
    let name: String
    let tagline: String
    /// nil = follow the system appearance.
    let appearance: NSAppearance.Name?

    let background: [Color]
    let glow: Color
    let glowStrength: Double
    let texture: ThemeTexture
    let usesMaterial: Bool

    let surface: Color
    let elevated: Color
    let stroke: Color
    let control: Color

    let text: Color
    let textMuted: Color

    let accent: Color
    let accent2: Color
    let onAccent: Color
    let warning: Color

    let fontDesign: Font.Design
    let radius: CGFloat

    static func == (lhs: Theme, rhs: Theme) -> Bool { lhs.id == rhs.id }

    var isDark: Bool {
        if let appearance { return appearance == .darkAqua }
        return NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: fontDesign)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - Catalog

extension Theme {
    static let all: [Theme] = [native, midnight, aurora, ember, forest, synthwave, terminal, paper, sakura, arctic]

    static func named(_ id: String) -> Theme { all.first { $0.id == id } ?? midnight }

    static let native = Theme(
        id: "native", name: "Native", tagline: "Follows macOS light & dark",
        appearance: nil,
        background: [Color(hex: 0x2B2F38), Color(hex: 0x16181D)],
        glow: .accentColor, glowStrength: 0.10, texture: .none, usesMaterial: true,
        surface: Color(nsColor: .controlBackgroundColor).opacity(0.55),
        elevated: Color(nsColor: .controlBackgroundColor),
        stroke: Color.primary.opacity(0.09),
        control: Color.primary.opacity(0.06),
        text: .primary, textMuted: .secondary,
        accent: .accentColor, accent2: Color.accentColor.opacity(0.75), onAccent: .white,
        warning: .orange,
        fontDesign: .default, radius: 12
    )

    static let midnight = Theme(
        id: "midnight", name: "Midnight", tagline: "Deep indigo, electric violet",
        appearance: .darkAqua,
        background: [Color(hex: 0x0B1020), Color(hex: 0x151B3B)],
        glow: Color(hex: 0x6D5DFC), glowStrength: 0.35, texture: .dots, usesMaterial: false,
        surface: Color.white.opacity(0.045), elevated: Color(hex: 0x1A2145),
        stroke: Color.white.opacity(0.08), control: Color.white.opacity(0.06),
        text: Color(hex: 0xE8EAFF), textMuted: Color(hex: 0x8D93B8),
        accent: Color(hex: 0x7C6CFF), accent2: Color(hex: 0x3DD6F5), onAccent: .white,
        warning: Color(hex: 0xFFB547),
        fontDesign: .rounded, radius: 16
    )

    static let aurora = Theme(
        id: "aurora", name: "Aurora", tagline: "Northern lights over teal",
        appearance: .darkAqua,
        background: [Color(hex: 0x03161B), Color(hex: 0x0A2A32), Color(hex: 0x1A1036)],
        glow: Color(hex: 0x2EF2B5), glowStrength: 0.30, texture: .none, usesMaterial: false,
        surface: Color.white.opacity(0.05), elevated: Color(hex: 0x0E3038),
        stroke: Color(hex: 0x2EF2B5, alpha: 0.14), control: Color.white.opacity(0.06),
        text: Color(hex: 0xE6FFF8), textMuted: Color(hex: 0x7FA9A0),
        accent: Color(hex: 0x2EF2B5), accent2: Color(hex: 0x8B5CF6), onAccent: Color(hex: 0x04141A),
        warning: Color(hex: 0xFFD166),
        fontDesign: .rounded, radius: 18
    )

    static let ember = Theme(
        id: "ember", name: "Ember", tagline: "Warm coals and molten orange",
        appearance: .darkAqua,
        background: [Color(hex: 0x1A0B0A), Color(hex: 0x2E120F)],
        glow: Color(hex: 0xFF6A3D), glowStrength: 0.32, texture: .none, usesMaterial: false,
        surface: Color.white.opacity(0.045), elevated: Color(hex: 0x3A1914),
        stroke: Color(hex: 0xFF6A3D, alpha: 0.16), control: Color.white.opacity(0.06),
        text: Color(hex: 0xFFEDE6), textMuted: Color(hex: 0xB88A7E),
        accent: Color(hex: 0xFF6A3D), accent2: Color(hex: 0xFFC14D), onAccent: Color(hex: 0x1A0B0A),
        warning: Color(hex: 0xFFD166),
        fontDesign: .default, radius: 14
    )

    static let forest = Theme(
        id: "forest", name: "Forest", tagline: "Moss, pine and fresh lime",
        appearance: .darkAqua,
        background: [Color(hex: 0x0B1911), Color(hex: 0x14301F)],
        glow: Color(hex: 0xA3E635), glowStrength: 0.22, texture: .none, usesMaterial: false,
        surface: Color.white.opacity(0.045), elevated: Color(hex: 0x173823),
        stroke: Color(hex: 0xA3E635, alpha: 0.13), control: Color.white.opacity(0.06),
        text: Color(hex: 0xEAF7EC), textMuted: Color(hex: 0x86A08E),
        accent: Color(hex: 0xA3E635), accent2: Color(hex: 0x34D399), onAccent: Color(hex: 0x0B1911),
        warning: Color(hex: 0xFBBF24),
        fontDesign: .rounded, radius: 16
    )

    static let synthwave = Theme(
        id: "synthwave", name: "Synthwave", tagline: "Neon grid, 1986 forever",
        appearance: .darkAqua,
        background: [Color(hex: 0x14062A), Color(hex: 0x2D0B48), Color(hex: 0x12042A)],
        glow: Color(hex: 0xFF2BD6), glowStrength: 0.38, texture: .grid, usesMaterial: false,
        surface: Color(hex: 0x1B0A33, alpha: 0.75), elevated: Color(hex: 0x2A0F4A),
        stroke: Color(hex: 0xFF2BD6, alpha: 0.28), control: Color.white.opacity(0.06),
        text: Color(hex: 0xFCE7FF), textMuted: Color(hex: 0xA78BBF),
        accent: Color(hex: 0xFF2BD6), accent2: Color(hex: 0x22D3EE), onAccent: .white,
        warning: Color(hex: 0xFDE047),
        fontDesign: .rounded, radius: 12
    )

    static let terminal = Theme(
        id: "terminal", name: "Terminal", tagline: "Green phosphor on black",
        appearance: .darkAqua,
        background: [Color(hex: 0x030703), Color(hex: 0x081108)],
        glow: Color(hex: 0x39FF6A), glowStrength: 0.16, texture: .scanlines, usesMaterial: false,
        surface: Color(hex: 0x0A140A, alpha: 0.85), elevated: Color(hex: 0x0C1A0C),
        stroke: Color(hex: 0x39FF6A, alpha: 0.28), control: Color(hex: 0x39FF6A, alpha: 0.07),
        text: Color(hex: 0xB6FFC6), textMuted: Color(hex: 0x4E8A5C),
        accent: Color(hex: 0x39FF6A), accent2: Color(hex: 0x1FB34A), onAccent: Color(hex: 0x021002),
        warning: Color(hex: 0xFFE14D),
        fontDesign: .monospaced, radius: 4
    )

    static let paper = Theme(
        id: "paper", name: "Paper", tagline: "Ink on warm cream stock",
        appearance: .aqua,
        background: [Color(hex: 0xF7F2E8), Color(hex: 0xEDE4D2)],
        glow: Color(hex: 0xE9C89A), glowStrength: 0.35, texture: .none, usesMaterial: false,
        surface: Color(hex: 0xFFFDF8, alpha: 0.85), elevated: Color(hex: 0xFFFDF8),
        stroke: Color(hex: 0x1C1A17, alpha: 0.12), control: Color(hex: 0x1C1A17, alpha: 0.06),
        text: Color(hex: 0x1C1A17), textMuted: Color(hex: 0x7A7164),
        accent: Color(hex: 0xC2410C), accent2: Color(hex: 0x9A3412), onAccent: .white,
        warning: Color(hex: 0xB45309),
        fontDesign: .serif, radius: 8
    )

    static let sakura = Theme(
        id: "sakura", name: "Sakura", tagline: "Soft blossom pink",
        appearance: .aqua,
        background: [Color(hex: 0xFFF6F9), Color(hex: 0xFCE4EE)],
        glow: Color(hex: 0xFF9EC0), glowStrength: 0.40, texture: .dots, usesMaterial: false,
        surface: Color.white.opacity(0.75), elevated: .white,
        stroke: Color(hex: 0xE11D48, alpha: 0.12), control: Color(hex: 0xE8487A, alpha: 0.07),
        text: Color(hex: 0x3B1B27), textMuted: Color(hex: 0x9C6B7C),
        accent: Color(hex: 0xE8487A), accent2: Color(hex: 0xF59EB8), onAccent: .white,
        warning: Color(hex: 0xD97706),
        fontDesign: .rounded, radius: 20
    )

    static let arctic = Theme(
        id: "arctic", name: "Arctic", tagline: "Crisp, cool and clean",
        appearance: .aqua,
        background: [Color(hex: 0xF4F8FC), Color(hex: 0xE3ECF7)],
        glow: Color(hex: 0x60A5FA), glowStrength: 0.30, texture: .none, usesMaterial: false,
        surface: Color.white.opacity(0.8), elevated: .white,
        stroke: Color(hex: 0x0F1B2D, alpha: 0.08), control: Color(hex: 0x0F1B2D, alpha: 0.05),
        text: Color(hex: 0x0F1B2D), textMuted: Color(hex: 0x64748B),
        accent: Color(hex: 0x2563EB), accent2: Color(hex: 0x06B6D4), onAccent: .white,
        warning: Color(hex: 0xD97706),
        fontDesign: .default, radius: 14
    )
}

// MARK: - Environment

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.midnight
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

// MARK: - Store

@MainActor
final class ThemeStore: ObservableObject {
    @Published var current: Theme {
        didSet {
            UserDefaults.standard.set(current.id, forKey: "theme")
            applyAppearance()
        }
    }

    init() {
        current = Theme.named(UserDefaults.standard.string(forKey: "theme") ?? Theme.midnight.id)
    }

    func applyAppearance() {
        NSApp.appearance = current.appearance.flatMap(NSAppearance.init(named:))
    }

    /// Theme selection by id for pickers; ignores redundant writes to avoid update loops.
    var idBinding: Binding<String> {
        Binding(
            get: { self.current.id },
            set: { id in if id != self.current.id { self.current = Theme.named(id) } }
        )
    }

    func cycle(_ step: Int) {
        let all = Theme.all
        let i = all.firstIndex(of: current) ?? 0
        current = all[(i + step + all.count) % all.count]
    }
}
