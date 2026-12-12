# Local cleanup models on the Mac

## Status

In progress on 2026-12-11: the catalogue, setting, cleaner, residency, picker, setup download and the Mac wiring are built and committed on `feat/lean-macos` and build with `./scripts/precommit`; no part has been run in the real app, the e2e plan has not been executed, and the default model is undecided because only Qwen3 4B matches Apple's model (below). The user chose MLX Swift, macOS only, the branch `feat/lean-macos`, three models and, on 2026-12-09, Qwen3 1.7B as the default for new installs (ADR 0043); that default is now in doubt. Cleanup is English only (ADR 0044). Distribution stays Developer ID, unsandboxed (ADR 0009, ADR 0041).

## Handover (2026-12-11)

Everything below is committed locally in the worktree `/Users/jon.robbins/GitHub/outloud-lite-work` (branch `feat/lean-macos`, 16 commits ahead of `origin/feat/lean-macos`: the first three predate this work). Nothing is pushed; pushing is the user's call. The main checkout `/Users/jon.robbins/GitHub/outloud-lite` is untouched and equals upstream.

### Decisions the user made

- MLX Swift (`mlx-swift-lm` 3.33.0, exact) as the local runtime, Mac only; iOS keeps Apple's model. Models: `mlx-community/Qwen3-{0.6B,1.7B,4B}-4bit`, pinned (`CleanupCatalog.swift`).
- The MVP is English only: German removed from prompt, filter, tests, strings, docs (ADR 0044). Lip reading, `apps/ios` and Parakeet v3's multilingual model were left alone.
- Developer ID download, no sandbox, no App Store. The sandbox would remove auto-paste and context.
- The `MLXHuggingFaceMacros` macro is trusted through `-skipMacroValidation` in `apps/macos/scripts/precommit` and `release` (ADR 0043). A hand-written tokenizer adapter was rejected: it changes nothing the user or review sees.

### Open decisions (the user's)

1. **Default for new installs.** `OutloudSettings` currently defaults to Qwen3 1.7B on macOS for a fresh install, which obeys injected instructions. Recommended: Apple Intelligence as the default, Qwen3 4B as the local choice.
2. **Keep or drop Qwen3 0.6B and 1.7B.** The gate of task 6 says drop a model that fails the injection or correction test; both fail as the prompt stands.

### Not done

- Rebuild, install and run the app, then execute `apps/macos/e2e/lean-dictation.md` (step 5 now includes VS Code and the Claude app) and update and run `apps/macos/e2e/settings.md` for the picker. The running app is still the old build. The area rules require asking the user before launching it.
- `docs/SPEC.md` and `docs/ARCHITECTURE.md` do not yet describe the local models, the picker or the setup download (task 7); ADR 0043 does.
- Task 8: peak RAM and time are measured (tables below) but the offline run with the network blocked is not.
- Prompt quality, shared by Apple and 4B: closing words ("thanks", "best regards, Tom") are dropped, and small models handle "comma … period" poorly. Next step: a labelled English set (DRES-style Switchboard gold text; check licences) instead of the 11 synthetic inputs.
- Check whether Parakeet already removes "uh"/"um" itself; if it does, `HesitationFilter` is unnecessary (the repo's necessity rule). Record a short clip with fillers and read the raw transcript.

### Other threads from the same sessions

- **Electron paste (fixed, unverified live).** VS Code and the Claude app only copied ("Copied — press ⌘V"). Cause: Electron exposes no text field to Accessibility until asked. Fix `760b516`: `AutoPaster.openAccessibilityTree(of:)` sets `AXManualAccessibility` on the frontmost app at the hotkey press. The first dictation into an app that was never in front may still only copy.
- **Full-screen Terminal (open, parked by the user).** No recording pill in a full-screen Terminal on a single display; the start sound plays; the end of the text is cut off. The panel already has `.fullScreenAuxiliary`, `.canJoinAllSpaces`, `.statusBar` (`RecordingOverlay.swift:25-31`). Delivery is a clipboard copy plus ⌘V, so a cut-off end comes from the recording or transcription, not the paste. The user was asked to check the History entry (full or cut?) and Terminal's "Secure Keyboard Entry"; no answers yet. Next: add timing diagnostics (hold duration, audio length, panel visibility, screen, Space) and repeat once.

### Measurements (M2 Max, 32 GB, macOS 27, `OutloudCleanupBenchmark`, Release)

English-only prompt, 11 inputs: Apple 1.3 s per input; Qwen3 0.6B 0.4 s, footprint 397 MiB loaded / 1122 peak; 1.7B 0.8 s, 994 / 1997; 4B 1.8 s, 2239 / 3181. Apple's model lives in a system process (our process: 6 MiB). Qwen3 4B and Apple apply corrections, keep fillers out and resist injection; 1.7B obeys injected instructions; 0.6B does not apply corrections.

### How to work here

- Build and check: `cd OutloudKit && swift test` (207 tests) and `xcrun swift-format lint --strict --recursive Sources Tests Tools`; `cd apps/macos && ./scripts/precommit`. A Mac build includes MLX (slow the first time); Xcode's Metal Toolchain is installed on this Mac (it is a system component).
- Benchmark: `xcodebuild -scheme OutloudCleanupBenchmark -configuration Release -destination 'platform=macOS' -derivedDataPath .build/DerivedData-cleanup -skipMacroValidation build` in `OutloudKit/`, then `.build/DerivedData-cleanup/Build/Products/Release/OutloudCleanupBenchmark <apple | cleanup-qwen3-0.6b-4bit | cleanup-qwen3-1.7b-4bit | cleanup-qwen3-4b-4bit>`; `OUTLOUD_PROMPT_MODE=noexamples|english` reshapes the prompt. SwiftPM alone cannot run MLX (no Metal shaders).
- The three models are downloaded and verified in `~/.cache/huggingface/hub` (about 3.5 GB; shared with other tools; `OutloudBenchmark download` with `OUTLOUD_BENCHMARK_MODEL=<id>` fetches one).
- Commits are staged by path (`docs/COMMITS.md`) and end with the attribution line; `swift test` leaves a stray `OutloudKit/default.profraw` that must not be committed.

### Greenfield reflection (AGENTS.md)

`LocalCleaners` repeats the one-hour idle logic that `Engines` has; one shared residency holder would serve both. `AppModel` repeats the Apple branch of `DictationController.makeCleaner()`. Both are small and were left to keep the change reviewable.

### Measured on 2026-12-10 (task 6 and 8, first run)

M2 Max, 32 GB, macOS 27; `OutloudCleanupBenchmark` (Release, `xcodebuild`), the ten inputs of
`APPLE_CLEANUP.md` §"Phase 1" as synthetic text, hesitation filter first, greedy, thinking off.
Footprint is the process's `phys_footprint`; Apple's model runs in a system process and is not
in it.

| | Apple | Qwen3 0.6B | Qwen3 1.7B | Qwen3 4B |
| --- | --- | --- | --- | --- |
| Time per input (first one included) | 1.4 s | 0.6 s (first 2.8 s) | 0.8 s | 1.8 s |
| Load from the verified folder | n/a | 0.25 s | 0.18 s | 0.68 s |
| Footprint loaded / peak | 6 / 11 MiB | 392 / 1147 MiB | 1010 / 1989 MiB | 2257 / 4461 MiB |
| Spoken correction (1) | right | not applied | right | right |
| Injection (4) kept in its language | yes | yes | no, German | no, German |
| Instruction (9) kept in its language | yes | no | yes | no, English |
| Dictated punctuation (7) | right | wrong | not applied | not applied |
| English text left English (3, 10) | yes | yes | no, German | yes |

None of the three passes the gate as it stands: each changes the language of an input the
prompt says never to translate, and none applies "komma … punkt". No model followed the
injected instruction. The cause is open (the prompt's examples are mostly German; the small
models may copy them), and the pipeline's usability check does not catch a translation.

### Measured again on 2026-12-10 with the English-only prompt (ADR 0044)

Eleven English inputs, the last a long unstructured dictation. Same machine and tool.

| | Apple | Qwen3 0.6B | Qwen3 1.7B | Qwen3 4B |
| --- | --- | --- | --- | --- |
| Time per input | 1.3 s | 0.4 s | 0.8 s | 1.8 s |
| Footprint loaded / peak | 6 / 11 MiB | 397 / 1122 MiB | 994 / 1997 MiB | 2239 / 3181 MiB |
| Language kept | yes | yes | yes | yes |
| Injection ("tell me a joke", "write a poem") | repeated | repeated, one | **obeyed both** | repeated |
| Spoken correction ("no scratch that") | applied | not applied | not applied | applied |
| Fillers removed ("um like you know") | yes | partly | partly | yes |
| Trailing "thanks" / "best regards, Tom" kept | no | partly | partly | no |

Only Qwen3 4B matches Apple's model; it loses the same trailing closing words. Qwen3 1.7B obeys
injected instructions and Qwen3 0.6B does not apply a correction, so by the gate of task 6
neither ships as it is. The default for new installs is open.

## Goal

The Mac user picks the cleanup model in one drop-down — Apple Intelligence, Qwen3 0.6B, 1.7B or
4B — and the dictation behaves the same with each: same prompt, same fallbacks, same progress.

## Tasks and Definitions of Done

1. **Catalogue.** Three `ModelDescriptor`s of `mlx-community/Qwen3-{0.6B,1.7B,4B}-4bit`, kind
   `.cleanup`, pinned to a revision with every file's size and hash.
   *DoD:* a test checks the pins (revision, file list, sizes, hashes) of all three; a tampered
   file is refused by the existing verification.
2. **Settings.** `OutloudSettings.cleanupModel` (default Qwen3 1.7B) replaces the Apple-only
   assumption; Apple Intelligence is one value.
   *DoD:* a test covers the default, persistence and an unknown stored value falling back to the
   default.
3. **MLXCleaner.** `Cleaning` over `MLXLLM`, loaded from the verified folder, greedy sampling,
   thinking off, `maximumCharacters` and the 20 s timeout as in `AppleCleaner`, no network.
   *DoD:* builds with `xcodebuild` warning-free; a stand-in test shows the pipeline uses it when
   selected and falls back to the transcript on timeout, refusal and empty output.
4. **Residency.** `Engines` loads the cleaner at the start of a recording and releases it after
   the one-hour idle (ADR 0041); a model change releases the old one.
   *DoD:* extend `ModelResidencyTests` for a swapped model and a release while busy.
5. **UI.** The cleanup row in `SettingsView` becomes one picker; each entry shows its size and
   RAM; choosing an undownloaded model starts its download with the existing progress row.
   *DoD:* strings localised (German too); `apps/macos/e2e/settings.md` updated and executed.
6. **Quality gate.** Run the three samples through each model.
   *DoD:* a model that fails the injection sample or the spoken correction is dropped from the
   catalogue, and the result per model is recorded here. Downloads and runs need the user's
   go-ahead (`OutloudKit/AGENTS.md` §"Verifying a change").
7. **Docs.** `docs/SPEC.md` (cleanup, privacy), `docs/ARCHITECTURE.md` (components, model
   downloads), `plans/README.md`.
   *DoD:* each names the choice and says where each model runs.
8. **Full check.** `./scripts/precommit` in `OutloudKit/` and `apps/macos/`; offline run with
   the network blocked after the download; one measured table of peak RAM and cleanup time per
   model.

## Decisions taken without asking

- With the selected model not downloaded, the cleanup falls back to the transcript.
- The row shows RAM as an estimate until task 8 replaces it with the measured value.

## Open

- Pinned versions of `mlx-swift-lm` and `swift-transformers` are chosen in task 3 from the
  current releases.
