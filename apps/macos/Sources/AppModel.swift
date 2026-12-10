import AppKit
import Observation
import OutloudKit
import OutloudMLX

@MainActor
@Observable
final class AppModel {
    let settings = OutloudSettings()
    let network = NetworkMonitor()
    let library: ModelLibrary
    let history: HistoryModel
    let dictation: DictationController
    let engines: Engines
    let localCleaners: LocalCleaners
    let loginItem = LoginItem()
    let overlay = RecordingOverlay()
    private(set) var lastOutcome: DictationOutcome?
    private(set) var accessibilityTrusted = AutoPaster.isTrusted
    private(set) var activeHotkey: HotkeyPreset? = .default
    var hotkey: HotkeyPreset {
        didSet {
            if held { hotkeyCancelled() }
            UserDefaults.standard.set(hotkey.rawValue, forKey: "hotkey")
            registerHotkey()
        }
    }
    var autoPasteEnabled: Bool {
        didSet { UserDefaults.standard.set(autoPasteEnabled, forKey: "autoPaste") }
    }
    var contextEnabled: Bool {
        didSet { UserDefaults.standard.set(contextEnabled, forKey: "contextEnabled") }
    }
    var hotkeyAvailable: Bool { activeHotkey != nil }
    var hotkeyFallsBack: Bool { hotkey.isModifierChord && activeHotkey == .fallback }
    var needsSetup: Bool { !settings.hasCompletedSetup || !dictation.hasRequiredModels }
    @ObservationIgnored private var hotkeyMonitor: HotkeyMonitor?
    @ObservationIgnored private var contextTask: Task<Void, Never>?
    private(set) var preparingModel = false
    @ObservationIgnored private var cueActive = false
    @ObservationIgnored private let startSound = NSSound(named: "Tink")
    @ObservationIgnored private let stopSound = NSSound(named: "Pop")
    @ObservationIgnored private var held = false
    @ObservationIgnored private var session = 0
    @ObservationIgnored private var startedAt: ContinuousClock.Instant?
    @ObservationIgnored private var trustPolling: Task<Void, Never>?

    init() {
        let support: URL
        #if DEBUG
            if let path = ProcessInfo.processInfo.environment["OUTLOUD_VERIFY_SUPPORT"] {
                support = URL(filePath: path)
            } else {
                support = URL.applicationSupportDirectory.appending(path: "OutloudLite")
            }
        #else
            support = URL.applicationSupportDirectory.appending(path: "OutloudLite")
        #endif
        let store = ModelStore(
            cache: .shared(), recordURL: support.appending(path: "model-verification.json"))
        library = ModelLibrary(store: store)
        engines = Engines(store: store)
        let historyStore = HistoryStore(folder: support.appending(path: "History"), textOnly: true)
        history = HistoryModel(store: historyStore, settings: settings)
        let localCleaners = LocalCleaners { model in
            try await MLXTextGenerator.load(from: store.verifiedFolder(of: model))
        }
        self.localCleaners = localCleaners
        let settings = self.settings
        let library = self.library
        dictation = DictationController(
            settings: settings, library: library, engines: engines, history: historyStore,
            cleaner: {
                guard let model = settings.localCleanupModel else {
                    localCleaners.unload()
                    return CleanupAvailability.current == .available
                        ? AppleCleaner(prompt: settings.cleanupPrompt) : nil
                }
                // Not downloaded: the transcript is the result, and the pill says so.
                guard library.state(of: model).isInstalled else { return nil }
                return localCleaners.cleaner(for: model, prompt: settings.cleanupPrompt)
            })
        hotkey =
            UserDefaults.standard.string(forKey: "hotkey").flatMap(HotkeyPreset.init(rawValue:))
            ?? .default
        autoPasteEnabled =
            UserDefaults.standard.object(forKey: "autoPaste") == nil
            || UserDefaults.standard.bool(forKey: "autoPaste")
        contextEnabled =
            UserDefaults.standard.object(forKey: "contextEnabled") == nil
            || UserDefaults.standard.bool(forKey: "contextEnabled")
        settings.pausesPlayback = false
        settings.lipReading = .off
        settings.learnsFromDictations = false
        settings.submitAfterPasteApps = []
        library.onDelete = { [engines, localCleaners] model in
            engines.unload(model)
            localCleaners.unload(model)
        }
        dictation.onHistoryChange = { [history] in
            Task { if history.isVisible { await history.refresh() } }
        }
        dictation.onRecordingEnded = { [weak self] in
            guard let self, self.cueActive else { return }
            self.cueActive = false
            self.startSound?.stop()
            self.stopSound?.play()
        }
        overlay.bind(to: dictation)
    }

    func start() async {
        hotkeyMonitor = HotkeyMonitor { [weak self] event in
            guard let self else { return }
            switch event {
            case .pressed: Task { await self.hotkeyPressed() }
            case .released: Task { await self.hotkeyReleased() }
            case .cancelled: self.hotkeyCancelled()
            }
        }
        registerHotkey()
        history.startExpiringEntries()
        await library.refresh()
        await library.resumeDownloads()
    }

    func hotkeyPressed() async {
        guard !held, !dictation.state.isBusy else { return }
        held = true
        // A re-press during model preparation adopts the same pending load.
        guard !preparingModel else { return }
        preparingModel = true
        defer { preparingModel = false }
        if let foreground = NSWorkspace.shared.frontmostApplication {
            AutoPaster.openAccessibilityTree(of: foreground.processIdentifier)
        }
        let model = settings.transcriptionModel
        engines.beginUse(model)
        overlay.showMessage(String(localized: "Loading speech model…"))
        do { _ = try await engines.transcriber(for: model) } catch {
            held = false
            engines.endUse()
            overlay.showMessage(
                String(localized: "Speech model could not load. Check Models in Settings."),
                briefly: true)
            return
        }
        guard held else {
            engines.endUse()
            overlay.hide()
            return
        }
        session += 1
        let current = session
        dictation.cleanupContext = .empty
        contextTask?.cancel()
        if contextEnabled, let foreground = NSWorkspace.shared.frontmostApplication {
            let pid = foreground.processIdentifier
            let appName = foreground.localizedName ?? ""
            contextTask = Task { [weak self] in
                let context = await Task.detached {
                    ContextReader.capture(pid: pid, appName: appName)
                }.value
                guard !Task.isCancelled, let self, self.session == current,
                    self.dictation.state == .recording
                else { return }
                self.dictation.cleanupContext = context
            }
        }
        overlay.show()
        let started = await dictation.startRecording { [weak self] in
            self?.held == true
        }
        guard current == session, held else {
            if started { dictation.cancelRecording() }
            engines.endUse()
            return
        }
        if started {
            startedAt = .now
            cueActive = true
            startSound?.play()
        }
        if !started {
            held = false
            engines.endUse()
            overlay.showBriefly()
        }
    }

    func hotkeyReleased() async {
        guard held else { return }
        held = false
        guard dictation.state == .recording else { return }
        if let startedAt, ContinuousClock.now - startedAt < .milliseconds(250) {
            hotkeyCancelled()
            return
        }
        let current = session
        let outcome = await dictation.stopRecording()
        engines.endUse()
        dictation.cleanupContext = .empty
        guard current == session else { return }
        guard let outcome else {
            overlay.showBriefly()
            return
        }
        lastOutcome = outcome
        overlay.showDelivery(
            AutoPaster.deliver(outcome.pasteText, autoPaste: autoPasteEnabled),
            cleanupFallback: settings.cleanupEnabled && outcome.cleaned == nil)
    }

    func hotkeyCancelled() {
        held = false
        contextTask?.cancel()
        dictation.cleanupContext = .empty
        if preparingModel {
            overlay.hide()
            return
        }
        session += 1
        dictation.cancelRecording()
        engines.endUse()
        overlay.hide()
    }

    func requestAccessibility() {
        AutoPaster.requestTrust()
        trustPolling?.cancel()
        trustPolling = Task { [weak self] in
            for _ in 0..<120 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { return }
                self.refreshAccessibility()
                if self.accessibilityTrusted { return }
            }
        }
    }

    func refreshAccessibility() {
        let trusted = AutoPaster.isTrusted
        guard trusted != accessibilityTrusted else { return }
        accessibilityTrusted = trusted
        if hotkey.isModifierChord { registerHotkey() }
    }

    #if DEBUG
        func verifyFixture(path: String, report: String) async {
            let pasteboard = NSPasteboard.general
            let saved = (pasteboard.pasteboardItems ?? []).map { original in
                let copy = NSPasteboardItem()
                for type in original.types {
                    if let data = original.data(forType: type) { copy.setData(data, forType: type) }
                }
                return copy
            }
            var result: [String: Any] = [:]
            do {
                await library.refresh()
                dictation.cleanupContext = .empty
                overlay.show()
                let samples = try AudioFile.samples(of: URL(filePath: path))
                guard let outcome = await dictation.process(samples: samples) else {
                    throw DictationError.nothingRecognised
                }
                let delivery = AutoPaster.deliver(outcome.pasteText, autoPaste: false)
                overlay.showDelivery(delivery)
                let entries = try await history.store.search()
                let cleanupProbe = await dictation.process(
                    text: "um the meeting is at three tomorrow")
                result = [
                    "success": pasteboard.string(forType: .string) == outcome.pasteText
                        && entries.first?.result == outcome.result,
                    "history_count": entries.count, "has_audio": entries.first?.hasAudio ?? true,
                    "cleanup_available": CleanupAvailability.current == .available,
                    "cleanup_succeeded": outcome.cleaned != nil,
                    "cleanup_probe_succeeded": cleanupProbe?.cleaned != nil,
                    "model_metadata_saved": entries.first?.modelID != nil,
                    "automatic_paste": "unverified", "microphone": "unverified",
                ]
            } catch { result = ["success": false, "error": "fixture verification failed"] }
            engines.endUse()
            engines.releaseWhenIdle()
            pasteboard.clearContents()
            if !saved.isEmpty { pasteboard.writeObjects(saved) }
            if let data = try? JSONSerialization.data(
                withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
            {
                try? data.write(to: URL(filePath: report), options: .atomic)
            }
            NSApp.terminate(nil)
        }
    #endif

    private func registerHotkey() { activeHotkey = hotkeyMonitor?.register(hotkey) }
}
