import SwiftUI

struct CalibrationSheet: View {
    @Bindable var monitor: ChargingMonitor
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Device Battery") {
                    LabeledContent("Detected Model", value: monitor.deviceSpec.modelName)
                    LabeledContent("Design Capacity", value: "\(monitor.deviceSpec.designCapacitymAh) mAh")
                    LabeledContent("Effective Capacity", value: "\(monitor.effectiveCapacitymAh) mAh")

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Battery Health")
                            Spacer()
                            Text("\(monitor.batteryHealthPercent)%")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(monitor.batteryHealthPercent) },
                                set: { monitor.batteryHealthPercent = Int($0.rounded()) }
                            ),
                            in: 70...100,
                            step: 1
                        )
                        Text("Match iOS Settings → Battery → Battery Health & Charging → Maximum Capacity for accurate mAh & wattage.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("Charger Profile") {
                    Picker("Charger Type", selection: $monitor.chargerProfile) {
                        ForEach(ChargerProfile.allCases) { profile in
                            Text(profile.displayName).tag(profile)
                        }
                    }
                    Text("Auto Detect infers USB-PD voltage (5V / 9V / 15V) from your measured charging speed. Pick MagSafe / Qi2 if charging wirelessly for wireless efficiency calibration.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("How ChargeChecker Measures") {
                    Text(
                        "iOS sandboxes raw hardware power controller sensors from App Store apps. ChargeChecker measures real-time charge rate from system battery transitions combined with your iPhone's exact battery capacity and health to compute Watts, Charger/Cell Volts, Time to 80%, and mAh added."
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Calibration")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
