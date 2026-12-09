# Local cleanup models on the Mac

## Status

Planned on 2026-12-09; nothing implemented yet. The user chose MLX Swift, macOS only, the branch
`feat/lean-macos`, three models and Qwen3 1.7B as the default for new installs (ADR 0043).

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
