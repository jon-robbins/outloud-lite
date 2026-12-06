import Foundation
import Testing

@testable import OutloudKit

@MainActor
struct DictationControlsTests {
    @Test func persistsPromptAndExportSettingsWithoutOverwritingTimingFingerprint() throws {
        let name = "DictationControlsTests-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("timing-fingerprint", forKey: "cleanupPrompt")
        let settings = OutloudSettings(defaults: defaults)
        #expect(settings.cleanupPrompt == CleanupPrompt.system)
        #expect(settings.transcriptExport == nil)
        #expect(settings.transcriptFileFormat == .jsonl)
        settings.cleanupPrompt = "Fix punctuation; preserve wording."
        settings.transcriptFolderPath = "/tmp/transcripts"
        settings.transcriptFileFormat = .text
        let restored = OutloudSettings(defaults: defaults)
        #expect(restored.cleanupPrompt == settings.cleanupPrompt)
        #expect(restored.transcriptExport?.folder.path == "/tmp/transcripts")
        #expect(restored.transcriptFileFormat == .text)
        #expect(defaults.string(forKey: "cleanupPrompt") == "timing-fingerprint")
    }

    @Test func whisperVariantsHavePinnedLocalAssetsAndOfficialTokenizerSources() throws {
        let models = ModelCatalog.all.filter { $0.id.hasPrefix("openai_whisper-") }
        #expect(models.count == 6)
        #expect(Set(models.map(\.id)).count == 6)
        for model in models {
            #expect(model.revision.count == 40)
            #expect(model.repository == "argmaxinc/whisperkit-coreml")
            #expect(!model.files.isEmpty)
            #expect(model.files.allSatisfy { $0.path.hasPrefix(model.id + "/") && $0.size > 0 })
            #expect(model.files.allSatisfy { !$0.path.contains(".mlpackage") })
            let tokenizers = model.files.filter { $0.source != nil }
            #expect(tokenizers.count == 2)
            for file in tokenizers {
                let source = try #require(file.source)
                #expect(source.repository.hasPrefix("openai/whisper-"))
                #expect(source.revision.count == 40)
                let cache = HubCache(root: URL(fileURLWithPath: "/tmp/cache"))
                #expect(
                    cache.downloadURL(file, of: model).absoluteString
                        == "https://huggingface.co/\(source.repository)/resolve/\(source.revision)/\(source.path)"
                )
            }
            #expect(model.id.hasSuffix(".en") == (model.languages == ["en"]))
        }
    }
}
