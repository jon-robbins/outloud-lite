# Dictate, clean up, paste and manage local history

- Covers: setup, menu bar panel, shortcut, popup, General/Models/History/Privacy settings, history search and result detail.
- Build: development-signed Release app under a distinct fork bundle identity. Debug fixture mode verifies the pipeline separately and bypasses keyboard/microphone input.
- Status: fixture verification passed; live keyboard, microphone and Accessibility checks await owner-assisted verification because the native UI connection is unavailable.

## Preconditions

Install Outloud Lite under the user's Applications folder. Use a fresh fork history. The pinned Parakeet model may be downloaded during setup. Apple Intelligence must be enabled and its on-device model available to exercise cleanup. Quit Ghost Pepper before testing the same Command + Option shortcut. Open an empty disposable TextEdit document and allow Microphone and Accessibility for Outloud Lite when prompted.

## Steps

1. Open Outloud Lite. Confirm setup describes local processing, shows Parakeet download state and leaves Open at login unselected.
2. Finish model setup. Reopen Outloud Lite from Finder or with `open "$HOME/Applications/Outloud Lite.app"` and confirm Settings comes forward. Open General settings and select Command + Option. Confirm cleanup availability is reported and context can be disabled.
3. Focus the empty TextEdit document. Hold Command + Option, speak a short sentence with a filler word, then release. Confirm the popup shows recording, transcribing and cleanup, then delivery. Recording must stop on release.
4. Confirm the completed text is inserted exactly once into the focused field. Paste into a second empty line manually and confirm the same final text remains on the clipboard.
5. Repeat in a Firefox editable field and Terminal. Confirm the popup never becomes the key window and the active field receives the result. Repeat in an Electron app — VS Code and the Claude app — with its text box focused: the result is pasted, not only copied. This needs the app's accessibility tree, which Outloud Lite asks for when the recording starts; a dictation in an Electron app that was never in front before may still only copy, and the next one pastes.
6. Press another key within the initial modifier chord to invoke an ordinary Command + Option shortcut. Confirm the unintended dictation is cancelled and no late paste follows.
7. Disable automatic paste and dictate. Confirm the result is copied, the popup explains recovery and no text is inserted. Re-enable it afterwards.
8. Enable focused-text context. Place a technical name in a selected or nearby range and dictate a sentence referring to it. Confirm cleanup preserves spoken meaning. Repeat with context disabled and with a secure field. The secure field supplies no context and receives no automatic paste.
9. Open History. Confirm the transcript, cleaned text, timestamp and model/outcome metadata are present, with no recording audio. Search for a term, copy a result and delete that result.
10. Keep History visible while dictating another result. Confirm the visible page refreshes and Load More does not duplicate entries. Search for an absent term, then clear history from Settings after confirmation. Confirm the database is empty.
11. Change the retention period and confirm expired results disappear from visible history as well as storage. Deterministic tests cover exact deadlines and month-end calendar behaviour.
12. Release the speech model manually while idle. Dictate again and confirm recording begins while the model loads. Repeat dictation immediately and confirm the loaded model is reused. Deadline tests cover the one-hour policy and busy-use deferral.
13. Inspect Privacy and model acknowledgements. Confirm they accurately describe local inference, optional context, text-only history and model downloads.

## Assertions

Final text remains on the clipboard, is pasted once into the active eligible field, and is retained in the fork's local history according to the selected retention. A refused, unavailable or unusable cleanup leaves recoverable raw text with a clear fallback status. Cancellation never causes a stale paste. The Mac app presents no lip-reading, camera, media-control, automatic correction-learning or recording-playback UI.

## Screen reader pass

With VoiceOver, repeat setup, the model download state, General settings, recording status and history search/detail/delete. Confirm controls have labels, keyboard focus follows the reading order, popup status is understandable without colour, and the popup does not steal focus. Where the driver cannot hear, inspect the accessibility tree. This pass is pending while the native UI bridge is unavailable.
