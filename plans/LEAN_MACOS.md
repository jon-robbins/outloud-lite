# Lightweight Mac Dictation Implementation Plan

## Status

Implementation is in review on 6 December 2026 on `feat/lean-macos`, based on upstream v0.8.0. Source changes and development packaging are implemented. 185 tests and signed fixture verification pass. Live microphone/Accessibility, clean-account/minimum-platform runtime checks and public signing/notarisation remain pending. See docs/verification-lean-macos.md.

> **For agentic workers:** Use `superpowers:executing-plans` to implement this plan task by task. Follow repository review and delivery instructions. Steps use checkbox syntax for tracking.

**Goal:** Deliver a native Mac dictation app with low idle memory, hold-to-record shortcuts, contextual cleanup, model selection and fresh local history.

**Architecture:** Create a focused fork of OutLoud v0.8.0, using the existing native dictation implementation. Benchmark upstream before editing to establish the comparison. Reuse its native capture and UI components, and add reliable model release, bounded context, persistent clipboard delivery and disk-backed history where needed. Start with Parakeet and explicitly on-device Apple Foundation Models cleanup, as accepted by the user. Keep the initial implementation on these engines. Any additional engine is a separately justified follow-up.

**Tech stack:** Swift, SwiftUI/AppKit, AVFoundation, Accessibility, system SQLite, and the selected local inference libraries. Pin dependency versions and the upstream baseline.

**Spec:** `../specs/2026-12-06-lightweight-dictation-design.md`.

## Global constraints

- Mac-specific development runs on JON-Mac.
- Fresh history, Command + Option held recording, release to process.
- Final text remains on the clipboard and is pasted into the active editable field.
- One-hour idle unload is the proposed default. Recording starts while models load.
- Reload target is 5–10 seconds, only after an idle period, subject to measurement.
- Under 100 MiB unloaded idle footprint is a proposed benchmark target.
- Audio, text and captured context remain on the Mac. Use explicitly on-device inference and verify offline operation.
- Release Apple cleanup sessions on idle and measure system-hosted model memory separately. Its residency is managed by macOS.
- Contextual text is bounded to 2,000 characters and excluded from history.
- Model and history work stays off the main thread. Avoid loading the entire history.
- Retain MIT attribution for all reused code and audit model redistribution terms.

## Review focus

1. Rapid release, cancellation or another dictation during loading must never deliver stale text. Task 3 owns this check.
2. Focus changes and secure fields must preserve clipboard recovery without an unintended paste. Task 4 owns this check.
3. Idle timeout, sleep/wake and model changes must not interrupt active inference or retain obsolete models. Task 3 owns this check.
4. Missing context or instructions embedded in surrounding text must not override spoken intent. Task 5 owns this check.
5. Disk-full or corrupt history must not destroy existing records or prevent recovery of a completed transcript. Task 6 owns this check.

## File ownership

Use upstream's `apps/macos/Sources/AppModel.swift` for orchestration, its existing hotkey and overlay files for capture feedback, `Dictation/Engines.swift` for model lifetime, and `History/HistoryStore.swift` for persistence. Mac hotkey, overlay and delivery files are `apps/macos/Sources/Hotkey.swift`, `RecordingOverlay.swift` and `AutoPaster.swift`. Mac settings live at `apps/macos/Sources/Views/SettingsView.swift`, shared settings at `OutloudKit/Sources/OutloudKit/Settings/OutloudSettings.swift`, and model choices at `OutloudKit/Sources/OutloudKit/Models/ModelCatalog.swift`. Proposed additions within `OutloudKit/Sources/OutloudKit` are `Dictation/ModelResidency.swift`, `Cleanup/CleanupContext.swift`, and `History/HistoryDatabase.swift`. Reuse `Dictation/ParakeetTranscriber.swift` and `Cleanup/AppleCleaner.swift`. Add tests beside upstream's existing focused test suites.

## Task 0 — Resolve publishing and minimum-platform requirements

**Files to add during implementation:** `docs/distribution.md`, `docs/compatibility.md`, `docs/privacy.md`, `THIRD_PARTY_NOTICES.md`, and later `scripts/release-macos.sh`. These are release deliverables, created as part of implementation.

- [ ] Verify the user's Apple Developer Program team and available signing identities locally. Confirm account eligibility and access without exporting keys or printing credentials. Record the team identifier and certificate type in local release configuration. Any account-holder agreements, financial details or certificate creation requiring owner action are explicit owner steps.
- [ ] Use Developer ID distribution as the initial publishing proposal. Document that App Store distribution requires sandboxing, and that Apple restricts Accessibility control of other apps in the sandbox. Inspect upstream hotkey/context/paste APIs and run a minimal sandbox feasibility check before allocating App Store work. Do not promise App Store acceptance or silently replace the required workflow. Record an evidence-backed verdict and any owner-level distribution choice.
- [ ] Audit macOS 27-only APIs in the retained feature set and selected dependency versions. Attempt a macOS 26 deployment target with Apple Silicon and on-device Apple cleanup. Separate cosmetic API availability from essential runtime requirements. Verify on the oldest supported system before declaring compatibility. Retain the proven floor if lowering it requires substantial engine or UI rewrites. Record hardware, OS, language/region, model disk space and Apple Intelligence availability separately.
- [ ] Define a one-bundle app installed by drag-and-drop, a stable bundle ID, microphone access and Accessibility consent for hotkeys/context/paste. Keep launch at login opt-in. Measure setup and first-run model preparation on a clean user account. Model downloads must not require command-line tools, Python, an API key or a separately installed inference server.
- [ ] Audit MIT and dependency/model licences for commercial redistribution. Retain notices, use distinct branding, and check model hosting/download terms. Record model sizes separately from app size and RAM requirements.
- [ ] Propose a simple upfront purchase for a future paid release, with a possible USD 0.99 base price subject to channel and available price points. Record advertising as a future product decision because an ad service adds network, dependency and privacy requirements. Initial release preparation covers distribution and does not add ad or payment infrastructure.
- [ ] For an eventual paid Mac App Store route, list the Account Holder's Paid Apps Agreement, tax/banking setup, name/bundle ID reservation, pricing, support URL, privacy policy, screenshots, age rating and review notes. Actual submission and commercial terms remain owner-controlled. For direct paid distribution, compare hosted checkout/download costs and fees at the proposed price before choosing a service. Avoid adding an in-app account or licence-server requirement to the basic dictation workflow.
- [ ] Prepare privacy disclosures from actual behaviour. Check required-reason API and privacy-manifest requirements for the app and packaged dependencies. Describe local microphone processing, bounded optional context reads, history retention/deletion, model downloads, manual updates and local error logs. Verify that clean-up uses the explicitly on-device model and that dictation succeeds offline after setup.
- [ ] Document a Developer ID Application signing and notarisation recipe using hardened runtime, secure timestamps, embedded-code signing, `xcrun notarytool`, ticket stapling and Gatekeeper verification. Use Keychain-backed credentials. Include owned helpers if the residency benchmark requires them. Use the user's available signing identity and request only account operations that are actually missing.

Deliverable is a publishing-readiness checklist with the supported deployment floor, distribution recommendation, required owner operations, licence inventory and release verification commands. This work runs before app architecture changes that would affect distribution.

## Task 1 — Establish the upstream baseline

- [ ] Read the root, Mac and shared-package AGENTS.md files, release instructions and build requirements before working in upstream.
- [ ] Check out v0.8.0 in an isolated local workspace. Record its resolved commit and dependency lockfiles. Inspect changes on main before considering an upgrade.
- [ ] Record app/helper footprints at launch, after setup, after one dictation, after 50 dictations and after 60 minutes idle. Include Apple model processes and transient peaks. Use `top` plus `footprint` or Instruments where available. Record permissions or measurement gaps.
- [ ] Verify hold/release, overlay, accuracy, history, clipboard retention and field targeting against the spec. Record exactly where upstream differs.
- [ ] Measure startup/reload separately from transcription and cleanup using fixed 5, 15 and 60 second audio fixtures. Keep personal recordings out of the repository.
- [ ] Compare Parakeet/Apple cleanup against the existing Whisper small.en/Qwen 2B setup on the same fixtures, including names and technical terms. Use these results to validate the selected Parakeet/Apple path. Escalate only if its accuracy or memory fails the requirements.
- [ ] Save the baseline results in `docs/benchmarks/upstream.md`, including build identity, OS, fixtures, active features, measurement tool and limitations. A smaller download alone cannot establish lower RAM use.

Deliverable is a reproducible benchmark for comparison with the fork. No claim of lower memory precedes measurement.

## Task 2 — Create the repository and minimal Mac build

- [ ] Create a GitHub fork under the authenticated user account. Proposed repository name is `outloud-lite`, subject to availability, and proposed display name is Outloud Lite. A fork of this public repository is public. Exclude personal data, model weights, signing keys and local build output from commits. Preserve the upstream remote and MIT notices.
- [ ] Use a distinct bundle identifier and Application Support directory. Replace upstream development-team settings with the available local signing identity. Disable the upstream Sparkle feed and remove its key. Remove Sparkle from the first custom build and distribute updates manually until a separately signed fork release channel is configured.
- [ ] Read the fork's inherited instructions. Register Mac-dependent work and use its required review workflow.
- [ ] Remove Mac lip-reading/camera wiring, practice UI, training scheduling, associated resources, camera purpose string and camera entitlement. Remove `OutloudLipreading` from Mac dependencies and MLX from the Mac dependency graph. Remove the unused CLI lip-training product or detach it from package resolution as required. Keep each removal buildable.
- [ ] Remove media-pause automation and its audio-capture purpose string where unused. Remove automatic correction learning and its field-observation loop. Keep the one-shot Accessibility context read from Task 5. Build only the Mac app for fork releases.
- [ ] Inspect the release binary, linked frameworks and bundled resources to verify that removed feature dependencies are absent. Camera, media and correction-learning background tasks must not start.
- [ ] Keep the menu bar, hotkey, recording popup, model settings and history. Update application descriptions and microphone/Accessibility purpose strings to the actual functionality.
- [ ] Build and run the release Mac target using the documented upstream build command. Verify a fresh identity starts with empty history and cannot modify upstream or Ghost Pepper data.
- [ ] Commit the minimal build and its build evidence.

Deliverable is a launchable Mac app with a documented dependency and resource inventory.

## Task 3 — Implement model lifetime and minimal model settings

**Interfaces:** `ModelResidency.beginUse() async throws`, `endUse()`, `unloadIfIdle(now:)`; use upstream `Transcribing` and `Cleaning` protocols for engine adapters. Timer scheduling takes an injectable clock for deterministic checks.

- [ ] Add focused tests for two uses within an hour causing one load, expiry after one hour causing release, and expiry while busy deferring release. Test cancellation during loading and replacement of a selected model.
- [ ] Run those tests and confirm that the current always-resident implementation fails the residency expectations.
- [ ] Load on shortcut press while capturing audio immediately. Reset idle time after processing ends. Prevent duplicate loads and stale results using session identifiers. Release references and audio buffers after cancellation.
- [ ] Reuse the Parakeet adapter and Apple cleaner. Keep model settings for supported local speech models, download state, deletion, cleanup enable/disable and on-device cleanup availability. Preserve existing download integrity and interrupted-download recovery. If only one supported speech model is shipped, show that honestly. Keep one selected speech model loaded. Release Apple sessions after use or on idle.
- [ ] Expose the idle policy in a small setting with one hour as the default. Support manual model release when idle. Do not unload during recording or inference. Treat memory-pressure release as an exceptional event and record reload reasons locally for performance diagnosis.
- [ ] Measure actual reclamation after unloading. If allocator or framework retention defeats the idle target, move inference into a bundled worker that exits on idle and restart it on the next press. Keep recording and history in the host.
- [ ] Exercise sleep/wake, memory pressure, interrupted downloads and three load/unload cycles. Confirm one-hour behaviour with a monotonic test clock and real model-reference release; a full hour of wall-clock observation is optional additional evidence. Report reload timing and peak footprint.
- [ ] Commit passing tests, implementation and measured evidence.

## Task 4 — Deliver clipboard and paste behaviour

**Interface:** delivery consumes a session ID and final text and returns a clipboard/paste outcome. Only the current uncancelled session may deliver.

- [ ] Add regression checks for final clipboard retention, one paste per session, a changed active field, a missing field, a secure field and a cancelled session completing late.
- [ ] Replace upstream clipboard restoration with the user's persistent final-text behaviour. Target the editable field active at delivery. Avoid focus stealing and delayed return-to-original-field pastes.
- [ ] Preserve the shortcut chord cancellation rules so ordinary Command + Option shortcuts continue working. Test permissions revoked while recording and a key release received during loading.
- [ ] Verify manually in Firefox, TextEdit and Terminal. Confirm popup stages and fallback messages. Check that popup and history windows never steal focus during capture or paste.
- [ ] Commit the delivery behaviour with verification evidence.

## Task 5 — Supply bounded cleanup context

**Interface:** `CleanupContext.capture() -> CleanupContext` returns app identity, title and up to 2,000 characters of selected/surrounding text, or an empty context. `Cleaning` receives context through an explicit request or adapter, with compatibility for existing callers.

- [ ] Add checks for missing Accessibility content, secure fields, oversized context, untrusted instructions in surrounding text, acronyms and conflicting context versus spoken intent.
- [ ] Capture context once per recording without stealing focus. Use a short deadline and proceed without context if reading stalls. Provide a setting to disable contextual reads.
- [ ] Build a cleanup prompt that quotes context as supporting material, preserves intended meaning and returns only cleaned text. Bound prompt and response tokens against the chosen model's context capacity.
- [ ] Feed the bounded context into Apple's on-device cleanup prompt. Extend `CleanupPrompt` and `AppleCleaner` to accept structured context with an empty default for compatibility. Evaluate the existing spellings hints together with the surrounding-text context. Use the existing raw-text fallback if Apple cleanup is unavailable.
- [ ] On cleanup timeout, refusal or empty output, retain raw transcription and show the fallback status. Drop late cleanup results. Check outputs against the technical-term fixtures.
- [ ] Commit the context and cleanup changes with test evidence.

## Task 6 — Keep searchable history bounded in memory

**Interfaces:** `HistoryDatabase.insert(entry:)`, `search(query:before:limit:)`, `delete(id:)`, `deleteAll()`, and `prune(expiredBefore:)` are serialised off the main thread. Default page size is 50 entries.

- [ ] Add regression checks for persistence across relaunch, search, deletion, retention, disk-full errors and a corrupt database. Confirm failed writes preserve previously saved entries.
- [ ] Use system SQLite with transactions and schema versioning. Start a fresh store under the fork identity. Store raw/cleaned text and outcome metadata, with text-only history as the proposed default.
- [ ] Wire paginated search, copy, delete and retention controls into the native history window. Implement clear-history with confirmation for that destructive user action.
- [ ] Verify that 100,000 synthetic history entries do not all load into memory. Release recording audio after processing. Show history failures while preserving clipboard recovery.
- [ ] Commit persistence and UI changes with evidence.

## Task 7 — Verify release and review delivery

- [ ] Run required upstream build, formatting and test checks after the final changes. Build a release app with the final identity and signing configuration. Test the deployment floor established in Task 0.
- [ ] Repeat Task 1's benchmark with identical fixtures. Report unloaded idle, warm idle, peak transcription, cleanup/system process memory, load delay and end-to-end delay. Compare on matched activity.
- [ ] Run 50 dictations and three complete release/reload cycles. Investigate memory that remains elevated after worker exit or model release before calling it a leak.
- [ ] Verify offline operation with network access blocked after model downloads, context disabled, fresh install, permission denial, app restart, failed cleanup and unavailable paste destinations. Inspect network activity and logs to verify that audio, text and context are kept local. Verify update-check controls and raw-text recovery when Apple cleanup is unavailable.
- [ ] Obtain specialised code review and address findings. Record evidence in `in_review`; follow the user's review and merge-delivery rules before task closure.
- [ ] Implement `scripts/release-macos.sh` with archive, Developer ID export, packaging, notarisation submission/log retrieval, stapling and verification steps. Sign nested code explicitly before the outer bundle. Fail the release on a rejected notarisation result or invalid signature. Keep credentials in Keychain or the approved build secret store.
- [ ] Verify the final artifact with `codesign --verify --deep --strict --verbose=2 <app>`, `spctl --assess --type execute --verbose=4 <app>` and `xcrun stapler validate <app>`. Capture successful results, without secrets, alongside the exact artifact hash and version.
- [ ] Install the downloaded, quarantined release artifact on a clean account or second Mac. Check first launch, model setup, consent prompts, offline operation after setup, history, shortcut and paste. Verify initial Gatekeeper acceptance with the notarisation ticket available and a repeat launch offline. Developer-run builds alone do not satisfy this check.
- [ ] Prepare the release archive, checksums, third-party notices, privacy/support text and concise installation instructions for Microphone and Accessibility permissions. Confirm real microphone and shortcut operation with the user if interactive consent is required. Public release publication, App Store submission and price activation require the owner's final approval of the concrete release.

## Acceptance checklist

- [ ] Command + Option records immediately, and release processes exactly once.
- [ ] Popup shows recording, transcribing, cleanup and completion or recovery status.
- [ ] Completed text stays on the clipboard and pastes into the active editable field.
- [ ] Parakeet and Apple cleanup work offline after setup, including contextual terminology cleanup.
- [ ] Searchable, fresh text history stays bounded in memory as the database grows.
- [ ] Camera, lip-reading, training, media automation, automatic correction learning and audio retention are absent from the shipped fork.
- [ ] Ordinary dictations within the hour reuse the loaded speech model. Idle release reclaims measured model memory.
- [ ] Benchmark reports app/helper memory and Apple system-model memory, plus loading and inference latency. The under-100-MiB unloaded app/helper target is assessed separately from macOS-managed model residency.
- [ ] The fork has its own identity, preserved attribution, reproducible build and specialised review evidence.
- [ ] A signed, notarised artifact passes Gatekeeper and clean-account setup on the documented minimum platform.
- [ ] Distribution and pricing feasibility are documented, including App Store sandbox constraints and any required owner account operations.

## Planning status

This document is a proposal. No code has been implemented, no app installed and no GitHub repository created by this planning task. The initial engine choice is Parakeet and on-device Apple cleanup. The measurable RAM advantage remains open until Task 1. Recommend executing the plan inline, followed by specialised review, because the lifecycle, cleanup and paste changes share tightly coupled interfaces.

## Publishing references checked on 6 December 2026

- [App Sandbox restrictions](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox) and [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) support the early sandbox feasibility check. App Review section 2.4.5 requires sandboxing for Mac App Store apps. This is a material constraint for Accessibility-based context and delivery.
- [Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates), [notarisation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) and [custom notarisation workflows](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow) define the initial direct-download release path.
- [macOS 26 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-26-release-notes) establish Foundation Models availability on macOS 26. This supports investigating a lower deployment floor, but does not establish that all retained upstream APIs support it.
- [On-device model availability](https://developer.apple.com/documentation/FoundationModels/generating-content-and-performing-tasks-with-foundation-models) depends on Apple Intelligence eligibility, region and model readiness.
- [Paid Apps Agreement](https://developer.apple.com/help/app-store-connect/manage-agreements/sign-and-update-agreements/), [tax setup](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information), [banking](https://developer.apple.com/help/app-store-connect/manage-banking-information/enter-banking-information/) and [pricing](https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price) cover future paid App Store publication. Currency and regional prices are selected in App Store Connect.
