#!/usr/bin/env python3
"""Render the Noir Eight app icon and every iPhone icon size.

Run from anywhere:

    python Design/make_icons.py

Requires Pillow. The 1024px master is written to Design/icon-1024.png and is
also the source for Assets.xcassets/AppIcon.appiconset. The mark mirrors the
game's in-page brand: off-white "8", thin square frame, four corner studs.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
MASTER = ROOT / "Design" / "icon-1024.png"
ICONSET = ROOT / "Sources" / "NoirEight" / "Assets.xcassets" / "AppIcon.appiconset"

SIZE = 1024
SUPERSAMPLE = 2
CANVAS = SIZE * SUPERSAMPLE
INK = (242, 240, 233)
FONT_PATH = "C:/Windows/Fonts/arialbd.ttf"

SIZES = {
    "Icon-20@2x.png": 40,
    "Icon-20@3x.png": 60,
    "Icon-29@2x.png": 58,
    "Icon-29@3x.png": 87,
    "Icon-40@2x.png": 80,
    "Icon-40@3x.png": 120,
    "Icon-60@2x.png": 120,
    "Icon-60@3x.png": 180,
    "Icon-1024.png": 1024,
}


def load_font(size: int) -> ImageFont.FreeTypeFont:
    for path in (FONT_PATH, "C:/Windows/Fonts/seguisb.ttf", "C:/Windows/Fonts/arial.ttf"):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size)


def render() -> Image.Image:
    image = Image.new("RGB", (CANVAS, CANVAS), (5, 5, 5))
    draw = ImageDraw.Draw(image)

    # Barely-there vertical lift so the tile does not look flat on a black home screen.
    for y in range(CANVAS):
        t = y / (CANVAS - 1)
        value = int(18 * (1 - t) ** 2 + 3)
        draw.line([(0, y), (CANVAS, y)], fill=(value, value, value))

    rgba = image.convert("RGBA")
    draw = ImageDraw.Draw(rgba)

    inset, stroke = 124 * SUPERSAMPLE, 7 * SUPERSAMPLE
    draw.rectangle(
        [inset, inset, CANVAS - inset, CANVAS - inset],
        outline=INK + (225,),
        width=stroke,
    )

    dot = 13 * SUPERSAMPLE
    for cx, cy in ((inset, inset), (CANVAS - inset, inset), (inset, CANVAS - inset), (CANVAS - inset, CANVAS - inset)):
        draw.rectangle([cx - dot, cy - dot, cx + dot, cy + dot], fill=INK + (80,))

    font = load_font(540 * SUPERSAMPLE)
    bbox = draw.textbbox((0, 0), "8", font=font)
    text_w, text_h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    draw.text(
        ((CANVAS - text_w) / 2 - bbox[0], (CANVAS - text_h) / 2 - bbox[1]),
        "8",
        font=font,
        fill=INK,
    )

    return rgba.convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def main() -> None:
    icon = render()
    MASTER.parent.mkdir(parents=True, exist_ok=True)
    ICONSET.mkdir(parents=True, exist_ok=True)

    icon.save(MASTER, format="PNG", optimize=True)
    for name, size in SIZES.items():
        resized = icon if size == SIZE else icon.resize((size, size), Image.Resampling.LANCZOS)
        resized.save(ICONSET / name, format="PNG", optimize=True)

    print(f"master  {MASTER}  {MASTER.stat().st_size:,} bytes")
    print(f"iconset {ICONSET}  {len(SIZES)} images")


if __name__ == "__main__":
    main()
