#!/usr/bin/env python3
"""App icon: gradient blue + bold white «S»."""

import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..", "SourceTreeSidecar", "Assets.xcassets", "AppIcon.appiconset")

FONT_CANDIDATES = [
    "/System/Library/Fonts/SFNSDisplay-Bold.otf",
    "/System/Library/Fonts/SFNSDisplay.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/Library/Fonts/Arial Bold.ttf",
]


def lerp(a, b, t):
    return a + (b - a) * t


def load_font(size: int):
    target = max(8, int(size * 0.58))
    for path in FONT_CANDIDATES:
        if os.path.isfile(path):
            try:
                return ImageFont.truetype(path, target)
            except OSError:
                continue
    return ImageFont.load_default()


def render(size: int) -> Image.Image:
    top = (58, 148, 228)
    bottom = (22, 78, 158)
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        t = y / max(size - 1, 1)
        col = (
            int(lerp(top[0], bottom[0], t)),
            int(lerp(top[1], bottom[1], t)),
            int(lerp(top[2], bottom[2], t)),
        )
        for x in range(size):
            px[x, y] = col

    draw = ImageDraw.Draw(img)
    font = load_font(size)
    letter = "S"
    bbox = draw.textbbox((0, 0), letter, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x = (size - tw) / 2 - bbox[0]
    y = (size - th) / 2 - bbox[1]
    draw.text((x, y), letter, fill=(255, 255, 255), font=font)
    return img


def main() -> None:
    os.makedirs(ROOT, exist_ok=True)
    master = render(1024)
    pairs = [
        ("icon_16x16.png", 16),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]
    for name, dim in pairs:
        master.resize((dim, dim), Image.Resampling.LANCZOS).save(os.path.join(ROOT, name))

    with open(os.path.join(ROOT, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(
            {
                "images": [
                    {"filename": "icon_16x16.png", "idiom": "mac", "scale": "1x", "size": "16x16"},
                    {"filename": "icon_32x32.png", "idiom": "mac", "scale": "1x", "size": "32x32"},
                    {"filename": "icon_32x32@2x.png", "idiom": "mac", "scale": "2x", "size": "32x32"},
                    {"filename": "icon_128x128.png", "idiom": "mac", "scale": "1x", "size": "128x128"},
                    {"filename": "icon_128x128@2x.png", "idiom": "mac", "scale": "2x", "size": "128x128"},
                    {"filename": "icon_256x256.png", "idiom": "mac", "scale": "1x", "size": "256x256"},
                    {"filename": "icon_256x256@2x.png", "idiom": "mac", "scale": "2x", "size": "256x256"},
                    {"filename": "icon_512x512.png", "idiom": "mac", "scale": "1x", "size": "512x512"},
                    {"filename": "icon_512x512@2x.png", "idiom": "mac", "scale": "2x", "size": "512x512"},
                ],
                "info": {"author": "xcode", "version": 1},
            },
            f,
            indent=2,
        )
        f.write("\n")

    assets_root = os.path.dirname(ROOT)
    with open(os.path.join(assets_root, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()