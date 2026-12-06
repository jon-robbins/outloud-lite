# 0042 – Local Whisper inference and optional transcript copies

- Status: accepted
- Date: 2026-12-06

## Context

The owner requests smaller speech-model choices, editable local cleanup, audible capture boundaries and a simpler interface. They also request local transcript files without losing paginated history. Reusing the maintained native Whisper runtime avoids shipping Python or model conversion tooling; Apple cleanup remains local.

## Decision

Use the WhisperKit product of Argmax Open-Source SDK 1.1.1, with pinned compiled Tiny/Base/Small variants and their original OpenAI tokenizer assets. ModelStore downloads and verifies every asset. Inject the parsed local tokenizer before loading models, bypassing SDK cache search and network fallback; request text only without word alignment. Retain one selected engine. Gate capture on readiness and held shortcut, with distinct start and stop cues.

Keep SQLite as the Mac history owner and add optional copies through HistoryStore. JSONL appends daily structured records; text/JSON use individual result IDs. Use nonblocking locks and bounded recovery for interrupted JSONL tails. Exported files remain independent of history deletion and retention. Keep canonical text separate from the trailing space used for clipboard/paste delivery.

## Consequences

Whisper adds native inference code and tokenizer assets; weights download only when requested. SDK updates must preserve offline loading and decoding token contracts. The private tokenizer adapter exposes no word alignment. File-export warnings do not undo history or discard the clipboard result. The resizable Settings window owns history and editable cleanup instructions; the menu needs only Settings and Quit. Complete Argmax licence and vendored dependency notices accompany distribution.
