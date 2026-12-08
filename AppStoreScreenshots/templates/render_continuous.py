#!/usr/bin/env python3
"""Render every store image in direction C, "Continuous": a light field, one
indigo line through all slides, large upright devices and real captures.
Slides come from final/storyboard.tsv; raw captures live in raw/ (git-ignored)."""

import csv
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "raw"
FINAL = ROOT / "final"
SF = "/System/Library/Fonts/SFNS.ttf"
FIELD = (0xEE, 0xF1, 0xF5)
INK = (0x14, 0x19, 0x23)
LINE = (0x5D, 0x6B, 0xFF)
SPEC = {
    # canvas, caption size, caption top, device width, device top, line y
    "iphone": dict(size=(1320, 2868), cap=112, cap_top=240, dev_w=1000, dev_top=700, line_y=1500),
    "ipad": dict(size=(2064, 2752), cap=120, cap_top=230, dev_w=1880, dev_top=600, line_y=1400),
    "mac": dict(size=(2880, 1800), cap=100, cap_top=110, dev_w=2440, dev_top=400, line_y=1000),
}


def font(size, weight="Bold"):
    f = ImageFont.truetype(SF, size)
    f.set_variation_by_name(weight)
    return f


def mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius, fill=255)
    return m


def load(rel):
    return Image.open(RAW / rel).convert("RGBA")


def device(rel, width, kind):
    shot = load(rel)
    bezel = int(width * (0.035 if kind == "iphone" else 0.022))
    sw = width - 2 * bezel
    sh = round(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    radius = 0.135 if kind == "iphone" else 0.04
    shot.putalpha(mask(shot.size, int(sw * radius)))
    frame = Image.new("RGBA", (width, sh + 2 * bezel), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle(
        (0, 0, width - 1, sh + 2 * bezel - 1), int(width * (0.16 if kind == "iphone" else 0.055)), fill=(18, 18, 20, 255))
    frame.alpha_composite(shot, (bezel, bezel))
    if kind == "iphone":
        w, h = int(sw * 0.3), int(sw * 0.085)
        top = bezel + int(sw * 0.03)
        ImageDraw.Draw(frame).rounded_rectangle(((width - w) // 2, top, (width + w) // 2, top + h), h // 2, fill=(0, 0, 0, 255))
    return frame


def window(rel, width):
    img = load(rel)
    img = img.resize((width, round(img.height * width / img.width)), Image.LANCZOS)
    img.putalpha(mask(img.size, int(width * 0.012)))
    return img


def cut(img, box, width, radius_ratio=0.075):
    img = img.crop(box)
    img = img.resize((width, round(img.height * width / img.width)), Image.LANCZOS)
    img.putalpha(mask(img.size, int(width * radius_ratio)))
    return img


def shadow(canvas, img, xy, opacity=60, blur=44, dy=26):
    pad = blur * 3
    layer = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    solid = Image.new("RGBA", img.size, (0, 0, 0, 255))
    solid.putalpha(img.split()[3].point(lambda a: a * opacity // 255))
    layer.alpha_composite(solid, (pad, pad))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)), (xy[0] - pad, xy[1] - pad + dy))
    canvas.alpha_composite(img, xy)


def caption(canvas, x_center, top, text, size):
    draw = ImageDraw.Draw(canvas)
    f = font(size)
    for i, line in enumerate(text.split("\n")):
        draw.text((x_center - draw.textlength(line, font=f) / 2, top + i * int(size * 1.1)), line, font=f, fill=INK)


WIDGET_INSETS = {"mac/B2-widget-large.png": (104, 104, 104, 106), "mac/B1-widget-medium.png": (80, 102, 103, 103)}


def mac_widget(rel, width):
    img = load(rel)
    l, t, r, b = WIDGET_INSETS[rel]
    return cut(img, (l, t, img.width - r, img.height - b), width, 0.16)


def render(kind, rows):
    spec = SPEC[kind]
    W, H = spec["size"]
    y = spec["line_y"]
    r = W // 38
    for i, row in enumerate(rows):
        frame = Image.new("RGBA", (W, H), FIELD + (255,))
        d = ImageDraw.Draw(frame)
        d.line((0, y, W, y), fill=LINE, width=max(10, W // 94))
        # Half dots on each shared edge join into one dot across neighbouring slides.
        if i > 0:
            d.ellipse((-r, y - r, r, y + r), fill=LINE)
        if i < len(rows) - 1:
            d.ellipse((W - r, y - r, W + r, y + r), fill=LINE)
        draw_slide(frame, kind, spec, row)
        out = FINAL / f"{kind}-{row['order']}.png"
        frame.convert("RGB").save(out, "PNG")
        print(out.name)


def draw_slide(frame, kind, spec, row):
    W, H = spec["size"]
    caption(frame, W // 2, spec["cap_top"], row["caption"].replace("\\n", "\n"), spec["cap"])
    src = row["source"]
    if kind == "ipad" and len(row.get("zoom", "").split(",")) == 2:
        scale, anchor = row["zoom"].split(",")
        dev = device(src, int(spec["dev_w"] * float(scale)), kind)
        x = 120 if anchor == "left" else W - dev.width - 120
        shadow(frame, dev, (x, spec["dev_top"]))
    elif kind in ("iphone", "ipad"):
        dev = device(src, spec["dev_w"], kind)
        shadow(frame, dev, ((W - dev.width) // 2, spec["dev_top"]))
        if row.get("zoom"):
            box = tuple(int(v) for v in row["zoom"].split(","))
            z = cut(load(src), box, int(W * (0.9 if kind == "iphone" else 0.64)))
            shadow(frame, z, ((W - z.width) // 2, spec["dev_top"] + int(spec["dev_w"] * 0.28)), opacity=110, blur=50, dy=30)
    else:
        layout, files = src.split(":")
        files = files.split("+")
        if layout == "window":
            win = window(files[0], spec["dev_w"])
            shadow(frame, win, ((W - win.width) // 2, spec["dev_top"]))
        elif layout == "widget":
            win = window(files[0], 1840)
            shadow(frame, win, (200, spec["dev_top"] + 60))
            wid = mac_widget(files[1], 820)
            shadow(frame, wid, (W - wid.width - 200, spec["dev_top"] + 220), opacity=100)
        elif layout == "menubar":
            win = window(files[0], 1840)
            shadow(frame, win, (200, spec["dev_top"] + 60))
            panel = load(files[1])
            panel = panel.resize((int(panel.width * 1.1), int(panel.height * 1.1)), Image.LANCZOS)
            panel.putalpha(mask(panel.size, 30))
            shadow(frame, panel, (W - panel.width - 240, spec["dev_top"] - 40), opacity=100)
        else:
            raise ValueError(f"Unknown Mac layout: {layout}")


def main():
    rows = {}
    with (FINAL / "storyboard.tsv").open(newline="") as f:
        for row in csv.DictReader(f, delimiter="\t"):
            rows.setdefault(row["device"], []).append(row)
    for kind, items in rows.items():
        render(kind, items)


if __name__ == "__main__":
    main()
