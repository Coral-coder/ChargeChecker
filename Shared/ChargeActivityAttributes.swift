import ActivityKit
import Foundation

public struct ChargeActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Current battery level percentage (0...100).
        public var batteryPercent: Int
        /// Whether the device is actively receiving charge.
        public var isCharging: Bool
        /// Whether the battery is full while plugged in.
        public var isFull: Bool
        /// Estimated minutes remaining to reach 80%. `0` when already >= 80%, `nil` if unavailable.
        public var timeTo80Minutes: Int?
        /// Estimated timestamp when the battery will hit 80% (nil if >= 80% or unavailable).
        public var estimated80Date: Date?
        /// Charger power delivery in watts (W).
        public var watts: Double
        /// Charger negotiation / supply voltage in volts (V).
        public var volts: Double
        /// Estimated Li-Ion cell voltage in volts (V).
        public var cellVolts: Double
        /// Milliamp-hours (mAh) added to the battery since plugged in.
        public var mAhAdded: Double
        /// True while waiting for the first battery percentage increment to lock in measured rate.
        public var isCalibrating: Bool
        /// Short human-readable charger tier description (e.g., "USB-PD Fast", "MagSafe", "Standard").
        public var chargerTierLabel: String
        /// True when running in user-triggered Demo / Preview mode.
        public var isDemo: Bool
        /// Timestamp of the latest telemetry update.
        public var lastUpdated: Date

        public init(
            batteryPercent: Int,
            isCharging: Bool,
            isFull: Bool,
            timeTo80Minutes: Int?,
            estimated80Date: Date?,
            watts: Double,
            volts: Double,
            cellVolts: Double,
            mAhAdded: Double,
            isCalibrating: Bool,
            chargerTierLabel: String,
            isDemo: Bool = false,
            lastUpdated: Date = Date()
        ) {
            self.batteryPercent = batteryPercent
            self.isCharging = isCharging
            self.isFull = isFull
            self.timeTo80Minutes = timeTo80Minutes
            self.estimated80Date = estimated80Date
            self.watts = watts
            self.volts = volts
            self.cellVolts = cellVolts
            self.mAhAdded = mAhAdded
            self.isCalibrating = isCalibrating
            self.chargerTierLabel = chargerTierLabel
            self.isDemo = isDemo
            self.lastUpdated = lastUpdated
        }

        public var formattedTimeTo80: String {
            if batteryPercent >= 80 {
                return "80%+ Ready"
            }
            guard let minutes = timeTo80Minutes else {
                return "Measuring"
            }
            let prefix = isCalibrating ? "~" : ""
            if minutes < 60 {
                return "\(prefix)\(max(1, minutes))m"
            }
            let hours = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? "\(prefix)\(hours)h" : "\(prefix)\(hours)h \(rem)m"
        }

        public var compactTimeTo80: String {
            if batteryPercent >= 80 {
                return "80%+"
            }
            guard let minutes = timeTo80Minutes else {
                return "--"
            }
            if minutes < 60 {
                return "\(max(1, minutes))m"
            }
            let hours = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? "\(hours)h" : "\(hours)h\(rem)m"
        }

        public var formattedWatts: String {
            if isCalibrating && watts <= 0.1 {
                return "-- W"
            }
            return String(format: "%.1f W", watts)
        }

        public var compactWatts: String {
            if isCalibrating && watts <= 0.1 {
                return "--W"
            }
            if watts >= 10 {
                return String(format: "%.0fW", watts)
            }
            return String(format: "%.1fW", watts)
        }

        public var formattedVolts: String {
            if isCalibrating && volts <= 0.1 {
                return "-- V"
            }
            return String(format: "%.1f V", volts)
        }

        public var formattedMahAdded: String {
            let rounded = Int(max(0, mAhAdded).rounded())
            return "+\(rounded) mAh"
        }

        public var compactMahAdded: String {
            let rounded = Int(max(0, mAhAdded).rounded())
            return "+\(rounded)"
        }
    }

    public var sessionStartDate: Date
    public var startBatteryPercent: Int
    public var effectiveCapacitymAh: Int
    public var deviceModelName: String

    public init(
        sessionStartDate: Date,
        startBatteryPercent: Int,
        effectiveCapacitymAh: Int,
        deviceModelName: String
    ) {
        self.sessionStartDate = sessionStartDate
        self.startBatteryPercent = startBatteryPercent
        self.effectiveCapacitymAh = effectiveCapacitymAh
        self.deviceModelName = deviceModelName
    }
}
