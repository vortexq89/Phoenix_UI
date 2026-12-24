#!/usr/bin/env python3
# Copyright (c) 2026 VortexQ8 (ABDULRAHMAN ALYOUSEF). All rights reserved.
"""Draws every rounded corner, corner stroke and disc of the interface at its exact size in screen pixels.

The game samples a texture once per screen pixel and has no mipmaps for addon art, so one large picture squeezed into
a 6 px corner loses most of its pixels and comes out as a staircase (owner's screenshot, 23 Dec 2026). Here each size
has its own picture, with true edge coverage, and Core/Skin.lua draws it one texel to one pixel.

Outputs (run from the repo root: python3 tools/media/gen_shapes.py):
  Media/Textures/Shapes.tga   white shapes on one 512 x 256 sheet, alpha is the coverage
  Core/ShapeData.lua          where each one sits: fill[r], ring[thickness][r] (top-left corners), disc[d]
  Media/Textures/Round<r>.tga a whole rounded box with r px corners, for the masks that cut bars and icons to shape
                              (sliced by the game: the corners keep their pixels, the middle stretches)
  Media/Textures/Icon<k>.tga  a whole rounded box of 64 texels with k texel corners, for game icons, which must not wear a
                              sliced mask (Core/Corners.lua)
  Media/Textures/Edge<t>_<r>.tga  the edge of a tooltip the game draws itself: t px thick, with r px corners
  Media/Textures/MapRing.tga  the round minimap's frame
  Media/Textures/RoundSwipe.tga  the same for a cooldown's sweep, which the game can only stretch whole"""
import pathlib

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHEET, HEIGHT, SS, GUTTER = 512, 256, 16, 1
MAX_R, MAX_D, MAX_MASK, MAX_ICON = 32, 48, 30, 32


def coverage(w, h, inside):
    """Share of each pixel that lies inside the shape, from SS x SS samples."""
    ys, xs = np.mgrid[0:h * SS, 0:w * SS]
    hit = inside((xs + 0.5) / SS, (ys + 0.5) / SS).astype(np.float32)
    return hit.reshape(h, SS, w, SS).mean(axis=(1, 3))


def corner(r, stroke=None):
    def inside(x, y):
        d = np.hypot(x - r, y - r)
        return d <= r if stroke is None else (d <= r) & (d >= r - stroke)
    return coverage(r, r, inside)


def disc(d):
    c = d / 2
    return coverage(d, d, lambda x, y: np.hypot(x - c, y - c) <= c)


def save_box(size, r, name):
    box = np.ones((size, size), np.float32)
    art = corner(r)
    box[:r, :r], box[:r, -r:] = art, art[:, ::-1]
    box[-r:, :r], box[-r:, -r:] = art[::-1], art[::-1, ::-1]
    alpha = Image.fromarray((box * 255 + 0.5).astype(np.uint8))
    white = Image.new("L", alpha.size, 255)
    Image.merge("RGBA", (white, white, white, alpha)).save(ROOT / "Media" / "Textures" / (name + ".tga"), compression=None)


# The largest corner of an edge that thick: the background inside it is a plain rectangle, and must not stick out.
EDGE = {1: 5, 2: 8, 3: 8}


def save_edge(t, r, n=14):
    """The eight pieces of a backdrop's edge side by side: left, right, top, bottom (both lying on their side), then the corners.
    The game cuts one texel off each side of a piece, so 14 of the 16 are seen."""
    side, turn = np.zeros((n, n), np.float32), np.zeros((n, n), np.float32)
    side[:, :t] = turn[:, :t] = turn[:t] = 1
    turn[:r, :r] = corner(r, t)
    pieces = [side, side[:, ::-1]] * 2 + [turn, turn[:, ::-1], turn[::-1], turn[::-1, ::-1]]
    art = np.concatenate([np.pad(p, 1, mode="edge") for p in pieces], axis=1)
    alpha = Image.fromarray((art * 255 + 0.5).astype(np.uint8))
    white = Image.new("L", alpha.size, 255)
    Image.merge("RGBA", (white, white, white, alpha)).save(ROOT / "Media" / "Textures" / ("Edge%d_%d.tga" % (t, r)), compression=None)


def map_ring(n=256, r=112):
    """The round minimap's frame: a dark line around the map (radius r), a breath of light inside it, soft shade on both sides."""
    ys, xs = np.mgrid[0:n, 0:n]
    d = np.hypot(xs + 0.5 - n / 2, ys + 0.5 - n / 2) - r
    def band(a, b):
        return np.clip(d - a + 0.5, 0, 1) * np.clip(b - d + 0.5, 0, 1)
    line = band(-2, 1.5)
    light = band(-3.4, -2) * 0.16
    inner = np.clip((d + 18) / 16, 0, 1) ** 2 * (d < -2) * 0.42
    outer = np.clip(1 - (d - 1.5) / 12, 0, 1) ** 2 * (d >= 1.5) * 0.45
    dark = np.clip(line * 0.95 + inner + outer, 0, 1)
    alpha = np.clip(dark + light, 0, 1)
    grey = np.where(alpha > 0, light / np.maximum(alpha, 1e-6), 0)
    g = Image.fromarray((grey * 255 + 0.5).astype(np.uint8))
    a = Image.fromarray((alpha * 255 + 0.5).astype(np.uint8))
    Image.merge("RGBA", (g, g, g, a)).save(ROOT / "Media" / "Textures" / "MapRing.tga", compression=None)


def main():
    jobs = [(("fill", r), corner(r)) for r in range(1, MAX_R + 1)]
    for t in (1, 2, 3):
        jobs += [(("ring%d" % t, r), corner(r, t)) for r in range(1, MAX_R + 1)]
    jobs += [(("disc", d), disc(d)) for d in range(2, MAX_D + 1)]
    jobs.sort(key=lambda j: -j[1].shape[0])
    sheet, at = np.zeros((HEIGHT, SHEET), np.float32), {}
    x = y = shelf = 0
    for key, art in jobs:
        n = art.shape[0]
        cell = n + 2 * GUTTER
        if x + cell > SHEET:
            x, y, shelf = 0, y + shelf, 0
        shelf = max(shelf, cell)
        if y + cell > HEIGHT:
            raise SystemExit("the sheet is full")
        # the edge pixels are repeated around each shape, so a sample a hair off its pixel never meets a neighbour
        sheet[y:y + cell, x:x + cell] = np.pad(art, GUTTER, mode="edge")
        at[key] = (x + GUTTER, y + GUTTER)
        x += cell
    alpha = Image.fromarray((sheet * 255 + 0.5).astype(np.uint8))
    white = Image.new("L", alpha.size, 255)
    Image.merge("RGBA", (white, white, white, alpha)).save(ROOT / "Media" / "Textures" / "Shapes.tga", compression=None)

    for r in range(1, MAX_MASK + 1):
        save_box(32 if r <= 14 else 64, r, "Round%d" % r)  # (sizes are powers of two, as the game wants them)
    for k in range(1, MAX_ICON + 1):
        save_box(64, k, "Icon%d" % k)
    for t, most in EDGE.items():
        for r in range(1, most + 1):
            save_edge(t, r)
    save_box(64, 7, "RoundSwipe")
    map_ring()

    out = ["local _, ns = ...", "", "-- GENERATED by tools/media/gen_shapes.py. Do not edit by hand.",
           "-- Media/Textures/Shapes: shapes drawn at their exact size in screen pixels. [size] = { left, top } in texels.",
           "ns.ShapeData = {", "    width = %d, height = %d," % (SHEET, HEIGHT)]
    for kind in ("fill", "ring1", "ring2", "ring3", "disc"):
        sizes = sorted(k[1] for k in at if k[0] == kind)
        out.append("    %s = {" % kind)
        line = "       "
        for n in sizes:
            part = " [%d] = { %d, %d }," % ((n,) + at[(kind, n)])
            if len(line) + len(part) > 130:
                out.append(line)
                line = "       "
            line += part
        out += [line, "    },"]
    out += ["    mask = %d, -- Media/Textures/Round1 .. Round%d" % (MAX_MASK, MAX_MASK),
            "    icon = %d, -- Media/Textures/Icon1 .. Icon%d" % (MAX_ICON, MAX_ICON),
            "    edge = { %s }, -- Media/Textures/Edge<thickness>_1 .. the largest corner there is" % ", ".join(map(str, EDGE.values())),
            "}", ""]
    (ROOT / "Core" / "ShapeData.lua").write_text("\n".join(out), encoding="utf-8")
    print("used %d of %d rows" % (y + shelf, HEIGHT))


if __name__ == "__main__":
    main()
