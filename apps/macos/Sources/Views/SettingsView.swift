import AppKit
import OutloudKit
import OutloudUI
import SwiftUI
import UniformTypeIdentifiers

/// The settings window (`docs/DESIGN.md` §"Screens": macOS settings window).
struct SettingsView: View {
    let app: AppModel

    var body: some View {
        TabView {
            GeneralSettings(app: app)
                .tabItem { Label("General", systemImage: "gearshape") }
            ModelSettings(app: app)
                .tabItem { Label("Models", systemImage: "cpu") }
            CleanupSettings(app: app)
                .tabItem { Label("Cleanup", systemImage: "text.badge.checkmark") }
            HistorySettings(app: app)
                .tabItem { Label("History", systemImage: "clock") }
        }
        .frame(minWidth: 680, minHeight: 480)
        // Push buttons, as the HIG asks: inside a grouped form, the automatic style draws
        // text only (`docs/DESIGN.md` §"Buttons").
        .buttonStyle(.bordered)
    }
}

private struct GeneralSettings: View {
    @Bindable var app: AppModel
    @State private var cleanup = CleanupAvailability.current

    /// A local model needs no Apple Intelligence; Apple's model does.
    private var cleanupUsable: Bool {
        app.settings.localCleanupModel != nil || cleanup == .available
    }

    var body: some View {
        Form {
            Section {
                Picker("Push-to-talk shortcut", selection: $app.hotkey) {
                    ForEach(HotkeyPreset.allCases) { preset in
                        Text(preset.title).tag(preset)
                    }
                }
                if !app.hotkeyAvailable {
                    Label(
                        "This shortcut is used by another app. Choose another one.",
                        systemImage: "exclamationmark.triangle"
                    )
                    .foregroundStyle(Tokens.warning)
                }
                if app.hotkeyFallsBack {
                    HStack {
                        Label(
                            "\(HotkeyPreset.optionCommand.title) needs Accessibility access. Until it is allowed, hold \(HotkeyPreset.fallback.title).",
                            systemImage: "exclamationmark.triangle"
                        )
                        .foregroundStyle(Tokens.warning)
                        Spacer()
                        Button("Allow…") { app.requestAccessibility() }
                    }
                }
            } footer: {
                Text("Hold the shortcut while you speak; Outloud transcribes when you release it.")
            }

            Section {
                Toggle(
                    "Run at startup",
                    isOn: Binding(
                        get: { app.loginItem.isEnabled },
                        set: { app.loginItem.setEnabled($0) }))
                if app.loginItem.needsApproval {
                    HStack {
                        Label(
                            "macOS asks you to allow Outloud in Login Items.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .foregroundStyle(Tokens.warning)
                        Spacer()
                        Button("Open Login Items…") { app.loginItem.openSystemSettings() }
                    }
                } else if app.loginItem.failed {
                    Label(
                        "macOS did not allow it. Add Outloud in System Settings › General › Login Items.",
                        systemImage: "exclamationmark.triangle"
                    )
                    .foregroundStyle(Tokens.warning)
                }
            } footer: {
                Text("Outloud waits in the menu bar, so the shortcut works right after you log in.")
            }

            Section {
                CleanupModelPicker(settings: app.settings)
                Toggle(
                    "Clean up the transcript",
                    isOn: Binding(
                        get: { app.settings.cleanupEnabled && cleanupUsable },
                        set: { app.settings.cleanupEnabled = $0 })
                )
                .disabled(!cleanupUsable)
                if let model = app.settings.localCleanupModel {
                    ModelRow(model: model, library: app.library, network: app.network)
                }
            } footer: {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text(
                        "Removes filler words, fixes punctuation and sets paragraphs, without changing what you said."
                    )
                    if app.settings.localCleanupModel == nil {
                        CleanupAvailabilityNote(availability: cleanup)
                    } else {
                        Text(
                            "Runs on this Mac and needs about as much memory as its download while loaded. It is released after one hour without dictation. Without the download, you get the transcript."
                        )
                    }
                }
            }

            Section {
                Toggle("Paste into the active text field", isOn: $app.autoPasteEnabled)
                if app.autoPasteEnabled {
                    LabeledContent("Accessibility access") {
                        if app.accessibilityTrusted {
                            Label("Allowed", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(Tokens.success)
                        } else {
                            Button("Allow…") { app.requestAccessibility() }
                        }
                    }
                }
            } footer: {
                Text(
                    "Without it, or when no text field is focused, the result stays on the clipboard for pasting with ⌘V."
                )
            }

            Section {
                Toggle("Use focused text as cleanup context", isOn: $app.contextEnabled)
                Button("Release models now") {
                    app.engines.releaseWhenIdle()
                    app.localCleaners.unload()
                }
                .disabled(app.dictation.state.isBusy || app.preparingModel)
            } footer: {
                Text(
                    "Context stays on this Mac. The speech model is released after one hour without dictation."
                )
            }

        }
        .formStyle(.grouped)
        .trackingCleanupAvailability($cleanup)
        .onAppear {
            app.refreshAccessibility()
            app.loginItem.refresh()
        }
    }
}

/// Models are grouped by language coverage, so the picker grows by one line per model while the
/// page grows only with the models that are on this Mac.
private enum LanguageGroup: Int, CaseIterable {
    case english, european, any

    init(_ model: ModelDescriptor) {
        switch model.languages {
        case ["en"]: self = .english
        case ["multilingual"]: self = .any
        default: self = .european
        }
    }

    var title: String {
        switch self {
        case .english: "English only"
        case .european: "European languages"
        case .any: "Any language"
        }
    }
}

private struct ModelSettings: View {
    let app: AppModel
    /// A model chosen but still downloading; the current one stays in use until it is ready.
    @State private var pendingID: String?
    @State private var confirmingCellular: ModelDescriptor?
    @State private var deleting: ModelDescriptor?
    @State private var deleteError: String?

    private var library: ModelLibrary { app.library }
    private var busy: Bool { app.dictation.state.isBusy || app.preparingModel }
    private var inUse: ModelDescriptor? {
        ModelCatalog.all.first { $0.id == app.settings.transcriptionModelID }
    }
    private var installed: [ModelDescriptor] {
        ModelCatalog.all.filter { library.state(of: $0).isInstalled }
    }
    private var pending: ModelDescriptor? {
        ModelCatalog.all.first { $0.id == pendingID }
    }

    var body: some View {
        Form {
            Section("Speech model") {
                Picker("Model", selection: choice) {
                    ForEach(LanguageGroup.allCases, id: \.self) { group in
                        let models = ModelCatalog.all.filter { LanguageGroup($0) == group }
                        if !models.isEmpty {
                            Section(group.title) {
                                ForEach(models) { model in
                                    Text(label(model)).tag(model.id)
                                }
                            }
                        }
                    }
                }
                .disabled(busy)
                if let inUse, !library.state(of: inUse).isInstalled, pending == nil {
                    Label(
                        "The selected model is not downloaded. Choose it again to download it.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.callout)
                }
                if let pending {
                    pendingRow(pending)
                }
                if busy {
                    Text("Model changes are unavailable while dictating.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section(
                "On this Mac — \(installed.count) \(installed.count == 1 ? "model" : "models"), \(installed.reduce(0) { $0 + $1.totalSize }.formattedBytes)"
            ) {
                ForEach(installed) { model in
                    installedRow(model)
                }
                if let deleteError {
                    Text(deleteError).font(.caption).foregroundStyle(.red)
                }
                Text(
                    "Only one speech model is kept in memory, and it is released after an hour without use."
                )
                .font(.caption).foregroundStyle(.secondary)
            }
            Section("Sources") {
                ForEach(Array(Set(ModelCatalog.all.map(\.attribution))).sorted(), id: \.self) {
                    Text($0).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .task { await app.library.refresh() }
        .onChange(of: app.settings.transcriptionModelID) { app.engines.releaseWhenIdle() }
        .onChange(of: library.states) { applyPendingChoice() }
        .confirmationDialog(
            "Download over cellular data?",
            isPresented: .init(
                get: { confirmingCellular != nil }, set: { if !$0 { confirmingCellular = nil } }),
            titleVisibility: .visible
        ) {
            if let model = confirmingCellular {
                Button("Download \(model.totalSize.formattedBytes)") {
                    pendingID = model.id
                    library.download(model, overCellular: true)
                }
            }
        } message: {
            Text("The connection is metered. The model is large.")
        }
        .confirmationDialog(
            "Delete \(deleting?.displayName ?? "")?",
            isPresented: .init(
                get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible
        ) {
            if let model = deleting {
                Button("Delete", role: .destructive) {
                    Task {
                        do {
                            try await library.delete(model)
                            deleteError = nil
                        } catch {
                            deleteError = error.localizedDescription
                        }
                    }
                }
            }
        } message: {
            Text(
                "The model lies in the shared Hugging Face cache. It will have to be downloaded again before you use it."
            )
        }
    }

    private var choice: Binding<String> {
        Binding(
            get: { app.settings.transcriptionModelID },
            set: { id in
                guard let model = ModelCatalog.all.first(where: { $0.id == id }) else { return }
                if library.state(of: model).isInstalled {
                    pendingID = nil
                    app.settings.transcriptionModelID = id
                } else if app.network.isExpensive {
                    confirmingCellular = model
                } else {
                    pendingID = id
                    library.download(model)
                }
            })
    }

    private func label(_ model: ModelDescriptor) -> String {
        let state = library.state(of: model)
        return "\(model.displayName) — \(model.totalSize.formattedBytes)"
            + (state.isInstalled ? " ✓" : "")
    }

    @ViewBuilder private func pendingRow(_ model: ModelDescriptor) -> some View {
        let state = library.state(of: model)
        HStack {
            VStack(alignment: .leading) {
                Text("Downloading \(model.displayName)")
                if case .failed(let message) = state {
                    Text(message).font(.caption).foregroundStyle(.red)
                } else {
                    Text("It becomes the speech model when the download finishes.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if state.isDownloading {
                Button("Stop") { library.cancelDownload(model) }
            } else {
                Button("Dismiss") { pendingID = nil }
            }
        }
        if let fraction = state.fraction {
            ProgressView(value: fraction)
        }
    }

    private func installedRow(_ model: ModelDescriptor) -> some View {
        let isInUse = model.id == app.settings.transcriptionModelID
        return HStack {
            VStack(alignment: .leading) {
                Text(model.displayName)
                Text("\(LanguageGroup(model).title) · \(model.totalSize.formattedBytes)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isInUse {
                Text("In use").foregroundStyle(.secondary)
            } else {
                Button("Use") { app.settings.transcriptionModelID = model.id }
                    .disabled(busy)
            }
            Button("Delete…", role: .destructive) { deleting = model }
                .disabled(isInUse || busy)
                .help(isInUse ? "In use. Choose another model first." : "")
        }
        .accessibilityElement(children: .combine)
    }

    /// Switches to a chosen model once its download has finished; drops the choice if it failed.
    private func applyPendingChoice() {
        guard let pending else { return }
        switch library.state(of: pending) {
        case .installed:
            app.settings.transcriptionModelID = pending.id
            pendingID = nil
        case .notInstalled:
            pendingID = nil
        case .downloading, .failed: break
        }
    }
}

private struct HistorySettings: View {
    @Bindable var app: AppModel
    @State private var confirmingDelete = false
    @State private var choosingFolder = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RetentionPicker(period: Bindable(app.settings).retentionPeriod)
                Spacer()
                Button("Delete All Results…", role: .destructive) { confirmingDelete = true }
            }
            .padding()
            DisclosureGroup("Transcript files") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(
                            app.settings.transcriptFolderPath
                                ?? String(localized: "No folder selected")
                        )
                        .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                        Spacer()
                        Button("Choose Folder…") { choosingFolder = true }
                        if app.settings.transcriptFolderPath != nil {
                            Button("Stop Saving Files") { app.settings.transcriptFolderPath = nil }
                        }
                    }
                    Picker("File format", selection: Bindable(app.settings).transcriptFileFormat) {
                        Text("JSONL — append to a single file").tag(TranscriptFileFormat.jsonl)
                        Text("Text — one file per day").tag(TranscriptFileFormat.text)
                        Text("JSON — one file per result").tag(TranscriptFileFormat.json)
                    }
                    Text(
                        "Saves new results to your chosen folder. History retention and deletion do not remove these files."
                    )
                    .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            }
            .padding(.horizontal).padding(.bottom)
            if let error = app.dictation.historyError {
                Text(error).foregroundStyle(Tokens.warning).padding(.horizontal)
            }
            Divider()
            HistoryWindow(app: app)
        }
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result {
                app.settings.transcriptFolderPath = folder.path
            }
        }
        .onChange(of: app.settings.retentionPeriod) { Task { await app.history.refresh() } }
        .confirmationDialog("Delete all results?", isPresented: $confirmingDelete) {
            Button("Delete All", role: .destructive) { Task { await app.history.deleteAll() } }
        } message: {
            Text(
                "Transcripts and cleaned versions are deleted from this Mac. Exported files are kept."
            )
        }
    }
}

private struct CleanupSettings: View {
    @Bindable var app: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cleanup prompt").font(.headline)
            Text(
                "Instructions for Apple's on-device cleanup model. Leave blank to use the default. Changes apply to the next recording."
            )
            .foregroundStyle(.secondary)
            TextEditor(text: Bindable(app.settings).cleanupPrompt)
                .font(.body.monospaced())
                .border(.secondary.opacity(0.3))
                .accessibilityLabel("Cleanup prompt")
            Button("Restore Default") { app.settings.cleanupPrompt = CleanupPrompt.system }
        }
        .padding()
    }
}

extension Int64 {
    fileprivate var formattedBytes: String {
        ByteCountFormatter.string(fromByteCount: self, countStyle: .file)
    }
}
