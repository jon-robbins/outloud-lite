import OutloudKit
import SwiftUI

/// The drop-down that chooses what cleans up the transcript: Apple Intelligence or one of the
/// models Outloud downloads (ADR 0043). The Mac only; iOS keeps Apple's model.
public struct CleanupModelPicker: View {
    @Bindable var settings: OutloudSettings

    public init(settings: OutloudSettings) {
        self.settings = settings
    }

    public var body: some View {
        Picker(localized("Cleanup model"), selection: $settings.cleanupModelID) {
            Text(localized("Apple Intelligence")).tag(OutloudSettings.appleCleanupID)
            ForEach(ModelCatalog.cleanup) { model in
                Text(verbatim: "\(model.displayName) · \(model.totalSize.formattedBytes)")
                    .tag(model.id)
            }
        }
    }
}
