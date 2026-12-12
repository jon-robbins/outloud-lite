# SDD ledger — plan: plans/LEAN_MACOS.md

- 6 December 2026. Created GitHub fork jon-robbins/outloud-lite and isolated worktree feat/lean-macos at v 0.8.0 (571dbe4).
- Task 0 in progress. Local keychain exposes one Apple Development identity. A Developer ID Application identity is unavailable to the current process. Continue app/build work while preparing release tooling.
- Ruling: user-approved local inference overrides the shared server-model default for this app. Native model execution is necessary for offline dictation.
- Ruling: use plans/ under inherited repository instructions. Keep the approved plan in the repository before implementation.

- Source implementation completed for Mac feature reduction, model residency, asynchronous bounded context, clipboard/active-field delivery, paginated text-only SQLite history and outcome metadata.
- Root precommit evidence is recorded in docs/verification-lean-macos.md. Final core suite 185 passes, Mac Debug/Release builds pass, development signature verifies.
- Specialised source review requested six changes. All six were implemented and the reviewer issued source PASS. A later tiny change moves residency deadlines to ContinuousClock; independent re-review was unavailable due reviewer usage limit, and monotonic deadline tests pass.
- Real-model benchmark completed 50 transcriptions. Cached reloads approximately 0.12 s; first preparation 17–21 s. Model process footprint approximately 43 MiB, app idle 38 MiB. Apple system-process memory is excluded and unverified.
- Synthetic 100,000-row history benchmark reads two 50-row pages with 2.53 MiB process footprint. Restricted outbound-network benchmark completed local transcription and cleanup.
- Signed app fixture verification passed cleanup, clipboard output, text-only history and model metadata, restoring clipboard afterwards.
- Publishing tooling and privacy/licence documentation are prepared. Developer ID identity, actual notarisation/Gatekeeper and clean-account/minimum-platform runtime checks remain pending.
- Native computer-use inspection failed repeatedly, including TextEdit. User-authorised live microphone/AX verification awaits owner permission steps and observed outcomes.
- Paseo Tasks bridge is inactive. No task was marked done. Implementation remains in review pending runtime/delivery gates.
- Ruling: retain lightweight in-process inference because measured app/helper footprint is below the proposed 100 MiB budget. Adding a separate worker is deferred unless system-wide measurement or release testing shows it is necessary.
- Ruling: the one-hour deadline is exercised with a monotonic test clock and real model-reference release. A redundant hour-long idle wait is optional additional evidence rather than a prerequisite for the development build.
- Review-state update: development app installed and its signature verified. The user attempted the path without quoting its space; the correctly quoted launch was issued successfully. Ghost Pepper remains running, so the owner was asked to quit it before testing the shared shortcut. Live outcomes are still pending.

- User reported that opening the configured menu-bar app showed no window. The process sample showed an idle, responsive main loop and setup was already marked complete. Added the standard application-reopen delegate handler, and show Settings on a configured non-login launch. Rebuilt, verified the development signature, installed with a retained backup and relaunched. The owner confirmed Settings is visible. Live microphone/paste verification remains pending.
- GitHub delivery authorised by the owner. Pushed feat/lean-macos and opened draft PR https://github.com/jon-robbins/outloud-lite/pull/1. Source is not merged and no task is marked done.
