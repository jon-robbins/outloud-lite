import AppKit
import Observation
import OutloudKit
import SwiftUI

/// A compact native menu with Settings and Quit, and a live dictation-state icon.
@MainActor
final class StatusItem: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let app: AppModel
    private let showSettings: () -> Void

    init(app: AppModel, showSettings: @escaping () -> Void) {
        self.app = app
        self.showSettings = showSettings
        super.init()
        let menu = NSMenu()
        menu.addItem(
            withTitle: String(localized: "Settings…"), action: #selector(openSettings),
            keyEquivalent: ","
        ).target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: String(localized: "Quit Outloud"), action: #selector(NSApp.terminate(_:)),
            keyEquivalent: "q")
        item.menu = menu
        item.button?.setAccessibilityLabel("Outloud Lite")
        followState()
    }

    @objc private func openSettings() { showSettings() }

    /// Shows the dictation state, whether dictations wait to be pasted, and whether the lip
    /// reader learns, in the icon, and follows them.
    private func followState() {
        let state = withObservationTracking {
            app.dictation.state
        } onChange: { [weak self] in
            Task { @MainActor in self?.followState() }
        }
        let image = NSImage(
            systemSymbolName: Self.symbol(for: state),
            accessibilityDescription: nil)
        image?.isTemplate = true
        item.button?.image = image
        item.button?.setAccessibilityValue(nil)
    }

    private static func symbol(for state: DictationState) -> String {
        switch state {
        case .recording: "record.circle"
        case .transcribing, .cleaning: "ellipsis.circle"
        case .failed: "exclamationmark.circle"
        default: "waveform"
        }
    }
}
