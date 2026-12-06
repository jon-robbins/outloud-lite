import Darwin
import Foundation

public enum TranscriptFileFormat: String, CaseIterable, Sendable {
    case jsonl, text, json
}

public struct TranscriptExportConfiguration: Sendable {
    public let folder: URL
    public let format: TranscriptFileFormat

    public init(folder: URL, format: TranscriptFileFormat = .jsonl) {
        self.folder = folder
        self.format = format
    }
}

/// Invoked only by HistoryStore, off the UI actor. Exports never govern history deletion.
enum TranscriptFiles {
    static func write(_ entry: HistoryEntry, to configuration: TranscriptExportConfiguration) throws
    {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let day = String(ISO8601DateFormatter().string(from: entry.createdAt).prefix(10))
        switch configuration.format {
        case .jsonl:
            let url = configuration.folder.appendingPathComponent("transcripts.jsonl")
            var record = try encoder.encode(entry)
            record.append(0x0A)
            try append(record, to: url)
        case .text:
            let url = configuration.folder.appendingPathComponent("transcripts-\(day).txt")
            try appendText(Data((entry.result + "\n\n").utf8), to: url)
        case .json:
            let url = configuration.folder.appendingPathComponent(
                "\(day)-\(entry.id.uuidString).json")
            try encoder.encode(entry).write(to: url, options: .atomic)
        }
    }

    /// One text file per day: entries are appended under an exclusive lock.
    private static func appendText(_ data: Data, to url: URL) throws {
        let descriptor = open(
            url.path, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? handle.close() }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { _ = flock(descriptor, LOCK_UN) }
        try handle.write(contentsOf: data)
        try handle.synchronize()
    }

    private static func append(_ record: Data, to url: URL) throws {
        // Lock the data file itself: independent processes share the same inode.
        let descriptor = open(url.path, O_RDWR | O_CREAT | O_NOFOLLOW, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? handle.close() }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { _ = flock(descriptor, LOCK_UN) }
        let originalEnd = try handle.seekToEnd()
        // A crash may leave an incomplete final line. Find the preceding newline in bounded
        // chunks; the canonical history retains the record even when export was interrupted.
        var end = originalEnd
        while end > 0 {
            guard originalEnd - end <= 8 * 1024 * 1024 else { throw POSIXError(.EFBIG) }
            let start = end > 4096 ? end - 4096 : 0
            try handle.seek(toOffset: start)
            let chunk = try handle.read(upToCount: Int(end - start)) ?? Data()
            if let newline = chunk.lastIndex(of: 0x0A) {
                end = start + UInt64(newline + 1)
                break
            }
            end = start
        }
        var separator = Data()
        if end != originalEnd {
            // JSONL permits a complete last record without a newline. Preserve it; only discard
            // an incomplete tail. Refuse unusually large tails rather than guessing or allocating
            // unbounded memory for an externally modified export file.
            guard originalEnd - end <= 8 * 1024 * 1024 else { throw POSIXError(.EFBIG) }
            try handle.seek(toOffset: end)
            let tail = try handle.read(upToCount: Int(originalEnd - end)) ?? Data()
            if (try? JSONSerialization.jsonObject(with: tail, options: .fragmentsAllowed)) != nil {
                end = originalEnd
                separator = Data([0x0A])
            } else {
                try handle.truncate(atOffset: end)
            }
        }
        try handle.seek(toOffset: end)
        do {
            try handle.write(contentsOf: separator)
            try handle.write(contentsOf: record)
            try handle.synchronize()
        } catch {
            try? handle.truncate(atOffset: end)
            throw error
        }
    }
}
