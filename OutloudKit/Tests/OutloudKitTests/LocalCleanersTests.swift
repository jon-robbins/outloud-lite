import Foundation
import Testing

@testable import OutloudKit

private actor Loads {
    private(set) var ids: [String] = []
    func record(_ id: String) { ids.append(id) }
}

private struct Echo: TextGenerating {
    func generate(_ turns: [ChatTurn]) async throws -> String { "ok" }
}

@MainActor
private final class TestClock {
    var now = ContinuousClock.now
}

@MainActor
struct LocalCleanersTests {
    private func make(_ loads: Loads, _ clock: TestClock) -> LocalCleaners {
        LocalCleaners(
            loader: { model in
                await loads.record(model.id)
                return Echo()
            }, clock: { clock.now })
    }

    @Test func twoCleanersForOneModelLoadItOnce() async throws {
        let loads = Loads()
        let host = make(loads, TestClock())
        let model = ModelCatalog.defaultCleanup
        let first = host.cleaner(for: model, prompt: CleanupPrompt.system)
        let second = host.cleaner(for: model, prompt: CleanupPrompt.system)
        #expect(try await first.clean("a") == "ok")
        #expect(try await second.clean("b") == "ok")
        #expect(await loads.ids == [model.id])
    }

    @Test func aDifferentModelReplacesTheLoadedOne() async throws {
        let loads = Loads()
        let host = make(loads, TestClock())
        _ = try await host.cleaner(for: ModelCatalog.cleanup[0], prompt: "p").clean("a")
        _ = try await host.cleaner(for: ModelCatalog.cleanup[1], prompt: "p").clean("a")
        #expect(await loads.ids == [ModelCatalog.cleanup[0].id, ModelCatalog.cleanup[1].id])
    }

    @Test func releasesAfterAnHourWithoutUseAndNotBefore() async throws {
        let clock = TestClock()
        let host = make(Loads(), clock)
        _ = try await host.cleaner(for: ModelCatalog.defaultCleanup, prompt: "p").clean("a")
        #expect(host.isLoaded)

        clock.now = clock.now.advanced(by: .seconds(3599))
        #expect(!host.releaseIfIdle())
        #expect(host.isLoaded)

        clock.now = clock.now.advanced(by: .seconds(2))
        #expect(host.releaseIfIdle())
        #expect(!host.isLoaded)
    }

    @Test func aUseRestartsTheHour() async throws {
        let clock = TestClock()
        let host = make(Loads(), clock)
        let model = ModelCatalog.defaultCleanup
        _ = host.cleaner(for: model, prompt: "p")
        clock.now = clock.now.advanced(by: .seconds(3000))
        _ = host.cleaner(for: model, prompt: "p")
        clock.now = clock.now.advanced(by: .seconds(3000))
        #expect(!host.releaseIfIdle())
        #expect(host.isLoaded)
    }

    @Test func deletingTheModelReleasesItButAnotherDeletionDoesNot() {
        let host = make(Loads(), TestClock())
        _ = host.cleaner(for: ModelCatalog.cleanup[1], prompt: "p")
        host.unload(ModelCatalog.cleanup[2])
        #expect(host.isLoaded)
        host.unload(ModelCatalog.cleanup[1])
        #expect(!host.isLoaded)
    }
}
