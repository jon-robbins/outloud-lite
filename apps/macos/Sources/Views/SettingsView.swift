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
                Toggle(
                    "Clean up the transcript",
                    isOn: Binding(
                        get: { app.settings.cleanupEnabled && cleanup == .available },
                        set: { app.settings.cleanupEnabled = $0 })
                )
                .disabled(cleanup != .available)
            } footer: {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text(
                        "Removes filler words, fixes punctuation and sets paragraphs, without changing what you said."
                    )
                    CleanupAvailabilityNote(availability: cleanup)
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
                Button("Release speech model now") { app.engines.releaseWhenIdle() }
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

private struct ModelSettings: View {
    let app: AppModel

    var body: some View {
        Form {
            Section("Transcription") {
                Picker("Speech model", selection: Bindable(app.settings).transcriptionModelID) {
                    ForEach(ModelCatalog.all) { model in
                        Text(model.displayName).tag(model.id)
                    }
                }
                .disabled(app.dictation.state.isBusy || app.preparingModel)
                Text(
                    "Download the selected model before dictating. Only one speech model is kept in memory."
                )
                .font(.caption).foregroundStyle(.secondary)
                ForEach(ModelCatalog.all) { model in
                    ModelRow(model: model, library: app.library, network: app.network)
                        .disabled(app.dictation.state.isBusy || app.preparingModel)
                    if model.id.hasPrefix("openai_whisper-") {
                        Text("OpenAI Whisper · CoreML conversion by Argmax")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .task { await app.library.refresh() }
        .onChange(of: app.settings.transcriptionModelID) { app.engines.releaseWhenIdle() }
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
                        Text("Text — one file per result").tag(TranscriptFileFormat.text)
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
