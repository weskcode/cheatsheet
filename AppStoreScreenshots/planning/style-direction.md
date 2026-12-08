# CheatSheet: Approved Screenshot Style Direction

**Current direction:** "Continuous", chosen 2026-12-08 and described in the
last section of this file. Render it with `templates/render_continuous.py` and
`templates/render_banners.py`. The sections before it are historical.

**Historical decision (2026-08-30):** Brand Gradient backdrop, eyebrow + headline caption, full-bleed
canvas with the device cropped at the bottom edge. Approved 2026-08-30 in two
passes:
1. Backdrop/palette choice, 3-option comp
   (`cheatsheet-screenshot-style-directions.html`).
2. Caption layout: the first pass had the caption overlaid *on top of* the
   device screen, overlapping real UI (correctly flagged as "crowded and not
   readable"). Rebuilt against real reference examples the user supplied
   (Claude, Eight Sleep, Nibble, Arc Search app-store screenshots) as a
   full-bleed canvas with the caption in dedicated space above the device,
   never overlapping, approved as "eyebrow + headline"
   (`cheatsheet-screenshot-style-v2.html`).

This gradient direction was replaced on 2026-12-08. `compose_screenshot.py`
still implements it for reference.

## System

- **Canvas**: full-bleed, exact required pixel size per device class (no
  rounded corners, no border, no card chrome on the canvas itself; this
  file IS the exported screenshot).
- **Backdrop**: `linear-gradient(165deg, #141923 0%, #1A2130 55%, #0D111C 100%)`,
  the app's own real `AppTheme.windowGradient` dark-mode stops
  (`CheatSheetApp/Sources/AppTheme.swift`), not an invented marketing color.
- **Caption zone**: top ~11% padding, left/right ~8% padding, left-aligned
  (not centered, matches the reference examples).
  - Eyebrow: ~3.2% of canvas width, SF Semibold, uppercase, manual letter
    tracking, color `#7FA6FF`.
  - Headline: ~8.8% of canvas width, SF Bold, line-height ~1.08, white,
    wrapped to fit the available width, one short benefit-first line where
    possible, two at most.
  - No subhead, no floating chip/pill badge over the device, both read as
    clutter against the reference examples; the eyebrow alone carries the
    "search theme" tag role.
- **Device frame**: drawn bezel (metal-gradient edge, rounded per device
  aspect, dynamic-island cutout for iPhone) at ~92% of canvas width,
  positioned so roughly the bottom ~9% of the device extends past the canvas
  edge, matches every one of the reference examples' "cropped, not
  floating" technique. Real captured app screen inside, never re-tinted to
  match the backdrop.
- **Type**: system San Francisco (`/System/Library/Fonts/SFNS.ttf`, variable
  font, Bold/Semibold instances), matches the app's own actual UI
  typography exactly, not an imported web font.

## Applies to

The full 15-concept shortlist in `shortlist.md`, across iPhone, iPad, and
Mac. iPad reuses the same phone-style bezel proportions adjusted for its own
aspect ratio; Mac needs a different frame treatment entirely (no phone
bezel: a window-chrome or bezel-free full-bleed treatment, since Mac
screenshots aren't phone-shaped).

## Mac (decided 2026-12-07)

Wes chose direction A, "same family as iPhone", over a real-desktop wallpaper
direction and a zoomed eyebrow-and-headline direction. Six images, one feature
each, on the brand gradient with the centered caption used by the iPhone set.
The app window is captured at about 1100 x 720 points so its text stays readable
at store size. The desktop widget and menu bar panel are live captures placed
beside the window, never mocked. Direction C below replaced this look on
2026-12-08.

## Localization

Once the English final set is approved end-to-end, produce a Spanish-
captioned twin: same backdrop/device/screen captures,
eyebrow + headline text translated, per
`Docs/app-store-localization-es.md`'s recommendation to target Spanish
(Mexico) only.

## All store art, direction C "Continuous" (decided 2026-12-08)

Wes chose direction C over "Note colors" (flat palette fields) and "Mono sheet"
(near-black with SF Mono lines). It replaces the dark-gradient look for every
store image: iPhone, iPad and Mac screenshots, the search card, the product page
header, featuring artwork and the website banner.

- Background `#EEF1F5`, captions SF Pro Bold in `#141923`, centered, two lines.
- One indigo `#5D6BFF` line runs through every slide at the same height, with a
  dot on each slide boundary, so the first three images read as one strip.
- Large upright devices. Slide 1 lifts an enlarged copy of the real widget out
  over the device so it reads at search-result size.
- Storyboard (approved): widget, note list (Mac: menu bar), plain-text
  formatting, Style, search, Trash.
- Never: gradient text, glow, sparkles, angled or scattered devices, invented
  reviews, numbers or awards.
