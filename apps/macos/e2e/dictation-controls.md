# Dictation controls, settings and transcript copies

## Preconditions

Use a separately signed development build and test history; microphone, shortcut and paste verification requires the owner's existing approval. Quit other apps using the same shortcut. Preserve the clipboard. Use synthetic text/audio and a temporary export folder.

## Steps and assertions

1. Open Settings from the menu icon. Both clicks show only Settings and Quit. Resize Settings, close and reopen: layout remains usable and frame restores. General says Run at startup. No Privacy tab appears.
2. Open History, with more than 50 synthetic results. It shows multiple rows, loads another page, searches, selects/copies details and deletes a result. Close Settings; no history query or audio player remains active.
3. Choose an export folder. Dictate twice using JSONL: `transcripts.jsonl` contains two independently decodable records. Select Text: both results append to one file for the day. Select JSON: each dictation makes a separate file. History deletion does not remove copies. Stop Saving Files prevents future copies. An unavailable folder reports a visible warning and leaves history and clipboard intact.
4. Hold the shortcut with a cold selected model: Loading speech model appears and no microphone starts until ready. Release early: no recording/start cue. Re-press while loading: only one recording starts after ready. Ready cue occurs once; release produces the distinct stop cue before processing. Cancellation and microphone denial cannot produce a spurious start cue.
5. In Models, choose Tiny English-only from the grouped picker: a download row appears, the current model stays in use, and it switches when the download ends. "On this Mac" lists installed models with the total size; the model in use has no enabled Delete. Choose/download Tiny English-only from Models, verify pinned assets, transcribe the English fixture offline. Switch to Parakeet and verify again. Only the selected engine remains resident; model controls are disabled during preparation/recording/processing.
6. Edit cleanup instructions; the next recording uses them, while the current recording keeps its prepared instructions. Restart retains the prompt. Restore Default and blank both use the original prompt. Transcripts resembling instructions remain data.
7. Paste two dictations into the same active text field. There is a separating space after the first period. Clipboard matches delivered text; canonical history and export text have no added delivery space. Existing trailing whitespace is preserved.

## Screen reader pass

Tab labels, model picker, prompt editor, export folder/format controls, history selection and destructive confirmation remain named and keyboard accessible. Ready/stop sounds supplement the visible recording state.
