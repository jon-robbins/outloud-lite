# Lean Mac benchmark record

Measured on the user's 32 GB, 12-logical-CPU Apple Silicon Mac running macOS 27.2.1, on 6 December 2026. These are development measurements, with other user applications running. Timing fixtures are the public synthetic `OutloudKit/Samples/en.wav`. The benchmark prints counts and timings without transcribed text.

| Measurement | Observed result |
| --- | --- |
| Release app, initial idle footprint from `top` | 38 MiB |
| Release app bundle on disk | About 15 MB |
| Benchmark process before speech-model loading | About 4.9 MiB |
| Benchmark process after model loading | About 28–34 MiB |
| Benchmark process after 50 transcriptions and one cleanup | About 43 MiB |
| Benchmark process after releasing its model reference | About 38 MiB |
| First preparation/load in initial runs | About 17 seconds |
| Two subsequent cached reloads | 0.127 and 0.122 seconds |
| First transcription in the 50-iteration run | 0.115 seconds |
| Mean transcription in that run | 0.091 seconds |
| Apple cleanup of a short synthetic sentence | About 1.1–2.4 seconds |
| History-only process, before reading 100,000-entry database | 1.89 MiB |
| History-only process, after two 50-row pages | 2.53 MiB, 100 unique IDs |

The initial preparations exceeded the user's 5–10-second reload target. Cached reloads met it. Setup should distinguish first preparation from ordinary reloads and must not promise a universal loading time.

The benchmark's `task_vm_info.phys_footprint` and `top` footprint differ from RSS and virtual address space. Apple Neural Engine, CoreML and Foundation Models can hold allocations in shared system processes. These figures exclude that separate cost. No total system-memory saving is claimed. Ghost Pepper's earlier approximately 1.1 GB footprint included a different engine/model configuration and is not a matched baseline.

## Reproduction

Run from `OutloudKit` after installing the pinned speech model.

```sh
swift run OutloudBenchmark download
swift run OutloudBenchmark Samples/en.wav 50
swift run --skip-build OutloudBenchmark Samples/en.wav 1
```

The app's release process was launched separately to observe its initial idle footprint. This was an app-start measurement with the model not yet loaded. The model benchmark used separate processes and three release/reload runs. A stable binary can use cached model preparation; changing the binary or sandbox context may incur another first preparation.

For the large-history check, a disposable SQLite v2 database containing 100,000 synthetic rows was generated under `/private/tmp/outloud-large-history`, then queried with `OutloudBenchmark history <folder>`. The model history store requested 50 rows per page and did not decode the entire index.

## Network-restricted run

The following command completed transcription and Apple cleanup after models were installed.

```sh
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
  .build/debug/OutloudBenchmark Samples/en.wav 1
```

It reported a 20.6-second first preparation in that sandbox context, 0.156-second transcription and 1.73-second cleanup. This restricted the benchmark process, rather than disconnecting the entire Mac or independently sandboxing Apple's system services. Source inspection confirms the selected cleanup API is the on-device model. A full packaged-app network audit remains a release gate.

## App fixture verification

A development-signed Debug app ran the audio fixture through DictationController, wrote to a fresh temporary text-only history and exercised clipboard delivery. It deep-copied and restored the existing clipboard items. The final report confirmed successful audio cleanup, a separate short-text cleanup probe, matching clipboard/history output, no saved audio and persisted model metadata. Earlier output that failed the inherited cleanup-validation checks correctly used the raw-transcript fallback.

This test bypassed the global hotkey and microphone. Automatic insertion into another app, live microphone permissions and contextual AX reads are separate checks. Native computer-use calls timed out for both the test app and TextEdit, preventing automated UI verification in this session.

## Review

Specialised source review initially requested six fixes, which were implemented and verified in a follow-up source PASS. The final tiny monotonic-clock hardening was covered by tests and self-review; the requested additional independent check was unavailable because that reviewer hit its usage limit. This does not change the remaining runtime and publishing gates.
