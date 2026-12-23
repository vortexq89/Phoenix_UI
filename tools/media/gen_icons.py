#!/usr/bin/env python3
"""Rasterizes the Phoenix icon set (Phosphor, MIT) and, with --brand, the first Phoenix emblem and logo.

Outputs (run from the repo root: python3 tools/media/gen_icons.py):
  Media/Icons/IconsSmall.tga, IconsMedium.tga, IconsLarge.tga   the glyphs, white, one block per size
  Media/Icons/LICENSE                                           Phosphor licence
  Core/IconData.lua                                             generated manifest (names, sizes, blocks)
The game samples a texture once per screen pixel and does not mipmap addon TGAs, so a glyph drawn smaller than its
picture loses pixels. Every size from 9 to 20 px therefore has its own picture, and larger ones step up; ns.Icons draws
a glyph at exactly one of these sizes. Up to 20 px the bold line set is used (its strokes are at least one whole pixel
wide there); above that the duotone set."""
import io
import pathlib
import re
import shutil
import sys

import cairosvg
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from icon_map import ICONS  # noqa: E402

SRC = ROOT / "tools" / "media" / "phosphor"
ICON_OUT = ROOT / "Media" / "Icons"
TEX_OUT = ROOT / "Media" / "Textures"
DOC_OUT = ROOT / "docs" / "screenshots" / "assets"
COLS = 16  # glyphs per row of a block
MAX_EDGE = 1024
DUOTONE_ALPHA = 0.3  # Phosphor ships 0.2; slightly stronger so the fill reads at 16 px on dark panels
# Micro-control glyphs keep only the line layer: Phosphor's duotone fill for these is a solid box that reads as a
# checkbox behind a close "x" or a check mark.
LINE_ONLY = {"close", "check", "add", "chevron-right", "chevron-down", "chevron-left", "resize"}
SHEETS = [("IconsSmall", 1024, (20, 19, 18, 17, 16, 15, 14, 13, 12, 11, 10, 9)),  # glyph sizes in screen pixels
          ("IconsMedium", 1024, (32, 28, 24, 22)), ("IconsLarge", 1024, (62, 44))]
GUTTER = 1
BOLD_UP_TO = 20
DOC_COLS, DOC_CELL, DOC_GUTTER = 10, 96, 3  # docs/screenshots/assets/icons96.png (mockups only, not shipped)


def pow2(n):
    p = 1
    while p < n:
        p *= 2
    return p


def bold_svg(name):
    return (SRC / f"{name}-bold.svg").read_text(encoding="utf-8").replace('fill="currentColor"', 'fill="#ffffff"')


def white_svg(name, line_only=False):
    svg = (SRC / f"{name}-duotone.svg").read_text(encoding="utf-8")
    svg = svg.replace('fill="currentColor"', 'fill="#ffffff"')
    if line_only:
        return re.sub(r'<(path|rect|circle|polygon)[^>]*opacity="0\.2"[^>]*/>', "", svg)
    return re.sub(r'opacity="0\.2"', f'opacity="{DUOTONE_ALPHA}"', svg)


def render(svg, size):
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=size, output_height=size)
    im = Image.open(io.BytesIO(png)).convert("RGBA")
    # pure white RGB everywhere (no dark fringes when tinted/filtered), alpha carries the glyph
    return Image.merge("RGBA", (Image.new("L", im.size, 255),) * 3 + (im.getchannel("A"),))


def save_tga(im, path):
    # Uncompressed, like every other Phoenix texture: RLE TGAs are documented as supported, but the 2.0 atlases
    # (RLE, 1024x2048) rendered nothing on a 12.1.5 client, so the shipped art uses the most conservative format.
    if max(im.size) > MAX_EDGE:
        raise SystemExit(f"{path.name}: {im.size[0]}x{im.size[1]} exceeds {MAX_EDGE} px")
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, compression=None)


def block(cols, glyph_px, gutter, bold):
    cell = glyph_px + 2 * gutter
    rows = (len(ICONS) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (255, 255, 255, 0))
    for i, (name, glyph) in enumerate(ICONS):
        svg = bold_svg(glyph) if bold else white_svg(glyph, name in LINE_ONLY)
        sheet.paste(render(svg, glyph_px), (i % cols * cell + gutter, i // cols * cell + gutter))
    return sheet


def atlases():
    """Packs the blocks of a sheet side by side in shelves; the sheet's height is the power of two that holds them."""
    tiers = []
    for old in ICON_OUT.glob("Icons*.tga"):
        old.unlink()
    for file, width, sizes in SHEETS:
        x = y = shelf = 0
        placed = []
        for px in sizes:
            art = block(COLS, px, GUTTER, px <= BOLD_UP_TO)
            if x + art.width > width:
                x, y, shelf = 0, y + shelf, 0
            placed.append((art, x, y))
            tiers.append({"file": file, "px": px, "cell": px + 2 * GUTTER, "gutter": GUTTER, "x": x, "y": y, "width": width})
            x, shelf = x + art.width, max(shelf, art.height)
        height = pow2(y + shelf)
        sheet = Image.new("RGBA", (width, height), (255, 255, 255, 0))
        for art, ax, ay in placed:
            sheet.paste(art, (ax, ay))
        save_tga(sheet, ICON_OUT / f"{file}.tga")
        for tier in tiers:
            if tier["file"] == file:
                tier["height"] = height
    DOC_OUT.mkdir(parents=True, exist_ok=True)
    block(DOC_COLS, DOC_CELL - 2 * DOC_GUTTER, DOC_GUTTER, False).save(DOC_OUT / "icons96.png")
    return sorted(tiers, key=lambda tier: tier["px"])


def write_manifest(tiers):
    lines = [
        "local _, ns = ...",
        "",
        "-- GENERATED by tools/media/gen_icons.py from tools/media/icon_map.py. Do not edit by hand.",
        "-- Glyphs: Phosphor Icons (bold up to 20 px, duotone above), MIT licence, see Media/Icons/LICENSE.",
        "-- tiers: one block of glyphs per size in screen pixels (px); x, y is the block's corner on its sheet.",
        "ns.IconData = {",
        f"    cols = {COLS},",
        "    tiers = {",
    ]
    for t in tiers:
        lines.append("        { " + ", ".join(
            f'{k} = "{t[k]}"' if k == "file" else f"{k} = {t[k]}"
            for k in ("file", "px", "cell", "gutter", "x", "y", "width", "height")) + " },")
    lines += ["    },", "    index = {"]
    for i, (name, _) in enumerate(ICONS, start=1):
        lines.append(f'        ["{name}"] = {i},')
    lines += ["    },", "}", ""]
    (ROOT / "Core" / "IconData.lua").write_text("\n".join(lines), encoding="utf-8")


def fire_paths():
    svg = (SRC / "fire-duotone.svg").read_text(encoding="utf-8")
    return re.findall(r'<path d="([^"]+)"( opacity="0\.2")?/>', svg)


def emblem_svg():
    duo, line = [p for p, _ in fire_paths()]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256">
<defs>
  <linearGradient id="rim" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#FFE0A0"/><stop offset="0.35" stop-color="#FFB23F"/>
    <stop offset="0.7" stop-color="#FF6A1A"/><stop offset="1" stop-color="#D93500"/></linearGradient>
  <radialGradient id="core" cx="0.5" cy="0.62" r="0.62">
    <stop offset="0" stop-color="#4A1E0C"/><stop offset="0.55" stop-color="#1D1013"/><stop offset="1" stop-color="#0E0F13"/></radialGradient>
  <linearGradient id="flame" x1="0" y1="1" x2="0" y2="0">
    <stop offset="0" stop-color="#FF4A0A"/><stop offset="0.5" stop-color="#FF8A2A"/><stop offset="1" stop-color="#FFE2A6"/></linearGradient>
</defs>
<rect x="53" y="53" width="150" height="150" rx="20" transform="rotate(45 128 128)" fill="url(#core)"/>
<rect x="53" y="53" width="150" height="150" rx="20" transform="rotate(45 128 128)" fill="none" stroke="url(#rim)" stroke-width="11"/>
<rect x="64" y="64" width="128" height="128" rx="13" transform="rotate(45 128 128)" fill="none"
      stroke="#FFFFFF" stroke-opacity="0.10" stroke-width="2"/>
<g transform="translate(128 134) scale(0.52) translate(-128 -128)">
  <path d="{duo}" fill="url(#flame)" opacity="0.55"/>
  <path d="{line}" fill="url(#flame)"/>
</g>
</svg>'''


def emblem(size):
    hi = size * 4
    png = cairosvg.svg2png(bytestring=emblem_svg().encode(), output_width=hi, output_height=hi)
    art = Image.open(io.BytesIO(png)).convert("RGBA")
    # soft ember glow behind the badge
    glow_mask = art.getchannel("A").filter(ImageFilter.GaussianBlur(hi / 32))
    glow = Image.new("RGBA", art.size, (255, 90, 16, 0))
    glow.putalpha(glow_mask.point(lambda a: int(a * 0.55)))
    out = Image.alpha_composite(glow, art)
    return out.resize((size, size), Image.LANCZOS)


def logo(width):
    h = width // 4
    im = Image.new("RGBA", (width * 2, h * 2), (0, 0, 0, 0))
    em = emblem(int(h * 2 * 0.94))
    im.alpha_composite(em, (int(h * 0.06), int(h * 0.06)))
    x0 = int(h * 2 * 1.1)
    fsize = int(h * 2 * 0.6)
    font_path = str(ROOT / "Media" / "Fonts" / "Cinzel-Bold.ttf")
    font = ImageFont.truetype(font_path, fsize)
    room = im.size[0] - x0 - int(h * 0.4)
    while font.getlength("PHOENIX") > room:  # fit the wordmark with a right margin
        fsize -= 2
        font = ImageFont.truetype(font_path, fsize)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).text((x0, h * 2 * 0.5), "PHOENIX", font=font, fill=255, anchor="lm")
    grad = Image.new("RGBA", im.size)
    px = grad.load()
    for x in range(im.size[0]):
        t = max(0.0, min(1.0, (x - x0) / (im.size[0] - x0)))
        col = (255, int(122 + (196 - 122) * t), int(38 + (92 - 38) * t), 255)
        for y in range(im.size[1]):
            px[x, y] = col
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(4)).point(lambda a: int(a * 0.6)))
    im = Image.alpha_composite(im, shadow)
    text = Image.new("RGBA", im.size, (0, 0, 0, 0))
    text.paste(grad, (0, 0), mask)
    im = Image.alpha_composite(im, text)
    return im.resize((width, h), Image.LANCZOS)


def brand():
    for size in (64, 128, 256):
        save_tga(emblem(size), TEX_OUT / f"Emblem{size}.tga")
    emblem(256).save(DOC_OUT / "emblem.png")
    for width in (512, 1024):
        save_tga(logo(width), TEX_OUT / f"Logo{width}.tga")
    logo(1024).save(DOC_OUT / "logo.png")


if __name__ == "__main__":
    DOC_OUT.mkdir(parents=True, exist_ok=True)
    ICON_OUT.mkdir(parents=True, exist_ok=True)
    shutil.copy(SRC / "LICENSE", ICON_OUT / "LICENSE")
    tiers = atlases()
    write_manifest(tiers)
    if "--brand" in sys.argv:  # the first emblem; the shipped one comes from gen_brand.py
        brand()
    total = sum(p.stat().st_size for p in list(ICON_OUT.glob("*.tga")) + list(TEX_OUT.glob("Emblem*.tga"))
                + list(TEX_OUT.glob("Logo*.tga")))
    print(f"{len(ICONS)} icons, sizes {[t['px'] for t in tiers]}, {total / 1024:.0f} KiB of TGA")
