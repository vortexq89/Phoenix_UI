"""Accent-tinted Phoenix emblem (design v4, owner: "the logo ... colour changing depends on the addon colour").

From the same Flame Crest source as gen_brand.py, writes Media/Textures:
  EmblemTint64/128/256  the emblem as light only: every facet keeps its shading as a grey level (the brightest
                        flame is white), so a vertex-colour gradient in game repaints it in the live accent family
  EmblemShine256        the hottest highlights alone (white, soft), drawn ADD over the tinted emblem for the lit
                        metal-and-fire sheen
Run: python3 tools/media/gen_emblem_tint.py
"""
import os
import numpy as np
from PIL import Image, ImageFilter
from gen_brand import OUT, emblem, small


def luminance(e):
    a = np.asarray(e).astype(np.float64)
    lum = (0.30 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2]) / 255.0
    alpha = a[..., 3] / 255.0
    inside = lum[alpha > 0.5]
    lo, hi = np.percentile(inside, 2), np.percentile(inside, 99.5)
    n = np.clip((lum - lo) / max(hi - lo, 1e-3), 0, 1)
    return n, a[..., 3]


def tint(e):
    n, alpha = luminance(e)
    grey = (0.30 + 0.70 * n ** 0.9) * 255.0  # dark facets stay coloured, never black
    return Image.fromarray(np.dstack([grey, grey, grey, alpha]).astype("uint8"), "RGBA")


def shine(e):
    n, alpha = luminance(e)
    hot = np.clip((n - 0.72) / 0.28, 0, 1) ** 1.6 * (alpha / 255.0)
    im = Image.fromarray((hot * 255).astype("uint8"), "L").filter(ImageFilter.GaussianBlur(3))
    white = Image.new("L", im.size, 255)
    return Image.merge("RGBA", (white, white, white, im))


if __name__ == "__main__":
    e = emblem()
    t = tint(e)
    for px in (64, 128, 256):
        small(t, px).save(os.path.join(OUT, f"EmblemTint{px}.tga"))
    shine(e).resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "EmblemShine256.tga"))
    print("tinted emblem written")
