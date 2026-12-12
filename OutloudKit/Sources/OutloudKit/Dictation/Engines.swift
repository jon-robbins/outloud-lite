import Foundation

/// Retains the transcription model for an hour between uses. The cleanup needs no loading: it
/// runs on Apple's on-device model (ADR 0019).
///
/// Loading takes a moment — a fraction of a second on an M1 Pro (`plans/FIRST_VERSION.md`
/// §"Status") — so the apps load it ahead of the first dictation.
@MainActor
public final class Engines {
    private var residency = ModelResidency()
    private var idleTask: Task<Void, Never>?
    private var generation = 0
    private let loader: @MainActor (ModelDescriptor) async throws -> any Transcribing
    private var transcriber: (id: String, engine: any Transcribing)?
    private var loading: [String: Task<Void, Error>] = [:]

    public init(store: ModelStore) {
        loader = { model in
            let folder = try await store.verifiedFolder(of: model)
            if model.id.hasPrefix("openai_whisper-") {
                return try await WhisperTranscriber.load(
                    from: folder.appendingPathComponent(model.id))
            }
            return try await ParakeetTranscriber.load(from: folder)
        }
    }

    init(loader: @escaping @MainActor (ModelDescriptor) async throws -> any Transcribing) {
        self.loader = loader
    }

    public func transcriber(for model: ModelDescriptor) async throws -> any Transcribing {
        if let transcriber, transcriber.id == model.id { return transcriber.engine }
        try await load(model)
        guard let transcriber, transcriber.id == model.id else {
            throw ModelStoreError.notInstalled
        }
        return transcriber.engine
    }

    /// Loads a model ahead of its first use. Errors are left for the first use to report.
    public func preload(_ model: ModelDescriptor) async {
        _ = try? await transcriber(for: model)
    }

    public func beginUse(_ model: ModelDescriptor) {
        residency.beginUse()
        idleTask?.cancel()
        Task { await preload(model) }
    }

    public func endUse() {
        guard residency.uses > 0 else { return }
        residency.endUse(at: .now)
        guard residency.uses == 0 else { return }
        idleTask?.cancel()
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(ModelResidency.idleInterval))
            guard !Task.isCancelled, let self else { return }
            if self.residency.shouldUnload(at: .now) { self.releaseWhenIdle() }
        }
    }

    public func releaseWhenIdle() {
        guard residency.uses == 0 else { return }
        generation += 1
        for task in loading.values { task.cancel() }
        transcriber = nil
        idleTask?.cancel()
    }

    public func unload(_ model: ModelDescriptor) {
        generation += 1
        loading[model.id]?.cancel()
        if transcriber?.id == model.id { transcriber = nil }
    }

    private func load(_ model: ModelDescriptor) async throws {
        if let task = loading[model.id] { return try await task.value }
        transcriber = nil
        let current = generation
        let task = Task { @MainActor in
            let engine = try await loader(model)
            try Task.checkCancellation()
            guard current == generation else { throw CancellationError() }
            transcriber = (model.id, engine)
        }
        loading[model.id] = task
        defer { loading[model.id] = nil }
        try await task.value
    }
}
