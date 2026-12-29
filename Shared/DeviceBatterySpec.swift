import Foundation

public enum ChargerProfile: String, CaseIterable, Identifiable, Codable {
    case auto = "auto"
    case usbPD = "usb_pd"
    case magSafe = "magsafe"
    case standardUSB = "standard_usb"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto Detect"
        case .usbPD: return "USB-C PD"
        case .magSafe: return "MagSafe / Qi2"
        case .standardUSB: return "5W–12W USB"
        }
    }

    /// Typical end-to-end conversion efficiency from charger output to Li-Ion cell storage.
    public var conversionEfficiency: Double {
        switch self {
        case .auto: return 0.86
        case .usbPD: return 0.87
        case .magSafe: return 0.75
        case .standardUSB: return 0.88
        }
    }

    /// Initial baseline estimate before the first battery percentage tick arrives.
    public var initialEstimateWatts: Double {
        switch self {
        case .auto: return 20.0
        case .usbPD: return 25.0
        case .magSafe: return 15.0
        case .standardUSB: return 7.5
        }
    }

    public func inferredVoltage(forWatts watts: Double) -> Double {
        switch self {
        case .standardUSB:
            return 5.0
        case .magSafe:
            return watts >= 10.0 ? 9.0 : 5.0
        case .usbPD, .auto:
            if watts < 11.5 {
                return 5.0
            } else if watts < 28.5 {
                return 9.0
            } else {
                return 15.0
            }
        }
    }

    public func tierLabel(forWatts watts: Double, batteryPercent: Int, isCalibrating: Bool) -> String {
        if isCalibrating {
            return "Measuring..."
        }
        if batteryPercent >= 80 && watts < 10.0 {
            return "Trickle (>80%)"
        }
        switch self {
        case .magSafe:
            return watts >= 12.0 ? "MagSafe Fast" : "Wireless"
        case .standardUSB:
            return "Standard USB"
        case .usbPD, .auto:
            if watts >= 28.5 {
                return "High-Power PD"
            } else if watts >= 15.0 {
                return "USB-PD Fast"
            } else if watts >= 9.0 {
                return "Standard Fast"
            } else {
                return "Standard 5V"
            }
        }
    }
}

public struct DeviceBatterySpec: Sendable, Hashable {
    public let machineIdentifier: String
    public let modelName: String
    public let designCapacitymAh: Int
    public let nominalVoltage: Double

    public static func current() -> DeviceBatterySpec {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(cString: $0)
            }
        }
        return lookup(machineIdentifier: machine)
    }

    public static func lookup(machineIdentifier: String) -> DeviceBatterySpec {
        if let match = knownDevices[machineIdentifier] {
            return DeviceBatterySpec(
                machineIdentifier: machineIdentifier,
                modelName: match.name,
                designCapacitymAh: match.mAh,
                nominalVoltage: match.nominalV
            )
        }
        if machineIdentifier.hasPrefix("iPad") {
            return DeviceBatterySpec(
                machineIdentifier: machineIdentifier,
                modelName: "iPad",
                designCapacitymAh: 7606,
                nominalVoltage: 3.82
            )
        }
        // Safe modern iPhone fallback
        return DeviceBatterySpec(
            machineIdentifier: machineIdentifier,
            modelName: "iPhone",
            designCapacitymAh: 3900,
            nominalVoltage: 3.88
        )
    }

    /// Estimates Li-Ion cell voltage along a typical charging curve for a given state of charge (0...100).
    public static func estimatedCellVoltage(batteryPercent: Int, isCharging: Bool) -> Double {
        let soc = max(0.0, min(1.0, Double(batteryPercent) / 100.0))
        // Resting OCV curve roughly 3.65V -> 4.22V; slight IR rise (+0.12V) while actively charging.
        let base = 3.65 + 0.57 * pow(soc, 0.72)
        return isCharging ? min(4.38, base + 0.12) : base
    }

    private struct Entry {
        let name: String
        let mAh: Int
        let nominalV: Double
    }

    private static let knownDevices: [String: Entry] = [
        // iPhone 17 / Air generation (2025)
        "iPhone18,1": Entry(name: "iPhone 17 Pro", mAh: 4000, nominalV: 3.89),
        "iPhone18,2": Entry(name: "iPhone 17 Pro Max", mAh: 4823, nominalV: 3.89),
        "iPhone18,3": Entry(name: "iPhone 17", mAh: 3692, nominalV: 3.89),
        "iPhone18,4": Entry(name: "iPhone Air", mAh: 3149, nominalV: 3.89),
        // iPhone 16 generation (2024–2025)
        "iPhone17,1": Entry(name: "iPhone 16 Pro", mAh: 3582, nominalV: 3.89),
        "iPhone17,2": Entry(name: "iPhone 16 Pro Max", mAh: 4685, nominalV: 3.89),
        "iPhone17,3": Entry(name: "iPhone 16", mAh: 3561, nominalV: 3.89),
        "iPhone17,4": Entry(name: "iPhone 16 Plus", mAh: 4674, nominalV: 3.89),
        "iPhone17,5": Entry(name: "iPhone 16e", mAh: 4005, nominalV: 3.89),
        // iPhone 15 generation (2023)
        "iPhone15,4": Entry(name: "iPhone 15", mAh: 3349, nominalV: 3.88),
        "iPhone15,5": Entry(name: "iPhone 15 Plus", mAh: 4383, nominalV: 3.88),
        "iPhone16,1": Entry(name: "iPhone 15 Pro", mAh: 3274, nominalV: 3.88),
        "iPhone16,2": Entry(name: "iPhone 15 Pro Max", mAh: 4422, nominalV: 3.88),
        // iPhone 14 generation (2022)
        "iPhone14,7": Entry(name: "iPhone 14", mAh: 3279, nominalV: 3.87),
        "iPhone14,8": Entry(name: "iPhone 14 Plus", mAh: 4325, nominalV: 3.86),
        "iPhone15,2": Entry(name: "iPhone 14 Pro", mAh: 3200, nominalV: 3.87),
        "iPhone15,3": Entry(name: "iPhone 14 Pro Max", mAh: 4323, nominalV: 3.86),
        // iPhone 13 / SE 3 generation (2021–2022)
        "iPhone14,4": Entry(name: "iPhone 13 mini", mAh: 2406, nominalV: 3.88),
        "iPhone14,5": Entry(name: "iPhone 13", mAh: 3227, nominalV: 3.84),
        "iPhone14,2": Entry(name: "iPhone 13 Pro", mAh: 3095, nominalV: 3.87),
        "iPhone14,3": Entry(name: "iPhone 13 Pro Max", mAh: 4352, nominalV: 3.85),
        "iPhone14,6": Entry(name: "iPhone SE (3rd gen)", mAh: 2018, nominalV: 3.88),
        // iPhone 12 generation (2020)
        "iPhone13,1": Entry(name: "iPhone 12 mini", mAh: 2227, nominalV: 3.85),
        "iPhone13,2": Entry(name: "iPhone 12", mAh: 2815, nominalV: 3.83),
        "iPhone13,3": Entry(name: "iPhone 12 Pro", mAh: 2815, nominalV: 3.83),
        "iPhone13,4": Entry(name: "iPhone 12 Pro Max", mAh: 3687, nominalV: 3.83),
    ]
}
