#!/usr/bin/env python3
"""Generate full-bleed opaque macOS AppIcon sizes from Scripts/app-icon-source.png."""

import json
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "SourceTreePlus", "Assets.xcassets", "AppIcon.appiconset")
SOURCE = os.path.join(os.path.dirname(__file__), "app-icon-source.png")

ICON_PAIRS = [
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

CONTENTS = {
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
}


def prepare_master(source: Image.Image) -> Image.Image:
    rgba = source.convert("RGBA")
    if rgba.size != (1024, 1024):
        rgba = rgba.resize((1024, 1024), Image.Resampling.LANCZOS)
    return rgba.convert("RGB")


def main() -> None:
    if not os.path.isfile(SOURCE):
        raise SystemExit(f"Missing source image: {SOURCE}")

    os.makedirs(ROOT, exist_ok=True)
    master = prepare_master(Image.open(SOURCE))

    for name, dim in ICON_PAIRS:
        master.resize((dim, dim), Image.Resampling.LANCZOS).save(os.path.join(ROOT, name))

    with open(os.path.join(ROOT, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(CONTENTS, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()