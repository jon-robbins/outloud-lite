import Foundation
import SQLite3

/// HistoryStore's actor owns this connection and decodes one requested page at a time.
final class HistoryDatabase {
    private var connection: OpaquePointer?
    private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init(file: URL) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard
            sqlite3_open_v2(
                file.path, &connection,
                SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX, nil)
                == SQLITE_OK
        else {
            let error = failure()
            sqlite3_close(connection)
            connection = nil
            throw error
        }
        sqlite3_busy_timeout(connection, 1000)
        do {
            let versionStatement = try prepare("PRAGMA user_version")
            guard sqlite3_step(versionStatement) == SQLITE_ROW else {
                sqlite3_finalize(versionStatement)
                throw failure()
            }
            let version = sqlite3_column_int(versionStatement, 0)
            sqlite3_finalize(versionStatement)
            guard version <= 2 else { throw CocoaError(.fileReadUnsupportedScheme) }
            try execute("PRAGMA journal_mode=WAL")
            try execute("BEGIN IMMEDIATE")
            try execute(
                "CREATE TABLE IF NOT EXISTS history (id TEXT PRIMARY KEY, created REAL NOT NULL, transcript TEXT NOT NULL, cleaned TEXT)"
            )
            try execute(
                "CREATE INDEX IF NOT EXISTS history_created ON history(created DESC, id DESC)")
            if version < 2 {
                try execute("ALTER TABLE history ADD COLUMN model_id TEXT")
                try execute("ALTER TABLE history ADD COLUMN cleanup_status TEXT")
            }
            try execute("PRAGMA user_version=2")
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            sqlite3_close(connection)
            connection = nil
            throw error
        }
    }

    deinit { sqlite3_close(connection) }

    func insert(_ entry: HistoryEntry) throws {
        let statement = try prepare(
            "INSERT INTO history(id, created, transcript, cleaned, model_id, cleanup_status) VALUES (?, ?, ?, ?, ?, ?)"
        )
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_text(statement, 1, entry.id.uuidString, -1, transient)
        sqlite3_bind_double(statement, 2, entry.createdAt.timeIntervalSince1970)
        sqlite3_bind_text(statement, 3, entry.transcript, -1, transient)
        if let cleaned = entry.cleaned {
            sqlite3_bind_text(statement, 4, cleaned, -1, transient)
        } else {
            sqlite3_bind_null(statement, 4)
        }
        if let modelID = entry.modelID { sqlite3_bind_text(statement, 5, modelID, -1, transient) }
        if let status = entry.cleanupStatus {
            sqlite3_bind_text(statement, 6, status, -1, transient)
        }
        guard sqlite3_step(statement) == SQLITE_DONE else { throw failure() }
    }

    func page(query: String, limit: Int, offset: Int) throws -> [HistoryEntry] {
        let statement = try prepare(
            "SELECT id, created, transcript, cleaned, model_id, cleanup_status FROM history WHERE (? = '' OR instr(lower(transcript), lower(?)) > 0 OR instr(lower(coalesce(cleaned, '')), lower(?)) > 0) ORDER BY created DESC, id DESC LIMIT ? OFFSET ?"
        )
        defer { sqlite3_finalize(statement) }
        for index in 1...3 { sqlite3_bind_text(statement, Int32(index), query, -1, transient) }
        sqlite3_bind_int(statement, 4, Int32(max(1, min(200, limit))))
        sqlite3_bind_int64(statement, 5, Int64(max(0, offset)))
        var entries: [HistoryEntry] = []
        var result = sqlite3_step(statement)
        while result == SQLITE_ROW {
            guard let rawID = sqlite3_column_text(statement, 0),
                let id = UUID(uuidString: String(cString: rawID)),
                let transcript = sqlite3_column_text(statement, 2)
            else { throw CocoaError(.fileReadCorruptFile) }
            entries.append(
                HistoryEntry(
                    id: id,
                    createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 1)),
                    transcript: String(cString: transcript),
                    cleaned: sqlite3_column_text(statement, 3).map { String(cString: $0) },
                    hasAudio: false,
                    modelID: sqlite3_column_text(statement, 4).map { String(cString: $0) },
                    cleanupStatus: sqlite3_column_text(statement, 5).map { String(cString: $0) }))
            result = sqlite3_step(statement)
        }
        guard result == SQLITE_DONE else { throw failure() }
        return entries
    }

    func delete(_ id: UUID) throws {
        let statement = try prepare("DELETE FROM history WHERE id = ?")
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_text(statement, 1, id.uuidString, -1, transient)
        guard sqlite3_step(statement) == SQLITE_DONE else { throw failure() }
    }

    func deleteAll() throws { try execute("DELETE FROM history") }

    func prune(before cutoff: Date) throws {
        let statement = try prepare("DELETE FROM history WHERE created <= ?")
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_double(statement, 1, cutoff.timeIntervalSince1970)
        guard sqlite3_step(statement) == SQLITE_DONE else { throw failure() }
    }

    func pruneMonthlyCandidates(from start: Date, through end: Date, now: Date, calendar: Calendar)
        throws
    {
        var offset = 0
        while true {
            let statement = try prepare(
                "SELECT id, created FROM history WHERE created >= ? AND created < ? ORDER BY created, id LIMIT 200 OFFSET ?"
            )
            sqlite3_bind_double(statement, 1, start.timeIntervalSince1970)
            sqlite3_bind_double(statement, 2, end.timeIntervalSince1970)
            sqlite3_bind_int64(statement, 3, Int64(offset))
            var rows: [(UUID, Date)] = []
            var result = sqlite3_step(statement)
            while result == SQLITE_ROW {
                if let raw = sqlite3_column_text(statement, 0),
                    let id = UUID(uuidString: String(cString: raw))
                {
                    rows.append(
                        (id, Date(timeIntervalSince1970: sqlite3_column_double(statement, 1))))
                }
                result = sqlite3_step(statement)
            }
            sqlite3_finalize(statement)
            guard result == SQLITE_DONE else { throw failure() }
            guard !rows.isEmpty else { return }
            var kept = 0
            for (id, created) in rows {
                if let expiry = RetentionPeriod.threeMonths.expiry(
                    ofResultCreatedAt: created, in: calendar), expiry <= now
                {
                    try delete(id)
                } else {
                    kept += 1
                }
            }
            offset += kept
            if rows.count < 200 { return }
        }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(connection, sql, -1, &statement, nil) == SQLITE_OK, let statement
        else { throw failure() }
        return statement
    }

    private func execute(_ sql: String) throws {
        guard sqlite3_exec(connection, sql, nil, nil, nil) == SQLITE_OK else { throw failure() }
    }

    private func failure() -> NSError {
        NSError(
            domain: "OutloudLite.History", code: Int(sqlite3_errcode(connection)),
            userInfo: [NSLocalizedDescriptionKey: "History storage is unavailable."])
    }
}
