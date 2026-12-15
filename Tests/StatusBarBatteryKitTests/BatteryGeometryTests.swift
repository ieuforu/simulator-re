import Testing
import SwiftUI
@testable import StatusBarBatteryKit

@Suite("Battery Geometry & State Rules")
struct BatteryGeometryTests {
    @Test("iOS 17 body and fill corner radii use 3.125 divisor")
    func legacy17CornerRadii() {
        let m = BatteryMetrics.legacy17
        #expect(abs(m.bodyCornerRadius(for: .legacy17, showsPercentage: false) - 3.84) < 0.001)

        let fullFill = m.fillGeometry(for: .legacy17, charge: 1.0, showsPercentage: false)
        #expect(abs(fullFill.rect.width - 21.0) < 0.001)
        #expect(abs(fullFill.rect.height - 9.0) < 0.001)
        #expect(abs(fullFill.cornerRadius - 2.88) < 0.001)
    }

    @Test("iOS 17 low charge shrinks fill height and radius before pixel clamping")
    func legacy17LowChargeShrink() {
        let m = BatteryMetrics.legacy17
        let low10 = m.fillGeometry(for: .legacy17, charge: 0.10, showsPercentage: false)
        // raw width = 2.1 < 2 * 2.88 = 5.76 -> shrink k = (2.88 - 1.05)/2 = 0.915
        #expect(low10.rect.height < 9.0)
        #expect(abs(low10.rect.height - (9.0 - 2.0 * 0.915)) < 0.001)
        #expect(abs(low10.cornerRadius - 1.05) < 0.001)

        // <= 1% clamps to 0 effective charge -> 1pt straight bar shrunk by 1.44 top & bottom
        let low1 = m.fillGeometry(for: .legacy17, charge: 0.01, showsPercentage: false)
        #expect(abs(low1.rect.width - 1.0) < 0.001)
        #expect(abs(low1.rect.height - (9.0 - 2.88)) < 0.001)
        #expect(abs(low1.cornerRadius - 0.0) < 0.001)
    }

    @Test("iOS 27 uses solid pill dimensions and straight-edge fill")
    func pill27Metrics() {
        let m = BatteryMetrics.pill27
        #expect(abs(m.bodyCornerRadius(for: .pill27, showsPercentage: false) - (41.0 / 3.0 / 3.125)) < 0.001)

        let half = m.fillGeometry(for: .pill27, charge: 0.5, showsPercentage: false)
        #expect(half.isStraightEdgeClipped)
        #expect(abs(half.rect.height - 41.0 / 3.0) < 0.001)
    }

    @Test("Bolt visibility respects percentage 99.5% cutoff and iOS 17 vs 27 charged/notCharging difference")
    func boltVisibilityRules() {
        #expect(BatteryChargingState.charging.showsBolt(for: .legacy17, charge: 0.5, showsPercentage: false))
        #expect(BatteryChargingState.charging.showsBolt(for: .legacy17, charge: 0.99, showsPercentage: true))
        #expect(!BatteryChargingState.charging.showsBolt(for: .legacy17, charge: 1.0, showsPercentage: true))

        #expect(!BatteryChargingState.charged.showsBolt(for: .legacy17, charge: 1.0, showsPercentage: false))
        #expect(BatteryChargingState.charged.showsBolt(for: .pill27, charge: 1.0, showsPercentage: false))
        #expect(BatteryChargingState.notCharging.showsBolt(for: .pill27, charge: 0.8, showsPercentage: false))
    }

    @Test("Percentage text floors 0% to 1")
    func percentageTextRules() {
        #expect(BatteryMetrics.displayPercentageText(for: 0.0) == "1")
        #expect(BatteryMetrics.displayPercentageText(for: 0.01) == "1")
        #expect(BatteryMetrics.displayPercentageText(for: 0.50) == "50")
        #expect(BatteryMetrics.displayPercentageText(for: 1.0) == "100")
    }
}
