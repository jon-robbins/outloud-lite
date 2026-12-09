# 0043 – The Mac cleans up with a choice of small local models on MLX, next to Apple's model

- Status: accepted
- Date: 2026-12-09

## Context

The cleanup runs only on Apple's on-device model (ADR 0019). That needs Apple Intelligence, a
supported device and language, and gives the user no choice of model. The user asked on
2026-12-09 for other small models — Qwen — selectable in the same drop-down, with the same
experience, on the Mac only.

ADR 0019 removed Qwen with llama.cpp for two reasons that do not apply to the Mac app: an iOS
app in the background may not use the GPU, and on the CPU the model was far too slow. A Mac app
may use the GPU, and Qwen 3.5 4B cleaned the test inputs in about 4 s on an M1 Pro (ADR 0015).
`plans/LEAN_MACOS.md` kept further engines as a separately justified follow-up; this is it.

Alternatives:

- llama.cpp through LLM.swift again (GGUF): already used once, but a bundled C++ runtime and a
  second Metal path next to MLX. Rejected by the user in favour of MLX.
- Apple's model only: no choice, no cleanup without Apple Intelligence. Stays one of the choices.
- Server-side models: contradict "inference stays local" (ADR 0041).

## Decision

We add MLX Swift LM (`MLXLLM`) as a second cleanup runtime on macOS and offer three models of
`mlx-community`, 4-bit, Apache-2.0, each pinned to a revision and file hashes in the model
catalogue: Qwen3 0.6B (0.34 GB), Qwen3 1.7B (0.97 GB) and Qwen3 4B (2.26 GB). The setting
"Cleanup model" is one drop-down: Apple Intelligence and the three models. New installs select
Qwen3 1.7B; the user decided this on 2026-12-09.

The existing downloader fetches and verifies the files (HTTPS, pinned revision, hashes); MLX
loads from that local folder and never from the network. A new `MLXCleaner` implements
`Cleaning` with the same prompt, the same `<USER-INPUT>` framing, greedy sampling, the same
timeout and the same fallback to the transcript. Qwen's thinking mode is switched off. The
loaded model is held by `Engines` under the one-hour idle release (ADR 0041).

iOS is unchanged and keeps Apple's model only. The MLX code sits in its own target so that the
core package, its tests and the iOS app do not link it.

## Consequences

- A downloaded model costs 0.34–2.26 GB of disk and about the same of the app's RAM while
  loaded; Apple's model is held by the system. The settings show both numbers per row.
- A small model follows the rules less reliably than Apple's model; each catalogue model must
  pass the three samples (German, English, injection) before it ships.
- With the default model not yet downloaded, cleanup falls back to the transcript and the app
  says so, as it does when Apple Intelligence is unavailable.
- MLX's Metal shaders are not compiled by SwiftPM, so the target is built with `xcodebuild`
  (`OutloudKit/AGENTS.md` §"Toolchain"); unit tests use a stand-in and never run the GPU.
- Qwen3 4B needs about 16 GB of RAM to be comfortable; the row says so.
- Partly supersedes ADR 0019 for macOS; ADR 0019 stays accepted for iOS.
- No cleanup text leaves the device: the only network use is the model download, and
  `docs/SPEC.md` §"Transparency and privacy" says so.
