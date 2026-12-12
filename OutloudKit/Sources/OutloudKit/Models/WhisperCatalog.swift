import Foundation

/// Pinned official Argmax CoreML conversions, with tokenizers from the original OpenAI repos.
/// The bundled manifest contains only compiled inference assets and their verified hashes.
enum WhisperCatalog {
    private struct Manifest: Decodable {
        let repository: String
        let revision: String
        let models: [Model]
    }
    private struct Model: Decodable {
        let id: String
        let name: String
        let englishOnly: Bool
        let files: [File]
    }
    private struct File: Decodable {
        let path: String
        let size: Int64
        let sha256: String?
        let gitBlob: String?
        let source: ModelFile.Source?
    }
    static let models: [ModelDescriptor] = {
        // A missing or malformed build resource is a packaging defect, not an empty catalogue.
        let url = Bundle.module.url(forResource: "WhisperModels", withExtension: "json")!
        let manifest = try! JSONDecoder().decode(Manifest.self, from: Data(contentsOf: url))
        return manifest.models.map { model in
            ModelDescriptor(
                id: model.id, displayName: model.name, repository: manifest.repository,
                revision: manifest.revision,
                files: model.files.map { file in
                    ModelFile(
                        source: file.source, path: file.path, size: file.size,
                        hash: file.sha256.map(ModelFile.Hash.sha256) ?? .gitBlob(file.gitBlob!))
                }, languages: model.englishOnly ? ["en"] : ["multilingual"],
                attribution: "OpenAI Whisper · CoreML conversion by Argmax (MIT)")
        }
    }()
}
