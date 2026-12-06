import Foundation
@preconcurrency import WhisperKit

/// A single locally verified Whisper model. ModelStore owns all downloads and hashes.
public actor WhisperTranscriber: Transcribing {
    private let pipeline: WhisperKit

    private init(pipeline: WhisperKit) { self.pipeline = pipeline }

    public static func load(from folder: URL) async throws -> WhisperTranscriber {
        let tokenizer = try await LocalWhisperTokenizer.load(from: folder)
        let pipeline = try await WhisperKit(
            WhisperKitConfig(
                modelFolder: folder.path, verbose: false,
                prewarm: false, load: false, download: false))
        // Inject the parsed verified tokenizer before loading. This bypasses the SDK's cache
        // search and network fallback completely, including malformed higher-priority caches.
        pipeline.tokenizer = tokenizer
        try await pipeline.loadModels()
        guard let logits = pipeline.textDecoder.logitsSize else {
            throw ModelStoreError.notInstalled
        }
        pipeline.textDecoder.isModelMultilingual = logits != 51864
        return WhisperTranscriber(pipeline: pipeline)
    }

    public func transcribe(_ samples: [Float]) async throws -> String {
        let results = try await pipeline.transcribe(
            audioArray: samples,
            decodeOptions: DecodingOptions(
                skipSpecialTokens: true,
                withoutTimestamps: true, wordTimestamps: false))
        return results.map(\.text).joined(separator: " ").trimmingCharacters(
            in: .whitespacesAndNewlines)
    }
}

/// Minimal adapter to WhisperKit's public tokenizer protocol. Tokenisation itself stays in the
/// SDK; this adapter gives it verified local assets without the SDK's implicit downloader.
struct LocalWhisperTokenizer: WhisperTokenizer {
    private let tokenizer: TokenizerWrapper
    let specialTokens: SpecialTokens
    let allLanguageTokens: Set<Int>

    static func load(from folder: URL) async throws -> LocalWhisperTokenizer {
        let tokenizer = try await AutoTokenizerWrapper.from(modelFolder: folder)
        return try LocalWhisperTokenizer(tokenizer: tokenizer)
    }

    private init(tokenizer: TokenizerWrapper) throws {
        func token(_ text: String) throws -> Int {
            guard let value = tokenizer.convertTokenToId(text) else {
                throw ModelStoreError.notInstalled
            }
            return value
        }
        let english = try token("<|en|>")
        let translate = try token("<|translate|>")
        guard english < translate, translate - english <= 200 else {
            throw ModelStoreError.notInstalled
        }
        specialTokens = try SpecialTokens(
            endToken: token("<|endoftext|>"), englishToken: english,
            noSpeechToken: token("<|nospeech|>"), noTimestampsToken: token("<|notimestamps|>"),
            specialTokenBegin: token("<|endoftext|>"),
            startOfPreviousToken: token("<|startofprev|>"),
            startOfTranscriptToken: token("<|startoftranscript|>"),
            timeTokenBegin: token("<|0.00|>"),
            transcribeToken: token("<|transcribe|>"), translateToken: translate,
            whitespaceToken: 220)
        self.tokenizer = tokenizer
        allLanguageTokens = Set(english..<translate)
    }

    func encode(text: String) -> [Int] { tokenizer.encode(text: text) }
    func decode(tokens: [Int]) -> String { tokenizer.decode(tokens: tokens) }
    func convertTokenToId(_ token: String) -> Int? { tokenizer.convertTokenToId(token) }
    func convertIdToToken(_ id: Int) -> String? { tokenizer.convertIdToToken(id) }

    func splitToWordTokens(tokenIds: [Int]) -> (words: [String], wordTokens: [[Int]]) {
        // This app requests text only, with word timestamps explicitly disabled. Retain the
        // whole span if an SDK caller asks for a split; no alignment data is exposed by this app.
        ([decode(tokens: tokenIds)], [tokenIds])
    }
}
