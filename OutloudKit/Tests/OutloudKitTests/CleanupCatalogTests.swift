import Testing

@testable import OutloudKit

struct CleanupCatalogTests {
    @Test func offersTheThreeQwenModelsSmallestFirst() {
        #expect(
            ModelCatalog.cleanup.map(\.displayName) == ["Qwen3 0.6B", "Qwen3 1.7B", "Qwen3 4B"])
        #expect(ModelCatalog.cleanup.allSatisfy { $0.kind == .cleanup })
        let sizes = ModelCatalog.cleanup.map(\.totalSize)
        #expect(sizes == sizes.sorted())
    }

    @Test func everyModelIsPinnedToACommitAndHashesEveryFile() {
        for model in ModelCatalog.cleanup {
            #expect(model.revision.count == 40, "\(model.id) is not pinned to a commit")
            #expect(model.files.contains { $0.path == "model.safetensors" })
            #expect(model.files.contains { $0.path == "tokenizer.json" })
            #expect(model.files.contains { $0.path == "config.json" })
            for file in model.files {
                switch file.hash {
                case .sha256(let value): #expect(value.count == 64, "\(file.path)")
                case .gitBlob(let value): #expect(value.count == 40, "\(file.path)")
                }
            }
        }
    }

    @Test func theDefaultIsInTheCatalogueAndTheModelsAreDownloadable() {
        #expect(ModelCatalog.cleanup.contains(ModelCatalog.defaultCleanup))
        for model in ModelCatalog.cleanup {
            #expect(ModelCatalog.model(id: model.id) == model)
        }
        #expect(!ModelCatalog.all.contains { $0.kind == .cleanup })
    }

    @Test func theIdsAreUniqueAcrossAllModels() {
        let ids = ModelCatalog.downloadable.map(\.id)
        #expect(Set(ids).count == ids.count)
    }
}
