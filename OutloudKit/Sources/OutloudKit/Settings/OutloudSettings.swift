import Foundation
import Observation

/// The settings both apps share, kept in `UserDefaults`.
@MainActor
@Observable
public final class OutloudSettings {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        cleanupEnabled =
            defaults.object(forKey: Key.cleanupEnabled) == nil
            ? true : defaults.bool(forKey: Key.cleanupEnabled)
        retentionPeriod =
            defaults.string(forKey: Key.retentionPeriod).flatMap(RetentionPeriod.init(rawValue:))
            ?? .unlimited
        transcriptionModelID =
            defaults.string(forKey: Key.transcriptionModel) ?? ModelCatalog.parakeetV3.id
        // On the Mac a new install starts with the default local model; an install that finished
        // its setup before the choice existed keeps Apple's model, which needs no download, and
        // so does iOS, which has no local models (ADR 0043).
        let storedCleanupModel = defaults.string(forKey: Key.cleanupModel)
        #if os(macOS)
            let defaultCleanupModelID =
                defaults.bool(forKey: Key.hasCompletedSetup)
                ? Self.appleCleanupID : ModelCatalog.defaultCleanup.id
        #else
            let defaultCleanupModelID = Self.appleCleanupID
        #endif
        cleanupModelID = storedCleanupModel.flatMap(Self.knownCleanupModel) ?? defaultCleanupModelID
        cleanupPrompt = defaults.string(forKey: "customCleanupPrompt") ?? CleanupPrompt.system
        transcriptFolderPath = defaults.string(forKey: "transcriptFolderPath")
        transcriptFileFormat =
            defaults.string(forKey: "transcriptFileFormat")
            .flatMap(TranscriptFileFormat.init(rawValue:)) ?? .jsonl
        hasCompletedSetup = defaults.bool(forKey: Key.hasCompletedSetup)
        submitAfterPasteApps = defaults.stringArray(forKey: Key.submitsAfterPaste) ?? []
        pausesPlayback =
            defaults.object(forKey: Key.pausesPlayback) == nil
            ? true : defaults.bool(forKey: Key.pausesPlayback)
        lipReading =
            defaults.string(forKey: Key.lipReading).flatMap(LipReadingMode.init(rawValue:)) ?? .off
        // Off until the user turns it on: it runs the camera (`plans/LIP_READING.md` §"Phase 6").
        learnsFromDictations = defaults.bool(forKey: Key.learnsFromDictations)
        lipReadingLanguage =
            defaults.string(forKey: Key.lipReadingLanguage)
            ?? (Locale.preferredLanguages.first?.hasPrefix("de") == true ? "de" : "en")
    }

    /// Whether the transcript is cleaned up; needs Apple's on-device model (ADR 0019).
    public var cleanupEnabled: Bool {
        didSet { defaults.set(cleanupEnabled, forKey: Key.cleanupEnabled) }
    }

    /// The id of `appleCleanupID` or of a model in `ModelCatalog.cleanup`: which model cleans up
    /// (ADR 0043).
    public var cleanupModelID: String {
        didSet { defaults.set(cleanupModelID, forKey: Key.cleanupModel) }
    }

    /// The value of `cleanupModelID` that selects Apple's on-device model.
    public static let appleCleanupID = "apple-intelligence"

    /// The downloaded model that cleans up, or `nil` when Apple's model does.
    public var localCleanupModel: ModelDescriptor? {
        ModelCatalog.cleanup.first { $0.id == cleanupModelID }
    }

    private static func knownCleanupModel(_ id: String) -> String? {
        id == appleCleanupID || ModelCatalog.cleanup.contains { $0.id == id } ? id : nil
    }

    public var cleanupPrompt: String {
        didSet { defaults.set(cleanupPrompt, forKey: "customCleanupPrompt") }
    }

    /// Optional copies in a user-selected folder, independent of history retention.
    public var transcriptFolderPath: String? {
        didSet { defaults.set(transcriptFolderPath, forKey: "transcriptFolderPath") }
    }

    public var transcriptFileFormat: TranscriptFileFormat {
        didSet { defaults.set(transcriptFileFormat.rawValue, forKey: "transcriptFileFormat") }
    }

    public var transcriptExport: TranscriptExportConfiguration? {
        guard let transcriptFolderPath else { return nil }
        return TranscriptExportConfiguration(
            folder: URL(fileURLWithPath: transcriptFolderPath, isDirectory: true),
            format: transcriptFileFormat)
    }

    /// How long results are kept (`docs/SPEC.md` §"History").
    public var retentionPeriod: RetentionPeriod {
        didSet { defaults.set(retentionPeriod.rawValue, forKey: Key.retentionPeriod) }
    }

    public var transcriptionModelID: String {
        didSet { defaults.set(transcriptionModelID, forKey: Key.transcriptionModel) }
    }

    /// Whether other audio pauses while a dictation records (ADR 0024).
    public var pausesPlayback: Bool {
        didSet { defaults.set(pausesPlayback, forKey: Key.pausesPlayback) }
    }

    /// When the lips are read instead of the voice (`plans/LIP_READING.md`); macOS only.
    public var lipReading: LipReadingMode {
        didSet { defaults.set(lipReading.rawValue, forKey: Key.lipReading) }
    }

    /// Whether the mouth frames of a dictation with sound are kept, with its transcript, to
    /// train the lip reader on the user.
    public var learnsFromDictations: Bool {
        didSet { defaults.set(learnsFromDictations, forKey: Key.learnsFromDictations) }
    }

    /// The language the lips are read in, "de" or "en": a silent dictation has no sound to
    /// tell it.
    public var lipReadingLanguage: String {
        didSet { defaults.set(lipReadingLanguage, forKey: Key.lipReadingLanguage) }
    }

    /// The bundle identifiers of the apps where a pasted dictation is sent with Return, on
    /// macOS (ADR 0036); empty unless the user listed some.
    public var submitAfterPasteApps: [String] {
        didSet { defaults.set(submitAfterPasteApps, forKey: Key.submitsAfterPaste) }
    }

    /// Whether a dictation pasted into the app `bundleID` is followed by Return (ADR 0036).
    public func submitsAfterPaste(in bundleID: String?) -> Bool {
        bundleID.map(submitAfterPasteApps.contains) ?? false
    }

    /// Whether the user has confirmed the models at first launch.
    public var hasCompletedSetup: Bool {
        didSet { defaults.set(hasCompletedSetup, forKey: Key.hasCompletedSetup) }
    }

    public var transcriptionModel: ModelDescriptor {
        ModelCatalog.all.first { $0.id == transcriptionModelID } ?? ModelCatalog.parakeetV3
    }

    private enum Key {
        static let cleanupEnabled = "cleanupEnabled"
        static let cleanupModel = "cleanupModel"
        static let retentionPeriod = "retentionPeriod"
        static let transcriptionModel = "transcriptionModel"
        static let hasCompletedSetup = "hasCompletedSetup"
        static let pausesPlayback = "pausesPlayback"
        static let lipReading = "lipReading"
        static let learnsFromDictations = "learnsFromDictations"
        static let lipReadingLanguage = "lipReadingLanguage"
        static let submitsAfterPaste = "submitsAfterPaste"
    }
}
