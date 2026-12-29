# ChargeChecker

An iOS Live Activity & Dynamic Island charging monitor that displays:

- **Time to 80%** (with an 80% milestone marker on the progress bar & ETA)
- **Power in Watts (W)** delivered by the charger
- **Voltage in Volts (V)** (inferred USB-PD / MagSafe rail + Li-Ion cell voltage)
- **Milliamp-hours (mAh) added** to the battery since plugged in

## Features

- **Lock Screen & Dynamic Island Live Activity**: Automatically pops up when activated and plugged in, with a live 4-metric telemetry bar and 80% target marker.
- **Auto-Launch on Plug-In (Shortcuts Automation)**: Ships with `Start ChargeChecker Live Activity` and `Stop ChargeChecker Live Activity` `LiveActivityIntent` actions so a 1-time Apple Shortcuts Personal Automation (*Charger → Is Connected → Run Immediately*) pops up the Live Activity automatically even when your iPhone is locked.
- **Device Capacity & Health Calibration**: Built-in design battery capacity database for iPhone 12 through iPhone 17 / Air plus a Battery Health % slider and Charger Profile selector (`Auto Detect`, `USB-C PD`, `MagSafe / Qi2`, `5W–12W USB`).
- **Demo / Preview Mode**: Preview the Lock Screen & Dynamic Island Live Activity anytime right from the app.

## Building & Deploying

This repo uses [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`project.yml`) and the `Dev_deploy_setup` TestFlight CI pipeline (`.github/workflows/ios-testflight.yml`):

- Push to `main` with `*b` in the commit subject: registers App IDs and archives/signs a Release build as a check.
- Push to `main` with `*u` in the commit subject (or run **Actions → iOS TestFlight → Run workflow**): archives, uploads to TestFlight, and ensures all App Store Connect internal team testers are enrolled in the app's Internal Testers group.

### Bundle Identifiers

- Main App: `com.lightwave.chargechecker`
- Widget / Live Activity Extension: `com.lightwave.chargechecker.widgets`
