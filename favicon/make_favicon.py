#!/usr/bin/env python3
"""Generate a transparent Infinity favicon from infinity-mark.svg.

Usage: python3 make_favicon.py /path/to/infinity-mark.svg

Writes favicon.ico (16/32/48, RGBA) and icon.png (512, RGBA).
Does not touch apple-touch-icon.png (iOS needs an opaque icon).

The mark sits on a fully transparent square. A thin dark hairline is
dilated around the paths so the light-gray bars stay visible on a
white browser tab; there is no filled background.
"""
from __future__ import annotations

import io
import struct
import sys
from pathlib import Path

import cairosvg
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
OUTLINE = (15, 10, 24, 255)


def load_mark(svg_path: Path) -> Image.Image:
    svg = svg_path.read_bytes()
    png = cairosvg.svg2png(bytestring=svg, output_width=2000, output_height=1056)
    im = Image.open(io.BytesIO(png)).convert("RGBA")
    alpha = im.getchannel("A").point(lambda p: 255 if p > 10 else 0)
    bbox = alpha.getbbox()
    if not bbox:
        raise SystemExit(f"no artwork in {svg_path}")
    return im.crop(bbox)


def add_outline(mark: Image.Image, radius: int) -> Image.Image:
    alpha = mark.getchannel("A")
    k = radius * 2 + 1
    if k % 2 == 0:
        k += 1
    halo = alpha.filter(ImageFilter.MaxFilter(k))
    halo = halo.filter(ImageFilter.GaussianBlur(radius=max(1.0, radius / 3)))
    pad = radius + 4
    canvas = Image.new("RGBA", (mark.size[0] + 2 * pad, mark.size[1] + 2 * pad), (0, 0, 0, 0))
    ring = Image.new("RGBA", mark.size, OUTLINE)
    canvas.paste(ring, (pad, pad), halo)
    canvas.alpha_composite(mark, (pad, pad))
    return canvas


def to_square(im: Image.Image, pad_ratio: float = 0.06) -> Image.Image:
    w, h = im.size
    side = int(max(w, h) * (1 + 2 * pad_ratio))
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - w) // 2, (side - h) // 2), im)
    return canvas


def save_ico(path: Path, frames: list[Image.Image]) -> None:
    # PNG-compressed ICO so each frame keeps full alpha (modern browsers).
    blobs: list[tuple[int, int, bytes]] = []
    for im in frames:
        buf = io.BytesIO()
        im.save(buf, format="PNG")
        blobs.append((im.size[0], im.size[1], buf.getvalue()))
    out = bytearray(struct.pack("<HHH", 0, 1, len(blobs)))
    offset = 6 + 16 * len(blobs)
    for w, h, data in blobs:
        out += struct.pack(
            "<BBBBHHII",
            w if w < 256 else 0,
            h if h < 256 else 0,
            0,
            0,
            1,
            32,
            len(data),
            offset,
        )
        offset += len(data)
    for _, _, data in blobs:
        out += data
    path.write_bytes(out)


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit("usage: python3 make_favicon.py /path/to/infinity-mark.svg")
    src_path = Path(sys.argv[1])
    mark = load_mark(src_path)
    outlined = add_outline(mark, radius=max(5, mark.size[1] // 50))
    master = to_square(outlined, 0.06)
    icon = master.resize((512, 512), Image.Resampling.LANCZOS)
    icon.save(HERE / "icon.png", format="PNG", optimize=True)
    frames = []
    for sz in (16, 32, 48):
        frames.append(master.resize((sz, sz), Image.Resampling.LANCZOS))
    ico_path = HERE / "favicon.ico"
    save_ico(ico_path, frames)
    print(
        "wrote",
        ico_path,
        ico_path.stat().st_size,
        "icon.png",
        (HERE / "icon.png").stat().st_size,
        "master",
        master.size,
        "mark",
        mark.size,
    )


if __name__ == "__main__":
    main()
