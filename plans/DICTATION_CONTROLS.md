# Dictation controls and transcript files

## Status

Implementation started on 6 December 2026 on the existing feature branch, following the owner's requested changes.

## Scope and decisions

- Play a ready/start cue when the selected speech model is loaded, the shortcut remains held and microphone capture starts. Releasing during preparation cancels without recording. Stop capture on release and play a different cue immediately, before processing.
- Offer Parakeet plus Whisper Tiny, Base and Small, each in multilingual and English-only variants. Use official WhisperKit SDK/CoreML sources and original OpenAI tokenizer repositories, with pinned revisions and hashes. Label conversion provenance and retain one selected model.
- Persist an editable local cleanup prompt with Restore Default. Default worked examples apply to the default prompt; edited prompts receive their own instruction session. Keep input/context framing and recovery behaviour.
- Embed paginated recent history in resizable Settings, remove the Privacy tab and use a compact native menu with Settings and Quit. Label login launch Run at startup.
- Deliver a trailing space unless text already ends in whitespace. Store canonical transcript text independently of delivery spacing.
- Add an optional transcript-file destination and JSONL, text and JSON formats. JSONL is the default for appended structured results. File writes run through the history owner, preserve history on export failures, and report errors. Keep memory bounded and recover an incomplete final JSONL line before appending.

## Tasks

1. Extend the pinned model catalogue and downloader with source provenance and local tokenizer assets. Verify hashes, model-specific deletion, offline loading and switching.
2. Add readiness-gated capture and sound cues. Verify release during loading, cancellation, microphone failure and immediate stop notification.
3. Persist/edit the cleanup prompt. Verify restored defaults and per-dictation prompt snapshots.
4. Embed history and simplify menu/settings. Verify pagination, search, resize and export configuration.
5. Implement transcript-file writing and delivery spacing. Test formats, malformed-tail recovery and filesystem failure while retaining history.
6. Run package/Mac checks and real Whisper Tiny/Parakeet fixtures, review the diff, update the draft PR and prepare a signed development update. Live microphone/sound verification uses the owner's existing approval and must avoid interrupting an active recording.
