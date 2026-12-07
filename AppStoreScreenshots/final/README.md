# CheatSheet App Store screenshots

The current set contains six iPhone screenshots (`iphone-01.png` through
`iphone-06.png`), three iPad screenshots (`ipad-01.png` through `ipad-03.png`)
and six Mac screenshots (`mac-01.png` through `mac-06.png`). Upload them in
filename order. iPhone files are 1320 × 2868 pixels for the 6.9-inch slot, iPad
files are 2064 × 2752 for the 13-inch slot, and Mac files are 2880 × 1800. All
are RGB PNGs without transparency. Captions and sources are in `captions.tsv`.

Each image shows one feature. iPhone: Home Screen widget, note list, checklist,
Style, search and Trash. Mac: desktop widget, menu bar panel, checklist, Style,
search and Trash. The iPad images keep the earlier eyebrow-and-headline layout
from `compose()` and use `M2-note-open`, `M5-search` and `M4-font-menu`. All
captures were taken on 2026-12-07 in light mode; `iphone-01.png` is older and
unchanged.

## Capture and render

The iPhone UI test target has a dedicated `MarketingScreenshotTests` suite.
It launches the app with `-cheatsheet-seed-screenshot-demo` to show curated
reference notes. Run it on an installed iPhone simulator runtime, then export
the kept attachments and copy them to `AppStoreScreenshots/raw/iphone/` using
the attachment names from `captions.tsv`:

```sh
xcodebuild test -project CheatSheet.xcodeproj -scheme CheatSheetiOSUI \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=<existing 6.9-inch iPhone simulator>,OS=27.0' \
  -resultBundlePath /tmp/CheatSheet-Marketing-Captures.xcresult \
  -only-testing:CheatSheetiOSUITests/MarketingScreenshotTests
xcrun xcresulttool export attachments \
  --path /tmp/CheatSheet-Marketing-Captures.xcresult \
  --output-path /tmp/CheatSheet-Marketing-Attachments
```

The widget source is cropped from the existing
`Docs/Images/cheatsheet-iphone-widget.png` marketing capture.

The Mac window sources were captured from the Debug build at about 1100 × 720
points with `-cheatsheet-ui-testing -cheatsheet-skip-onboarding
-cheatsheet-seed-screenshot-demo -showWidgetHints NO`. The desktop widget and
menu bar panel were captured live on a Mac with a temporary demo note, which
was deleted afterwards. Copy the sources to `AppStoreScreenshots/raw/mac/`. The
raw capture directory is ignored by Git. Render the Mac set with
`python3 AppStoreScreenshots/templates/render_mac.py`.

Once the sources are present, render the final assets with:

```sh
python3 AppStoreScreenshots/templates/render_final.py
```

The renderer uses the approved centered-caption layout and the existing dark
CheatSheet gradient. Captions describe visible features. They are short enough
to read at App Store preview size.
