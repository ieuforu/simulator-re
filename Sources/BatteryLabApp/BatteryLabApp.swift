import SwiftUI
import StatusBarBatteryKit

#if os(macOS)
import AppKit

@main
struct BatteryLabApp: App {
    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup("StatusBar Battery Lab") {
            BatteryPlaygroundView()
                .frame(minWidth: 420, idealWidth: 460, minHeight: 740, idealHeight: 910)
        }
        .windowResizability(.contentSize)
    }
}
#else
@main
struct BatteryLabApp: App {
    var body: some Scene {
        WindowGroup {
            BatteryPlaygroundView()
        }
    }
}
#endif
