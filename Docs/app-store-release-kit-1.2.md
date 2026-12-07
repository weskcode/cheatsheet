# CheatSheet 1.2: App Store Release Kit

Draft metadata for version **1.2**. iOS 1.2 was rejected under Guideline 2.1
(Information Needed) with build 42. The replacement candidate removes the
TelemetryDeck SDK and builds from `main` in Xcode Cloud. The physical-device
recording remains pending. Character counts below are measured from these
draft text blocks.

Spanish listing copy is drafted in
[`Docs/app-store-localization-es.md`](app-store-localization-es.md).
Live app-info and iOS/Mac 1.2 version queries returned only en-US on
2026-11-04. Runtime Spanish support and staged Spanish store metadata are
separate checks. Reconcile the Spanish draft's app name before staging it.

---

## 1. App Information (one-time, or confirm unchanged)

| Field | Value |
| --- | --- |
| App Name | `Liquid Glass Notes: CheatSheet` |
| Bundle ID | `com.wesleykeetch.wesleycheatsheet` |
| SKU | `com.wesleykeetch.wesleycheatsheet` (existing, immutable) |
| Primary Language | English (U.S.) |
| Primary Category | **Productivity** |
| Secondary Category | **Developer Tools** (verified in ASC on 2026-11-04) |
| Content Rights | **No**: the app contains no third-party content (all content is the user's own local notes) |

## 2. Age Rating: 4+

The existing ASC age rating is **FOUR_PLUS**. The live declaration reports
content-frequency answers **NONE** and the listed feature booleans false.
Preserve the existing answers unless a product change requires reassessment.
A 4+ rating is separate from the Made for Kids designation.

The iOS candidate contains no third-party SDK. CheatSheet's own privacy
manifests declare no collected data; see section 10.

## 3. App Name (30/30 characters)

```
Liquid Glass Notes: CheatSheet
```

The name is shared by the iOS and Mac listings. Wes chose to keep it on
2026-12-07 after the risk of using Apple's "Liquid Glass" term was raised.
The installed display name is CheatSheet.

## 4. Subtitle (27/30 characters)

```
Pin commands and checklists
```

Shared by both platforms. It adds "pin", "commands" and "checklists", which
the name lacks, so keywords need not repeat them.

## 5. Promotional Text

Editable any time without a new build or review.

iOS (159/170 characters):

```
Pin the note you keep looking up to your Home Screen: git commands, a release checklist, keyboard shortcuts. Notes stay on your device, and there's no account.
```

Mac (127/170 characters). This can change on the live Mac 1.2 version now:

```
Pin the note you keep looking up to your desktop, or open it from the menu bar. Notes stay on your Mac, and there's no account.
```

## 6. Description

Written with the humanizer rules. Every claim is checked against the code.
Earlier drafts claimed an iOS menu bar widget and that nothing ever leaves the
device; both were removed.

iOS (943/4,000 characters):

```
CheatSheet is for the short notes you look up over and over: git commands, a release checklist, keyboard shortcuts, the flags you always forget.

Pin one note and it appears in a Home Screen widget, in small, medium, or large. When you edit the note, the widget updates to match.

Notes are plain text. Start a line with # for a heading, - for a bullet, or - [ ] for a checklist item, and previews and the widget show it formatted. Mark an item done with - [x].

Each note gets one of ten colors, one of four fonts (Mono, System, Rounded, or Serif), and one of three text sizes. Search checks titles and note text as you type. On iPad, the note list and the editor sit side by side.

Deleted notes stay in Trash for 30 days, so you can bring back one you removed by mistake.

There's no account. Notes are stored on your device and the app works offline. CheatSheet is open source under the MIT license and is available in English and Spanish.
```

Mac 1.2.1 (942/4,000 characters):

```
CheatSheet is for the short notes you look up over and over: git commands, a release checklist, Xcode shortcuts, the flags you always forget.

Pin one note to a widget on your desktop or in Notification Center, in small, medium, or large. The menu bar icon opens your pinned note, your five most recent notes, and a field for a new note.

Notes are plain text. Start a line with # for a heading, - for a bullet, or - [ ] for a checklist item, and previews and the widget show it formatted. Mark an item done with - [x].

Each note gets one of ten colors, one of four fonts (Mono, System, Rounded, or Serif), and one of three text sizes. Search checks titles and note text as you type.

Deleted notes stay in Trash for 30 days, so you can bring back one you removed by mistake.

There's no account. Notes are stored on your Mac and the app works offline. CheatSheet is open source under the MIT license and is available in English and Spanish.
```

## 7. Keywords

Keywords skip words already in the name or subtitle. "cheat" and "sheet" are
separate because the name has them only as one word.

iOS (98/100 characters):

```
cheat,sheet,snippets,git,terminal,shell,code,developer,shortcuts,reference,todo,sticky,home,screen
```

Mac 1.2.1 (97/100 characters):

```
cheat,sheet,snippets,git,terminal,shell,code,developer,shortcuts,reference,sticky,menubar,desktop
```

## 8. What's New in This Version

The first iOS release has no editable What's New field; leave it blank as
documented in [`physical-device-qa.md`](physical-device-qa.md).

Mac 1.2.1 (304/4,000 characters). Mac 1.2 (build 39) is live, so
this lists only what changed since that build:

```
What's new in 1.2.1:
- Color, font, and text size are now together in Style, above the editor.
- The widget no longer repeats a note's title when the note starts with it as a heading.
- After you restore a note and leave Trash, that note stays selected.
- The app no longer includes an analytics library.
```

The 1.2 draft below is kept for reference only:

```
What's new in 1.2:
- Spanish localization throughout the app and widget.
- A redesigned note editor with color, font, and text-size controls in Style.
- Improved note navigation and editor layouts on iPhone, iPad, and Mac.
- Fixed headings such as C# and F# losing their trailing character in previews and widgets.
```

Physical QA and final-candidate checks remain pending. No iOS 26 floor test
was run in this session; local policy forbids restoring that runtime.

## 9. URLs and contact email

| Field | Value |
| --- | --- |
| Support URL | `https://cheatsheet.apphq.online/` |
| Marketing URL | `https://cheatsheet.apphq.online/` (branded landing page) |
| Privacy Policy URL | `https://cheatsheet.apphq.online/privacy` (corrected policy published) |
| App Review contact email | `weskcode@duck.com` (Wes chose it on 2026-12-07; ASC had `keetchcode@gmail.com`) |

The URL table describes iOS and app-level privacy fields. Mac support remains
`https://github.com/weskcode/cheatsheet/issues` and its marketing URL is empty.
No Mac field was changed.

The corrected AppHQ privacy policy was published and read back on 2026-11-04.
It says TelemetryDeck is included but disabled. That stays true for Mac build
39 only; update the hosted policy after the SDK-free builds ship.
The existing name, contact, download URL, and description fields were preserved.
The separate GitHub Pages policy previously described active analytics signals;
its deployment remains unverified. App Store Connect uses the corrected AppHQ URL.

## 10. App Privacy ("Nutrition Label") questionnaire

The published answer for version 1.2 is **Data Not Collected**. The TelemetryDeck
SDK was removed from every target on 2026-12-07 (Wes's decision). The app and
widget manifests set `NSPrivacyCollectedDataTypes` to an empty array and
tracking to false. With no third-party manifest left, the iOS archive's
aggregate privacy report matches Data Not Collected.

Mac 1.2 (build 39) is live and contains the disabled SDK. Its
own privacy manifest declares Product Interaction and Device ID for Analytics.
A later Mac build drops it.

## 11. Screenshots

Available in [`AppStoreScreenshots/final/`](../AppStoreScreenshots/final/README.md):
6 iPhone (1320×2868), 3 iPad (2064×2752), and 6 Mac (2880×1800) images,
all recaptured on 2026-12-07 except `iphone-01.png`. App Store Connect still has
the earlier 10 iPhone, 3 iPad, and 3 Mac screenshots. iPhone and iPad uploads
go with the iOS 1.2 resubmission; Mac uploads need the new Mac 1.2.1 version.

## 12. Review notes draft (2,963/4,000 characters)

This answers Apple's six requests. Replace the three recording placeholders
with the verified device, OS version, and TestFlight build before staging it.
Upload the recording as an App Review attachment. Do not submit this block with
placeholders. Mac 1.2 is live; Mac 1.2.1 gets its own review notes.

```
CheatSheet 1.2 - Additional review information

1. Physical-device demonstration
A screen recording is attached in App Review Information. It begins on the Home Screen, launches the app, and shows the typical flow: onboarding, creating and editing a note, Style, search, pinning a note, the Home Screen widget, Settings, and Trash and restore.
Device: [INSERT DEVICE MODEL], iOS [INSERT VERSION], CheatSheet 1.2 ([INSERT BUILD]) from TestFlight.
The app has no accounts, user-generated content shared with others, or paid content, so those flows are not shown.

2. Purpose and audience
CheatSheet is a personal notes and checklist app for the general public, including developers who keep coding notes and command reminders. Short reference text that people look up often, such as commands or checklists, gets lost in long notes apps and browser tabs. CheatSheet keeps it one tap away and can show one note in a Home Screen widget. It is not restricted to a business or organization.

3. Setup and main features
No account, login credentials, sample files, or external hardware are required. Complete onboarding if shown. Open a starter note or tap New Note, then enter a title and text.

Try these lines to see formatting in previews and widgets:
# Heading
- Item
- [ ] Incomplete task
- [x] Completed task

Tap Style above the editor to change color, font style, and text size. Search finds notes by title and text. Move a note to Trash, open Show Trash, and restore it. Trash keeps notes for 30 days; permanent deletion is also available.

Open a note and tap the pin control labeled Use in Widget. Add the CheatSheet widget from the Home Screen widget picker on iPhone or iPad. Small, medium, and large widgets show the selected note. Pin another note to change it.

Settings includes Show widget setup hint, Show onboarding next launch, and a Privacy Policy link.

Users write private local notes. There are no accounts, public posting, social feeds, subscriptions, or in-app purchases. Registration, login, account deletion, content reporting and blocking, and paid-content flows do not apply.

4. External services and tools
Core features use only Apple frameworks: SwiftUI, SwiftData, and WidgetKit, with an App Group container shared with the widget. Notes are stored on the device and all note features work offline. The app contains no third-party SDKs and uses no external authentication, payment, analytics, AI, or content service. The Privacy Policy and support links open in Safari: https://cheatsheet.apphq.online/privacy

5. Regional behavior
The app functions the same in all regions where it is distributed. The app and widget support English and Spanish, with locale-aware dates and times.

6. Regulated services and third-party material
CheatSheet is a personal productivity tool. It does not operate in a regulated industry and contains no protected third-party material. Users enter their own notes. No credentials or licenses are required.
```

App Store Connect also asks for App Review Contact Information: a separate
first name, last name, phone number, and email, kept for Apple's internal
use during review. The email is `weskcode@duck.com`.

---

## Release state

Both 1.2 versions use **MANUAL** release. On 2026-12-07, iOS 1.2 was
**REJECTED** (Guideline 2.1) and Mac 1.2 (build 39) was **READY_FOR_SALE**. The
next Mac release is 1.2.1. No release setting was changed. Uploads, metadata
publication and submission each still need Wes's named approval.

## Open items: need you or App Store Connect access

- **Physical QA and final candidate**: all 23 unique UI cases have passing SE
  evidence across two test binaries. The 21 unchanged cases passed at `c5cf88e`
  with diff `8ba18be2`. The corrected sweep and marketing cases passed after a
  signed rebuild at `e8d61de` with reviewed diff `e4ac9581`. That exact five-file
  correction is committed as `489cd91`. The rebuild took 10.04 seconds; both
  affected cases passed with no failures, skips, or runtime warnings. This is
  combined evidence, not a single 23-case run on one binary. Earlier capacity
  stops, automation timeouts, and the failed diagnostic are historical evidence.
  The owner reports normal-disk cold-relaunch persistence, with limited installed
  binary identification. Actual widgets, VoiceOver, Mac Quick Capture, physical
  iPad checks, and final-candidate recording and screenshot parity remain pending.
  Mac minimum-window editing and Style opening and dismissal passed separately.
- **Privacy policies and App Privacy**: the corrected AppHQ policy is published,
  and a restored web-session check on 2026-11-04 confirmed Data Not Collected
  is published in ASC. The approved owned-manifest correction is applied.
  The Settings link opened Safari in a passing physical SE test at source
  `0a55950`; final-candidate runtime and archive privacy
  aggregation checks remain pending as described in section 10.
- **Mac App Store screenshots**: the uploaded set contains three images.
  Six 2880×1800 images exist locally, `mac-01.png` through `mac-06.png`.
  They replace the uploaded set when Mac 1.2.1 is prepared.
- **Compatibility and declarations**: the restored web session confirmed
  iOS-on-Mac and iOS-on-Vision-Pro are enabled; neither setting was changed.
  This readback does not prove runtime compatibility. The returned medical-device
  declaration is pending but optional (`required=false`); no required pending
  declaration was returned. Trader self-assessment remains open as described
  below. Do not change declarations or compatibility settings without named
  approval.
- **Trader self-assessment**: the owner reports business or professional activity
  and an existing non-trader declaration. Owner self-assessment and confirmation
  of the account and app declarations remain pending. No DSA declaration change
  or publication of contact information is authorized or made.
  Current agreement readback has no pending alert; do not treat the former
  Schedule 2 alert or expired web session as current blockers.
