import SwiftUI

/// Exact status-bar battery metrics reconstructed from SpringBoard (`STUIStatusBarStaticBatteryView`).
public struct BatteryMetrics: Sendable, Equatable {
    public let bodyWidth: CGFloat
    public let baseBodyHeight: CGFloat
    public let lineWidth: CGFloat
    public let pinSize: CGSize
    public let boltScaleMultiplier: CGFloat
    public let percentageBoltScaleMultiplier: CGFloat
    public let percentageFontSize: CGFloat
    public let fullPercentageXOffset: CGFloat
    public let cornerRadiusFactor: CGFloat
    public let supportsInactiveBolt: Bool

    /// iOS 17.4 iPhone 15 Pro (`iconSize = 7`, `rounded = true`).
    public static let legacy17 = BatteryMetrics(
        bodyWidth: 25.0,
        baseBodyHeight: 13.0,
        lineWidth: 1.0,
        pinSize: CGSize(width: 4.0 / 3.0, height: 4.5),
        boltScaleMultiplier: 26.0 / 23.0,
        percentageBoltScaleMultiplier: 0.71014492753623,
        percentageFontSize: 11.0 + 2.0 / 3.0,
        fullPercentageXOffset: 1.0 / 3.0,
        cornerRadiusFactor: 3.125,
        supportsInactiveBolt: false
    )

    /// iOS 27.0 iPhone 17 Pro (`iconSize = 8`, `rounded = true`).
    public static let pill27 = BatteryMetrics(
        bodyWidth: 79.0 / 3.0,
        baseBodyHeight: 41.0 / 3.0,
        lineWidth: 0.75,
        pinSize: CGSize(width: 2.0, height: 5.0),
        boltScaleMultiplier: 1.18840579710145,
        percentageBoltScaleMultiplier: 0.75072463768116,
        percentageFontSize: 12.0 + 1.0 / 3.0,
        fullPercentageXOffset: 1.0 / 3.0,
        cornerRadiusFactor: 3.125,
        supportsInactiveBolt: true
    )

    /// Data-layer clamping verified from `STUIStatusBarBatteryItem`: values <= 1% render as 0% width.
    public static func effectiveCharge(_ raw: Double) -> Double {
        let clamped = min(max(raw, 0.0), 1.0)
        return clamped <= 0.01 ? 0.0 : clamped
    }

    public static func displayPercentageText(for rawCharge: Double) -> String {
        let clamped = min(max(rawCharge, 0.0), 1.0)
        return "\(max(Int(round(clamped * 100.0)), 1))"
    }

    public func bodyHeight(showsPercentage: Bool, pixelScale: CGFloat = 3.0) -> CGFloat {
        baseBodyHeight + (showsPercentage ? 2.0 / pixelScale : 0.0)
    }

    public func totalSize(showsPercentage: Bool, pixelScale: CGFloat = 3.0) -> CGSize {
        CGSize(
            width: bodyWidth + lineWidth + pinSize.width,
            height: bodyHeight(showsPercentage: showsPercentage, pixelScale: pixelScale)
        )
    }

    public func bodyRect(for style: BatteryStyle, showsPercentage: Bool, pixelScale: CGFloat = 3.0) -> CGRect {
        let h = bodyHeight(showsPercentage: showsPercentage, pixelScale: pixelScale)
        if style == .legacy17 && !showsPercentage {
            return CGRect(x: 0, y: 0, width: bodyWidth, height: h)
                .insetBy(dx: lineWidth / 2.0, dy: lineWidth / 2.0)
        }
        return CGRect(x: 0, y: 0, width: bodyWidth, height: h)
    }

    public func bodyCornerRadius(for style: BatteryStyle, showsPercentage: Bool, pixelScale: CGFloat = 3.0) -> CGFloat {
        bodyRect(for: style, showsPercentage: showsPercentage, pixelScale: pixelScale).height / cornerRadiusFactor
    }

    public func pinRect(showsPercentage: Bool, pixelScale: CGFloat = 3.0) -> CGRect {
        let h = bodyHeight(showsPercentage: showsPercentage, pixelScale: pixelScale)
        return CGRect(
            x: bodyWidth + lineWidth,
            y: (h - pinSize.height) / 2.0,
            width: pinSize.width,
            height: pinSize.height
        )
    }

    public func boltScale(showsPercentage: Bool) -> CGFloat {
        let mult = showsPercentage ? percentageBoltScaleMultiplier : boltScaleMultiplier
        return (2.0 / 3.0) * 0.5 * mult
    }

    /// Reconstructs `-[_UIBatteryView _fillLayerFrame:cornerRadius:]`.
    public func fillGeometry(
        for style: BatteryStyle,
        charge: Double,
        showsPercentage: Bool,
        pixelScale: CGFloat = 3.0,
        snapToPixels: Bool = true
    ) -> BatteryFillGeometry {
        let effective = Self.effectiveCharge(charge)
        let h = bodyHeight(showsPercentage: showsPercentage, pixelScale: pixelScale)
        let snap: (CGFloat) -> CGFloat = { v in
            snapToPixels ? round(v * pixelScale) / pixelScale : v
        }

        if style == .legacy17 && !showsPercentage {
            let inset = 2.0 * lineWidth
            let fullRect = CGRect(x: inset, y: inset, width: bodyWidth - 2.0 * inset, height: h - 2.0 * inset)
            var r = fullRect.height / cornerRadiusFactor
            var y = fullRect.minY
            var fh = fullRect.height
            let rawWidth = fullRect.width * effective

            // When fill width < 2r, UIKit shrinks vertical height & radius before pixel snapping.
            if rawWidth < 2.0 * r {
                let shrink = (r - rawWidth / 2.0) / 2.0
                y += shrink
                fh -= 2.0 * shrink
                r = rawWidth / 2.0
            }
            let finalWidth = max(snap(rawWidth), 1.0)
            return BatteryFillGeometry(
                rect: CGRect(x: fullRect.minX, y: y, width: finalWidth, height: max(fh, 0)),
                cornerRadius: max(r, 0),
                isStraightEdgeClipped: false
            )
        } else {
            let finalWidth = max(snap(bodyWidth * effective), 1.0)
            return BatteryFillGeometry(
                rect: CGRect(x: 0, y: 0, width: finalWidth, height: h),
                cornerRadius: h / cornerRadiusFactor,
                isStraightEdgeClipped: true
            )
        }
    }
}

/// Computed battery fill frame and corner radius.
public struct BatteryFillGeometry: Sendable, Equatable {
    public let rect: CGRect
    public let cornerRadius: CGFloat
    public let isStraightEdgeClipped: Bool
}

// MARK: - Shapes (Zero Private APIs)

/// Analytical circular-arc slice reconstructed from `+[_UIBatteryView _pinBezierPathForSize:isComplex:NO]`.
public struct BatteryPinArcShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        guard w > 0, h > 0 else { return Path() }

        let r = h / 2.0
        let d = r - w
        let halfChord = sqrt(max(0.0, r * r - d * d))
        let angle = acos(min(1.0, max(-1.0, d / r)))

        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + r - halfChord))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r + halfChord))
        p.addArc(
            center: CGPoint(x: rect.minX - d, y: rect.minY + r),
            radius: r,
            startAngle: .radians(angle),
            endAngle: .radians(-angle),
            clockwise: true // visually counter-clockwise in SwiftUI's y-down coordinates
        )
        p.closeSubpath()
        return p
    }
}

/// Raw 32x40 bolt and bolt-mask paths reconstructed from `_UIBatteryView`.
public enum BatteryBoltPaths {
    public static let nominalSize = CGSize(width: 32.0, height: 40.0)
    public static let visibleBounds = CGRect(x: 4.262, y: 2.18, width: 23.476, height: 35.64)

    /// 13-segment charging bolt path in 32x40 coordinates.
    public static func bolt() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 12.4290, y: 37.0230))
        p.addLine(to: CGPoint(x: 27.2720, y: 19.1520))
        p.addCurve(
            to: CGPoint(x: 27.7380, y: 18.0340),
            control1: CGPoint(x: 27.5830, y: 18.7790),
            control2: CGPoint(x: 27.7380, y: 18.4220)
        )
        p.addCurve(
            to: CGPoint(x: 26.4180, y: 16.7920),
            control1: CGPoint(x: 27.7380, y: 17.3040),
            control2: CGPoint(x: 27.1790, y: 16.7920)
        )
        p.addLine(to: CGPoint(x: 17.2580, y: 16.7920))
        p.addLine(to: CGPoint(x: 22.0240, y: 4.3090))
        p.addCurve(
            to: CGPoint(x: 19.5710, y: 2.9740),
            control1: CGPoint(x: 22.7380, y: 2.4770),
            control2: CGPoint(x: 20.8130, y: 1.4830)
        )
        p.addLine(to: CGPoint(x: 4.7280, y: 20.8440))
        p.addCurve(
            to: CGPoint(x: 4.2620, y: 21.9780),
            control1: CGPoint(x: 4.4170, y: 21.2170),
            control2: CGPoint(x: 4.2620, y: 21.5740)
        )
        p.addCurve(
            to: CGPoint(x: 5.5820, y: 23.2200),
            control1: CGPoint(x: 4.2620, y: 22.6920),
            control2: CGPoint(x: 4.8210, y: 23.2200)
        )
        p.addLine(to: CGPoint(x: 14.7420, y: 23.2200))
        p.addLine(to: CGPoint(x: 9.9760, y: 35.6880))
        p.addCurve(
            to: CGPoint(x: 12.4290, y: 37.0230),
            control1: CGPoint(x: 9.2620, y: 37.5350),
            control2: CGPoint(x: 11.1870, y: 38.5130)
        )
        p.closeSubpath()
        return p
    }

    /// Expanded flat-tip fat-bolt cutout path in 32x40 coordinates (`+[_UIBatteryView _boltMaskBezierPath]`).
    public static func boltMask() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 27.8280, y: -2.5000))
        p.addLine(to: CGPoint(x: 20.1720, y: -2.5000))
        p.addLine(to: CGPoint(x: 17.2860, y: 0.9480))
        p.addLine(to: CGPoint(x: 2.3510, y: 18.9290))
        p.addCurve(
            to: CGPoint(x: 1.1880, y: 21.9900),
            control1: CGPoint(x: 1.5790, y: 19.8560),
            control2: CGPoint(x: 1.1880, y: 20.8860)
        )
        p.addCurve(
            to: CGPoint(x: 5.5170, y: 26.2400),
            control1: CGPoint(x: 1.1880, y: 24.3730),
            control2: CGPoint(x: 3.0900, y: 26.2400)
        )
        p.addLine(to: CGPoint(x: 10.3760, y: 26.2400))
        p.addLine(to: CGPoint(x: 7.1400, y: 34.7050))
        p.addLine(to: CGPoint(x: 4.1800, y: 42.5000))
        p.addLine(to: CGPoint(x: 11.8340, y: 42.5000))
        p.addLine(to: CGPoint(x: 14.7140, y: 39.0480))
        p.addLine(to: CGPoint(x: 29.6480, y: 21.0670))
        p.addCurve(
            to: CGPoint(x: 30.8130, y: 18.0210),
            control1: CGPoint(x: 30.4210, y: 20.1400),
            control2: CGPoint(x: 30.8130, y: 19.1150)
        )
        p.addCurve(
            to: CGPoint(x: 26.4840, y: 13.7710),
            control1: CGPoint(x: 30.8130, y: 15.6380),
            control2: CGPoint(x: 28.9120, y: 13.7710)
        )
        p.addLine(to: CGPoint(x: 21.6230, y: 13.7710))
        p.addLine(to: CGPoint(x: 24.8580, y: 5.2990))
        p.addLine(to: CGPoint(x: 27.8280, y: -2.5000))
        p.closeSubpath()
        return p
    }
}

/// Centered bolt path scaled from its 32x40 coordinate origin around `center`.
public struct BatteryBoltCenteredShape: Shape {
    public var center: CGPoint
    public var scale: CGFloat

    public init(center: CGPoint, scale: CGFloat) {
        self.center = center
        self.scale = scale
    }

    public var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(center.x, center.y), scale) }
        set {
            center = CGPoint(x: newValue.first.first, y: newValue.first.second)
            scale = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
        let t = CGAffineTransform(translationX: center.x, y: center.y)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -16.0, y: -20.0)
        return BatteryBoltPaths.bolt().applying(t)
    }
}

/// Centered fat-bolt `destinationOut` mask path scaled around `center`.
public struct BatteryBoltMaskCenteredShape: Shape {
    public var center: CGPoint
    public var scale: CGFloat

    public init(center: CGPoint, scale: CGFloat) {
        self.center = center
        self.scale = scale
    }

    public var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(center.x, center.y), scale) }
        set {
            center = CGPoint(x: newValue.first.first, y: newValue.first.second)
            scale = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
        let t = CGAffineTransform(translationX: center.x, y: center.y)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -16.0, y: -20.0)
        return BatteryBoltPaths.boltMask().applying(t)
    }
}

/// Tightly fitted bolt shape that scales cleanly into any frame (ideal for inline percentage HStack layout).
public struct BatteryBoltGlyphShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let vb = BatteryBoltPaths.visibleBounds
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let sx = rect.width / vb.width
        let sy = rect.height / vb.height
        let s = min(sx, sy)
        let dx = rect.midX - vb.midX * s
        let dy = rect.midY - vb.midY * s
        let t = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: s, y: s)
        return BatteryBoltPaths.bolt().applying(t)
    }
}
