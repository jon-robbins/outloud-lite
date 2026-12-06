# 0041 — Lean Mac dictation fork

Accepted on 6 December 2026 for this fork.

Reuse OutLoud v0.8.0 native capture, hotkey, overlay, Parakeet and Apple on-device cleanup. Remove camera/lip training, media control, correction learning and Sparkle from the Mac app. Use a distinct identity and fresh text-only paginated history. Add optional bounded Accessibility context and one-hour model release. This follows the user-approved plan and overrides upstream requirements for camera capture, original-field paste, restored clipboard and upstream signing. Deliver to the active editable field with the final text retained on the clipboard. Keep MIT attribution. Initial distribution is a Developer ID notarised Mac app. Investigate macOS 26 compatibility before lowering the deployment floor. SQLite uses the system library. Inference stays local as explicitly required by the user.
