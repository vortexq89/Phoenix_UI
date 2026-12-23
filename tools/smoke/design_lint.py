#!/usr/bin/env python3
"""Design lint for the settings window: reads the scenes tools/smoke/shot.lua writes (PUI_SHOT_OUT), the same input
as layout_lint.py, and checks the design rules a reader feels before anything else:

  small text   text drawn under MIN_PX pixels tall (font size x scale); the in-game diagnostics use 12 effective px
  contrast     text whose colour, at its alpha, over what is drawn behind it (the flat fills under its centre laid
               over the window surface), is under the WCAG ratio (4.5:1 for body text, 3:1 for LARGE_PX and up)

    python3 tools/smoke/design_lint.py <scene dir> [--strict] [--list] [--max-small N] [--max-contrast N]
      --strict        exit 1 on any finding
      --list          print every finding, not only the totals and the worst ten
      --max-small N / --max-contrast N   ratchet: exit 1 when a total grows past the recorded baseline
    Baseline 5 Dec 2026 (97 scenes, 1300x946): 77 small text, 923 low contrast (disabled controls such as Undo are
    counted too; the scene does not record the disabled state). Lower the ratchet as pages are fixed, never raise it.
    6 Dec 2026 (104 scenes): 77 small text, 31 low contrast: disabled controls (drawn at 0.4) are exempt as WCAG's
    inactive components, section titles went from white 0.41 to 0.5 and text.muted from 0.48 to 0.5.
    Turn 57: 0 small text (the 77 were preview samples: real frames at the player's own sizes, now exempt).
"""
import glob
import json
import os
import sys

MIN_PX = 11.0       # px: smallest text a settings window may draw
LARGE_PX = 18.0     # px: from here WCAG's large-text ratio (3:1) applies
DISABLED_ALPHA = 0.41  # W.SetEnabledState draws a disabled control at 0.4: inactive, exempt from contrast
SURFACE = (0.09, 0.085, 0.08)  # the window surface (bg.base on the Phoenix theme, before art)


def lum(c):
    def ch(v):
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(x) for x in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(fg, bg):
    a, b = lum(fg), lum(bg)
    hi, lo = max(a, b), min(a, b)
    return (hi + 0.05) / (lo + 0.05)


def over(col, alpha, bg):
    return tuple(col[i] * alpha + bg[i] * (1 - alpha) for i in range(3))


def colour(it):
    """(r, g, b, a) of a text; an unset colour (empty parts, a gradient) counts as white, the common case."""
    c = it.get("col") or [1, 1, 1, 1]
    rgb = [v if isinstance(v, (int, float)) else 1.0 for v in (list(c) + [1, 1, 1])[:3]]
    a = c[3] if len(c) > 3 and isinstance(c[3], (int, float)) else 1.0
    return rgb, a


SOLID = ("WHITE8X8", "\\WHITE", "\\Shapes")


def order(it):
    return (it.get("lvl", 0), it.get("layer", 0), it.get("sub", 0), it.get("seq", 0))


def backdrop(texs, it):
    """The colour behind a text: every solid, flat-coloured texture under its centre and drawn before it, laid over
    the window surface in drawing order. Pictures are skipped (their colour is not known here)."""
    xs, ys = it.get("xs") or [], it.get("ys") or []
    if not xs or not ys:
        return SURFACE
    cx = sum(x[1] for x in xs) / len(xs)
    cy = sum(y[1] for y in ys) / len(ys)
    me = order(it)
    bg = SURFACE
    for t in texs:
        if order(t) >= me:
            break
        x, y, w, h = t["rect"]
        if not (x <= cx <= x + w and y <= cy <= y + h):
            continue
        clip = t.get("clip")
        if clip and not (clip[0] <= cx <= clip[2] and clip[1] <= cy <= clip[3]):
            continue
        vc = t.get("vc") or [1, 1, 1, 1]
        if t.get("grad"):  # its colour where the text stands: the first one is at the left or the bottom
            way, c1, c2 = t["grad"]
            p = (cx - x) / w if way == "HORIZONTAL" else 1 - (cy - y) / h
            vc = [a + (b - a) * p for a, b in zip(c1, c2)]
        if not all(isinstance(v, (int, float)) for v in vc[:4]) or len(vc) < 4:
            continue
        if min(vc[:3]) > 0.98:
            continue  # untinted: a gradient or a picture paints it, colour unknown here
        a = vc[3] * (t.get("alpha", 1) or 0)
        if a > 0.01:
            bg = over(vc[:3], a, bg)
    return bg


def lint(scene):
    d = json.load(open(scene, encoding="utf-8"))
    px = float(d.get("px", 1) or 1)  # a PUI_SHOT_GAME scene: screen pixels in one UI unit
    out = []
    texs = sorted((t for t in d["items"] if t.get("kind") == "tex" and t.get("rect") and any(k in (t.get("tex") or "")
                   for k in SOLID)), key=order)
    for it in d["items"]:
        if it.get("kind") != "text" or not (it.get("text") or "").strip():
            continue
        col, ca = colour(it)
        alpha = (it.get("alpha", 1) or 0) * ca
        if (it.get("alpha", 1) or 0) < 0.05:
            continue
        size = float((it.get("font") or [None, 12])[1] or 12) * float(it.get("scale", 1) or 1) * px
        name = it["text"].replace("\n", " ")[:40]
        # text on a preview sample is a real frame at the player's chosen size (a 9 px nameplate name is the
        # player's call, measured in game); the window's own text must reach MIN_PX
        if size < MIN_PX and not it.get("sample"):
            out.append(("small text", size, "%s: %.1f px" % (name, size)))
        # a control drawn at the disabled alpha (W.SetEnabledState: 0.4) is an inactive component, which WCAG 1.4.3
        # exempts from the contrast minimum; its size still counts
        if (it.get("alpha", 1) or 0) <= DISABLED_ALPHA:
            continue
        clip, ys = it.get("clip"), it.get("ys") or []
        if clip and ys and not clip[1] <= sum(y[1] for y in ys) / len(ys) <= clip[3]:
            continue  # scrolled out of its list: nobody reads it there, and nothing is drawn behind it
        bg = backdrop(texs, it)
        ratio = contrast(over(col, alpha, bg), bg)
        need = 3.0 if size >= LARGE_PX else 4.5
        if ratio < need:
            out.append(("contrast", ratio, "%s: %.2f:1 (needs %.1f)" % (name, ratio, need)))
    return out


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    strict, show = "--strict" in argv, "--list" in argv
    scenes = sorted(glob.glob(os.path.join(argv[0], "*.json")))
    total, worst = {}, []
    for sc in scenes:
        page = os.path.basename(sc)[:-5]
        for kind, value, text in lint(sc):
            total[kind] = total.get(kind, 0) + 1
            worst.append((kind, value, page, text))
    worst.sort(key=lambda w: w[1])
    rows = worst if show else worst[:10]
    for kind, _, page, text in rows:
        print("  %-10s %-24s %s" % (kind, page, text))
    print("design_lint: %d scenes, %d small text, %d low contrast" % (len(scenes), total.get("small text", 0),
                                                                     total.get("contrast", 0)))
    def limit(flag):
        return int(argv[argv.index(flag) + 1]) if flag in argv else None
    over_small = limit("--max-small") is not None and total.get("small text", 0) > limit("--max-small")
    over_contrast = limit("--max-contrast") is not None and total.get("contrast", 0) > limit("--max-contrast")
    if over_small or over_contrast:
        print("design_lint: worse than the baseline")
        return 1
    return 1 if strict and worst else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
