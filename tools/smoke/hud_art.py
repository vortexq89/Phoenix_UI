#!/usr/bin/env python3
"""Stand-ins for what only the game has, so a picture of the game screen can be judged: a landscape behind the interface
(dusk, dungeon or snow: a middling, a dark and a very bright one) and a painted tile for every game icon. Everything is
computed from a seed; nothing is taken from the game."""
import functools
import hashlib
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

_icons = {}


def _seed(text):
    return int(hashlib.md5(text.encode()).hexdigest()[:8], 16)


def _hsv(h, s, v):
    i = int(h * 6) % 6
    f = h * 6 - int(h * 6)
    p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    return [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][i]


def icon(path, n=64):
    """A painted 64 px tile in the manner of a spell icon: a dark ground, a lit shape, a bright core."""
    if path in _icons:
        return _icons[path]
    rng = np.random.default_rng(_seed(path))
    hue = rng.random()
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n - 0.5
    ang = rng.random() * math.tau
    base = np.array(_hsv(hue, 0.7, 0.22), np.float32)
    mid = np.array(_hsv((hue + rng.uniform(-0.06, 0.06)) % 1, 0.75, 0.75), np.float32)
    hot = np.array(_hsv((hue + rng.uniform(-0.1, 0.1)) % 1, 0.25, 1.0), np.float32)
    r = np.hypot(x - rng.uniform(-.12, .12), y - rng.uniform(-.12, .12))
    a = np.arctan2(y, x) + ang
    k = int(rng.integers(2, 7))
    shape = np.exp(-((r - 0.24 - 0.10 * np.sin(a * k)) / 0.085) ** 2)
    slash = np.exp(-((x * math.cos(ang) + y * math.sin(ang)) / 0.05) ** 2) * np.clip(1 - r / 0.5, 0, 1)
    core = np.exp(-(r / 0.13) ** 2)
    rgb = base[None, None] * (1.3 - r[..., None] * 1.4)
    for amount, col in ((shape * 0.85, mid), (slash * 0.7, mid), (core * 0.9, hot)):
        rgb = rgb * (1 - amount[..., None]) + col[None, None] * amount[..., None]
    img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).convert("RGBA")
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, n - 1, n - 1), outline=(20, 18, 16, 255), width=3)
    _icons[path] = img
    return img


def minimap(n=256):
    """A round map: land, a river, paths."""
    if 'map' not in _icons:
        rng = np.random.default_rng(3)
        small = Image.fromarray((rng.random((9, 9)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
        v = np.asarray(small, np.float32) / 255
        rgb = np.where(v[..., None] > 0.42, np.array([92, 84, 52]) + (v[..., None] - .4) * 90, np.array([38, 74, 92]) + v[..., None] * 40)
        img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).convert("RGBA")
        d = ImageDraw.Draw(img)
        d.line([(20, 200), (90, 150), (140, 160), (230, 60)], fill=(150, 132, 92, 255), width=5)
        d.polygon([(n / 2, n / 2 - 9), (n / 2 + 6, n / 2 + 7), (n / 2 - 6, n / 2 + 7)], fill=(255, 235, 180, 255))
        big = Image.new("L", (n * 4, n * 4), 0)
        ImageDraw.Draw(big).ellipse((0, 0, n * 4 - 1, n * 4 - 1), fill=255)
        img.putalpha(big.resize((n, n), Image.BOX))
        _icons['map'] = img
    return _icons['map']


def _ridge(w, h, rng, base, rough, y0):
    pts = np.zeros(w, np.float32)
    for o in range(1, 8):
        k = 2 ** o
        knots = rng.uniform(-1, 1, k + 2)
        pts += np.interp(np.linspace(0, k + 1, w), np.arange(k + 2), knots) * base / (1.7 ** o)
    return (y0 - pts * rough).astype(np.int32)


SCENES = {
    # sky top, sky foot, ridges far to near, ground near, ground far
    "dusk": ((58, 44, 70), (222, 142, 92), [(150, 92, 78), (110, 62, 52), (76, 42, 36)], (96, 54, 34), (158, 94, 52)),
    "dungeon": ((8, 9, 14), (22, 26, 38), [(18, 21, 30), (13, 15, 22), (9, 10, 15)], (20, 20, 26), (34, 34, 42)),
    "snow": ((126, 164, 206), (214, 228, 240), [(178, 198, 220), (150, 174, 202), (196, 210, 226)], (212, 220, 230), (238, 242, 246)),
}


def backdrop(w, h, scene="dusk"):
    top, foot, ridges, near, far = SCENES[scene]
    rng = np.random.default_rng(7)
    hor = int(h * 0.42)
    t = np.linspace(0, 1, hor)[:, None, None]
    img = np.zeros((h, w, 3), np.float32)
    img[:hor] = np.array(top) * (1 - t) + np.array(foot) * t
    g = np.linspace(0, 1, h - hor)[:, None, None] ** 0.6
    img[hor:] = np.array(far) * (1 - g) + np.array(near) * g
    small = rng.random((h // 24, w // 24)).astype(np.float32)
    n1 = np.asarray(Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255 - 0.5
    fine = np.asarray(Image.fromarray((rng.random((h // 3, w // 3)) * 255).astype(np.uint8)).resize((w, h), Image.BILINEAR), np.float32) / 255 - 0.5
    img[hor:] *= (1 + n1[hor:] * 0.5 + fine[hor:] * 0.28)[..., None]
    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(out)
    for i, col in enumerate(ridges):
        ys = _ridge(w, h, rng, 1.0, h * (0.10 - i * 0.015), int(hor * (0.80 + i * 0.13)))
        d.polygon([(0, hor + 40)] + [(x, int(ys[x])) for x in range(0, w, 3)] + [(w, hor + 40)], fill=col)
    # a hero and an enemy as plain figures, so the middle of the screen is not empty
    for cx, cy, s, col in ((w // 2, int(h * 0.56), h * 0.075, tuple(int(c * 0.35) for c in near)),
                           (int(w * 0.56), int(h * 0.40), h * 0.11, tuple(int(c * 0.30) for c in near))):
        d.ellipse((cx - s * .7, cy + s * .82, cx + s * .7, cy + s * 1.1), fill=tuple(int(c * 0.55) for c in near))
        d.polygon([(cx - s * .38, cy + s), (cx - s * .5, cy - s * .15), (cx, cy - s * .42), (cx + s * .5, cy - s * .15), (cx + s * .38, cy + s)], fill=col)
        d.ellipse((cx - s * .2, cy - s * .82, cx + s * .2, cy - s * .38), fill=col)
    return out.filter(ImageFilter.GaussianBlur(1.2)).convert("RGBA")


@functools.lru_cache(maxsize=None)
def portrait():
    """A stand-in for a unit's portrait: a lit head and shoulders on a dark ground."""
    n = 128
    im = Image.new('RGBA', (n, n), (38, 34, 44, 255))
    d = ImageDraw.Draw(im)
    for r in range(70, 0, -2):
        k = 1 - r / 70
        d.ellipse((40 - r, 20 - r, 40 + r, 20 + r), fill=(38 + int(60 * k), 34 + int(44 * k), 44 + int(36 * k), 255))
    d.ellipse((14, 86, 114, 190), fill=(74, 58, 62, 255))
    d.ellipse((38, 24, 90, 92), fill=(196, 152, 124, 255))
    d.pieslice((32, 14, 96, 84), 180, 360, fill=(94, 44, 30, 255))
    d.ellipse((50, 54, 57, 60), fill=(40, 30, 30, 255)); d.ellipse((71, 54, 78, 60), fill=(40, 30, 30, 255))
    return im.filter(ImageFilter.GaussianBlur(1.2))


@functools.lru_cache(maxsize=None)
def marks():
    """The eight raid target marks on the game's 4 x 4 sheet."""
    n = 64
    sheet = Image.new('RGBA', (4 * n, 4 * n), (0, 0, 0, 0))
    d = ImageDraw.Draw(sheet)
    def at(i): return (i % 4) * n, (i // 4) * n
    def poly(i, pts, c):
        x, y = at(i)
        d.polygon([(x + px, y + py) for px, py in pts], fill=c, outline=(20, 16, 10, 255))
    star = [(32 + (28 if k % 2 == 0 else 12) * math.sin(k * math.pi / 5), 32 - (28 if k % 2 == 0 else 12) * math.cos(k * math.pi / 5)) for k in range(10)]
    poly(0, star, (250, 214, 50, 255))
    x, y = at(1); d.ellipse((x + 8, y + 8, x + 56, y + 56), fill=(244, 134, 30, 255), outline=(20, 16, 10, 255))
    poly(2, [(32, 4), (56, 32), (32, 60), (8, 32)], (178, 72, 220, 255))
    poly(3, [(32, 58), (6, 12), (58, 12)], (40, 190, 60, 255))
    x, y = at(4); d.ellipse((x + 8, y + 6, x + 56, y + 58), fill=(190, 214, 236, 255)); d.ellipse((x + 24, y + 2, x + 66, y + 50), fill=(0, 0, 0, 0))
    poly(5, [(10, 10), (54, 10), (54, 54), (10, 54)], (44, 130, 230, 255))
    poly(6, [(16, 6), (32, 22), (48, 6), (58, 16), (42, 32), (58, 48), (48, 58), (32, 42), (16, 58), (6, 48), (22, 32), (6, 16)], (216, 44, 40, 255))
    x, y = at(7); d.ellipse((x + 10, y + 6, x + 54, y + 46), fill=(236, 232, 220, 255)); d.rectangle((x + 22, y + 40, x + 42, y + 58), fill=(236, 232, 220, 255))
    d.ellipse((x + 18, y + 20, x + 29, y + 31), fill=(20, 16, 10, 255)); d.ellipse((x + 35, y + 20, x + 46, y + 31), fill=(20, 16, 10, 255))
    return sheet


def stand_in(name):
    """The picture behind a PICTURE: name of tools/smoke/world.lua, or None."""
    make = {'PICTURE:MINIMAP': minimap, 'PICTURE:PORTRAIT': portrait, 'PICTURE:MARKS': marks}.get(name)
    return make() if make else None
