import Foundation

/// Holds the local cleanup model that is loaded, and releases it after an hour without use, as
/// `Engines` does the transcription model (ADR 0041, ADR 0043).
///
/// Making a cleaner starts loading the model, so that it is ready when the recording ends. A
/// text takes seconds at most, far under the idle hour, so a use marks the moment and nothing
/// has to count the dictations in flight.
@MainActor
public final class LocalCleaners {
    static let idleInterval = Duration.seconds(ModelResidency.idleInterval)

    private let loader: @Sendable (ModelDescriptor) async throws -> any TextGenerating
    private let clock: @MainActor () -> ContinuousClock.Instant
    private var loaded: (id: String, task: Task<any TextGenerating, Error>)?
    private var lastUse: ContinuousClock.Instant
    private var idleTask: Task<Void, Never>?

    /// - Parameter loader: Loads the model from its verified folder.
    public convenience init(
        loader: @escaping @Sendable (ModelDescriptor) async throws -> any TextGenerating
    ) {
        self.init(loader: loader, clock: { .now })
    }

    init(
        loader: @escaping @Sendable (ModelDescriptor) async throws -> any TextGenerating,
        clock: @escaping @MainActor () -> ContinuousClock.Instant
    ) {
        self.loader = loader
        self.clock = clock
        lastUse = clock()
    }

    /// A cleaner for `model`; the model starts loading now.
    public func cleaner(
        for model: ModelDescriptor, prompt: String, context: CleanupContext = .empty
    ) -> LocalCleaner {
        _ = generator(for: model)
        return LocalCleaner(context: context, prompt: prompt) { [self] in
            try await generator(for: model).value
        }
    }

    /// Whether a model is in memory or loading.
    public var isLoaded: Bool { loaded != nil }

    private func generator(for model: ModelDescriptor) -> Task<any TextGenerating, Error> {
        lastUse = clock()
        scheduleRelease()
        if let loaded, loaded.id == model.id { return loaded.task }
        let loader = self.loader
        let task = Task { try await loader(model) }
        loaded = (model.id, task)
        return task
    }

    /// Drops a model that was deleted, or any model at the user's request.
    public func unload(_ model: ModelDescriptor? = nil) {
        guard model == nil || loaded?.id == model?.id else { return }
        loaded?.task.cancel()
        loaded = nil
        idleTask?.cancel()
    }

    /// Releases the model when it has been idle for the interval, and says whether it did.
    @discardableResult
    func releaseIfIdle() -> Bool {
        guard loaded != nil, lastUse.duration(to: clock()) >= Self.idleInterval else {
            return false
        }
        unload()
        return true
    }

    private func scheduleRelease() {
        idleTask?.cancel()
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: Self.idleInterval)
            guard !Task.isCancelled else { return }
            self?.releaseIfIdle()
        }
    }
}
