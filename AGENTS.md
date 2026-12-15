# CheatSheet agent notes

Owner rulings that Codex and worktree sessions must follow. Claude memory does not reach them.

## App Store listing (2026-12-07)

- Keep the app name `Liquid Glass Notes: CheatSheet`. Wes chose this after the Apple-trademark risk of "Liquid Glass" was raised. Do not propose a rename again unless App Review objects.
- The Mac app ships as 1.2.2 (build 71, 2026-12-15) after 1.2.1; iOS stays 1.2 until its first approval. The Mac targets override `MARKETING_VERSION` in `project.yml`.
- Store art uses direction C "Continuous" (2026-12-08), recorded in `AppStoreScreenshots/planning/style-direction.md`. iPhone, iPad and Mac sets have 6 images each, one feature per image.
- Mac screenshots use real captures. The desktop widget is captured live on a Mac, never mocked.
- All store and review copy goes through the `humanizer` skill.
- The TelemetryDeck SDK is removed. Adding any analytics SDK needs a new owner decision.

## Builds and CI (2026-12-07)

- The team has no Xcode Cloud hours. Run tests and release archives locally; do not start Xcode Cloud runs.
- Release builds are archived from a clean `main` worktree with `xcodebuild -allowProvisioningUpdates`, which uses Xcode's signed-in account for App Store signing.
- `CURRENT_PROJECT_VERSION` in `project.yml` must exceed every build already uploaded for either platform. Build 70 follows iOS 63 and the cancelled Xcode Cloud runs 68 and 69. Build 71 (2026-12-13) carries the fixes merged after build 70, for iOS 1.2 and Mac 1.2.2.
- Spanish store listings wait for a later version (Wes, 2026-12-15); the app itself already supports Spanish.
- iOS review needs a physical-iPhone screen recording attached in App Review Information. Wes records it.
