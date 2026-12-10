# Local cleanup models on the Mac

## Status

Planned on 2026-12-09. Tasks 1–5 and 7 (ADR, catalogue, setting, cleaner, residency, picker, setup, docs of the decision) are built and committed; task 6 ran once on 2026-12-10 and no model passed (below); the e2e run and the full check are open. The user chose MLX Swift, macOS only, the branch
`feat/lean-macos`, three models and Qwen3 1.7B as the default for new installs (ADR 0043).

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
