# Outloud Lite

A small native Mac dictation app, forked from [OutLoud](https://github.com/maxnowack/OutLoud) under the MIT licence.

Hold **Command + Option**, speak, and release. Parakeet transcribes locally and Apple's on-device model cleans up the text. The result stays on the clipboard and is pasted into the active editable field when Accessibility access is available.

The Mac build keeps the shortcut, recording popup, local model settings, optional focused-text context and searchable text history. Camera capture, lip reading/training, media control, automatic correction learning, recording retention and Sparkle updates have been removed from the Mac app. The speech model is released after one hour without dictation, and can be released manually in Settings.

## Requirements

- An Apple Silicon Mac. The deployment target is macOS 26, with runtime verification performed on macOS 27.2.1. A macOS 26 runtime check is still required before advertising that version as supported.
- Microphone permission. Automatic paste and modifier-only shortcuts additionally require Accessibility permission.
- A one-time speech model download of approximately 483 MB. End users need no developer tools or separate inference service.
- Apple Intelligence enabled, supported in the user's region, and its on-device model ready for cleanup. If cleanup is unavailable or fails validation, the raw transcript remains available.

## Development status

The implementation is under review in [draft PR #1](https://github.com/jon-robbins/outloud-lite/pull/1) on `feat/lean-macos`. It is not a public release. The current development certificate cannot provide a notarised public download. Real microphone, Accessibility insertion, offline network-isolation checks and a clean second-Mac install remain release gates. See [verification](docs/verification-lean-macos.md) and [publishing](docs/distribution.md).

History starts fresh under `~/Library/Application Support/OutloudLite/History`. It keeps raw and cleaned text, model identity and cleanup outcome in SQLite, with 50-row pages. Retention is unlimited by default and can be changed in Settings. Deletion controls operate on this app's history.

## Build and check

Install Xcode and XcodeGen, then run each unit's checks from that unit.

```sh
cd OutloudKit
./scripts/precommit
cd ../apps/macos
./scripts/precommit
./scripts/release --build-only
```

The build-only archive is unsigned. For local interactive testing, sign embedded Mach-O code and then the outer app with your Apple Development identity and the generated microphone entitlement. Public distribution uses the separate Developer ID and notarisation workflow documented in [distribution](docs/distribution.md).

The optional developer benchmark runs separately from the app.

```sh
cd OutloudKit
swift run OutloudBenchmark download
swift run OutloudBenchmark Samples/en.wav 50
```

It prints timings and memory figures, excluding dictated text. Measurements and their limits are in [the benchmark record](docs/benchmarks/lean-macos.md).

## Privacy and licences

Audio, dictated text and optional focused-field context are processed on the Mac. Context is bounded and excluded from history. Model downloads use Hugging Face. App updates are manual in this version. See [privacy](docs/privacy.md) and [third-party notices](docs/THIRD_PARTY_NOTICES.md).

The approved implementation plan is [Lean MacOS](plans/LEAN_MACOS.md). The inherited iOS app and historical upstream documents remain in the fork for reference and are outside the Mac release.
