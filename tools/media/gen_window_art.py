#!/usr/bin/env python3
# Copyright (c) 2026 VortexQ8 (ABDULRAHMAN ALYOUSEF). All rights reserved. See Media/LICENSE.md.
"""Vortex settings-window art, v2 "Forge" (Nov 2026). Every pixel is generated here from seeded noise and
geometry, plus the Vortex emblem (gen_logo.py) as a faint watermark: nothing is taken from another addon.
SurfacePhoenix.png, the same surface with the wings of the Phoenix theme, was made by an earlier version of this file. Run from the repo root:  python3 tools/media/gen_window_art.py

Surfaces are neutral graphite so the theme colours stay in charge; the accent pieces are white with alpha and
get tinted in the game by accent.primary / accent.glow (class colour, custom colour and every theme alike).

  Media/Window/Surface.png     1600x1200  content background: smooth graphite lit from above, emblem watermark
  Media/Window/Rail.png         512x1200  sidebar background: the same graphite, darker
  Media/Window/HeaderGlow.png  1024x64    accent line under the page header, fading out at both ends
  Media/Window/Corner.png       512x512   soft accent light in a bottom corner (mirrored for the other)
  Media/Textures/SoftGlow.tga   256x256   a soft round pool of light, also the shadow under knobs
(Corners, strokes and discs come from gen_shapes.py.)
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Media", "Window")
TEX = os.path.join(ROOT, "Media", "Textures")
rng = np.random.default_rng(1797)  # fixed seed: the files are reproducible byte for byte


def radial(w, h, cx, cy, rx, ry):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    return np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)


def save_rgb(arr, name):
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
    img.save(os.path.join(OUT, name), optimize=True)


def save_alpha(alpha, name, folder=OUT, tga=False):
    a = np.clip(alpha * 255, 0, 255).astype(np.uint8)
    rgba = np.dstack([np.full_like(a, 255)] * 3 + [a])
    img = Image.fromarray(rgba, "RGBA")
    if tga:
        img.save(os.path.join(folder, name), compression=None)
    else:
        img.save(os.path.join(folder, name), optimize=True)


def emblem_mask(w, h, size, cy):
    """The emblem as a shape of light, size px wide, its core at the middle of the page and cy down."""
    e = Image.open(os.path.join(ROOT, "tools", "media", "brand", "vortex_source.png")).resize((size, size), Image.LANCZOS)
    grey = np.asarray(e.convert("L"), np.float32) / 255 * np.asarray(e.getchannel("A"), np.float32) / 255
    big = Image.new("F", (w, h), 0)
    big.paste(Image.fromarray(grey), ((w - size) // 2, int(h * cy) - size // 2))
    return np.asarray(big, np.float32)


def dither(h, w):
    """Half a level of noise: it breaks the bands of a slow dark gradient and cannot be seen itself."""
    return rng.random((h, w)).astype(np.float32) - 0.5


def surface():
    w, h = 1600, 1200
    L = np.full((h, w), 20.0, np.float32)
    L += np.clip(1 - radial(w, h, w * 0.5, -h * 0.2, w * 0.95, h * 0.95), 0, 1) ** 1.4 * 15  # light from above
    L -= np.clip(radial(w, h, w / 2, h * 0.42, w * 0.70, h * 0.75) - 0.55, 0, 1) * 9  # the edges fall away
    L += emblem_mask(w, h, 1150, 0.52) * 7  # the watermark, a breath lighter than the graphite
    save_rgb(np.dstack([L * 0.95 + dither(h, w), L * 0.98 + dither(h, w), L * 1.14 + dither(h, w)]), "Surface.png")


def rail():
    w, h = 512, 1200
    L = np.full((h, w), 13.5, np.float32)
    L += np.clip(1 - radial(w, h, w * 0.3, 0, w * 1.6, h * 0.7), 0, 1) ** 1.5 * 8
    save_rgb(np.dstack([L * 0.95 + dither(h, w), L * 0.98 + dither(h, w), L * 1.14 + dither(h, w)]), "Rail.png")


def header_glow():
    """The accent line under a header: one clean pixel line that fades out at both ends, with a soft light on it."""
    w, h = 1024, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / (w - 1)
    env = np.clip(np.sin(u * np.pi), 0, 1) ** 1.2
    core = np.exp(-((y - 40) / 0.9) ** 2)
    halo = np.exp(-((y - 40) / 8) ** 2) * 0.10
    save_alpha(np.clip((core + halo) * env, 0, 1), "HeaderGlow.png")


def corner():
    w = h = 512
    save_alpha(np.clip(1 - radial(w, h, 0, h, w * 0.98, h * 0.98), 0, 1) ** 2.2, "Corner.png")


def soft_glow():
    """Media/Textures/SoftGlow.tga 256x256: a white disc whose alpha falls off smoothly to nothing at the edge, for
    pools of light (the Hall's stage and pedestals)."""
    n = 256
    d = radial(n, n, n / 2, n / 2, n / 2, n / 2)
    a = np.clip(1 - d, 0, 1) ** 2.2
    save_alpha(a, "SoftGlow.tga", TEX, tga=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    surface(); rail(); header_glow(); corner(); soft_glow()
    for f in sorted(os.listdir(OUT)):
        print(f, os.path.getsize(os.path.join(OUT, f)) // 1024, "KB")
