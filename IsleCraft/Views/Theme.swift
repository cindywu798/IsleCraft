import SwiftUI

public enum IsleTheme {
    // Deep nautical ocean backdrop
    public static let oceanDeep = Color(red: 0.06, green: 0.19, blue: 0.29)
    public static let oceanMid = Color(red: 0.10, green: 0.30, blue: 0.43)
    public static let oceanLight = Color(red: 0.16, green: 0.42, blue: 0.55)

    // Hand-rubbed oak & walnut wood tones
    public static let oakDark = Color(red: 0.28, green: 0.17, blue: 0.09)
    public static let oakMid = Color(red: 0.45, green: 0.29, blue: 0.15)
    public static let oakLight = Color(red: 0.63, green: 0.44, blue: 0.25)
    public static let oakGoldTrim = Color(red: 0.80, green: 0.61, blue: 0.36)

    // Warm parchment & ink
    public static let parchment = Color(red: 0.96, green: 0.93, blue: 0.86)
    public static let parchmentWarm = Color(red: 0.92, green: 0.87, blue: 0.77)
    public static let parchmentEdge = Color(red: 0.78, green: 0.70, blue: 0.55)
    public static let inkDark = Color(red: 0.18, green: 0.12, blue: 0.08)
    public static let inkMuted = Color(red: 0.42, green: 0.33, blue: 0.24)

    // Accents
    public static let crimsonAccent = Color(red: 0.74, green: 0.18, blue: 0.16)
    public static let goldAccent = Color(red: 0.84, green: 0.61, blue: 0.16)
    public static let emeraldAccent = Color(red: 0.17, green: 0.53, blue: 0.34)
    public static let llmViolet = Color(red: 0.44, green: 0.27, blue: 0.67)

    public static var oceanGradient: RadialGradient {
        RadialGradient(
            colors: [oceanLight, oceanMid, oceanDeep],
            center: .center,
            startRadius: 30,
            endRadius: 680
        )
    }

    public static var oakBarGradient: LinearGradient {
        LinearGradient(
            colors: [oakMid, oakDark],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    public static var parchmentGradient: LinearGradient {
        LinearGradient(
            colors: [parchment, parchmentWarm],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

public struct ParchmentPanelModifier: ViewModifier {
    var cornerRadius: CGFloat = 14

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(IsleTheme.parchmentGradient)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(IsleTheme.parchmentEdge, lineWidth: 1.5)
                    )
                    .shadow(color: .black.opacity(0.24), radius: 8, x: 0, y: 4)
            )
    }
}

public struct OakButtonStyle: ButtonStyle {
    var tint: Color = IsleTheme.oakMid
    var textColor: Color = IsleTheme.parchment
    var isDisabled: Bool = false

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .serif).weight(.semibold))
            .foregroundColor(isDisabled ? textColor.opacity(0.5) : textColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                (isDisabled ? tint.opacity(0.45) : tint.opacity(0.98)),
                                (isDisabled ? tint.opacity(0.35) : tint.opacity(0.78))
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(IsleTheme.oakGoldTrim.opacity(isDisabled ? 0.25 : 0.7), lineWidth: 1.2)
                    )
                    .shadow(color: .black.opacity(configuration.isPressed ? 0.1 : 0.26), radius: configuration.isPressed ? 2 : 4, y: configuration.isPressed ? 1 : 2)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public extension View {
    func parchmentPanel(cornerRadius: CGFloat = 14) -> some View {
        modifier(ParchmentPanelModifier(cornerRadius: cornerRadius))
    }
}

// MARK: - Tactile Resource Badge

public struct ResourceCardChip: View {
    public let resource: ResourceType
    public let count: Int
    public let language: AppLanguage
    public var compact: Bool = false

    public var body: some View {
        VStack(spacing: compact ? 2 : 4) {
            Text(resource.emoji)
                .font(.system(size: compact ? 18 : 22))
            Text("\(count)")
                .font(.system(compact ? .subheadline : .headline, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundColor(count > 0 ? IsleTheme.inkDark : IsleTheme.inkMuted.opacity(0.5))
            if !compact {
                Text(resource.name(language))
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .foregroundColor(IsleTheme.inkMuted)
                    .lineLimit(1)
            }
        }
        .frame(minWidth: compact ? 44 : 58, minHeight: compact ? 48 : 68)
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(count > 0 ? IsleTheme.parchment : IsleTheme.parchmentWarm.opacity(0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            count > 0 ? resource.cardColor.opacity(0.85) : IsleTheme.parchmentEdge.opacity(0.6),
                            lineWidth: count > 0 ? 2 : 1
                        )
                )
        )
    }
}
