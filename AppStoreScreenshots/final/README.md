# CheatSheet App Store art

Every image uses direction C, "Continuous", chosen by Wes on 2026-12-08 and
described in `../planning/style-direction.md`: a light `#EEF1F5` field, one
indigo line through every slide, centered captions and large upright devices
showing real captures.

## Files

| Files | Size (px) | App Store slot |
| --- | --- | --- |
| `iphone-01.png` to `iphone-06.png` | 1320 × 2868 | iPhone 6.9-inch |
| `ipad-01.png` to `ipad-06.png` | 2064 × 2752 | iPad 13-inch |
| `mac-01.png` to `mac-06.png` | 2880 × 1800 | Mac |
| `banners/product-page-header-3840x1646.png` | 3840 × 1646 | Product page header (size not yet confirmed in App Store Connect) |
| `banners/featuring-3840x2160.png` | 3840 × 2160 | Featuring nomination art (16:9 assumed) |
| `banners/web-banner-2560x1280.png` | 2560 × 1280 | Website and README |

All files are RGB PNGs without transparency. Upload screenshots in filename
order. `storyboard.tsv` lists each slide's caption and capture.

## Capture

Raw captures live in `AppStoreScreenshots/raw/`, which Git ignores.

- iPhone and iPad app screens: run the `MarketingScreenshotTests` UI suite on
  an existing 6.9-inch iPhone or 13-inch iPad simulator in light mode with the
  status bar set to 9:41, export the attachments with
  `xcrun xcresulttool export attachments`, and copy them to `raw/iphone/` or
  `raw/ipad/` under their attachment names (`M1-library.png` and so on). The
  suite seeds demo notes in memory with `-cheatsheet-seed-screenshot-demo`.
- Home Screen widgets: run the normal app (no launch arguments), create the
  demo note "Git Rescue", pin it, add the Large CheatSheet widget at the top of
  the Home Screen, and save `raw/iphone/home-widget.png` or
  `raw/ipad/home-widget.png`.
- Mac app window and menu bar panel: capture the Debug app at about
  1100 × 720 points with `-cheatsheet-ui-testing -cheatsheet-skip-onboarding
  -cheatsheet-seed-screenshot-demo -showWidgetHints NO`. These demo notes live
  in memory only.
- Mac desktop widget: the widget reads the App Group, so launch the Debug app
  normally (no arguments), create and pin the demo note "Git Rescue", add the
  Large widget to the desktop, and capture it. Delete the demo note afterwards,
  then pin your previous widget note again if you had one.
  Save every Mac file in `raw/mac/` under the names in `storyboard.tsv`.

## Render

```sh
python3 AppStoreScreenshots/templates/render_continuous.py
python3 AppStoreScreenshots/templates/render_banners.py
```

The scripts need Pillow and the system San Francisco font.
