# End-to-end coverage (`apps/macos`)

Execute the current fork flow under the user's approved verification session. Historical upstream test plans cover features removed from the Mac release and do not define its present acceptance criteria.

| Screen or route | Plan | Current state |
| --- | --- | --- |
| Setup and permissions | `lean-dictation.md` | Live verification pending |
| Menu bar and shortcut | `lean-dictation.md` | Live verification pending |
| Recording/transcription/cleanup popup | `lean-dictation.md` | Fixture pipeline passed; live pass pending |
| Automatic paste and clipboard recovery | `lean-dictation.md` | Clipboard fixture passed; AX insertion pending |
| General and Models settings | `lean-dictation.md` | Build passed; live pass pending |
| History search, detail, copy and deletion | `lean-dictation.md` | Persistence/pagination tests passed; live pass pending |
| Privacy and acknowledgements | `lean-dictation.md` | Content updated; live pass pending |

Additional non-UI evidence is in [the verification record](../../../docs/verification-lean-macos.md). Actual microphone/keyboard/Accessibility tests, VoiceOver and clean-install publication checks remain required before release.

- [Dictation controls, settings and transcript files](dictation-controls.md).
