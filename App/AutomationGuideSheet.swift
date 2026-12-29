import SwiftUI

struct AutomationGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private let steps: [(number: String, title: String, detail: String)] = [
        ("1", "Open Apple Shortcuts", "Tap the Automation tab at the bottom, then tap + to create a new Personal Automation."),
        ("2", "Choose Charger Trigger", "Scroll to Charger, select Is Connected, choose Run Immediately (so it triggers without asking), and tap Next."),
        ("3", "Add ChargeChecker Action", "Tap New Blank Automation → Add Action → search ChargeChecker → pick Start ChargeChecker Live Activity."),
        ("4", "Optional: Stop on Unplug", "Repeat with Charger → Is Disconnected → Stop ChargeChecker Live Activity so it dismisses cleanly.")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("iOS only lets background apps launch a Live Activity automatically on plug-in via a Shortcuts Personal Automation. Once configured, plugging in your charger pops up ChargeChecker right on your Lock Screen & Dynamic Island.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    VStack(spacing: 12) {
                        ForEach(steps, id: \.number) { step in
                            HStack(alignment: .top, spacing: 12) {
                                Text(step.number)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .frame(width: 28, height: 28)
                                    .background(Color.accentColor.opacity(0.18), in: Circle())
                                    .foregroundStyle(Color.accentColor)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(step.title)
                                        .font(.system(size: 15, weight: .semibold))
                                    Text(step.detail)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    Button {
                        if let url = URL(string: "shortcuts://") {
                            openURL(url)
                        }
                    } label: {
                        Label("Open Shortcuts App", systemImage: "arrow.up.forward.app.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
                }
                .padding(18)
            }
            .navigationTitle("Auto-Pop on Plug-In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
