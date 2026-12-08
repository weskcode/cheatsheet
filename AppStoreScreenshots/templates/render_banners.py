#!/usr/bin/env python3
"""Render the wide store and web banners in direction C from the same raw
captures as the screenshots. Output goes to final/banners/."""

from pathlib import Path

from PIL import Image, ImageDraw

from render_continuous import FIELD, INK, LINE, RAW, ROOT, device, font, mac_widget, mask, shadow, window

OUT = ROOT / "final" / "banners"
ICON = ROOT.parent / "Docs" / "Images" / "cheatsheet-app-icon.png"


def base(w, h, line_ratio=0.56):
    c = Image.new("RGBA", (w, h), FIELD + (255,))
    ImageDraw.Draw(c).line((0, int(h * line_ratio), w, int(h * line_ratio)), fill=LINE, width=max(12, w // 260))
    return c


def product_scene(c, x, y, scale):
    win = window("mac/A1-git-rescue.png", int(1900 * scale))
    shadow(c, win, (x, y))
    wid = mac_widget("mac/B2-widget-large.png", int(760 * scale))
    shadow(c, wid, (x + win.width - int(wid.width * 0.55), y + int(300 * scale)), opacity=100)
    phone = device("iphone/home-widget.png", int(820 * scale), "iphone")
    shadow(c, phone, (x + win.width + int(420 * scale), y - int(120 * scale)))


def header():
    c = base(3840, 1646)
    product_scene(c, 360, 300, 1.0)
    return c


def featuring():
    c = base(3840, 2160, 0.5)
    product_scene(c, 360, 420, 1.0)
    return c


def web():
    c = base(2560, 1280, 0.86)
    icon = Image.open(ICON).convert("RGBA").resize((300, 300), Image.LANCZOS)
    icon.putalpha(mask(icon.size, 68))
    shadow(c, icon, (180, 250), opacity=70, blur=30, dy=16)
    d = ImageDraw.Draw(c)
    d.text((180, 600), "CheatSheet", font=font(150), fill=INK)
    d.text((184, 790), "Pin commands and checklists", font=font(64, "Medium"), fill=(0x4A, 0x52, 0x60))
    d.text((184, 880), "iPhone, iPad and Mac", font=font(52, "Regular"), fill=(0x6B, 0x73, 0x80))
    win = window("mac/A1-git-rescue.png", 1300)
    shadow(c, win, (1180, 300))
    phone = device("iphone/home-widget.png", 560, "iphone")
    shadow(c, phone, (2560 - phone.width - 90, 420))
    return c


def main():
    OUT.mkdir(exist_ok=True)
    for name, make in [("product-page-header-3840x1646", header), ("featuring-3840x2160", featuring), ("web-banner-2560x1280", web)]:
        path = OUT / f"{name}.png"
        make().convert("RGB").save(path, "PNG")
        print(path.name)


if __name__ == "__main__":
    main()
