#!/usr/bin/env python3
"""Generate favicon.ico (16/32/48), icon.png (512) and apple-touch-icon.png (180)
from TicketJuy's public/icons/icon-512.png.

Usage: python3 make_favicon.py /path/to/icon-512.png

The ICO and app icon use a 400px crop so the mark stays readable at 16px.
The Apple touch icon keeps the original framing (iOS already has padding).
"""
from pathlib import Path
import sys
from PIL import Image

HERE = Path(__file__).resolve().parent
if len(sys.argv) < 2:
    raise SystemExit("usage: python3 make_favicon.py /path/to/icon-512.png")
src_path = Path(sys.argv[1])
src = Image.open(src_path).convert("RGBA")
if src.size != (512, 512):
    raise SystemExit(f"expected 512x512 source, got {src.size} from {src_path}")


def crop_square(im, side, cx=256, cy=254):
    x0 = int(round(cx - side / 2))
    y0 = int(round(cy - side / 2))
    return im.crop((x0, y0, x0 + side, y0 + side))


cropped = crop_square(src, 400)
cropped.save(HERE / "favicon.ico", format="ICO", sizes=[(16, 16), (32, 32), (48, 48)])
cropped.resize((512, 512), Image.Resampling.LANCZOS).convert("RGB").save(
    HERE / "icon.png", format="PNG", optimize=True
)
src.resize((180, 180), Image.Resampling.LANCZOS).convert("RGB").save(
    HERE / "apple-touch-icon.png", format="PNG", optimize=True
)
print("wrote", HERE / "favicon.ico", HERE / "icon.png", HERE / "apple-touch-icon.png")
