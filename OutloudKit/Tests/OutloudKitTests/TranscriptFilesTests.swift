import Darwin
import Foundation
import Testing

@testable import OutloudKit

struct TranscriptFilesTests {
    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func entry(_ text: String = "Raw.") -> HistoryEntry {
        HistoryEntry(
            createdAt: Date(timeIntervalSince1970: 1_700_000_000), transcript: text,
            cleaned: "Cleaned.\nSecond line.", hasAudio: false, modelID: "test",
            cleanupStatus: "cleaned")
    }

    @Test func appendsStructuredRecordsAndRepairsIncompleteTail() async throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HistoryStore(folder: folder.appendingPathComponent("history"), textOnly: true)
        let configuration = TranscriptExportConfiguration(folder: folder)
        let first = entry("Raw.\nA second line with \"quotes\".")
        try await store.export(first, to: configuration)
        let url = try #require(
            FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .first)
        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("{\"interrupted\":".utf8))
        try handle.close()
        let second = entry("Next.")
        try await store.export(second, to: configuration)
        let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        #expect(lines.count == 2)
        #expect(try decoder.decode(HistoryEntry.self, from: Data(lines[0].utf8)) == first)
        #expect(try decoder.decode(HistoryEntry.self, from: Data(lines[1].utf8)) == second)
    }

    @Test func preservesValidTailWithoutNewlineAndFailsPromptlyWhenLocked() async throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HistoryStore(folder: folder.appendingPathComponent("history"), textOnly: true)
        let configuration = TranscriptExportConfiguration(folder: folder)
        try await store.export(entry(), to: configuration)
        let url = try #require(
            FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .first)
        var data = try Data(contentsOf: url)
        data.removeLast()
        try data.write(to: url)
        try await store.export(entry("Second."), to: configuration)
        #expect(try String(contentsOf: url, encoding: .utf8).split(separator: "\n").count == 2)
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        #expect(flock(handle.fileDescriptor, LOCK_EX | LOCK_NB) == 0)
        defer { _ = flock(handle.fileDescriptor, LOCK_UN) }
        await #expect(throws: (any Error).self) {
            try await store.export(entry("Locked."), to: configuration)
        }
        #expect(try String(contentsOf: url, encoding: .utf8).split(separator: "\n").count == 2)
    }

    @Test func textIsOneFilePerDayJSONIsPerResultAndBothIndependentOfHistory() async throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HistoryStore(folder: folder.appendingPathComponent("history"), textOnly: true)
        let saved = try #require(
            try await store.add(
                transcript: "Raw.", cleaned: "Cleaned.", audio: nil,
                at: Date(timeIntervalSince1970: 1_700_000_000), period: .unlimited))
        try await store.export(saved, to: .init(folder: folder, format: .text))
        try await store.export(saved, to: .init(folder: folder, format: .text))
        try await store.export(saved, to: .init(folder: folder, format: .json))
        try await store.deleteAll()
        let files = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)
        let text = try #require(files.first { $0.pathExtension == "txt" })
        #expect(try String(contentsOf: text, encoding: .utf8) == "Cleaned.\n\nCleaned.\n\n")
        let json = try #require(files.first { $0.pathExtension == "json" })
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        #expect(try decoder.decode(HistoryEntry.self, from: Data(contentsOf: json)) == saved)
        #expect(try await store.search().isEmpty)
    }

    @Test func exportFailurePreservesHistory() async throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HistoryStore(folder: folder, textOnly: true)
        let saved = try #require(
            try await store.add(
                transcript: "Kept.", cleaned: nil, audio: nil,
                at: Date(timeIntervalSince1970: 1_700_000_000), period: .unlimited))
        await #expect(throws: (any Error).self) {
            try await store.export(
                saved, to: .init(folder: folder.appendingPathComponent("missing")))
        }
        #expect(try await store.search() == [saved])
    }

    @Test func separatesPastedDictationsAndPreservesExistingWhitespace() {
        #expect(DictationOutcome(transcript: "Done.").pasteText == "Done. ")
        #expect(
            DictationOutcome(transcript: "Raw", cleanup: .cleaned("Clean.")).pasteText == "Clean. ")
        #expect(DictationOutcome(transcript: "Done. ").pasteText == "Done. ")
        #expect(DictationOutcome(transcript: "Done.\n").pasteText == "Done.\n")
        #expect(DictationOutcome(transcript: "").pasteText.isEmpty)
    }
}
