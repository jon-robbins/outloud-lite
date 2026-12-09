import Foundation
import Testing

@testable import OutloudKit

/// Answers with a fixed text and keeps what it was asked.
private final class Recorder: TextGenerating, @unchecked Sendable {
    private let lock = NSLock()
    private var asked: [[ChatTurn]] = []
    let answer: String
    let delay: Duration

    init(answer: String = "Cleaned.", delay: Duration = .zero) {
        self.answer = answer
        self.delay = delay
    }

    var turns: [[ChatTurn]] { lock.withLock { asked } }

    func generate(_ turns: [ChatTurn]) async throws -> String {
        lock.withLock { asked.append(turns) }
        try await Task.sleep(for: delay)
        return answer
    }
}

private struct Broken: TextGenerating {
    func generate(_ turns: [ChatTurn]) async throws -> String { throw ModelStoreError.notInstalled }
}

struct LocalCleanerTests {
    @Test func askWithTheSystemPromptTheExamplesAndTheFramedText() async throws {
        let recorder = Recorder()
        let cleaner = LocalCleaner { recorder }
        let answer = try await cleaner.clean("so um hello", spellings: ["Nowack"])

        #expect(answer == "Cleaned.")
        let turns = try #require(recorder.turns.first)
        #expect(turns.first == ChatTurn(.system, CleanupPrompt.system))
        #expect(turns.count == 2 + 2 * CleanupPrompt.examples.count)
        #expect(turns.last?.role == .user)
        #expect(turns.last?.content.contains("<USER-INPUT>\nso um hello\n</USER-INPUT>") == true)
        #expect(turns.last?.content.contains("Nowack") == true)
    }

    @Test func anEditedPromptHasNoExamples() async throws {
        let recorder = Recorder()
        let cleaner = LocalCleaner(prompt: "Fix commas only.") { recorder }
        _ = try await cleaner.clean("a b")
        let turns = try #require(recorder.turns.first)
        #expect(turns.map(\.role) == [.system, .user])
        #expect(turns[0].content == "Fix commas only.")
    }

    @Test func aTranscriptTooLongForTheModelIsRefusedWithoutAsking() async {
        let recorder = Recorder()
        let cleaner = LocalCleaner { recorder }
        let long = String(repeating: "a", count: AppleCleaner.maximumCharacters + 1)
        await #expect(throws: CleanerError.tooLong) { try await cleaner.clean(long) }
        #expect(recorder.turns.isEmpty)
    }

    @Test func aSlowModelTimesOut() async {
        let cleaner = LocalCleaner(timeout: .milliseconds(50)) {
            Recorder(delay: .seconds(5))
        }
        await #expect(throws: CleanerError.timedOut) { try await cleaner.clean("hello") }
    }

    @Test func aFailureNamesTheReasonOnlyNeverTheText() async {
        let cleaner = LocalCleaner { Broken() }
        await #expect(throws: CleanerError.refused("generationFailed")) {
            try await cleaner.clean("secret words")
        }
    }
}
