import AppKit
import OutloudKit
import OutloudUI
import SwiftUI

struct MenuBarPanel: View {
    let app: AppModel
    let showSetup: () -> Void
    let showHistory: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            StatusIndicator(state: app.dictation.state)
            if app.needsSetup {
                Button("Set Up Outloud") { showSetup() }
            } else {
                Text(
                    "Hold \(app.activeHotkey?.title ?? app.hotkey.title) to dictate, release it to paste."
                )
            }
            if let outcome = app.lastOutcome { ResultCard(outcome: outcome) }
            if let error = app.dictation.historyError {
                Text(error).foregroundStyle(Tokens.warning)
            }
            Button("History…") { showHistory() }
            if !app.accessibilityTrusted {
                Button("Allow Accessibility…") { app.requestAccessibility() }
            }
        }
        .padding(Tokens.Spacing.l)
        .frame(width: 360)
        .onAppear { app.refreshAccessibility() }
    }
}

@MainActor
enum PrivacyLinks {
    static func openMicrophone() {
        NSWorkspace.shared.open(
            URL(
                string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
            )!)
    }
    static func openAccessibility() {
        NSWorkspace.shared.open(
            URL(
                string:
                    "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        )
    }
}
