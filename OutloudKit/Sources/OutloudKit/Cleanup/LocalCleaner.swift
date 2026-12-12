import Foundation

/// One turn of the conversation a local cleanup model continues.
public struct ChatTurn: Equatable, Sendable {
    public enum Role: Sendable { case system, user, assistant }

    public let role: Role
    public let content: String

    public init(_ role: Role, _ content: String) {
        self.role = role
        self.content = content
    }
}

/// A language model that Outloud runs itself and that answers a conversation with greedy
/// sampling (ADR 0043). The MLX implementation lives in `OutloudMLX`, so that this package and its
/// tests do not link it.
public protocol TextGenerating: Sendable {
    func generate(_ turns: [ChatTurn]) async throws -> String
}

/// Cleans up with a model Outloud runs itself (ADR 0043): the same prompt, the same worked
/// examples as earlier turns, the same limit and timeout as `AppleCleaner`.
///
/// The model is fetched through `generator` when a text arrives; the host that made the cleaner
/// started loading it at the start of the recording, so that it is ready when the user stops.
public struct LocalCleaner: Cleaning {
    private let context: CleanupContext
    private let timeout: Duration
    private let prompt: String
    private let generator: @Sendable () async throws -> any TextGenerating

    public init(
        timeout: Duration = .seconds(20), context: CleanupContext = .empty,
        prompt: String = CleanupPrompt.system,
        generator: @escaping @Sendable () async throws -> any TextGenerating
    ) {
        self.timeout = timeout
        self.context = context
        self.prompt = prompt
        self.generator = generator
    }

    public func clean(_ transcript: String) async throws -> String {
        try await clean(transcript, spellings: [], context: context)
    }

    public func clean(_ transcript: String, spellings: [String]) async throws -> String {
        try await clean(transcript, spellings: spellings, context: context)
    }

    public func clean(_ transcript: String, spellings: [String], context: CleanupContext)
        async throws -> String
    {
        guard transcript.count <= AppleCleaner.maximumCharacters else {
            throw CleanerError.tooLong
        }
        let turns = Self.turns(
            for: CleanupPrompt.userMessage(for: transcript, spellings: spellings, context: context),
            prompt: prompt)
        let generator = self.generator
        return try await AppleCleaner.withDeadline(timeout) {
            do {
                return try await generator().generate(turns)
            } catch {
                throw CleanerError.refused("generationFailed")
            }
        }
    }

    /// The instructions, the worked examples as earlier turns, then the text: a model follows
    /// demonstrated turns more reliably than examples listed in the instructions
    /// (`plans/APPLE_CLEANUP.md` §"Status"). A prompt the user edited has no examples, as with
    /// `AppleCleaner`.
    static func turns(for message: String, prompt: String) -> [ChatTurn] {
        let effective = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard effective.isEmpty || prompt == CleanupPrompt.system else {
            return [ChatTurn(.system, prompt), ChatTurn(.user, message)]
        }
        var turns = [ChatTurn(.system, CleanupPrompt.system)]
        for example in CleanupPrompt.examples {
            turns.append(ChatTurn(.user, CleanupPrompt.userMessage(for: example.transcript)))
            turns.append(ChatTurn(.assistant, example.cleaned))
        }
        turns.append(ChatTurn(.user, message))
        return turns
    }
}
