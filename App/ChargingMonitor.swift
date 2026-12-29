import ActivityKit
import BackgroundTasks
import Foundation
import Observation
import UIKit

public struct ChargeSample: Identifiable, Hashable {
    public let id = UUID()
    public let timestamp: Date
    public let batteryPercent: Int
    public let watts: Double
}

@MainActor
@Observable
public final class ChargingMonitor {
    public static let shared = ChargingMonitor()
    public static let refreshTaskIdentifier = "com.lightwave.chargechecker.refresh"

    // MARK: - Persisted Settings

    public var isActivated: Bool {
        didSet {
            UserDefaults.standard.set(isActivated, forKey: Keys.isActivated)
            handleActivationChanged()
        }
    }

    public var batteryHealthPercent: Int {
        didSet {
            let clamped = max(60, min(100, batteryHealthPercent))
            if clamped != batteryHealthPercent {
                batteryHealthPercent = clamped
                return
            }
            UserDefaults.standard.set(clamped, forKey: Keys.batteryHealthPercent)
            recalculateTelemetry(pushLiveActivityUpdate: true)
        }
    }

    public var chargerProfile: ChargerProfile {
        didSet {
            UserDefaults.standard.set(chargerProfile.rawValue, forKey: Keys.chargerProfile)
            recalculateTelemetry(pushLiveActivityUpdate: true)
        }
    }

    // MARK: - Live State

    public let deviceSpec: DeviceBatterySpec
    public private(set) var batteryPercent: Int = 0
    public private(set) var batteryState: UIDevice.BatteryState = .unknown
    public private(set) var isPluggedIn: Bool = false
    public private(set) var isCharging: Bool = false
    public private(set) var isFull: Bool = false

    public private(set) var sessionStartDate: Date?
    public private(set) var startBatteryPercent: Int = 0
    public private(set) var watts: Double = 0.0
    public private(set) var volts: Double = 0.0
    public private(set) var cellVolts: Double = 3.85
    public private(set) var mAhAdded: Double = 0.0
    public private(set) var timeTo80Minutes: Int?
    public private(set) var estimated80Date: Date?
    public private(set) var isCalibrating: Bool = true
    public private(set) var chargerTierLabel: String = "Standby"
    public private(set) var samples: [ChargeSample] = []

    public private(set) var isLiveActivityRunning: Bool = false
    public private(set) var isDemoMode: Bool = false
    public private(set) var liveActivityErrorMessage: String?
    public private(set) var lastUpdated: Date = Date()

    // MARK: - Internals

    private var currentActivity: Activity<ChargeActivityAttributes>?
    private var lastObservedPercent: Int = 0
    private var lastObservedStepDate: Date?
    private var smoothedRatePercentPerMinute: Double?
    private var foregroundTimer: Timer?
    private var demoTimer: Timer?
    private var observersInstalled = false

    private enum Keys {
        static let isActivated = "chargechecker.isActivated"
        static let batteryHealthPercent = "chargechecker.batteryHealthPercent"
        static let chargerProfile = "chargechecker.chargerProfile"
    }

    public var effectiveCapacitymAh: Int {
        Int((Double(deviceSpec.designCapacitymAh) * Double(batteryHealthPercent) / 100.0).rounded())
    }

    public var areLiveActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    public var currentContentState: ChargeActivityAttributes.ContentState {
        ChargeActivityAttributes.ContentState(
            batteryPercent: batteryPercent,
            isCharging: isCharging,
            isFull: isFull,
            timeTo80Minutes: timeTo80Minutes,
            estimated80Date: estimated80Date,
            watts: watts,
            volts: volts,
            cellVolts: cellVolts,
            mAhAdded: mAhAdded,
            isCalibrating: isCalibrating,
            chargerTierLabel: chargerTierLabel,
            isDemo: isDemoMode,
            lastUpdated: lastUpdated
        )
    }

    private init() {
        self.deviceSpec = DeviceBatterySpec.current()
        let defaults = UserDefaults.standard
        self.isActivated = defaults.object(forKey: Keys.isActivated) as? Bool ?? true
        let savedHealth = defaults.integer(forKey: Keys.batteryHealthPercent)
        self.batteryHealthPercent = savedHealth >= 60 ? min(100, savedHealth) : 100
        if let rawProfile = defaults.string(forKey: Keys.chargerProfile),
           let profile = ChargerProfile(rawValue: rawProfile) {
            self.chargerProfile = profile
        } else {
            self.chargerProfile = .auto
        }

        attachExistingActivityIfAny()
        startMonitoring()
    }

    // MARK: - Monitoring Lifecycle

    public func startMonitoring() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        installNotificationObserversIfNeeded()
        readHardwareBattery(initial: true)
        startForegroundTimer()
    }

    public func handleSceneBecameActive() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        if !isDemoMode {
            readHardwareBattery(initial: false)
            if isActivated && isPluggedIn && currentActivity == nil {
                startLiveActivityIfPossible()
            } else if isLiveActivityRunning {
                Task { await pushLiveActivityUpdate() }
            }
        }
        startForegroundTimer()
    }

    public func handleSceneEnteredBackground() {
        foregroundTimer?.invalidate()
        foregroundTimer = nil
        if isActivated && isPluggedIn && !isDemoMode {
            scheduleBackgroundRefresh()
        }
    }

    /// Invoked by Shortcuts / LiveActivityIntent when charger is connected.
    public func triggerFromChargerConnectedIntent() async {
        UIDevice.current.isBatteryMonitoringEnabled = true
        stopDemoMode()
        if !isActivated {
            isActivated = true
        }
        readHardwareBattery(initial: false)
        if sessionStartDate == nil {
            beginChargingSession(atPercent: batteryPercent)
        }
        startLiveActivityIfPossible()
        await pushLiveActivityUpdate()
        scheduleBackgroundRefresh()
    }

    /// Invoked by Shortcuts / LiveActivityIntent when charger is disconnected.
    public func triggerFromChargerDisconnectedIntent() async {
        stopDemoMode()
        readHardwareBattery(initial: false)
        await endLiveActivity()
    }

    /// Invoked by BGAppRefreshTask to keep Live Activity telemetry fresh while backgrounded.
    public func performBackgroundRefresh() async {
        UIDevice.current.isBatteryMonitoringEnabled = true
        guard !isDemoMode else { return }
        readHardwareBattery(initial: false)
        if isActivated && isPluggedIn {
            await pushLiveActivityUpdate()
            scheduleBackgroundRefresh()
        } else if !isPluggedIn && currentActivity != nil {
            await endLiveActivity()
        }
    }

    public func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 3 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    // MARK: - Demo / Preview Mode

    public func toggleDemoMode() {
        if isDemoMode {
            stopDemoMode()
        } else {
            startDemoMode()
        }
    }

    public func startDemoMode() {
        demoTimer?.invalidate()
        isDemoMode = true
        liveActivityErrorMessage = nil

        let startPct = 48
        sessionStartDate = Date().addingTimeInterval(-14 * 60)
        startBatteryPercent = startPct
        batteryPercent = 62
        isPluggedIn = true
        isCharging = true
        isFull = false
        isCalibrating = false
        watts = 23.4
        volts = 9.0
        cellVolts = DeviceBatterySpec.estimatedCellVoltage(batteryPercent: 62, isCharging: true)
        mAhAdded = Double(effectiveCapacitymAh) * Double(62 - startPct) / 100.0
        timeTo80Minutes = 16
        estimated80Date = Date().addingTimeInterval(16 * 60)
        chargerTierLabel = "USB-PD Fast"
        lastUpdated = Date()
        samples = [
            ChargeSample(timestamp: Date().addingTimeInterval(-14 * 60), batteryPercent: 48, watts: 24.1),
            ChargeSample(timestamp: Date().addingTimeInterval(-9 * 60), batteryPercent: 54, watts: 23.8),
            ChargeSample(timestamp: Date().addingTimeInterval(-4 * 60), batteryPercent: 58, watts: 23.5),
            ChargeSample(timestamp: Date(), batteryPercent: 62, watts: 23.4),
        ]

        startLiveActivityIfPossible()

        demoTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceDemoTick()
            }
        }
    }

    public func stopDemoMode() {
        guard isDemoMode else { return }
        demoTimer?.invalidate()
        demoTimer = nil
        isDemoMode = false
        Task {
            await endLiveActivity()
            readHardwareBattery(initial: true)
            if isActivated && isPluggedIn {
                startLiveActivityIfPossible()
            }
        }
    }

    private func advanceDemoTick() {
        guard isDemoMode else { return }
        let jitter = Double.random(in: -0.4...0.4)
        watts = max(18.0, min(27.0, 23.4 + jitter))
        volts = 9.0
        mAhAdded += 4.2
        let gainedPct = Int((mAhAdded / Double(max(1, effectiveCapacitymAh)) * 100.0).rounded(.down))
        batteryPercent = min(99, startBatteryPercent + gainedPct)
        cellVolts = DeviceBatterySpec.estimatedCellVoltage(batteryPercent: batteryPercent, isCharging: true)
        if batteryPercent >= 80 {
            timeTo80Minutes = 0
            estimated80Date = nil
            chargerTierLabel = "Trickle (>80%)"
        } else {
            let mins = max(1, Int(ceil(Double(80 - batteryPercent) / 1.15)))
            timeTo80Minutes = mins
            estimated80Date = Date().addingTimeInterval(Double(mins) * 60)
            chargerTierLabel = "USB-PD Fast"
        }
        lastUpdated = Date()
        Task { await pushLiveActivityUpdate() }
    }

    // MARK: - Notification Observers

    private func installNotificationObserversIfNeeded() {
        guard !observersInstalled else { return }
        observersInstalled = true

        NotificationCenter.default.addObserver(
            forName: UIDevice.batteryStateDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isDemoMode else { return }
                self.readHardwareBattery(initial: false)
            }
        }

        NotificationCenter.default.addObserver(
            forName: UIDevice.batteryLevelDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isDemoMode else { return }
                self.readHardwareBattery(initial: false)
            }
        }
    }

    private func startForegroundTimer() {
        foregroundTimer?.invalidate()
        foregroundTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isDemoMode else { return }
                self.tickInterpolatedTelemetry()
            }
        }
    }

    // MARK: - Telemetry Engine

    private func readHardwareBattery(initial: Bool) {
        let rawLevel = UIDevice.current.batteryLevel
        let state = UIDevice.current.batteryState

        let percent: Int
        if rawLevel < 0 {
            // Simulator or unavailable sensor
            percent = batteryPercent > 0 ? batteryPercent : 50
        } else {
            percent = max(0, min(100, Int((rawLevel * 100.0).rounded())))
        }

        let wasPluggedIn = isPluggedIn
        batteryState = state
        isFull = (state == .full)
        isCharging = (state == .charging)
        isPluggedIn = (state == .charging || state == .full)

        let now = Date()

        if isPluggedIn {
            if !wasPluggedIn || sessionStartDate == nil {
                beginChargingSession(atPercent: percent)
                if isActivated {
                    startLiveActivityIfPossible()
                }
            } else if percent > lastObservedPercent {
                recordChargeStep(newPercent: percent, at: now)
            } else if percent != batteryPercent {
                batteryPercent = percent
                recalculateTelemetry(pushLiveActivityUpdate: true)
            }
        } else {
            batteryPercent = percent
            cellVolts = DeviceBatterySpec.estimatedCellVoltage(batteryPercent: percent, isCharging: false)
            watts = 0
            volts = 0
            timeTo80Minutes = nil
            estimated80Date = nil
            isCalibrating = false
            chargerTierLabel = "Unplugged"
            lastUpdated = now

            if wasPluggedIn && !initial {
                sessionStartDate = nil
                smoothedRatePercentPerMinute = nil
                lastObservedStepDate = nil
                Task { await endLiveActivity() }
            }
        }
    }

    private func beginChargingSession(atPercent percent: Int) {
        let now = Date()
        sessionStartDate = now
        startBatteryPercent = percent
        batteryPercent = percent
        lastObservedPercent = percent
        lastObservedStepDate = now
        smoothedRatePercentPerMinute = nil
        isCalibrating = true
        mAhAdded = 0
        samples = [ChargeSample(timestamp: now, batteryPercent: percent, watts: chargerProfile.initialEstimateWatts)]
        recalculateTelemetry(pushLiveActivityUpdate: true)
    }

    private func recordChargeStep(newPercent: Int, at now: Date) {
        let deltaPct = newPercent - lastObservedPercent
        if let prevDate = lastObservedStepDate, deltaPct > 0 {
            let dtMinutes = now.timeIntervalSince(prevDate) / 60.0
            if dtMinutes >= 0.25 {
                let instantRatePctPerMin = Double(deltaPct) / dtMinutes
                // Sanity clamp: iPhones charge between ~0.08%/min (trickle) and ~3.5%/min (peak fast charge)
                let clampedRate = max(0.08, min(3.5, instantRatePctPerMin))
                if let existing = smoothedRatePercentPerMinute {
                    smoothedRatePercentPerMinute = 0.65 * clampedRate + 0.35 * existing
                } else {
                    smoothedRatePercentPerMinute = clampedRate
                }
                isCalibrating = false
            }
        }

        batteryPercent = newPercent
        lastObservedPercent = newPercent
        lastObservedStepDate = now
        recalculateTelemetry(pushLiveActivityUpdate: true)
        samples.append(ChargeSample(timestamp: now, batteryPercent: newPercent, watts: watts))
        if samples.count > 40 {
            samples.removeFirst(samples.count - 40)
        }
    }

    private func tickInterpolatedTelemetry() {
        guard isPluggedIn else { return }
        recalculateTelemetry(pushLiveActivityUpdate: isLiveActivityRunning)
    }

    private func recalculateTelemetry(pushLiveActivityUpdate shouldPush: Bool) {
        let now = Date()
        lastUpdated = now
        cellVolts = DeviceBatterySpec.estimatedCellVoltage(batteryPercent: batteryPercent, isCharging: isCharging)

        guard isPluggedIn else {
            watts = 0
            volts = 0
            timeTo80Minutes = nil
            estimated80Date = nil
            chargerTierLabel = "Unplugged"
            return
        }

        let effectiveAh = Double(effectiveCapacitymAh) / 1000.0
        let efficiency = chargerProfile.conversionEfficiency

        if isFull || batteryPercent >= 100 {
            watts = 0.5
            volts = 5.0
            timeTo80Minutes = 0
            estimated80Date = nil
            isCalibrating = false
            chargerTierLabel = "Fully Charged"
            let exactGainedPct = max(0, batteryPercent - startBatteryPercent)
            mAhAdded = Double(exactGainedPct) / 100.0 * Double(effectiveCapacitymAh)
        } else if let ratePctPerMin = smoothedRatePercentPerMinute, !isCalibrating {
            // Compute real measured power from observed %/min
            let deltaAhPerHour = (ratePctPerMin * 60.0 / 100.0) * effectiveAh
            let cellIntakeWatts = deltaAhPerHour * cellVolts
            let chargerWatts = max(1.0, min(45.0, cellIntakeWatts / efficiency))

            watts = chargerWatts
            volts = chargerProfile.inferredVoltage(forWatts: chargerWatts)
            chargerTierLabel = chargerProfile.tierLabel(
                forWatts: chargerWatts,
                batteryPercent: batteryPercent,
                isCalibrating: false
            )

            // Exact mAh from observed percentage steps + bounded smooth interpolation since last tick
            let baseGainedPct = Double(max(0, batteryPercent - startBatteryPercent))
            let minutesSinceTick = lastObservedStepDate.map { max(0, now.timeIntervalSince($0) / 60.0) } ?? 0
            let interpPct = min(4.5, ratePctPerMin * minutesSinceTick)
            let totalGainedPct = min(Double(100 - startBatteryPercent), baseGainedPct + interpPct)
            mAhAdded = (totalGainedPct / 100.0) * Double(effectiveCapacitymAh)

            if batteryPercent >= 80 {
                timeTo80Minutes = 0
                estimated80Date = nil
            } else {
                let effectiveCurrentPct = min(79.9, Double(batteryPercent) + interpPct)
                let remainingTo80 = max(0.0, 80.0 - effectiveCurrentPct)
                let mins = max(1, Int(ceil(remainingTo80 / ratePctPerMin)))
                timeTo80Minutes = mins
                estimated80Date = now.addingTimeInterval(Double(mins) * 60.0)
            }
        } else {
            // Initial calibration phase before first 5% UIDevice tick arrives
            let baselineWatts = batteryPercent >= 80 ? 7.5 : chargerProfile.initialEstimateWatts
            let estCellWatts = baselineWatts * efficiency
            let estRatePctPerMin = max(0.25, (estCellWatts / (effectiveAh * cellVolts)) * 100.0 / 60.0)

            watts = baselineWatts
            volts = chargerProfile.inferredVoltage(forWatts: baselineWatts)
            chargerTierLabel = chargerProfile.tierLabel(
                forWatts: baselineWatts,
                batteryPercent: batteryPercent,
                isCalibrating: true
            )

            let minutesSinceStart = sessionStartDate.map { max(0, now.timeIntervalSince($0) / 60.0) } ?? 0
            let interpPct = min(4.5, estRatePctPerMin * minutesSinceStart)
            mAhAdded = (interpPct / 100.0) * Double(effectiveCapacitymAh)

            if batteryPercent >= 80 {
                timeTo80Minutes = 0
                estimated80Date = nil
            } else {
                let remainingTo80 = max(0.0, 80.0 - Double(batteryPercent))
                let mins = max(1, Int(ceil(remainingTo80 / estRatePctPerMin)))
                timeTo80Minutes = mins
                estimated80Date = now.addingTimeInterval(Double(mins) * 60.0)
            }
        }

        if shouldPush && currentActivity != nil {
            Task { await pushLiveActivityUpdate() }
        }
    }

    // MARK: - ActivityKit Lifecycle

    private func handleActivationChanged() {
        if isActivated {
            if isPluggedIn || isDemoMode {
                startLiveActivityIfPossible()
            }
        } else {
            if isDemoMode {
                stopDemoMode()
            } else {
                Task { await endLiveActivity() }
            }
        }
    }

    private func attachExistingActivityIfAny() {
        let existing = Activity<ChargeActivityAttributes>.activities
        if let first = existing.first {
            currentActivity = first
            isLiveActivityRunning = true
            // Clean up any duplicate stale activities
            for extra in existing.dropFirst() {
                Task {
                    await extra.end(nil, dismissalPolicy: .immediate)
                }
            }
        }
    }

    public func startLiveActivityIfPossible() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            liveActivityErrorMessage = "Live Activities are disabled for ChargeChecker in iOS Settings."
            return
        }

        if currentActivity != nil {
            Task { await pushLiveActivityUpdate() }
            return
        }

        let attributes = ChargeActivityAttributes(
            sessionStartDate: sessionStartDate ?? Date(),
            startBatteryPercent: startBatteryPercent,
            effectiveCapacitymAh: effectiveCapacitymAh,
            deviceModelName: deviceSpec.modelName
        )

        let content = ActivityContent(
            state: currentContentState,
            staleDate: Date().addingTimeInterval(15 * 60)
        )

        do {
            let activity = try Activity<ChargeActivityAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            currentActivity = activity
            isLiveActivityRunning = true
            liveActivityErrorMessage = nil
        } catch {
            liveActivityErrorMessage = "Could not start Live Activity: \(error.localizedDescription)"
            isLiveActivityRunning = false
        }
    }

    public func pushLiveActivityUpdate() async {
        guard let activity = currentActivity else { return }
        let content = ActivityContent(
            state: currentContentState,
            staleDate: Date().addingTimeInterval(15 * 60)
        )
        await activity.update(content)
    }

    public func endLiveActivity() async {
        let activitiesToEnd = Activity<ChargeActivityAttributes>.activities
        let finalContent = ActivityContent(state: currentContentState, staleDate: nil)
        for activity in activitiesToEnd {
            await activity.end(finalContent, dismissalPolicy: .immediate)
        }
        currentActivity = nil
        isLiveActivityRunning = false
    }
}
