#!/usr/bin/env python3
"""Render the Mac set in direction A: brand gradient, centered caption, a
readable app window, and real widget or menu bar captures beside it."""

import csv
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from compose_screenshot import GRADIENT_STOPS, HEADLINE_COLOR, diagonal_gradient, rounded_mask, sf_font

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "raw" / "mac"
W, H = 2880, 1800
# Wallpaper margin around each live widget capture, in pixels (left, top, right, bottom).
WIDGET_INSETS = {"B1-widget-medium.png": (80, 102, 103, 103), "B2-widget-large.png": (104, 104, 104, 106)}


def load(name):
    return Image.open(RAW / name).convert("RGBA")


def rounded(img, width, radius):
    height = round(img.height * width / img.width)
    img = img.resize((width, height), Image.LANCZOS)
    img.putalpha(rounded_mask(img.size, radius))
    return img


def widget(name, scale):
    img = load(name)
    left, top, right, bottom = WIDGET_INSETS[name]
    img = img.crop((left, top, img.width - right, img.height - bottom))
    return rounded(img, int(img.width * scale), int(min(img.size) * scale * 0.16))


def paste_with_shadow(canvas, img, xy):
    blur, pad = 36, 120
    shadow = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    shape = Image.new("RGBA", img.size, (0, 0, 0, 105))
    shape.putalpha(img.split()[3].point(lambda a: a * 105 // 255))
    shadow.alpha_composite(shape, (pad, pad))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(blur)), (xy[0] - pad, xy[1] - pad + 18))
    canvas.alpha_composite(img, xy)


def caption(canvas, text):
    draw = ImageDraw.Draw(canvas)
    font = sf_font(int(W * 0.036), "Bold")
    y = int(H * 0.06)
    for line in text.split("\n"):
        width = draw.textlength(line, font=font)
        draw.text(((W - width) / 2, y), line, font=font, fill=HEADLINE_COLOR)
        y += int(font.size * 1.12)


def scene(layout, sources):
    canvas = diagonal_gradient(W, H, 165, GRADIENT_STOPS).convert("RGBA")
    window_name, *extras = sources
    if layout == "window":
        win = rounded(load(window_name), 2240, 26)
        paste_with_shadow(canvas, win, ((W - win.width) // 2, 450))
    elif layout == "widget":
        win = rounded(load(window_name), 1900, 26)
        paste_with_shadow(canvas, win, (220, 470))
        large = widget(extras[0], 1.15)
        paste_with_shadow(canvas, large, (W - large.width - 200, 620))
    elif layout == "menubar":
        win = rounded(load(window_name), 1900, 26)
        paste_with_shadow(canvas, win, (220, 500))
        panel = load(extras[0])
        panel = panel.resize((int(panel.width * 1.05), int(panel.height * 1.05)), Image.LANCZOS)
        panel.putalpha(rounded_mask(panel.size, 30))
        paste_with_shadow(canvas, panel, (W - panel.width - 260, 400))
    else:
        raise ValueError(layout)
    return canvas


def main():
    with (ROOT / "final" / "captions.tsv").open(newline="") as manifest:
        for row in csv.DictReader(manifest, delimiter="\t"):
            if row["device"] != "mac":
                continue
            layout, *sources = row["source"].split("+")
            canvas = scene(layout, sources)
            caption(canvas, row["caption"].replace("\\n", "\n"))
            output = ROOT / "final" / f"mac-{row['order']}.png"
            canvas.convert("RGB").save(output, "PNG")
            print(output.name)


if __name__ == "__main__":
    main()
