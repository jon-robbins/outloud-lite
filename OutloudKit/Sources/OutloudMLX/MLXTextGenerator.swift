import Foundation
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import OutloudKit
import Tokenizers

/// Runs a cleanup model from its verified folder with MLX (ADR 0043). The folder is the only
/// input: nothing here reaches the network.
public struct MLXTextGenerator: TextGenerating {
    /// The answer is at most a little longer than the text it cleans, which is at most 4000
    /// characters (`AppleCleaner.maximumCharacters`); this bounds a model that does not stop.
    private static let maximumTokens = 2048

    private let container: ModelContainer

    public static func load(from folder: URL) async throws -> MLXTextGenerator {
        MLXTextGenerator(
            container: try await loadModelContainer(
                from: folder, using: #huggingFaceTokenizerLoader()))
    }

    public func generate(_ turns: [ChatTurn]) async throws -> String {
        let messages = turns.map { turn -> Chat.Message in
            switch turn.role {
            case .system: .system(turn.content)
            case .user: .user(turn.content)
            case .assistant: .assistant(turn.content)
            }
        }
        // Qwen3 reasons before it answers unless its template is told not to.
        let input = try await container.prepare(
            input: UserInput(chat: messages, additionalContext: ["enable_thinking": false]))
        let stream = try await container.generate(
            input: input,
            parameters: GenerateParameters(maxTokens: Self.maximumTokens, temperature: 0))
        var answer = ""
        for await event in stream {
            if case .chunk(let text) = event { answer += text }
        }
        return answer
    }
}
