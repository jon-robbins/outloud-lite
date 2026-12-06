import Darwin
import Foundation
import OutloudKit

@main
struct Benchmark {
    static func main() async throws {
        let arguments = CommandLine.arguments
        if arguments.count == 3, arguments[1] == "history" {
            let store = HistoryStore(folder: URL(filePath: arguments[2]), textOnly: true)
            report("before_history")
            let page = try await store.search()
            let next = try await store.search(offset: 50)
            print(
                "history_page_count=\(page.count) next_page_count=\(next.count) unique_ids=\(Set((page + next).map(\.id)).count)"
            )
            report("after_history")
            return
        }
        let support = FileManager.default.temporaryDirectory.appending(path: "OutloudLiteBenchmark")
        let store = ModelStore(
            cache: .shared(), recordURL: support.appending(path: "verification.json"))
        let model = ModelCatalog.parakeetV3
        if arguments.dropFirst().first == "download" {
            try await store.download(model)
            print("Model download and verification completed.")
            _ = try await store.verifiedFolder(of: model)
            return
        }
        guard arguments.count >= 2 else {
            print("Usage: OutloudBenchmark download | <wav> [iterations]")
            return
        }
        let samples = try AudioFile.samples(of: URL(filePath: arguments[1]))
        let folder = try await store.verifiedFolder(of: model)
        report("before_load")
        try await cycle(
            folder: folder, samples: samples, iterations: Int(arguments.last ?? "") ?? 1)
        try await Task.sleep(for: .seconds(3))
        report("after_release")
    }

    @inline(never)
    static func cycle(folder: URL, samples: [Float], iterations: Int) async throws {
        let clock = ContinuousClock()
        let start = clock.now
        let transcriber = try await ParakeetTranscriber.load(from: folder)
        print("load_seconds=\(seconds(clock.now - start))")
        report("loaded")
        var durations: [Double] = []
        for _ in 0..<max(1, min(50, iterations)) {
            let start = clock.now
            let text = try await transcriber.transcribe(samples)
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw DictationError.nothingRecognised
            }
            durations.append(seconds(clock.now - start))
        }
        print(
            "iterations=\(durations.count) transcription_seconds_first=\(durations[0]) transcription_seconds_mean=\(durations.reduce(0, +) / Double(durations.count))"
        )
        report("after_transcription")
        print("cleanup_availability=\(CleanupAvailability.current)")
        if CleanupAvailability.current == .available {
            let start = clock.now
            let cleaned = try await AppleCleaner(
                context: CleanupContext(
                    app: "Benchmark", window: "Synthetic fixture",
                    text: "Swift, Parakeet, Outloud Lite")
            ).clean("um the meeting is at three tomorrow")
            print(
                "cleanup_seconds=\(seconds(clock.now - start)) cleanup_nonempty=\(!cleaned.isEmpty)"
            )
            report("after_cleanup")
        }
    }

    static func seconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }

    static func report(_ label: String) {
        defer { fflush(nil) }
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        if result == KERN_SUCCESS {
            print("\(label)_footprint_mib=\(Double(info.phys_footprint) / 1_048_576)")
        }
    }
}
