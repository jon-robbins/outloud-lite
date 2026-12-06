# Lean Mac verification

## Current evidence

- `OutloudKit/scripts/precommit` passed, including warnings-as-errors build, strict Swift formatting, 185 tests and the shared UI simulator build.
- `apps/macos/scripts/precommit` passed, including strict formatting and an unsigned Debug build.
- A Release build with macOS 26 deployment target succeeded on macOS 27.2.1.
- `apps/macos/scripts/release --build-only` produced an unsigned app archive and checksum. The notarisation branch passes shell syntax validation and awaits a Developer ID identity and Keychain notary profile.
- A separately installed development-signed app passed `codesign --verify --deep --strict --verbose=2`.
- The signed app's fixture report confirmed audio transcription/cleanup, short-text cleanup, clipboard output, text-only history and model metadata. Test clipboard contents were restored.
- The model, large-history and network-restricted benchmarks are recorded in [benchmarks/lean-macos.md](benchmarks/lean-macos.md).
- Specialised source review passed its six requested fixes. The later clock hardening uses a monotonic clock and passed the unit suite, with independent re-review unavailable because of a reviewer usage limit.

## Required live checks

The native UI bridge timed out for the custom app and TextEdit. The user authorised live verification and was asked to grant this new app Microphone and Accessibility permissions. Those permissions and the following observed behaviour must be confirmed before treating interactive verification as complete.

1. Complete model setup. Verify the app defaults to Parakeet, local Apple cleanup and opt-in login launch.
2. In TextEdit, hold Command and Option, speak a short sentence and release. Confirm recording stops on release, popup stages advance, cleaned text appears once in the active field and remains on the clipboard.
3. Repeat in Firefox and Terminal. Verify the popup never takes the insertion focus. Changing the hotkey while held cancels the recording.
4. Check a cancelled chord and rapid press/release. Confirm no stale paste occurs.
5. Disable cleanup, dictate, and confirm raw text is delivered. For an unavailable/rejected cleanup, confirm the recovery popup and history outcome.
6. Enable optional context and dictate a technical name visible in the selected or surrounding text. Confirm terminology is improved while spoken intent is retained. A secure field must supply no context and receive no automatic paste.
7. Open History, search, copy and delete a result. Dictate again with History visible and confirm it refreshes. Clear history after an empty search and confirm it is actually cleared.
8. Repeated dictations within an hour must reuse the speech model. Manual model release must work while idle. Deadline and active-use deferral are covered deterministically with clock-based tests; real one-hour idle observation remains optional additional evidence.
9. On a clean account or second Mac, verify first-run permissions, model preparation, offline behaviour after setup and minimum-platform compatibility.
10. After Developer ID signing/notarisation, verify Gatekeeper, the stapled ticket and the quarantined downloadable artifact.

## Delivery state

The GitHub fork and [draft PR #1](https://github.com/jon-robbins/outloud-lite/pull/1) exist. Implementation is on `feat/lean-macos`. It is not merged or marked done. The owner confirmed the corrected launch presents Settings. The development app is installed under `~/Applications/Outloud Lite.app`. Public submission, pricing and release upload remain owner-controlled operations.
