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

// MARK: - Shared Hover / Tap Inspection Model

public struct HoverTooltipInfo: Equatable, Sendable {
    public let icon: String
    public let title: String
    public let subtitle: String
    public let detail: String
    public let accentColor: Color

    public init(icon: String, title: String, subtitle: String, detail: String = "", accentColor: Color = IsleTheme.oakMid) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.detail = detail
        self.accentColor = accentColor
    }
}

public struct HoverTooltipBanner: View {
    public let info: HoverTooltipInfo

    public init(info: HoverTooltipInfo) {
        self.info = info
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(info.accentColor)
                    .frame(width: 36, height: 36)
                Text(info.icon)
                    .font(.title3)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(info.title)
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)
                    .lineLimit(1)
                Text(info.subtitle)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(info.accentColor)
                    .lineLimit(2)
                if !info.detail.isEmpty {
                    Text(info.detail)
                        .font(.caption2)
                        .foregroundColor(IsleTheme.inkMuted)
                        .lineLimit(2)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(IsleTheme.parchment.opacity(0.97))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(info.accentColor.opacity(0.85), lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.32), radius: 10, y: 4)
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

// MARK: - Vivid Color-Coded Handcrafted Resource Card (with Hover & Tap Inspection!)

public struct ResourceCardChip: View {
    public let resource: ResourceType
    public let count: Int
    public let language: AppLanguage
    public var tradeRate: Int = 4
    public var productionPips: Int = 0
    public var compact: Bool = false
    public var onHoverChange: ((HoverTooltipInfo?) -> Void)? = nil

    @State private var isHovered: Bool = false
    @State private var showTapPopover: Bool = false

    public init(
        resource: ResourceType,
        count: Int,
        language: AppLanguage,
        tradeRate: Int = 4,
        productionPips: Int = 0,
        compact: Bool = false,
        onHoverChange: ((HoverTooltipInfo?) -> Void)? = nil
    ) {
        self.resource = resource
        self.count = count
        self.language = language
        self.tradeRate = tradeRate
        self.productionPips = productionPips
        self.compact = compact
        self.onHoverChange = onHoverChange
    }

    private var tooltipInfo: HoverTooltipInfo {
        HoverTooltipInfo(
            icon: resource.emoji,
            title: "\(resource.name(language)) · \(language.t("持有 \(count) 张", "In Hand: \(count)"))",
            subtitle: language.t(
                "港口汇率 \(tradeRate):1 · 当前地块产出点数 \(productionPips)",
                "Harbor Rate \(tradeRate):1 · Active Yield Pips \(productionPips)"
            ),
            detail: resource.usageSummary(language),
            accentColor: resource.cardColor
        )
    }

    public var body: some View {
        let hasCards = count > 0

        VStack(spacing: compact ? 2 : 3) {
            // Top strip: Emoji + Resource Name
            HStack(spacing: 3) {
                Text(resource.emoji)
                    .font(.system(size: compact ? 13 : 15))
                Text(resource.name(language))
                    .font(.system(size: compact ? 10 : 11.5, weight: .heavy, design: .serif))
                    .foregroundColor(hasCards ? .white : IsleTheme.inkDark.opacity(0.75))
                    .lineLimit(1)
            }

            // Huge unmistakable remaining count right in center!
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(count)")
                    .font(.system(size: compact ? 18 : 24, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(hasCards ? .white : IsleTheme.inkMuted.opacity(0.6))
                if !compact {
                    Text(language.t("张", ""))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(hasCards ? Color.white.opacity(0.85) : IsleTheme.inkMuted.opacity(0.5))
                }
            }

            // Subtle Harbor Rate tag when player has a 2:1 or 3:1 port
            if tradeRate < 4 && !compact {
                Text("⚓️\(tradeRate):1")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .foregroundColor(IsleTheme.inkDark)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(IsleTheme.goldAccent))
            }
        }
        .frame(minWidth: compact ? 58 : 74, minHeight: compact ? 54 : 74)
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    hasCards
                        ? LinearGradient(
                            colors: [resource.cardGradientTop, resource.cardGradientBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        : LinearGradient(
                            colors: [resource.cardGradientTop.opacity(0.18), resource.cardGradientBottom.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            isHovered
                                ? IsleTheme.goldAccent
                                : (hasCards ? Color.white.opacity(0.72) : resource.cardColor.opacity(0.42)),
                            lineWidth: isHovered ? 2.6 : (hasCards ? 2 : 1.2)
                        )
                )
                .shadow(color: hasCards ? resource.cardColor.opacity(0.38) : .clear, radius: isHovered ? 8 : 4, y: 2)
        )
        .scaleEffect(isHovered ? 1.07 : 1.0)
        .animation(.easeOut(duration: 0.14), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
            onHoverChange?(hovering ? tooltipInfo : nil)
        }
        .onTapGesture {
            showTapPopover.toggle()
        }
        .popover(isPresented: $showTapPopover) {
            HoverTooltipBanner(info: tooltipInfo)
                .padding(8)
        }
        .help("\(tooltipInfo.title) — \(tooltipInfo.subtitle) — \(tooltipInfo.detail)")
    }
}

// MARK: - Color-Coded Mini Cost Pills (For Instant Cost Readability)

public struct CostPillsRow: View {
    public let cost: [ResourceType: Int]

    public init(cost: [ResourceType: Int]) {
        self.cost = cost
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(ResourceType.allCases) { res in
                if let amt = cost[res], amt > 0 {
                    HStack(spacing: 1) {
                        Text(res.emoji)
                            .font(.system(size: 9))
                        if amt > 1 {
                            Text("×\(amt)")
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(res.cardColor))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 0.7))
                }
            }
        }
    }
}
