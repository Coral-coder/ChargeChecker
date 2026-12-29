import ActivityKit
import SwiftUI
import WidgetKit

struct ChargeCheckerLiveActivity: Widget {
    private let accentEmerald = Color(red: 0.18, green: 0.90, blue: 0.50)
    private let accentCyan = Color(red: 0.25, green: 0.82, blue: 0.98)
    private let accentAmber = Color(red: 1.00, green: 0.72, blue: 0.24)
    private let bannerBackground = Color(red: 0.06, green: 0.08, blue: 0.11)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChargeActivityAttributes.self) { context in
            lockScreenView(context: context)
                .activityBackgroundTint(bannerBackground.opacity(0.94))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: context.state.isCharging ? "bolt.fill" : "battery.100")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(statusColor(for: context.state))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(context.state.batteryPercent)%")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                            Text(context.state.isDemo ? "Demo" : context.state.chargerTierLabel)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.65))
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(context.state.formattedTimeTo80)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(context.state.batteryPercent >= 80 ? accentEmerald : accentCyan)
                        Text(context.state.batteryPercent >= 80 ? "target met" : "to 80%")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        ChargeProgressBar(
                            percent: context.state.batteryPercent,
                            accent: statusColor(for: context.state)
                        )
                        .frame(height: 8)

                        HStack(spacing: 8) {
                            expandedMetricPill(
                                icon: "bolt.circle.fill",
                                label: "Power",
                                value: context.state.formattedWatts,
                                tint: accentEmerald
                            )
                            expandedMetricPill(
                                icon: "gauge.with.needle.fill",
                                label: "Voltage",
                                value: context.state.formattedVolts,
                                tint: accentAmber
                            )
                            expandedMetricPill(
                                icon: "plus.circle.fill",
                                label: "Added",
                                value: context.state.formattedMahAdded,
                                tint: accentCyan
                            )
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                HStack(spacing: 3) {
                    Image(systemName: context.state.isCharging ? "bolt.fill" : "battery.100")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(statusColor(for: context.state))
                    Text("\(context.state.batteryPercent)%")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
            } compactTrailing: {
                Text(context.state.compactWatts)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(accentEmerald)
            } minimal: {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(statusColor(for: context.state))
            }
            .keylineTint(statusColor(for: context.state))
        }
    }

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<ChargeActivityAttributes>) -> some View {
        let state = context.state
        VStack(spacing: 10) {
            // Header row
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: state.isCharging ? "bolt.fill" : "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(statusColor(for: state))
                    Text("ChargeChecker")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    if state.isDemo {
                        Text("DEMO")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(accentAmber.opacity(0.22), in: Capsule())
                            .foregroundStyle(accentAmber)
                    } else {
                        Text(state.chargerTierLabel)
                            .font(.system(size: 10, weight: .medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.white.opacity(0.10), in: Capsule())
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                }

                Spacer()

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(state.batteryPercent)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text("%")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }

            // Battery progress bar with 80% target tick
            ChargeProgressBar(
                percent: state.batteryPercent,
                accent: statusColor(for: state)
            )
            .frame(height: 9)

            // 4-metric telemetry grid: Time to 80%, Watts, Volts, mAh Added
            HStack(spacing: 8) {
                lockScreenMetric(
                    title: "To 80%",
                    value: state.formattedTimeTo80,
                    icon: "clock.fill",
                    tint: accentCyan
                )
                lockScreenMetric(
                    title: "Power",
                    value: state.formattedWatts,
                    icon: "bolt.fill",
                    tint: accentEmerald
                )
                lockScreenMetric(
                    title: "Voltage",
                    value: state.formattedVolts,
                    icon: "gauge.with.needle.fill",
                    tint: accentAmber
                )
                lockScreenMetric(
                    title: "Added",
                    value: state.formattedMahAdded,
                    icon: "battery.100percent.bolt",
                    tint: Color(red: 0.62, green: 0.72, blue: 1.0)
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func lockScreenMetric(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
            }
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func expandedMetricPill(icon: String, label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func statusColor(for state: ChargeActivityAttributes.ContentState) -> Color {
        if state.isDemo {
            return accentAmber
        }
        if state.batteryPercent >= 80 {
            return accentEmerald
        }
        return state.isCharging ? accentEmerald : accentCyan
    }
}

private struct ChargeProgressBar: View {
    let percent: Int
    let accent: Color

    var body: some View {
        GeometryReader { geo in
            let fraction = CGFloat(max(0, min(100, percent))) / 100.0
            let eightyX = geo.size.width * 0.80
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.14))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.85), accent],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(8, geo.size.width * fraction))

                // Crisp 80% target milestone marker
                Rectangle()
                    .fill(.white.opacity(0.85))
                    .frame(width: 2, height: geo.size.height + 2)
                    .offset(x: eightyX - 1)
            }
        }
    }
}
