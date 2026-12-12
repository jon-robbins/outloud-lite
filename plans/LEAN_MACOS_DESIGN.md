# Lightweight Mac dictation design

## User requirements

The primary goal is a very small memory footprint. Keep a native Mac wrapper with a configurable shortcut, a recording/transcription/cleanup popup, model selection, cleanup context, and searchable history. Hold Command and Option to record, release to transcribe and clean up, write the resulting text to the clipboard, and paste into the active editable field. Start with fresh history.

The user accepts a 5–10 second model reload a few times per day. Proposed policy is to unload after one hour without dictation, resetting the timer after each completed use. Recording must begin immediately while models load. Measure actual loading time on the user's Mac before promising a latency.

## Selected approach

The user selected a focused OutLoud fork to retain the native dictation implementation and reduce its feature and memory footprint. Start from v0.8.0, benchmark upstream, and implement the changes below. The initial new-wrapper approach is superseded by this fork.

OutLoud currently uses Parakeet through FluidAudio and Apple Foundation Models cleanup. The user accepts any local cleanup engine and prioritises privacy. Use Parakeet transcription and explicitly on-device Apple Foundation Models cleanup as the initial engine set. Compare accuracy and total memory with Ghost Pepper before adding another engine. Model selection initially manages supported local speech models and cleanup availability. Additional engines require a separate follow-up justified by measured accuracy or memory results.

## Upstream findings

Inspected on 6 December 2026. Main was `1fd16b00ef14ea05b5fb9b9c60cd808e841e9e50`. Latest published release was v0.8.0, with an approximately 11.4 MB ZIP. Archive size does not establish RAM usage.

- Native Swift, MIT licensed, macOS 27 and Apple Silicon. The user's Mac reports macOS 27.2.1.
- `Engines.swift` retains the loaded transcriber and exposes an unload method. The app preloads models at startup. No one-hour idle release is implemented there.
- `AppleCleaner.swift` uses a system-hosted Apple model and prewarms a fresh session. Measure memory across the app and associated system processes.
- `HistoryStore.swift` loads the complete JSON index into memory and can retain WAV audio. Assess growth with large history.
- The Mac app links `OutloudLipreading`, and starts an idle training task. Presence of that task does not establish expensive work when the feature is inactive.
- Upstream follows the original field and restores the previous clipboard. Both differ from the requested active-field delivery and persistent transcript clipboard.

Sources are the [README](https://github.com/maxnowack/OutLoud), [engine lifetime](https://github.com/maxnowack/OutLoud/blob/1fd16b00ef14ea05b5fb9b9c60cd808e841e9e50/OutloudKit/Sources/OutloudKit/Dictation/Engines.swift), [Mac app wiring](https://github.com/maxnowack/OutLoud/blob/1fd16b00ef14ea05b5fb9b9c60cd808e841e9e50/apps/macos/Sources/AppModel.swift), and [history store](https://github.com/maxnowack/OutLoud/blob/1fd16b00ef14ea05b5fb9b9c60cd808e841e9e50/OutloudKit/Sources/OutloudKit/History/HistoryStore.swift).

## Proposed fork behaviour

Keep the Mac app and required native libraries. Remove the Mac camera/lip-reading integration, practice UI, training tasks and associated MLX linkage. Remove media-pause automation, automatic correction learning and saved audio. Retain the one-shot context read used for cleanup. Remove Sparkle from the first fork build and use manual updates pending a separately signed fork release channel. Retain the native popup and shortcut mechanics. Avoid a browser runtime. Choose separate app identity and storage so that fresh history is independent of Ghost Pepper and upstream OutLoud.

Store timestamp, raw text, cleaned text, selected models and outcome. Provide search, copy, delete individual entries, clear history and retention selection. Proposed default is text-only history kept until deletion, with paginated SQLite queries using system SQLite. This is a proposal, replacing upstream's one-day audio retention default. Save failed-cleanup raw text and make it available for copying. Release audio buffers after processing and delete temporary audio.

Load the selected engines on shortcut press, concurrently with microphone recording. Keep them available for repeated use, then unload at one hour idle. Prevent unloading during recording or inference. Handle sleep/wake and memory-pressure events. Use process isolation only if measurement shows that releasing engine references fails to reclaim model memory reliably. Loading a new selection must release the old engine. A cancelled operation must never paste a late result.

For cleanup context, propose the focused app identity, window title, selected text and a bounded region of surrounding editable text, obtained once per recording through Accessibility. Limit contextual text to 2,000 characters, exclude secure fields, and allow context to be switched off. Missing Accessibility content must allow dictation to continue. Treat context as quoted reference material, with spoken words taking priority. Cleanup fixes punctuation, fillers, self-corrections and terminology while preserving meaning. Do not retain context in history. OCR is a fallback to evaluate only if Accessibility proves insufficient in the user's apps.

On success, persist the result, set the clipboard to the final text, and send one paste to the currently focused editable field. Retain the final text on the clipboard. A missing or secure destination leaves the result in history and on the clipboard with a clear status. Never steal focus to force a paste. Save errors must be visible while still allowing clipboard delivery.

## Performance and acceptance

Proposed acceptance target is under 100 MiB idle footprint for the app and owned helpers after model unloading, with no loaded inference worker remaining if isolation is used. This is an engineering target to verify, not a measured result. Report warm model memory separately and include attributable Apple cleanup processes. Test at least 50 dictations and three load/unload cycles for growth that persists after idle release. Report reload latency, first-use preparation, warm latency and transient peaks separately. The one-hour policy must not reload on every dictation within that hour.

This planning work creates no GitHub repository or installed app. Repository name, owner and visibility can follow the user's GitHub conventions when implementation starts. Local inference on this Mac follows the user's explicit requirement in this conversation.

## Privacy requirements confirmed by the user

Use the explicitly on-device Apple model for cleanup. Foundation Models also supports remote providers, so verify the actual configured model and every call site. Apple describes its [on-device model as usable offline](https://developer.apple.com/foundation-models-framework). Audio, transcript, selected text and window context remain on the Mac. Restrict runtime network activity to user-visible model downloads. The first fork build uses manual app updates. A later update channel must have a user control and fork-specific signing. Diagnostics use local timing and error metadata without transcripts or captured context. Test transcription and cleanup with network access blocked after setup. If local cleanup is unavailable, preserve the raw transcript and report the condition.

The system manages Apple model residency. The app can release its sessions, but the one-hour unload policy and worker exit cannot guarantee that Apple releases system model memory. Account for that memory in the benchmark and report the limitation explicitly.

## Implementation choices for review

Proposed repository name is `outloud-lite` and proposed app display name is Outloud Lite. Forking the public upstream makes the fork public. Proposed history storage is system SQLite with pages of 50 results and retention until deletion. Proposed context bound is 2,000 characters. These are implementation choices made for the plan. The user explicitly chose the feature set, fresh history, local privacy-first engines and the one-hour residency approach.

## Publishing preparation added by the user

The user has an Apple developer account and wants minimal setup and broad practical compatibility. Prepare a signed, notarised native app and assess an eventual paid release around USD 0.99 or advertising later. The proposed initial distribution is a Developer ID download, because App Store sandbox requirements conflict with the current Accessibility-based workflow. Verify the actual APIs and document feasibility before committing to an App Store architecture. The initial proposed commercial model is an upfront purchase, with final channel and price selected by the owner after review of fees and distribution constraints.

Investigate macOS 26 plus Apple Silicon as the minimum platform for the retained Apple cleanup implementation. The supported floor is established by builds and runtime tests. Model and first-use preparation must be automatic, with no external inference service or development tools required for end users. Apple Intelligence eligibility and model readiness are explicitly disclosed. Prepare account, signing, privacy, licence, branding and clean-install checks before publication. Do not use the upstream signing identity or release channel. Actual publishing and financial agreements await the owner's approval.
