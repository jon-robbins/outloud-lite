import Foundation
import Testing

@testable import OutloudKit

@MainActor
struct OutloudSettingsTests {
    @Test func pausesPlaybackUnlessTheUserTurnedItOff() throws {
        let defaults = try #require(UserDefaults(suiteName: "OutloudSettingsTests-\(UUID())"))
        #expect(OutloudSettings(defaults: defaults).pausesPlayback)
        OutloudSettings(defaults: defaults).pausesPlayback = false
        #expect(!OutloudSettings(defaults: defaults).pausesPlayback)
    }

    @Test func submitsOnlyInTheAppsTheUserListed() throws {
        let defaults = try #require(UserDefaults(suiteName: "OutloudSettingsTests-\(UUID())"))
        let settings = OutloudSettings(defaults: defaults)
        #expect(settings.submitAfterPasteApps.isEmpty)
        #expect(!settings.submitsAfterPaste(in: "com.anthropic.claudefordesktop"))
        settings.submitAfterPasteApps = ["com.anthropic.claudefordesktop"]

        let reloaded = OutloudSettings(defaults: defaults)
        #expect(reloaded.submitsAfterPaste(in: "com.anthropic.claudefordesktop"))
        #expect(!reloaded.submitsAfterPaste(in: "com.apple.MobileSMS"))
        #expect(!reloaded.submitsAfterPaste(in: "com.anthropic"))
        #expect(!reloaded.submitsAfterPaste(in: ""))
        #expect(!reloaded.submitsAfterPaste(in: nil))
    }

    @Test func aNewInstallCleansUpWithQwen17B() throws {
        let defaults = try #require(UserDefaults(suiteName: "OutloudSettingsTests-\(UUID())"))
        let settings = OutloudSettings(defaults: defaults)
        #expect(settings.cleanupModelID == ModelCatalog.defaultCleanup.id)
        #expect(settings.localCleanupModel?.displayName == "Qwen3 1.7B")
    }

    @Test func anInstallFromBeforeTheChoiceKeepsAppleIntelligence() throws {
        let defaults = try #require(UserDefaults(suiteName: "OutloudSettingsTests-\(UUID())"))
        defaults.set(true, forKey: "hasCompletedSetup")
        let settings = OutloudSettings(defaults: defaults)
        #expect(settings.cleanupModelID == OutloudSettings.appleCleanupID)
        #expect(settings.localCleanupModel == nil)
    }

    @Test func theCleanupChoiceIsKeptAndAnUnknownOneFallsBack() throws {
        let defaults = try #require(UserDefaults(suiteName: "OutloudSettingsTests-\(UUID())"))
        OutloudSettings(defaults: defaults).cleanupModelID = ModelCatalog.cleanup[0].id
        #expect(OutloudSettings(defaults: defaults).cleanupModelID == ModelCatalog.cleanup[0].id)
        OutloudSettings(defaults: defaults).cleanupModelID = OutloudSettings.appleCleanupID
        #expect(OutloudSettings(defaults: defaults).localCleanupModel == nil)

        defaults.set("a-model-from-the-future", forKey: "cleanupModel")
        #expect(
            OutloudSettings(defaults: defaults).cleanupModelID == ModelCatalog.defaultCleanup.id)
    }
}
