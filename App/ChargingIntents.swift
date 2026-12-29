import AppIntents
import Foundation

struct StartChargingLiveActivityIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start ChargeChecker Live Activity"
    static let description = IntentDescription(
        "Pops up the ChargeChecker Live Activity showing time to 80%, power (W), voltage (V), and mAh added. Ideal for a Shortcuts 'When Charger Is Connected' automation."
    )

    func perform() async throws -> some IntentResult {
        await ChargingMonitor.shared.triggerFromChargerConnectedIntent()
        return .result()
    }
}

struct StopChargingLiveActivityIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop ChargeChecker Live Activity"
    static let description = IntentDescription(
        "Ends the ChargeChecker Live Activity. Ideal for a Shortcuts 'When Charger Is Disconnected' automation."
    )

    func perform() async throws -> some IntentResult {
        await ChargingMonitor.shared.triggerFromChargerDisconnectedIntent()
        return .result()
    }
}

struct ChargeCheckerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartChargingLiveActivityIntent(),
            phrases: [
                "Start \(.applicationName) live activity",
                "Monitor charging with \(.applicationName)"
            ],
            shortTitle: "Start Charging Live Activity",
            systemImageName: "bolt.batteryblock.fill"
        )
        AppShortcut(
            intent: StopChargingLiveActivityIntent(),
            phrases: [
                "Stop \(.applicationName) live activity",
                "End \(.applicationName) charging monitor"
            ],
            shortTitle: "Stop Charging Live Activity",
            systemImageName: "bolt.slash.fill"
        )
    }
}
