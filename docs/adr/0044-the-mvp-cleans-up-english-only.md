# 0044 – The MVP cleans up English only; German is removed from the cleanup prompt

- Status: accepted
- Date: 2026-12-10

## Context

Upstream wrote the cleanup prompt for a German and English speaker: German filler words and
comma rules, German dictation words and 7 of 13 worked examples in German. Measured on
2026-12-10 (`plans/LOCAL_CLEANUP_MODELS.md`), the small local models copied the German
examples: an English dictation came back in German on three of ten inputs, and one echoed the
wording of the German injection example. With the examples removed the language held but the
models stopped cleaning; with English-only examples the language held and the cleaning worked.

The user decided on 2026-12-10 that the MVP is English only.

## Decision

The cleanup prompt, its worked examples, the hesitation filter, the usability check of the
pipeline, the test inputs and the Mac app's strings are English only. The German injection example is replaced by an English one. The transcription models are
unchanged.

## Consequences

- The prompt is shorter and the same for Apple's model and the local models.
- A German dictation is cleaned up by instructions that do not mention German; the result is
  not measured and may keep fillers or change wording. Adding a language later means a
  language-matched example set, not more examples in one prompt.
- The German sounds and the German "also" rule of `HesitationFilter` are removed; "um" and "er"
  are removed everywhere, since they are not English words. The test inputs are English.
- The German translations are removed from the string catalogs of `OutloudKit`, `OutloudUI` and
  the Mac app, and from the bundle's language list; strings keep their English keys so that a
  language can be added later. The German sample recording is deleted.
- `apps/ios`, the lip-reading code and its German decoder are untouched: the Mac fork excludes
  lip reading (ADR 0041), and iOS is not part of this MVP.
- Parakeet v3 stays multilingual; an English-only transcription model is a separate decision.
