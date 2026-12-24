#!/usr/bin/env python3
"""Paints a scene written by tools/smoke/shot.lua (PUI_SHOT_OUT) into a PNG: the settings window as the game draws
it, with the bundled font files, the icon atlases and the texture files of the addon.
    python3 tools/smoke/shot_render.py <scene.json> <out.png> [scale]
Textures are sampled the way the game does it (checked against a 1440p screenshot, 23 Dec 2026): edges on whole
pixels, one bilinear sample per pixel and no mipmaps, so art much larger than its place on the screen breaks into
steps here as it does there. A scene made with PUI_SHOT_GAME carries its own scale; draw it at 1:1.
Approximations: no font hinting or WoW's text renderer, and string widths come from the real font file."""
import json, math, os, re, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont

import hud_art

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
WHITE = ('WHITE', 'Interface\\Buttons\\WHITE8X8', 'Interface\\Buttons\\WHITE8x8', 'Interface\\BUTTONS\\WHITE8X8')


def local_path(p):
    if not p:
        return None
    p = p.replace('\\', '/')
    for prefix in ('Interface/AddOns/Phoenix_UI/', 'Interface/AddOns/Phoenix_UI_Options/'):
        if p.lower().startswith(prefix.lower()):
            rel = p[len(prefix):]
            base = ROOT if 'Phoenix_UI/' in prefix else os.path.join(ROOT, 'Phoenix_UI_Options')
            for ext in ('', '.tga', '.TGA', '.png', '.blp'):
                full = os.path.join(base, rel + ext)
                if os.path.exists(full):
                    return full
    return None


_tex, _font = {}, {}
GAME = os.environ.get('PUI_SHOT_ART')  # retail | forever: the game's own art from the reference checkouts (tools/windows.py)
_art = None


def game_art(p):
    """A picture of the game itself: (image, tiles across, tiles down, width, height), or None without the references."""
    global _art
    if not GAME or not p:
        return None
    if _art is None:
        import game_art as g
        _art = g.Art(GAME)
    p = str(p)
    if p.startswith('atlas:'):
        return _art.atlas(p[6:])
    img = _art.file(p)
    return img and (img, False, False, img.width, img.height)


def natural(it):
    """A picture without a size in one direction or both (natx, naty: the side it hangs on) is as large as its file."""
    got = game_art(it.get('tex'))
    if not got:
        return False
    x, y, w, h = it['rect']
    if 'natx' in it:
        w = got[3] * it['nats']
        x -= it['natx'] * w
    if 'naty' in it:
        h = got[4] * it['nats']
        y -= (1 - it['naty']) * h
    it['rect'] = [x, y, w, h]
    return True


def tiled(it, s, Wd, Ht):
    """Game art that repeats: drawn at its own size as often as it takes."""
    got = game_art(it.get('tex'))
    if not got:
        return None
    img, across, down, w, h = got
    across, down = across or it.get('th'), down or it.get('tv')
    if not (across or down):
        return None
    tw = max(1, int(round(w * s))) if across else Wd
    th = max(1, int(round(h * s))) if down else Ht
    piece = sample(img, texels(it, img), tw, th)
    out = Image.new('RGBA', (Wd, Ht))
    for y in range(0, Ht, th):
        for x in range(0, Wd, tw):
            out.paste(piece, (x, y))
    return out


def texture(p):
    if p in _tex:
        return _tex[p]
    img = None
    lp = local_path(p)
    if not lp:
        got = game_art(p)
        img = got and got[0] or None
    if lp and not lp.endswith('.blp'):
        try:
            img = Image.open(lp).convert('RGBA')
        except Exception:
            img = None
    _tex[p] = img
    return img


def font(path, size):
    key = (path, size)
    if key not in _font:
        lp = local_path(path) or os.path.join(ROOT, 'Media', 'Fonts', 'PhoenixFont-Regular.ttf')
        if path == 'BLIZZARD':  # (the game's Friz Quadrata is not free: a serif stands in, so its texts are told apart)
            lp = '/usr/share/fonts/truetype/dejavu/DejaVuSerifCondensed-Bold.ttf'
            size = max(1, int(size * 0.88))
        try:
            _font[key] = ImageFont.truetype(lp, size)
        except Exception:
            _font[key] = ImageFont.truetype(os.path.join(ROOT, 'Media', 'Fonts', 'PhoenixFont-Regular.ttf'), size)
    return _font[key]


def rgba(c, alpha=1.0):
    c = [v if isinstance(v, (int, float)) else 1 for v in (c if isinstance(c, list) else [])]
    c = (c + [1, 1, 1, 1])[:4]
    a = (c[3] if len(c) > 3 else 1) * alpha
    return tuple(max(0, min(255, int(round(v * 255)))) for v in (c[0], c[1], c[2], a))


def gradient(w, h, g, alpha):
    def num4(c):
        c = [v if isinstance(v, (int, float)) else 1 for v in (c if isinstance(c, list) else [])]
        return (c + [1, 1, 1, 1])[:4]
    o, c1, c2 = g[0], num4(g[1]), num4(g[2])
    img = Image.new('RGBA', (w, h))
    px = img.load()
    for i in range(w if o == 'HORIZONTAL' else h):
        t = i / max(1, (w if o == 'HORIZONTAL' else h) - 1)
        if o != 'HORIZONTAL':
            t = 1 - t  # WoW: the first colour is at the bottom
        col = rgba([c1[k] + (c2[k] - c1[k]) * t for k in range(4)], alpha)
        if o == 'HORIZONTAL':
            for y in range(h):
                px[i, y] = col
        else:
            for x in range(w):
                px[x, i] = col
    return img


def edge(v):
    """The first pixel past an edge at v, as the graphics card finds it: places in steps of 1/256, a pixel belongs to what
    covers its centre, and one right on an edge to what begins there."""
    return math.ceil(round(v * 256) / 256 - 0.5)


def paste(canvas, img, x, y, clip, s, add=False):
    if clip:
        cx0, cy0, cx1, cy1 = [edge(v * s) for v in clip]
        l, t = max(x, cx0), max(y, cy0)
        r, b = min(x + img.width, cx1), min(y + img.height, cy1)
        if r <= l or b <= t:
            return
        img = img.crop((l - x, t - y, r - x, b - y))
        x, y = l, t
    if add:  # blend mode ADD: the texture's colour times its alpha is added to what is under it
        l, t = max(0, x), max(0, y)
        r, b = min(canvas.width, x + img.width), min(canvas.height, y + img.height)
        if r <= l or b <= t:
            return
        src = img.crop((l - x, t - y, r - x, b - y))
        base = canvas.crop((l, t, r, b))
        sr, sg, sb, sa = [ch.point(lambda v: v) for ch in src.split()]
        k = sa
        lit = Image.merge('RGB', [ImageChops.multiply(c, k) for c in (sr, sg, sb)])
        out = ImageChops.add(base.convert('RGB'), lit)
        out.putalpha(base.getchannel('A'))
        canvas.paste(out, (l, t))
        return
    canvas.alpha_composite(img, (x, y)) if x >= 0 and y >= 0 else canvas.paste(img, (x, y), img)


def sample(src, box, wd, ht):
    """The part of src inside box (u0, v0, u1, v1 in texels) drawn at wd x ht as the graphics card does it: one
    bilinear sample at each pixel's centre, no mipmaps, edges clamped."""
    u0, v0, u1, v1 = box
    kx, ky = (u1 - u0) / wd, (v1 - v0) / ht
    pad = Image.new('RGBA', (src.width + 2, src.height + 2))
    pad.paste(src, (0, 0)); pad.paste(src, (2, 2)); pad.paste(src, (2, 0)); pad.paste(src, (0, 2)); pad.paste(src, (1, 1))
    return pad.transform((wd, ht), Image.AFFINE, (kx, 0, u0 + 1, 0, ky, v0 + 1), Image.BILINEAR)


def texels(it, src):
    tc = it.get('tc') or [0, 1, 0, 1]  # mirrored texcoords flip the picture by themselves
    return tc[0] * src.width, tc[2] * src.height, tc[1] * src.width, tc[3] * src.height


def mask_alpha(it, X, Y, Wd, Ht, s):
    """What the item's masks let through, at each of its pixels: the mask art is sliced, so its corners keep their size."""
    out = None
    for m in it.get('masks') or []:
        src = texture(m['tex'])
        if src is None:
            continue
        x, y, w, h = m['rect']
        l, t = edge(x * s), edge(y * s)
        mw, mh = max(1, edge((x + w) * s) - l), max(1, edge((y + h) * s) - t)
        n = int(round(float(m.get('slice') or 0)))
        art = src.getchannel('A')
        if n > 0:
            box = Image.new('L', (mw, mh), 255)
            n2 = min(n, mw // 2, mh // 2)
            S = src.width
            for (sx, sy, dx, dy) in ((0, 0, 0, 0), (S - n, 0, mw - n2, 0), (0, S - n, 0, mh - n2), (S - n, S - n, mw - n2, mh - n2)):
                corner = art.crop((sx, sy, sx + n, sy + n))
                box.paste(corner if n2 == n else corner.resize((max(1, n2), max(1, n2)), Image.BILINEAR), (dx, dy))
        else:
            box = sample(src, (0, 0, src.width, src.height), mw, mh).getchannel('A')
        layer = Image.new('L', (Wd, Ht), 0)
        layer.paste(box, (l - X, t - Y))
        out = layer if out is None else ImageChops.multiply(out, layer)
    return out


def draw_tex(canvas, it, s):
    x, y, w, h = it['rect']
    X, Y = edge(x * s), edge(y * s)
    Wd, Ht = edge((x + w) * s) - X, edge((y + h) * s) - Y
    Wd, Ht = max(1, Wd), max(1, Ht)
    cut = mask_alpha(it, X, Y, Wd, Ht, s) if it.get('masks') else None

    def put(img, *more):
        if cut is not None:
            img.putalpha(ImageChops.multiply(img.getchannel('A'), cut))
        paste(canvas, img, X, Y, it.get('clip'), s, *more)
    alpha = it.get('alpha', 1)
    tex = it.get('tex')
    if it.get('grad'):
        img = gradient(Wd, Ht, it['grad'], alpha)
        src = None if tex in WHITE or not tex else (texture(tex) or hud_art.stand_in(str(tex)))
        if src is not None:
            img = ImageChops.multiply(img, sample(src, texels(it, src), Wd, Ht))
        put(img)
        return
    col = rgba(it.get('vc'), alpha)
    if not tex or tex in WHITE:
        img = Image.new('RGBA', (Wd, Ht), col)
    else:
        src = texture(tex)
        if src is None and 'raidtargetingicon' in str(tex).lower():
            src = hud_art.marks()
        if src is None:
            # game art is not on disk here: a painted tile for an icon, a neutral one for the rest
            src = hud_art.stand_in(str(tex))
            if src is None and ('\\icons\\' in str(tex).lower() or str(tex).isdigit()):
                src = hud_art.icon(str(tex))
        if src is None:
            img = Image.new('RGBA', (Wd, Ht), (0, 0, 0, 0))
            dd = ImageDraw.Draw(img)
            dd.rectangle((0, 0, Wd - 1, Ht - 1), fill=(46, 44, 52, int(230 * alpha)), outline=(78, 74, 86, int(255 * alpha)))
            if Wd > 12 and Ht > 12:
                dd.rectangle((Wd // 4, Ht // 4, Wd * 3 // 4, Ht * 3 // 4), fill=(66, 60, 72, int(255 * alpha)))
            put(img)
            return
        part = tiled(it, s, Wd, Ht) or sample(src, texels(it, src), Wd, Ht)
        if it.get('grey'):
            part = Image.merge('RGBA', (*[part.convert('L')] * 3, part.getchannel('A')))
        r, g, b, a = part.split()
        r = r.point(lambda v: v * col[0] // 255); g = g.point(lambda v: v * col[1] // 255)
        b = b.point(lambda v: v * col[2] // 255); a = a.point(lambda v: v * col[3] // 255)
        img = Image.merge('RGBA', (r, g, b, a))
    put(img, it.get('blend') == 'ADD')


def wrap_lines(text, f, width):
    out = []
    for para in text.split('\n'):
        words, line = para.split(' '), ''
        for wd in words:
            test = (line + ' ' + wd).strip()
            if width and f.getlength(test) > width and line:
                out.append(line); line = wd
            else:
                line = test
        out.append(line)
    return out


def ellipsize(line, f, width):
    if not width or f.getlength(line) <= width:
        return line
    while line and f.getlength(line + '\u2026') > width:
        line = line[:-1]
    return line + '\u2026'


NBSP = '\u00a0'
PICTURE = re.compile(r'\|T([^:|]*):(\d+):?(\d*)((?::-?\d+)*)\|t')


def pictures(text, f, k):
    """The text with a run of no-break spaces for every picture in it (|T...|t), and those pictures: (path, w, h, texcoords, colour)."""
    found = []

    def room(m):
        h, more = int(m[2]), [int(v) for v in m[4].split(':')[1:]]
        w = int(m[3] or 0) or h
        tc = [more[4] / more[2], more[5] / more[2], more[6] / more[3], more[7] / more[3]] if len(more) >= 8 else None
        found.append((m[1], w * k, h * k, tc, [v / 255 for v in more[8:11]] if len(more) >= 11 else [1, 1, 1]))
        return NBSP * max(2, round(w * k / f.getlength(NBSP)))
    return PICTURE.sub(room, text), found


def layout_text(it, s):
    """Where a font string's text lands, as the game would lay it out (used by the renderer and layout_lint.py)."""
    fnt = it.get('font') or ['', 13, '']
    sc = it.get('scale', 1)
    size = max(6, int(round(float(fnt[1] or 13) * sc * s)))
    f = font(fnt[0], size)
    raw, found = pictures(it['text'], f, sc * s)
    text = re.sub(r'\|c[0-9a-fA-F]{8}|\|r|\|A[^|]*\|a', '', raw)
    xs, ys = it['xs'], it['ys']
    lo = next((p[1] for p in xs if p[0] == 0), None)
    hi = next((p[1] for p in xs if p[0] == 1), None)
    width = None
    if lo is not None and hi is not None:
        width = (hi - lo) * s
    elif it.get('w'):
        width = it['w'] * sc * s
    lines = wrap_lines(text, f, width) if (it.get('wrap') and width) else text.split('\n')
    if not it.get('wrap') and width:
        lines = [ellipsize(line, f, width) for line in lines]
    maxl = int(it.get('maxl') or 0)
    if maxl > 0 and len(lines) > maxl:  # SetMaxLines: the last kept line ends in an ellipsis, as in game
        lines = lines[:maxl - 1] + [ellipsize(lines[maxl - 1] + '\u2026', f, width)]
    asc, desc = f.getmetrics()
    lh = int(round(size * 1.18))
    bh = lh * len(lines)
    tw = max(f.getlength(l) for l in lines) if lines else 0
    if width is None:
        width = tw
    if lo is not None:
        left = lo * s
    else:
        p = xs[0]
        left = p[1] * s - width * p[0]
    top_p = next((p[1] for p in ys if p[0] == 1), None)
    bot_p = next((p[1] for p in ys if p[0] == 0), None)
    box_h = None
    if top_p is not None and bot_p is not None:
        top, box_h = top_p * s, (bot_p - top_p) * s
    elif it.get('h'):
        box_h = it['h'] * sc * s
        p = ys[0]
        top = p[1] * s - box_h * (1 - p[0])
    else:
        p = ys[0]
        top = p[1] * s - bh * (1 - p[0])
    if box_h is not None:
        jv = it.get('jv') or 'MIDDLE'
        top = top + (0 if jv == 'TOP' else (box_h - bh if jv == 'BOTTOM' else (box_h - bh) / 2))
    jh = it.get('jh') or 'CENTER'
    cut = bool(width) and not it.get('wrap') and lines[0].endswith('\u2026') and not text.endswith('\u2026')
    return {'f': f, 'size': size, 'lines': lines, 'left': left, 'top': top, 'width': width, 'lh': lh, 'bh': bh,
            'asc': asc, 'desc': desc, 'jh': jh, 'cut': cut, 'text': text, 'raw': raw, 'pictures': found}


def draw_text(canvas, it, s):
    L = layout_text(it, s)
    f, size, lines, left, top, width, lh, bh, asc, desc, jh = (L[k] for k in
        ('f', 'size', 'lines', 'left', 'top', 'width', 'lh', 'bh', 'asc', 'desc', 'jh'))
    fnt = it.get('font') or ['', 13, '']
    col = rgba(it.get('col'), it.get('alpha', 1))
    # drawn four times as large and averaged down: glyphs keep their true shapes and spacing (at the final size the
    # font library moves every stem and gap to whole pixels, which the game does not)
    K = 4
    big = font(fnt[0], size * K)
    lw_, lh_ = int(width + 8 * s) + 4, int(bh + 6 * s) + 4
    mask = Image.new('L', (lw_ * K, lh_ * K), 0)
    edge = Image.new('L', mask.size, 0) if 'OUTLINE' in (fnt[2] or '') else None
    d, e = ImageDraw.Draw(mask), edge and ImageDraw.Draw(edge)
    codes = colour_runs(L['raw'], col[:3]) if len(lines) == 1 and '|c' in it['text'] else None
    left_over, there = list(L['pictures']), []  # the pictures in the text, and where they go
    paint = Image.new('RGB', (lw_, lh_), col[:3])
    for i, line in enumerate(lines):
        lw = big.getlength(line) / K
        x = 2 + (0 if jh == 'LEFT' else ((width - lw) if jh == 'RIGHT' else (width - lw) / 2))
        y = 2 + i * lh + (lh - (asc + desc)) / 2
        if e:
            e.text((x * K, y * K), line, font=big, fill=255, stroke_width=K * max(1, int(s)), stroke_fill=255)
        d.text((x * K, y * K), line, font=big, fill=255)
        for run in re.finditer(NBSP + '{2,}', line):
            if left_over:
                x0, x1 = (x + big.getlength(line[:n]) / K for n in run.span())
                there.append((left_over.pop(0), (x0 + x1) / 2, 2 + (i + 0.5) * lh))
        done = ''
        for part, rgb in codes or []:
            x0 = x + big.getlength(done) / K
            done += part
            paint.paste(rgb, (int(x0), 0, max(int(x0) + 1, int(x + big.getlength(done) / K) + 1), lh_))
    mask = mask.resize((lw_, lh_), Image.BOX)
    at = int(round(left)) - 2, int(round(top)) - 2
    shadow = it.get('shadow')  # x, y (UI units), alpha: the same letters in black, under the text
    if shadow and shadow[2] > 0:
        dark = Image.new('RGBA', (lw_, lh_), (0, 0, 0, 0))
        dark.putalpha(mask.point(lambda v: int(v * shadow[2] * col[3] / 255)))
        paste(canvas, dark, at[0] + max(1, int(round(shadow[0] * s))), at[1] + max(1, int(round(-shadow[1] * s))), it.get('clip'), s)
    layer = paint.convert('RGBA')
    layer.putalpha(mask.point(lambda v: v * col[3] // 255))
    if edge:
        dark = Image.new('RGBA', layer.size, (0, 0, 0, 0))
        dark.putalpha(edge.resize(layer.size, Image.BOX).point(lambda v: v * col[3] // 255))
        layer = Image.alpha_composite(dark, layer)
    paste(canvas, layer, at[0], at[1], it.get('clip'), s)
    for (path, w, h, tc, tint), x, y in there:
        draw_tex(canvas, {'rect': [(at[0] + x - w / 2) / s, (at[1] + y - h / 2) / s, w / s, h / s], 'tex': path, 'tc': tc,
                          'vc': tint + [1], 'alpha': it.get('alpha', 1), 'clip': it.get('clip')}, s)


def colour_runs(text, base):
    """A line's pieces with the colour each is written in (|cffRRGGBB ... |r)."""
    out, stack = [], [base]
    for part in re.split(r'(\|c[0-9a-fA-F]{8}|\|r)', re.sub(r'\|A[^|]*\|a', '', text)):
        if part.startswith('|c') and len(part) == 10:
            stack.append(tuple(int(part[i:i + 2], 16) for i in (4, 6, 8)))
        elif part == '|r':
            if len(stack) > 1:
                stack.pop()
        elif part:
            out.append((part, stack[-1]))
    return out


def main():
    scene, out = sys.argv[1], sys.argv[2]
    d = json.load(open(scene, encoding='utf-8'))
    s = float(sys.argv[3]) if len(sys.argv) > 3 else d.get('px', 1.0)
    wx, wy, ww, wh = d['window']
    sw, sh = d['screen']
    if d['window'][2] >= sw - 1:  # the whole game screen (PUI_SHOT_HUD), over a landscape: dusk, dungeon or snow
        canvas = hud_art.backdrop(int(sw * s), int(sh * s), os.environ.get('PUI_SHOT_SCENE', 'dusk'))
    else:
        canvas = Image.new('RGBA', (int(sw * s), int(sh * s)), (10, 10, 12, 255))
    items = sorted(d['items'], key=lambda i: (i['lvl'], i['layer'], i['sub'], i['seq']))
    for it in items:
        if it['kind'] == 'tex':
            if ('natx' in it or 'naty' in it) and not natural(it):
                continue
            draw_tex(canvas, it, s)
        else:
            draw_text(canvas, it, s)
    pad = int(24 * s)
    low = pad + (int(34 * s) if GAME else 0)  # (Blizzard's windows wear their tabs underneath)
    crop = canvas.crop((max(0, int(wx * s) - pad), max(0, int(wy * s) - pad),
                        min(canvas.width, int((wx + ww) * s) + pad), min(canvas.height, int((wy + wh) * s) + low)))
    crop.convert('RGB').save(out)
    print(out, crop.size)


if __name__ == '__main__':
    main()
