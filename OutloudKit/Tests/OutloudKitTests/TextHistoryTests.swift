import Foundation
import SQLite3
import Testing

@testable import OutloudKit

struct TextHistoryTests {
    @Test func storesTextWithoutAudioAndPagesAcrossRestart() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "TextHistory-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HistoryStore(folder: folder, textOnly: true)
        for index in 0..<125 {
            try await store.add(
                transcript: "entry \(index)", cleaned: "Clean \(index)", audio: [0, 1],
                at: Date(timeIntervalSince1970: Double(index)), period: .unlimited)
        }
        let first = try await store.search()
        let second = try await store.search(offset: 50)
        #expect(first.count == 50)
        #expect(second.count == 50)
        #expect(Set(first.map(\.id)).isDisjoint(with: second.map(\.id)))
        #expect(first.first?.transcript == "entry 124")
        #expect(first.allSatisfy { !$0.hasAudio })
        let reopened = HistoryStore(folder: folder, textOnly: true)
        #expect(try await reopened.search() == first)
        #expect(try await reopened.search(query: "Clean 124").count == 1)
        #expect(try await reopened.search(query: "' OR 1=1 --").isEmpty)
        try await reopened.delete(first[0].id)
        #expect(try await reopened.search().first?.transcript == "entry 123")
        try await reopened.deleteAll()
        #expect(try await reopened.search().isEmpty)
        #expect(
            try FileManager.default.contentsOfDirectory(atPath: folder.path).allSatisfy {
                !$0.hasSuffix(".wav")
            })
    }

    @Test func corruptDatabaseIsPreservedAndReported() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "CorruptHistory-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "history.sqlite")
        let corrupt = Data("invalid database".utf8)
        try corrupt.write(to: file)
        let store = HistoryStore(folder: folder, textOnly: true)
        await #expect(throws: (any Error).self) {
            try await store.add(
                transcript: "new", cleaned: nil, audio: nil, at: Date(), period: .unlimited)
        }
        #expect(try Data(contentsOf: file) == corrupt)
    }

    @Test func retentionDeletesExpiredText() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "RetentionHistory-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HistoryStore(folder: folder, textOnly: true)
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        try await store.add(
            transcript: "old", cleaned: nil, audio: nil, at: date, period: .unlimited)
        try await store.add(
            transcript: "new", cleaned: nil, audio: nil, at: date.addingTimeInterval(86000),
            period: .unlimited)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        try await store.removeExpired(
            now: date.addingTimeInterval(86400), period: .oneDay, calendar: calendar)
        #expect(try await store.search().map(\.transcript) == ["new"])
    }
}

@MainActor
struct VisibleHistoryTests {
    @Test func refreshAfterInsertionPreventsDuplicatePagesAndExpiryClearsVisibleText() async throws
    {
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "VisibleHistory-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = UserDefaults(suiteName: "VisibleHistoryTests-\(UUID())")!
        let settings = OutloudSettings(defaults: defaults)
        settings.retentionPeriod = .unlimited
        let store = HistoryStore(folder: folder, textOnly: true)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        for index in 0..<55 {
            try await store.add(
                transcript: "entry \(index)", cleaned: nil, audio: nil, at: start,
                period: .unlimited, modelID: "parakeet-v3", cleanupStatus: "failed")
        }
        let model = HistoryModel(store: store, settings: settings)
        model.isVisible = true
        await model.refresh(now: start)
        try await store.add(
            transcript: "new", cleaned: nil, audio: nil, at: start.addingTimeInterval(1),
            period: .unlimited, modelID: "parakeet-v3", cleanupStatus: "unavailable")
        await model.refresh(now: start)
        await model.loadMore()
        #expect(model.entries.count == 56)
        #expect(Set(model.entries.map(\.id)).count == 56)
        #expect(model.entries.first?.cleanupStatus == "unavailable")
        let old = try #require(model.entries.last)
        #expect(DictationOutcome(entry: old).cleanup == .failed)
        model.query = "absent"
        await model.refresh(now: start)
        #expect(model.entries.isEmpty)
        await model.deleteAll()
        #expect(try await store.search().isEmpty)
        try await store.add(
            transcript: "expired", cleaned: nil, audio: nil, at: start, period: .unlimited)
        model.query = ""
        await model.refresh(now: start)
        settings.retentionPeriod = .oneDay
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        await model.expire(at: start.addingTimeInterval(86400), calendar: calendar)
        #expect(model.entries.isEmpty)
        model.close()
    }
}

struct CalendarHistoryTests {
    @Test func threeMonthsExpiresClampedMonthEndDates() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "MonthHistory-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HistoryStore(folder: folder, textOnly: true)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let created = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 10))!
        let expired = calendar.date(from: DateComponents(year: 2027, month: 2, day: 28, hour: 10))!
        try await store.add(
            transcript: "month-end", cleaned: nil, audio: nil, at: created, period: .unlimited)
        try await store.removeExpired(
            now: expired.addingTimeInterval(-1), period: .threeMonths, calendar: calendar)
        #expect(try await store.search().count == 1)
        try await store.removeExpired(now: expired, period: .threeMonths, calendar: calendar)
        #expect(try await store.search().isEmpty)
    }
}

struct HistoryMigrationTests {
    @Test func upgradesVersionOneWithoutLosingText() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "MigrationHistory-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var connection: OpaquePointer?
        #expect(
            sqlite3_open(folder.appending(path: "history.sqlite").path, &connection) == SQLITE_OK)
        #expect(
            sqlite3_exec(
                connection,
                "CREATE TABLE history(id TEXT PRIMARY KEY, created REAL NOT NULL, transcript TEXT NOT NULL, cleaned TEXT); PRAGMA user_version=1; INSERT INTO history VALUES ('00000000-0000-0000-0000-000000000001', 0, 'legacy', NULL)",
                nil, nil, nil) == SQLITE_OK)
        sqlite3_close(connection)
        let store = HistoryStore(folder: folder, textOnly: true)
        let old = try #require(try await store.search().first)
        #expect(old.transcript == "legacy")
        #expect(old.modelID == nil)
        try await store.add(
            transcript: "new", cleaned: nil, audio: nil, at: Date(), period: .unlimited,
            modelID: "parakeet-v3", cleanupStatus: "failed")
        let reopened = HistoryStore(folder: folder, textOnly: true)
        #expect(try await reopened.search().first?.cleanupStatus == "failed")
        #expect(try await reopened.search().count == 2)
    }
}
