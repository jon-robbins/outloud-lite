# Privacy behaviour

Parakeet or the selected Whisper model recognises speech on the Mac. Cleanup explicitly uses Apple's on-device Foundation Models implementation. Optional context is read from the focused editable field on a background task, using Accessibility permission. Requested text ranges are bounded to 2,000 UTF-16 units and the final string to 2,000 characters, with app and window labels bounded separately. Secure fields are excluded. Context is reference material for terminology, is discarded after the dictation and is excluded from history.

The app keeps timestamps, raw and cleaned text, model identity and cleanup outcome in its local SQLite history. It stores no recording audio in the Mac history. Retention starts as unlimited and can be changed in Settings. Delete individual results or clear this app's history there. A failed history write is reported while leaving the result available for clipboard recovery.

The app uses Microphone permission for held recording and Accessibility permission for the modifier shortcut, context and paste. The recording popup does not take keyboard focus. The finished transcript remains on the system clipboard until another application or the user replaces it. Other apps with clipboard access may consequently read it.

Model downloads use pinned Hugging Face resources with integrity checks. Downloads and retries use the network. The first fork release uses manual updates. The app includes no advertising or analytics service. Local diagnostics should contain timings, counts and error categories, never dictated text or captured context. History is the explicit store for text the user chooses to retain.

Apple manages its on-device model and its system-process memory. Model availability depends on hardware, region, Apple Intelligence settings and readiness. If cleanup is unavailable, refuses, times out or returns an unusable answer, the app retains the raw transcript. Offline behaviour and the final packaged app's network traffic remain release checks. [Apple Foundation Models](https://developer.apple.com/foundation-models-framework)

An optional folder stores transcript copies as text, JSON or JSONL. These copies remain until the user removes them; history retention and deletion do not manage that folder. A folder in a synchronised location may be uploaded by its sync provider. Custom cleanup instructions are stored locally in app preferences. The Privacy settings tab has been removed; this document and first-launch information remain the privacy reference.
