# CheatSheet agent notes

Owner rulings that Codex and worktree sessions must follow. Claude memory does not reach them.

## App Store listing (2026-12-07)

- Keep the app name `Liquid Glass Notes: CheatSheet`. Wes chose this after the Apple-trademark risk of "Liquid Glass" was raised. Do not propose a rename again unless App Review objects.
- The Mac app ships as 1.2.1 with a refreshed listing; iOS stays 1.2 until its first approval. The Mac targets override `MARKETING_VERSION` in `project.yml`.
- The iPhone screenshot set has 6 images, one feature each, in the approved centered-caption style.
- Mac screenshots use real captures. The desktop widget is captured live on a Mac, never mocked.
- All store and review copy goes through the `humanizer` skill.
- The TelemetryDeck SDK is removed. Adding any analytics SDK needs a new owner decision.
