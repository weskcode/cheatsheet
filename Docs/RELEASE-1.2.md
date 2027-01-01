# CheatSheet 1.2: Release Checklist

Master index for shipping 1.2. State on 2026-12-24:

- iOS 1.2 has build 71 attached and is not yet submitted.
- Mac 1.2.1 (build 70) is live.
- Mac 1.2.2 (build 71) is approved and waits for a manual release.

Both platforms use manual release. History: the first submitted builds were
macOS **39** and iOS **42**, both from `4bef828`. iOS build 42 was rejected
under Guideline 2.1. Mac 1.2 (build 39) shipped first.

## Documents in this release kit

| Document | Contents |
| --- | --- |
| [`app-store-release-kit-1.2.md`](app-store-release-kit-1.2.md) | Every App Store Connect field: name, subtitle, description, keywords, promo text, what's new, category, age rating, review notes, URLs |
| [`app-store-localization-es.md`](app-store-localization-es.md) | The same fields in Spanish (Mexico) |
| [`testflight-1.2-what-to-test.md`](testflight-1.2-what-to-test.md) | The TestFlight "What to Test" tester message (full + short versions) |
| [`press-kit-1.2.md`](press-kit-1.2.md) | Fact sheet, journalist pitch email, Product Hunt copy, Apple editorial nomination text, social launch posts |
| [`../AppStoreScreenshots/final/`](../AppStoreScreenshots/final/README.md) | 18 store screenshots: 6 iPhone (1320×2868), 6 iPad (2064×2752) and 6 Mac (2880×1800), plus banners |

## Historical test pass: 1.2 / build 14

Run against a clean XcodeGen-generated project, both device families, both
platforms, on `release/1.2`.

This table records the earlier build-14 session. It is not verification of
submitted builds 39 or 42. Current UI-test evidence is in
[PR #13](https://github.com/weskcode/cheatsheet/pull/13), and the Mac rename
and SDK checks are in [PR #12](https://github.com/weskcode/cheatsheet/pull/12).

Recorded results (shared-machine load ~700–900):

| Check | Result |
| --- | --- |
| Config gates (project / localization / SDK) | 3/3 PASS |
| Unit tests (macOS) | 69 PASS |
| Unit tests (iOS) | 69 PASS |
| UI tests (iPhone) | 11 PASS |
| UI tests (iPad) | (running, prior full-session run: 11 PASS) |
| Release builds, universal binary, archives | (running, prior full-session run: all PASS, lipo arm64 + x86_64) |
| 20 shipped screenshot assets | exact sizes, no alpha |

App code changed since `f99d35b`: `e49be08` keeps the iPhone editor header controls on screen. Unit tests (69, macOS and iOS), the iPhone UI suite (11), and a universal Release build were re-run after it on 2026-10-01 against the Xcode 27 beta SDK, which verifies behavior but not submission readiness. Update this table from the
latest `finalsuite2` run if any step regresses.

## Signing and distribution: local archives

The team has no Xcode Cloud hours. Run tests and release archives locally, and
do not start Xcode Cloud runs.

1. Check that `CURRENT_PROJECT_VERSION` in `project.yml` exceeds every build
   already uploaded for either platform.
2. Create a clean `main` worktree and run `xcodegen generate` in it. Use
   XcodeGen 2.45.1 or later; an older one ships the archive with no app icon.
3. Run `Scripts/verify-build-sdk.sh` (without `--warn`),
   `Scripts/verify-project-config.sh` and `Scripts/verify-localization.sh`.
   Select a released Xcode, not a beta; `.xcode-version` records 27.2.
4. Run the tests: the `CheatSheet` (macOS), `CheatSheetiOS` and
   `CheatSheetiOSUI` schemes.
5. Archive with `xcodebuild -allowProvisioningUpdates`, which signs with
   Xcode's signed-in account. Use `CheatSheetiOS` for iOS and `CheatSheet` for
   macOS.
6. Upload the archive to App Store Connect. Each upload needs Wes's named
   approval.

## After upload: TestFlight

1. App Store Connect → your app → **TestFlight** tab → the new build.
2. Fill in **Test Information → What to Test** with the message from
   [`testflight-1.2-what-to-test.md`](testflight-1.2-what-to-test.md).
3. Add internal testers immediately (no review needed); external testers
   require Apple's brief TestFlight review first.
4. Once testers confirm the build is solid, move to submission.

## Submission for App Store review

1. App Store Connect → **App Information**: fill in Category, Age Rating,
   Content Rights per [`app-store-release-kit-1.2.md`](app-store-release-kit-1.2.md#1-app-information-one-time-or-confirm-unchanged).
2. The version page: paste in Name, Subtitle, Description, Keywords,
   Promotional Text, What's New, Support/Privacy URLs from the same file.
3. Upload the iPhone, iPad and Mac screenshots from `AppStoreScreenshots/final/`
   in filename order.
4. Select the build you just validated in TestFlight.
5. Paste the Review Notes block from the release kit.
6. Resolve any remaining open items flagged in the release kit before
   submitting.
7. **Add for Review.**

## Merge: after everything above is real and tested

Merge the release pull request into `main`, then tag it (see `CONTRIBUTING.md`):

```sh
git checkout main && git pull
git tag -a v<version> -m "CheatSheet <version>"
git push origin main --tags
```

Delete the release branch once its pull request has merged.
