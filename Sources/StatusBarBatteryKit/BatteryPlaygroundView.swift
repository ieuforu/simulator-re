import SwiftUI

/// Stage backdrop presets to inspect light, wallpaper `destinationOut` cutouts, and dark mode.
public enum BatteryStageBackdrop: String, CaseIterable, Identifiable, Sendable {
    case wallpaper
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .wallpaper: "淡蓝壁纸"
        case .light: "纯白"
        case .dark: "深色"
        }
    }

    public var colorScheme: ColorScheme {
        self == .dark ? .dark : .light
    }
}

/// Display layout in `BatteryPlaygroundView`.
public enum BatteryStageMode: String, CaseIterable, Identifiable, Sendable {
    case compare
    case legacy17
    case pill27

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .compare: "双版对比"
        case .legacy17: "iOS 17"
        case .pill27: "iOS 27"
        }
    }
}

/// Interactive SwiftUI lab for inspecting `StatusBarBatteryView` curvature, low-charge shrink,
/// `destinationOut` cutouts, and slow-motion bolt animations.
public struct BatteryPlaygroundView: View {
    @State public var charge: Double
    @State public var stageMode: BatteryStageMode
    @State public var chargingState: BatteryChargingState
    @State public var isLowPowerMode: Bool
    @State public var showsPercentage: Bool
    @State public var backdrop: BatteryStageBackdrop
    @State public var boltAnimationStyle: BatteryBoltAnimationStyle
    @State public var animationSpeed: Double
    @State public var zoomScale: Double
    @State public var showsGeometryOverlay: Bool
    @State public var manualBoltScrubEnabled: Bool
    @State public var manualBoltProgress: Double

    public init(
        charge: Double = 0.50,
        stageMode: BatteryStageMode = .compare,
        chargingState: BatteryChargingState = .charging,
        isLowPowerMode: Bool = false,
        showsPercentage: Bool = false,
        backdrop: BatteryStageBackdrop = .wallpaper,
        boltAnimationStyle: BatteryBoltAnimationStyle = .system,
        animationSpeed: Double = 0.25,
        zoomScale: Double = 4.2,
        showsGeometryOverlay: Bool = false,
        manualBoltScrubEnabled: Bool = false,
        manualBoltProgress: Double = 1.0
    ) {
        _charge = State(initialValue: charge)
        _stageMode = State(initialValue: stageMode)
        _chargingState = State(initialValue: chargingState)
        _isLowPowerMode = State(initialValue: isLowPowerMode)
        _showsPercentage = State(initialValue: showsPercentage)
        _backdrop = State(initialValue: backdrop)
        _boltAnimationStyle = State(initialValue: boltAnimationStyle)
        _animationSpeed = State(initialValue: animationSpeed)
        _zoomScale = State(initialValue: zoomScale)
        _showsGeometryOverlay = State(initialValue: showsGeometryOverlay)
        _manualBoltScrubEnabled = State(initialValue: manualBoltScrubEnabled)
        _manualBoltProgress = State(initialValue: manualBoltProgress)
    }

    private let quickLevels: [(String, Double)] = [
        ("1%", 0.01),
        ("10%", 0.10),
        ("20%", 0.20),
        ("50%", 0.50),
        ("99%", 0.99),
        ("100%", 1.00)
    ]

    private let speeds: [(String, Double)] = [
        ("1× 原速", 1.0),
        ("0.25× 慢放", 0.25),
        ("0.1× 超慢", 0.10)
    ]

    public var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                headerBar
                stageCard
                chargeSection
                stateSection
                boltAnimationSection
                appearanceSection
            }
            .padding(16)
        }
        .background(Color.gray.opacity(0.08))
    }

    private var headerBar: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("StatusBar Battery Lab")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text("iOS 17 描边 · iOS 27 药丸 · 连续曲率与闪电慢放")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(Int(round(charge * 100)))%")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                .foregroundStyle(Color.accentColor)
        }
    }

    private var stageCard: some View {
        let effectiveScale: CGFloat = stageMode == .compare ? min(zoomScale, 4.4) : zoomScale
        let boltOverride: Double? = manualBoltScrubEnabled ? manualBoltProgress : nil

        return VStack(spacing: 10) {
            ZStack {
                stageBackgroundView

                Group {
                    switch stageMode {
                    case .compare:
                        HStack(spacing: 26) {
                            stageItem(style: .legacy17, scale: effectiveScale, boltOverride: boltOverride)
                            stageItem(style: .pill27, scale: effectiveScale, boltOverride: boltOverride)
                        }
                    case .legacy17:
                        stageItem(style: .legacy17, scale: effectiveScale, boltOverride: boltOverride)
                    case .pill27:
                        stageItem(style: .pill27, scale: effectiveScale, boltOverride: boltOverride)
                    }
                }
                .environment(\.colorScheme, backdrop.colorScheme)
                .padding(.vertical, 24)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 152)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )

            liveGeometryReadout
        }
    }

    @ViewBuilder
    private var stageBackgroundView: some View {
        switch backdrop {
        case .wallpaper:
            LinearGradient(
                colors: [
                    Color(red: 0.78, green: 0.88, blue: 0.99),
                    Color(red: 0.89, green: 0.86, blue: 0.98),
                    Color(red: 0.95, green: 0.89, blue: 0.93)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .light:
            Color.white
        case .dark:
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.11, blue: 0.16),
                    Color(red: 0.14, green: 0.15, blue: 0.24)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private func stageItem(style: BatteryStyle, scale: CGFloat, boltOverride: Double?) -> some View {
        VStack(spacing: 10) {
            StatusBarBatteryView(
                charge: charge,
                style: style,
                chargingState: chargingState,
                isLowPowerMode: isLowPowerMode,
                showsPercentage: showsPercentage,
                scale: scale,
                boltAnimationStyle: boltAnimationStyle,
                animationSpeed: animationSpeed,
                showsGeometryOverlay: showsGeometryOverlay,
                boltProgressOverride: boltOverride
            )
            Text(style.shortName)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(backdrop == .dark ? Color.white.opacity(0.75) : Color.black.opacity(0.55))
        }
    }

    private var liveGeometryReadout: some View {
        let m17 = BatteryMetrics.legacy17
        let fill17 = m17.fillGeometry(for: .legacy17, charge: charge, showsPercentage: showsPercentage, snapToPixels: false)
        let r17Body = m17.bodyCornerRadius(for: .legacy17, showsPercentage: showsPercentage)
        let r27Body = BatteryMetrics.pill27.bodyCornerRadius(for: .pill27, showsPercentage: showsPercentage)

        return HStack(spacing: 8) {
            metricChip("17 外 r", String(format: "%.2f", r17Body))
            metricChip("17 内 r", String(format: "%.2f", fill17.cornerRadius))
            metricChip("17 填充高", String(format: "%.2fpt", fill17.rect.height))
            metricChip("27 外 r", String(format: "%.2f", r27Body))
        }
        .frame(maxWidth: .infinity)
    }

    private func metricChip(_ label: String, _ value: String) -> some View {
        VStack(spacing: 1) {
            Text(label)
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.05)))
    }

    private var chargeSection: some View {
        card("电量控制（Slider & 临界阈值）") {
            VStack(spacing: 10) {
                HStack {
                    Text("电量")
                        .font(.system(size: 12.5, weight: .medium))
                    Slider(value: $charge, in: 0.0...1.0)
                    Text("\(Int(round(charge * 100)))%")
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .frame(width: 42, alignment: .trailing)
                }

                HStack(spacing: 6) {
                    ForEach(quickLevels, id: \.0) { label, value in
                        let selected = abs(charge - value) < 0.005
                        Button {
                            withAnimation(.easeInOut(duration: 0.45 / animationSpeed)) {
                                charge = value
                            }
                        } label: {
                            Text(label)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(selected ? Color.accentColor : Color.primary.opacity(0.06))
                                )
                                .foregroundStyle(selected ? Color.white : Color.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var stateSection: some View {
        card("模式与状态机") {
            VStack(spacing: 10) {
                Picker("风格", selection: $stageMode) {
                    ForEach(BatteryStageMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Picker("充电状态", selection: $chargingState) {
                    ForEach(BatteryChargingState.allCases) { st in
                        Text(st.displayName).tag(st)
                    }
                }
                .pickerStyle(.segmented)

                HStack(spacing: 12) {
                    Toggle("百分比", isOn: $showsPercentage)
                    Toggle("省电模式", isOn: $isLowPowerMode)
                }
                .font(.system(size: 12.5, weight: .medium))
            }
        }
    }

    private var boltAnimationSection: some View {
        card("充电闪电（Bolt）慢速动画") {
            VStack(spacing: 10) {
                Picker("动画方式", selection: $boltAnimationStyle) {
                    ForEach(BatteryBoltAnimationStyle.allCases) { s in
                        Text(s.displayName).tag(s)
                    }
                }
                .pickerStyle(.segmented)

                HStack(spacing: 6) {
                    ForEach(speeds, id: \.0) { label, speed in
                        let active = abs(animationSpeed - speed) < 0.01
                        Button {
                            animationSpeed = speed
                        } label: {
                            Text(label)
                                .font(.system(size: 11, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(active ? Color.accentColor : Color.primary.opacity(0.06))
                                )
                                .foregroundStyle(active ? Color.white : Color.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        replaySlowMoCharging()
                    } label: {
                        Label("慢放演示充电进入", systemImage: "bolt.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.green.opacity(0.18)))
                            .foregroundStyle(Color.green)
                    }
                    .buttonStyle(.plain)

                    Toggle("手动搓帧", isOn: $manualBoltScrubEnabled)
                        .font(.system(size: 12, weight: .medium))
                        .fixedSize()
                }

                if manualBoltScrubEnabled {
                    HStack {
                        Text("进度")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        Slider(value: $manualBoltProgress, in: 0.0...1.0)
                        Text("\(Int(round(manualBoltProgress * 100)))%")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .frame(width: 38, alignment: .trailing)
                    }
                }
            }
        }
    }

    private var appearanceSection: some View {
        card("放大镜 · 背景 · 几何透视") {
            VStack(spacing: 10) {
                Picker("背景", selection: $backdrop) {
                    ForEach(BatteryStageBackdrop.allCases) { bg in
                        Text(bg.displayName).tag(bg)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("放大")
                        .font(.system(size: 12.5, weight: .medium))
                    Slider(value: $zoomScale, in: 1.0...7.0)
                    Text(String(format: "%.1f×", zoomScale))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .frame(width: 40, alignment: .trailing)
                }

                Toggle("显示几何透视（填充框 · 凸头源圆 · 胖闪电挖缝）", isOn: $showsGeometryOverlay)
                    .font(.system(size: 12, weight: .medium))
            }
        }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                )
        )
    }

    private func replaySlowMoCharging() {
        manualBoltScrubEnabled = false
        if charge >= 0.995 && showsPercentage {
            charge = 0.65
        }
        chargingState = .draining
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            chargingState = .charging
        }
    }
}

#Preview("Battery Playground") {
    BatteryPlaygroundView()
        .frame(width: 420, height: 820)
}
