import SwiftUI

struct ContentView: View {
    @Bindable var monitor: ChargingMonitor
    @State private var showingCalibration = false
    @State private var showingAutomationGuide = false

    private let bgTop = Color(red: 0.05, green: 0.07, blue: 0.10)
    private let bgBottom = Color(red: 0.03, green: 0.04, blue: 0.06)
    private let cardSurface = Color(red: 0.10, green: 0.12, blue: 0.16)
    private let accentEmerald = Color(red: 0.18, green: 0.90, blue: 0.50)
    private let accentCyan = Color(red: 0.25, green: 0.82, blue: 0.98)
    private let accentAmber = Color(red: 1.00, green: 0.72, blue: 0.24)
    private let accentIndigo = Color(red: 0.58, green: 0.68, blue: 1.00)

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [bgTop, bgBottom], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        activationCard

                        batteryGaugeHero

                        telemetryGrid

                        if let error = monitor.liveActivityErrorMessage {
                            errorBanner(error)
                        }

                        quickActionsSection

                        sessionFooter
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("ChargeChecker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingCalibration = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .accessibilityLabel("Calibration and Settings")
                }
            }
            .sheet(isPresented: $showingCalibration) {
                CalibrationSheet(monitor: monitor)
            }
            .sheet(isPresented: $showingAutomationGuide) {
                AutomationGuideSheet()
            }
        }
    }

    // MARK: - Activation Card

    private var activationCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(activationTint.opacity(0.16))
                    .frame(width: 44, height: 44)
                Image(systemName: monitor.isLiveActivityRunning ? "bolt.badge.checkmark.fill" : (monitor.isActivated ? "bolt.fill" : "bolt.slash.fill"))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(activationTint)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(monitor.isActivated ? "Live Activity Armed" : "Live Activity Paused")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Text(activationSubtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(2)
            }

            Spacer()

            Toggle("", isOn: $monitor.isActivated)
                .labelsHidden()
                .tint(accentEmerald)
        }
        .padding(14)
        .background(cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(activationTint.opacity(monitor.isLiveActivityRunning ? 0.45 : 0.14), lineWidth: 1)
        )
    }

    private var activationTint: Color {
        if monitor.isDemoMode { return accentAmber }
        if monitor.isLiveActivityRunning { return accentEmerald }
        return monitor.isActivated ? accentCyan : .gray
    }

    private var activationSubtitle: String {
        if monitor.isDemoMode {
            return "Demo Live Activity running on Lock Screen & Dynamic Island"
        }
        if monitor.isLiveActivityRunning {
            return "Active on Lock Screen & Dynamic Island"
        }
        if monitor.isActivated {
            return monitor.isPluggedIn
                ? "Plugged in — tap below or reopen to display Live Activity"
                : "Will pop up automatically when plugged in"
        }
        return "Activate to show charging telemetry as a Live Activity"
    }

    // MARK: - Hero 80% Gauge

    private var batteryGaugeHero: some View {
        let state = monitor.currentContentState
        let progress = Double(max(0, min(100, state.batteryPercent))) / 100.0
        let gaugeTint = monitor.isDemoMode ? accentAmber : (monitor.isPluggedIn ? accentEmerald : accentCyan)

        return VStack(spacing: 12) {
            ZStack {
                // Background track
                Circle()
                    .trim(from: 0.12, to: 0.88)
                    .stroke(.white.opacity(0.10), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(90))

                // Active charge arc
                Circle()
                    .trim(from: 0.12, to: 0.12 + 0.76 * progress)
                    .stroke(
                        AngularGradient(
                            colors: [gaugeTint.opacity(0.75), gaugeTint],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(90))
                    .animation(.easeOut(duration: 0.4), value: progress)

                // 80% milestone marker notch on arc (0.12 + 0.76 * 0.80 = 0.728)
                Circle()
                    .trim(from: 0.724, to: 0.732)
                    .stroke(.white, style: StrokeStyle(lineWidth: 20, lineCap: .butt))
                    .rotationEffect(.degrees(90))

                VStack(spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: monitor.isPluggedIn ? "bolt.fill" : "battery.50percent")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(gaugeTint)
                        Text(monitor.isDemoMode ? "DEMO SESSION" : state.chargerTierLabel.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(.white.opacity(0.68))
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(state.batteryPercent)")
                            .font(.system(size: 54, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(.white)
                        Text("%")
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.65))
                    }

                    Text(heroSubtitle(for: state))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(state.batteryPercent >= 80 ? accentEmerald : .white.opacity(0.62))
                }
            }
            .frame(width: 214, height: 214)

            HStack(spacing: 16) {
                Label("80% target marker", systemImage: "flag.checkered")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))

                if monitor.isPluggedIn && monitor.isCalibrating && !monitor.isDemoMode {
                    Label("Calibrating on first % tick", systemImage: "waveform.path.ecg")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(accentAmber.opacity(0.9))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(cardSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func heroSubtitle(for state: ChargeActivityAttributes.ContentState) -> String {
        if !monitor.isPluggedIn {
            return "Plug in charger to measure power"
        }
        if state.batteryPercent >= 80 {
            return "80% target reached"
        }
        if let eta = state.estimated80Date {
            return "80% at ~\(eta.formatted(date: .omitted, time: .shortened))"
        }
        return "Calculating time to 80%..."
    }

    // MARK: - 2x2 Telemetry Grid

    private var telemetryGrid: some View {
        let state = monitor.currentContentState
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

        return LazyVGrid(columns: columns, spacing: 12) {
            metricCard(
                title: "TIME TO 80%",
                value: monitor.isPluggedIn ? state.formattedTimeTo80 : "--",
                subtitle: timeTo80Subtitle(state),
                icon: "clock.fill",
                tint: accentCyan
            )

            metricCard(
                title: "CHARGER POWER",
                value: monitor.isPluggedIn ? state.formattedWatts : "0.0 W",
                subtitle: monitor.isPluggedIn ? state.chargerTierLabel : "Not charging",
                icon: "bolt.fill",
                tint: accentEmerald
            )

            metricCard(
                title: "VOLTAGE",
                value: monitor.isPluggedIn ? state.formattedVolts : "0.0 V",
                subtitle: String(format: "Cell %.2f V", state.cellVolts),
                icon: "gauge.with.needle.fill",
                tint: accentAmber
            )

            metricCard(
                title: "ADDED THIS SESSION",
                value: monitor.isPluggedIn ? state.formattedMahAdded : "+0 mAh",
                subtitle: sessionAddedSubtitle,
                icon: "battery.100percent.bolt",
                tint: accentIndigo
            )
        }
    }

    private func timeTo80Subtitle(_ state: ChargeActivityAttributes.ContentState) -> String {
        guard monitor.isPluggedIn else { return "Plug in to estimate" }
        if state.batteryPercent >= 80 {
            return "Optimal charge reached"
        }
        if state.isCalibrating {
            return "Refines after first % step"
        }
        if let eta = state.estimated80Date {
            return "ETA \(eta.formatted(date: .omitted, time: .shortened))"
        }
        return "Measuring charge slope"
    }

    private var sessionAddedSubtitle: String {
        guard monitor.isPluggedIn, let start = monitor.sessionStartDate else {
            return "Resets on plug-in"
        }
        let mins = max(0, Int(Date().timeIntervalSince(start) / 60))
        let pctGain = max(0, monitor.batteryPercent - monitor.startBatteryPercent)
        return "+\(pctGain)% over \(mins)m"
    }

    private func metricCard(
        title: String,
        value: String,
        subtitle: String,
        icon: String,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }

            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(subtitle)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Quick Actions

    private var quickActionsSection: some View {
        VStack(spacing: 10) {
            Button {
                showingAutomationGuide = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(accentCyan)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto-Pop Live Activity on Plug-In")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("Set up a 1-time Shortcuts Charger Automation")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .padding(14)
                .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(accentCyan.opacity(0.25), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                Button {
                    monitor.toggleDemoMode()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: monitor.isDemoMode ? "stop.circle.fill" : "play.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                        Text(monitor.isDemoMode ? "Stop Demo Activity" : "Preview Live Activity")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        (monitor.isDemoMode ? accentAmber : accentEmerald).opacity(0.16),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .foregroundStyle(monitor.isDemoMode ? accentAmber : accentEmerald)
                }
                .buttonStyle(.plain)

                if monitor.isPluggedIn && !monitor.isLiveActivityRunning && monitor.isActivated {
                    Button {
                        monitor.startLiveActivityIfPossible()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Start Now")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(accentEmerald, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.black)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(accentAmber)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.85))
            Spacer()
        }
        .padding(12)
        .background(accentAmber.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(accentAmber.opacity(0.35), lineWidth: 1)
        )
    }

    private var sessionFooter: some View {
        HStack {
            Text("\(monitor.deviceSpec.modelName) • \(monitor.effectiveCapacitymAh) mAh (\(monitor.batteryHealthPercent)% health)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.42))
            Spacer()
            Text(monitor.chargerProfile.displayName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.42))
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }
}
