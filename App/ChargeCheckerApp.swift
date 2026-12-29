import BackgroundTasks
import SwiftUI

@main
struct ChargeCheckerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var monitor = ChargingMonitor.shared

    init() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: ChargingMonitor.refreshTaskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let work = Task { @MainActor in
                await ChargingMonitor.shared.performBackgroundRefresh()
                refreshTask.setTaskCompleted(success: true)
            }
            refreshTask.expirationHandler = {
                work.cancel()
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(monitor: monitor)
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                monitor.handleSceneBecameActive()
            case .background:
                monitor.handleSceneEnteredBackground()
            default:
                break
            }
        }
    }
}
