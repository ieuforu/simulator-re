import SwiftUI

/// Visual generation of the iOS status bar battery icon.
public enum BatteryStyle: String, CaseIterable, Identifiable, Sendable {
    /// Classic pre-iOS 27 stroked outline with inset fill and dynamic low-charge height shrink (iOS 17.4, iconSize 7).
    case legacy17
    /// Solid translucent pill with cropped straight-edge fill and bold 2x5 pin (iOS 27.0, iconSize 8).
    case pill27

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .legacy17: "iOS 17 经典描边"
        case .pill27: "iOS 27 实心药丸"
        }
    }

    public var shortName: String {
        switch self {
        case .legacy17: "iOS 17"
        case .pill27: "iOS 27"
        }
    }

    public var metrics: BatteryMetrics {
        switch self {
        case .legacy17: .legacy17
        case .pill27: .pill27
        }
    }
}

/// Battery charging state mirroring iOS `_UIBatteryView.chargingState`.
public enum BatteryChargingState: String, CaseIterable, Identifiable, Sendable {
    /// Normal discharging (no bolt).
    case draining
    /// Actively charging (green fill unless low/saver; active bolt).
    case charging
    /// Connected and fully charged (iOS 27 shows inactive translucent bolt; iOS 17 hides bolt).
    case charged
    /// Connected but not charging (default fill; iOS 27 shows inactive translucent bolt; iOS 17 hides bolt).
    case notCharging

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .draining: "放电"
        case .charging: "充电"
        case .charged: "已充满"
        case .notCharging: "未充电"
        }
    }

    public func showsBolt(for style: BatteryStyle, charge: Double, showsPercentage: Bool) -> Bool {
        let hasRoom = !showsPercentage || charge < 0.995
        guard hasRoom else { return false }
        switch self {
        case .draining:
            return false
        case .charging:
            return true
        case .charged, .notCharging:
            return style.metrics.supportsInactiveBolt
        }
    }

    public var isBoltInactive: Bool {
        self == .charged || self == .notCharging
    }

    public var usesChargingGreen: Bool {
        self == .charging || self == .charged
    }
}

/// Animation style used when the charging bolt enters or exits.
public enum BatteryBoltAnimationStyle: String, CaseIterable, Identifiable, Sendable {
    /// Authentic iOS SpringBoard animation: scale 0.75x -> 1.0x + opacity 0 -> 1 with synchronized destOut cutout bloom.
    case system
    /// Educational slow-motion mode: traces the 13-segment reverse-engineered Bezier path before filling & opening the cutout.
    case strokeDraw

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: "系统缩放挖缝"
        case .strokeDraw: "贝塞尔逐笔绘制"
        }
    }
}

/// Resolved colors for a given battery style, state, and light/dark color scheme.
public struct BatteryPalette: Sendable {
    public let body: Color
    public let pin: Color
    public let fill: Color
    public let bolt: Color
    public let percentageText: Color
    public let isPercentageCutout: Bool

    public static func resolve(
        style: BatteryStyle,
        charge: Double,
        chargingState: BatteryChargingState,
        isLowPowerMode: Bool,
        showsPercentage: Bool,
        colorScheme: ColorScheme
    ) -> BatteryPalette {
        let effective = BatteryMetrics.effectiveCharge(charge)
        let isLow = effective <= 0.2
        let isFull = effective >= 0.995
        let isDark = colorScheme == .dark
        let label: Color = isDark ? .white : .black

        // Color priority verified from UIKitCore: Saver > Low (<=20%) > Charging > Default.
        let fill: Color = {
            if isLowPowerMode {
                return Color(red: 1.0, green: 0.8, blue: 0.0)
            }
            if isLow {
                return style == .pill27
                    ? Color(red: 1.0, green: 0.22, blue: 0.235)
                    : Color(red: 1.0, green: 0.231, blue: 0.188)
            }
            if chargingState.usesChargingGreen {
                return Color(red: 0.204, green: 0.78, blue: 0.349)
            }
            return label
        }()

        // Unfilled/inactive track color (light vs dark verified against _UIBatteryView.inactiveColor).
        let inactive: Color = {
            if isDark {
                if isLowPowerMode { return Color.white.opacity(0.5) }
                if isLow || chargingState != .draining { return Color.white.opacity(0.3) }
                return Color.white.opacity(0.5)
            } else {
                return Color.black.opacity(isLowPowerMode ? 0.2 : 0.3)
            }
        }()

        let body: Color
        let pin: Color
        if style == .legacy17 && !showsPercentage {
            body = label.opacity(0.4)
            pin = label.opacity(0.5)
        } else {
            let shell = isFull ? fill : inactive
            body = shell
            pin = shell
        }

        // Percentage text is punched through via destinationOut when not saver, not low, and not actively green-charging.
        let isCutout = !isLowPowerMode && !isLow && (chargingState == .draining || chargingState == .notCharging)
        let textColor: Color = isLowPowerMode ? .black : .white

        let bolt: Color = {
            if showsPercentage {
                if chargingState.isBoltInactive && !isCutout {
                    return textColor.opacity(0.6)
                }
                return textColor
            } else {
                if chargingState.isBoltInactive {
                    return label.opacity(isDark ? 0.5 : 0.3)
                }
                return label
            }
        }()

        return BatteryPalette(
            body: body,
            pin: pin,
            fill: fill,
            bolt: bolt,
            percentageText: textColor,
            isPercentageCutout: isCutout
        )
    }
}
