#!/usr/bin/env python3
"""Writes the README screenshots from the pictures of `Padglide --render-previews`: with round corners, as the
popover and the windows have them. Needs Pillow.
Usage: make-screenshots.py PREVIEW_DIR OUT_DIR"""
import sys
from PIL import Image, ImageChops, ImageDraw

SRC, OUT = sys.argv[1], sys.argv[2]
RADIUS = 40  # pixels; the previews have two pixels per point
PICTURES = {  # name in the README: name of the preview
    "panel-gestures": "standard",
    "panel-actions": "picker",
    "panel-field": "full",
    "panel-live": "live",
    "settings": "settings-general",
    "welcome": "welcome-3",
    "touch-inspector": "inspector",
}

def rounded(picture):
    """A row of pixels at an edge may be half empty, where a view's height is not a whole number."""
    box = picture.getchannel("A").point(lambda a: 255 if a == 255 else 0).getbbox()
    picture = picture.crop(box)
    scale = 4
    mask = Image.new("L", (picture.width * scale, picture.height * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), RADIUS * scale, fill=255)
    mask = mask.resize(picture.size, Image.LANCZOS)
    picture.putalpha(ImageChops.multiply(picture.getchannel("A"), mask))
    return picture

for name, preview in PICTURES.items():
    for theme, suffix in (("light", ""), ("dark", "-dark")):
        rounded(Image.open(f"{SRC}/{preview}-{theme}.png").convert("RGBA")).save(f"{OUT}/{name}{suffix}.png", optimize=True)
