import SwiftUI

/// Pure SwiftUI 1:1 reconstruction of the iOS status bar battery icon (iOS 17 classic stroke & iOS 27 solid pill).
///
/// Uses zero private APIs and zero AppKit/UIKit dependencies.
/// Supports authentic continuous corner curvature (`height / 3.125`), analytical arc-sliced pin,
/// dynamic low-charge height shrink, `destinationOut` cutout text & bolt halo, and slow-motion bolt animations.
public struct StatusBarBatteryView: View {
    public var charge: Double
    public var style: BatteryStyle
    public var chargingState: BatteryChargingState
    public var isLowPowerMode: Bool
    public var showsPercentage: Bool
    public var scale: CGFloat
    public var boltAnimationStyle: BatteryBoltAnimationStyle
    public var animationSpeed: Double
    public var showsGeometryOverlay: Bool
    /// Optional explicit progress (0...1) for scrubbing or offline frame-by-frame animation rendering.
    public var boltProgressOverride: Double?

    @Environment(\.colorScheme) private var colorScheme
    @State private var animatedBoltProgress: Double = 0.0

    public init(
        charge: Double,
        style: BatteryStyle = .legacy17,
        chargingState: BatteryChargingState = .draining,
        isLowPowerMode: Bool = false,
        showsPercentage: Bool = false,
        scale: CGFloat = 1.0,
        boltAnimationStyle: BatteryBoltAnimationStyle = .system,
        animationSpeed: Double = 1.0,
        showsGeometryOverlay: Bool = false,
        boltProgressOverride: Double? = nil
    ) {
        self.charge = charge
        self.style = style
        self.chargingState = chargingState
        self.isLowPowerMode = isLowPowerMode
        self.showsPercentage = showsPercentage
        self.scale = scale
        self.boltAnimationStyle = boltAnimationStyle
        self.animationSpeed = max(animationSpeed, 0.05)
        self.showsGeometryOverlay = showsGeometryOverlay
        self.boltProgressOverride = boltProgressOverride
    }

    private var metrics: BatteryMetrics { style.metrics }

    private var shouldShowBolt: Bool {
        chargingState.showsBolt(for: style, charge: charge, showsPercentage: showsPercentage)
    }

    private var effectiveBoltProgress: Double {
        if let override = boltProgressOverride {
            return min(max(override, 0.0), 1.0)
        }
        return animatedBoltProgress
    }

    public var body: some View {
        let total = metrics.totalSize(showsPercentage: showsPercentage)
        let palette = BatteryPalette.resolve(
            style: style,
            charge: charge,
            chargingState: chargingState,
            isLowPowerMode: isLowPowerMode,
            showsPercentage: showsPercentage,
            colorScheme: colorScheme
        )

        AnimatableBatteryCanvas(
            charge: charge,
            boltProgress: effectiveBoltProgress,
            style: style,
            showsPercentage: showsPercentage,
            palette: palette,
            boltAnimationStyle: boltAnimationStyle,
            showsGeometryOverlay: showsGeometryOverlay
        )
        .frame(width: total.width, height: total.height, alignment: .topLeading)
        .scaleEffect(scale, anchor: .center)
        .frame(width: total.width * scale, height: (total.height + 2.0) * scale)
        .onAppear {
            if boltProgressOverride == nil {
                animatedBoltProgress = shouldShowBolt ? 1.0 : 0.0
            }
        }
        .onChange(of: shouldShowBolt) { _, wantsBolt in
            guard boltProgressOverride == nil else { return }
            let baseDuration: Double = {
                switch boltAnimationStyle {
                case .system:
                    return (showsPercentage && wantsBolt) ? 0.25 : 0.5
                case .strokeDraw:
                    return wantsBolt ? 0.9 : 0.45
                }
            }()
            let duration = baseDuration / animationSpeed
            withAnimation(.easeInOut(duration: duration)) {
                animatedBoltProgress = wantsBolt ? 1.0 : 0.0
            }
        }
        .animation(.easeInOut(duration: 0.5 / animationSpeed), value: palette.fill)
        .animation(.easeInOut(duration: 0.35 / animationSpeed), value: showsPercentage)
        .animation(.easeInOut(duration: 0.35 / animationSpeed), value: style)
    }
}

// MARK: - Animatable Inner Renderer

private struct AnimatableBatteryCanvas: View, Animatable {
    nonisolated var charge: Double
    nonisolated var boltProgress: Double
    let style: BatteryStyle
    let showsPercentage: Bool
    let palette: BatteryPalette
    let boltAnimationStyle: BatteryBoltAnimationStyle
    let showsGeometryOverlay: Bool

    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(charge, boltProgress) }
        set {
            charge = newValue.first
            boltProgress = newValue.second
        }
    }

    var body: some View {
        let m = style.metrics
        let total = m.totalSize(showsPercentage: showsPercentage)
        let bodyRect = m.bodyRect(for: style, showsPercentage: showsPercentage)
        let bodyR = m.bodyCornerRadius(for: style, showsPercentage: showsPercentage)
        let pinRect = m.pinRect(showsPercentage: showsPercentage)
        let fillGeo = m.fillGeometry(for: style, charge: charge, showsPercentage: showsPercentage, snapToPixels: false)
        let fullW = m.bodyWidth
        let fullH = m.bodyHeight(showsPercentage: showsPercentage)

        let p = min(max(boltProgress, 0.0), 1.0)
        let boltK = m.boltScale(showsPercentage: showsPercentage)
        let bodyCenter = CGPoint(x: bodyRect.midX, y: bodyRect.midY)

        // Compute animation sub-phases for system bloom vs stroke draw.
        let systemScaleFactor: CGFloat = 0.75 + 0.25 * p
        let maskScaleFactor: CGFloat = {
            switch boltAnimationStyle {
            case .system:
                return systemScaleFactor
            case .strokeDraw:
                // Open the cutout smoothly during the second half as the fill settles in.
                let t = smoothstep(edge0: 0.42, edge1: 0.92, x: p)
                return 0.78 + 0.22 * t
            }
        }()
        let maskOpacity: Double = {
            switch boltAnimationStyle {
            case .system:
                return p
            case .strokeDraw:
                return smoothstep(edge0: 0.38, edge1: 0.85, x: p)
            }
        }()
        let strokeTrimEnd: Double = {
            switch boltAnimationStyle {
            case .system:
                return 1.0
            case .strokeDraw:
                return smoothstep(edge0: 0.0, edge1: 0.68, x: p)
            }
        }()
        let boltFillOpacity: Double = {
            switch boltAnimationStyle {
            case .system:
                return p
            case .strokeDraw:
                return smoothstep(edge0: 0.48, edge1: 0.96, x: p)
            }
        }()
        let boltStrokeOpacity: Double = {
            switch boltAnimationStyle {
            case .system:
                return 0.0
            case .strokeDraw:
                // Visible while tracing, gently fades once solid fill completes.
                let fadeIn = smoothstep(edge0: 0.0, edge1: 0.08, x: p)
                let fadeOut = 1.0 - smoothstep(edge0: 0.82, edge1: 1.0, x: p)
                return fadeIn * fadeOut
            }
        }()

        let pctText = BatteryMetrics.displayPercentageText(for: charge)
        let isFull = BatteryMetrics.effectiveCharge(charge) >= 0.995
        let pctBoltW = BatteryBoltPaths.visibleBounds.width * boltK
        let pctBoltH = BatteryBoltPaths.visibleBounds.height * boltK

        ZStack(alignment: .topLeading) {
            // Layer 1: Offscreen compositing group so destinationOut punches only the battery body & fill.
            ZStack(alignment: .topLeading) {
                // Body
                if style == .legacy17 && !showsPercentage {
                    RoundedRectangle(cornerRadius: bodyR, style: .continuous)
                        .stroke(palette.body, lineWidth: m.lineWidth)
                        .frame(width: bodyRect.width, height: bodyRect.height)
                        .offset(x: bodyRect.minX, y: bodyRect.minY)
                } else {
                    RoundedRectangle(cornerRadius: bodyR, style: .continuous)
                        .fill(palette.body)
                        .frame(width: bodyRect.width, height: bodyRect.height)
                        .offset(x: bodyRect.minX, y: bodyRect.minY)
                }

                // Fill
                if fillGeo.isStraightEdgeClipped {
                    RoundedRectangle(cornerRadius: fillGeo.cornerRadius, style: .continuous)
                        .fill(palette.fill)
                        .frame(width: max(fullW, 2.0 * fillGeo.cornerRadius), height: fullH)
                        .mask(
                            Rectangle()
                                .frame(width: fillGeo.rect.width, height: fillGeo.rect.height)
                                .frame(width: max(fullW, 2.0 * fillGeo.cornerRadius), height: fullH, alignment: .leading)
                        )
                } else {
                    RoundedRectangle(cornerRadius: fillGeo.cornerRadius, style: .continuous)
                        .fill(palette.fill)
                        .frame(width: fillGeo.rect.width, height: fillGeo.rect.height)
                        .offset(x: fillGeo.rect.minX, y: fillGeo.rect.minY)
                }

                // Non-percentage fat-bolt destinationOut cutout
                if !showsPercentage && maskOpacity > 0.001 {
                    BatteryBoltMaskCenteredShape(center: bodyCenter, scale: boltK * maskScaleFactor)
                        .fill(Color.black)
                        .opacity(maskOpacity)
                        .blendMode(.destinationOut)
                }

                // Percentage destinationOut cutout (digits + inline bolt when discharging / notCharging)
                if showsPercentage && palette.isPercentageCutout {
                    percentageRow(
                        text: pctText,
                        isFull: isFull,
                        bodyRect: bodyRect,
                        fontSize: m.percentageFontSize,
                        xAdjFull: m.fullPercentageXOffset,
                        boltProgress: p,
                        boltW: pctBoltW,
                        boltH: pctBoltH,
                        strokeTrimEnd: strokeTrimEnd,
                        boltFillOpacity: boltFillOpacity,
                        boltStrokeOpacity: boltStrokeOpacity,
                        textColor: .black,
                        boltColor: .black
                    )
                    .blendMode(.destinationOut)
                }
            }
            .compositingGroup()

            // Layer 2: Pin (arc-sliced terminal cap, never punched by bolt cutout)
            BatteryPinArcShape()
                .fill(palette.pin)
                .frame(width: pinRect.width, height: pinRect.height)
                .offset(x: pinRect.minX, y: pinRect.minY)

            // Layer 3: Visible non-percentage charging bolt
            if !showsPercentage && p > 0.001 {
                let activeScale: CGFloat = (boltAnimationStyle == .system) ? boltK * systemScaleFactor : boltK
                ZStack {
                    if boltFillOpacity > 0.001 {
                        BatteryBoltCenteredShape(center: bodyCenter, scale: activeScale)
                            .fill(palette.bolt)
                            .opacity(boltFillOpacity)
                    }
                    if boltStrokeOpacity > 0.001 {
                        BatteryBoltCenteredShape(center: bodyCenter, scale: activeScale)
                            .trim(from: 0, to: strokeTrimEnd)
                            .stroke(
                                palette.bolt,
                                style: StrokeStyle(lineWidth: 0.85, lineCap: .round, lineJoin: .round)
                            )
                            .opacity(boltStrokeOpacity)
                    }
                }
            }

            // Layer 4: Visible percentage text & inline bolt (non-cutout: green charging / red low / yellow saver)
            if showsPercentage && !palette.isPercentageCutout {
                percentageRow(
                    text: pctText,
                    isFull: isFull,
                    bodyRect: bodyRect,
                    fontSize: m.percentageFontSize,
                    xAdjFull: m.fullPercentageXOffset,
                    boltProgress: p,
                    boltW: pctBoltW,
                    boltH: pctBoltH,
                    strokeTrimEnd: strokeTrimEnd,
                    boltFillOpacity: boltFillOpacity,
                    boltStrokeOpacity: boltStrokeOpacity,
                    textColor: palette.percentageText,
                    boltColor: palette.bolt
                )
            }

            // Layer 5: Optional craft / geometry overlay (shows destOut mask outline, low-charge frame & cap center)
            if showsGeometryOverlay {
                geometryOverlay(
                    bodyRect: bodyRect,
                    bodyCenter: bodyCenter,
                    fillGeo: fillGeo,
                    pinRect: pinRect,
                    boltK: boltK,
                    maskScaleFactor: maskScaleFactor,
                    boltProgress: p
                )
            }
        }
        .frame(width: total.width, height: total.height, alignment: .topLeading)
    }

    @ViewBuilder
    private func percentageRow(
        text: String,
        isFull: Bool,
        bodyRect: CGRect,
        fontSize: CGFloat,
        xAdjFull: CGFloat,
        boltProgress: Double,
        boltW: CGFloat,
        boltH: CGFloat,
        strokeTrimEnd: Double,
        boltFillOpacity: Double,
        boltStrokeOpacity: Double,
        textColor: Color,
        boltColor: Color
    ) -> some View {
        let boltSlotW = boltW * boltProgress
        let boltGap = 0.65 * boltProgress
        let boltScale: CGFloat = (boltAnimationStyle == .system) ? (0.75 + 0.25 * boltProgress) : 1.0

        HStack(spacing: boltGap) {
            Text(text)
                .font(.system(
                    size: fontSize,
                    weight: .bold,
                    design: style == .pill27 ? .rounded : .default
                ))
                .tracking(text == "100" ? -0.75 : -0.45)
                .scaleEffect(x: text == "100" ? 0.88 : 0.94, y: 1.0)
                .foregroundStyle(textColor)
                .fixedSize()

            if boltProgress > 0.001 {
                ZStack {
                    if boltFillOpacity > 0.001 {
                        BatteryBoltGlyphShape()
                            .fill(boltColor)
                            .opacity(boltFillOpacity)
                    }
                    if boltStrokeOpacity > 0.001 {
                        BatteryBoltGlyphShape()
                            .trim(from: 0, to: strokeTrimEnd)
                            .stroke(
                                boltColor,
                                style: StrokeStyle(lineWidth: 0.7, lineCap: .round, lineJoin: .round)
                            )
                            .opacity(boltStrokeOpacity)
                    }
                }
                .frame(width: boltW, height: boltH)
                .scaleEffect(boltScale)
                .frame(width: boltSlotW, height: boltH)
            }
        }
        .offset(x: (isFull && boltProgress < 0.01) ? xAdjFull : 0, y: 0.15)
        .frame(width: bodyRect.width, height: bodyRect.height, alignment: .center)
        .offset(x: bodyRect.minX, y: bodyRect.minY)
    }

    @ViewBuilder
    private func geometryOverlay(
        bodyRect: CGRect,
        bodyCenter: CGPoint,
        fillGeo: BatteryFillGeometry,
        pinRect: CGRect,
        boltK: CGFloat,
        maskScaleFactor: CGFloat,
        boltProgress: Double
    ) -> some View {
        // Fill bounding box
        Rectangle()
            .stroke(Color.cyan.opacity(0.85), style: StrokeStyle(lineWidth: 0.35, dash: [1.2, 0.8]))
            .frame(width: fillGeo.rect.width, height: fillGeo.rect.height)
            .offset(x: fillGeo.rect.minX, y: fillGeo.rect.minY)

        // Pin generating circle (r = h/2, center at x = pin.minX - (r - w))
        let r = pinRect.height / 2.0
        let d = r - pinRect.width
        Circle()
            .stroke(Color.orange.opacity(0.75), style: StrokeStyle(lineWidth: 0.35, dash: [1.0, 0.8]))
            .frame(width: r * 2, height: r * 2)
            .offset(x: pinRect.minX - d - r, y: pinRect.minY)

        // Fat-bolt destOut cutout outline
        if !showsPercentage && boltProgress > 0.01 {
            BatteryBoltMaskCenteredShape(center: bodyCenter, scale: boltK * maskScaleFactor)
                .stroke(Color.pink.opacity(0.9), style: StrokeStyle(lineWidth: 0.35, dash: [1.2, 0.8]))
        }
    }

    private func smoothstep(edge0: Double, edge1: Double, x: Double) -> Double {
        let t = min(max((x - edge0) / max(edge1 - edge0, 0.0001), 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    }
}
