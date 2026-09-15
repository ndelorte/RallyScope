import SwiftUI
import RallyScopeCore

/// RallyScope's visual identity: broadcast scoreboard + court materiality,
/// not a generic SaaS dashboard. Every color is a dynamic (light/dark
/// aware) system color so the app respects the device's appearance setting
/// rather than forcing one look. Team A/B are distinguished by hue and
/// value, never by red/green alone, and every place that uses them also
/// carries a text/shape cue (docs/product-spec.md §14-16).
enum Theme {
    // MARK: Surfaces

    static let background = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.035, green: 0.078, blue: 0.070, alpha: 1)
            : UIColor(red: 0.965, green: 0.972, blue: 0.965, alpha: 1)
    })

    static let surface = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.071, green: 0.129, blue: 0.114, alpha: 1)
            : UIColor.white
    })

    static let surfaceElevated = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.102, green: 0.169, blue: 0.149, alpha: 1)
            : UIColor(red: 0.933, green: 0.945, blue: 0.933, alpha: 1)
    })

    static let line = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.14)
            : UIColor.black.withAlphaComponent(0.10)
    })

    // MARK: Text

    static let textPrimary = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor.white : UIColor(white: 0.08, alpha: 1)
    })

    static let textSecondary = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.62)
            : UIColor.black.withAlphaComponent(0.56)
    })

    // MARK: Brand

    /// Optic-yellow-green, the tennis-ball accent from the app icon.
    static let accent = Color(red: 0.792, green: 0.945, blue: 0.169)

    // MARK: Team / side identity — clay (A) vs hard-court blue (B).

    static let teamA = Color(red: 0.886, green: 0.478, blue: 0.243) // terracotta clay
    static let teamB = Color(red: 0.310, green: 0.694, blue: 0.831) // hard-court blue

    static func teamColor(for side: Side) -> Color { side == .a ? teamA : teamB }

    // MARK: Semantic

    static let danger = Color(red: 0.898, green: 0.365, blue: 0.365)
    static let success = Color(red: 0.494, green: 0.784, blue: 0.475)
}

/// All of these scale with the user's Dynamic Type setting (built on
/// `Font.system(TextStyle:)`, which SwiftUI resizes automatically) except
/// `scoreDisplay`, which is deliberately fixed: it's the giant "40 : 15"
/// game-score readout that has to stay legible and layout-stable at a
/// glance from a few feet away — the same reasoning a stopwatch app fixes
/// its running time display rather than reflowing it (docs/product-spec.md
/// §14 "score imposible de confundir").
enum Typography {
    static let scoreDisplay = Font.system(size: 64, weight: .bold, design: .rounded).monospacedDigit()
    static let scoreSecondary = Font.system(.title2, design: .rounded).weight(.semibold).monospacedDigit()
    static let title = Font.system(.title3, design: .default).weight(.bold)
    static let headline = Font.system(.headline)
    static let body = Font.system(.body)
    static let caption = Font.system(.caption).weight(.medium)
    static let label = Font.system(.caption2).weight(.semibold).smallCaps()
}

enum Metrics {
    static let cornerRadius: CGFloat = 20
    static let minTouchTarget: CGFloat = 52
    static let padding: CGFloat = 16
}
