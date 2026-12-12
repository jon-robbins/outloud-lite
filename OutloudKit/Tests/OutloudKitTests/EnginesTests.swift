import Testing

@testable import OutloudKit

@MainActor
struct EnginesTests {
    private struct Stub: Transcribing {
        func transcribe(_ samples: [Float]) async throws -> String { "fixture" }
    }

    @Test func preloadingAResidentModelDoesNotReloadIt() async throws {
        var loads = 0
        let engines = Engines { _ in
            loads += 1
            return Stub()
        }
        await engines.preload(ModelCatalog.parakeetV3)
        await engines.preload(ModelCatalog.parakeetV3)
        _ = try await engines.transcriber(for: ModelCatalog.parakeetV3)
        #expect(loads == 1)
        engines.releaseWhenIdle()
        await engines.preload(ModelCatalog.parakeetV3)
        #expect(loads == 2)
    }

    @Test func activeUsePreventsManualRelease() async throws {
        var loads = 0
        let engines = Engines { _ in
            loads += 1
            return Stub()
        }
        engines.beginUse(ModelCatalog.parakeetV3)
        _ = try await engines.transcriber(for: ModelCatalog.parakeetV3)
        engines.releaseWhenIdle()
        _ = try await engines.transcriber(for: ModelCatalog.parakeetV3)
        #expect(loads == 1)
        engines.endUse()
        engines.releaseWhenIdle()
        _ = try await engines.transcriber(for: ModelCatalog.parakeetV3)
        #expect(loads == 2)
    }
}
