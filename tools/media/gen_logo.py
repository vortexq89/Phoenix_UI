"""The Vortex emblem: six blades of light between two spirals, turning round a white core. Writes the vector and the picture
the textures are made from (gen_brand.py, gen_emblem_tint.py): tools/media/brand/vortex.svg and vortex_source.png.
Needs cairosvg. Run: python3 tools/media/gen_logo.py
"""
import math
import os
import cairosvg

BRAND = os.path.join(os.path.dirname(os.path.abspath(__file__)), "brand")
C = 128
DEFS = """<defs>
<linearGradient id="light" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8FFBEA"/><stop offset="1" stop-color="#17A5F2"/></linearGradient>
<linearGradient id="deep" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4A84FF"/><stop offset="1" stop-color="#5A2FE0"/></linearGradient>
<radialGradient id="core"><stop offset="0" stop-color="#fff"/><stop offset=".35" stop-color="#9DFDF0"/><stop offset="1" stop-color="#1FB6FF" stop-opacity="0"/></radialGradient>
</defs>"""


def blade(phase, r0, r1, turn, thick, n=120):
    """The area between two spirals that meet in a point inside and outside."""
    inner, outer = [], []
    for i in range(n + 1):
        t = i / n
        r, a = r0 * (r1 / r0) ** t, phase + turn * t
        w = thick * math.sin(math.pi * t ** 0.62) ** 1.25
        inner.append((C + r * math.cos(a), C + r * math.sin(a)))
        outer.append((C + r * math.cos(a + w), C + r * math.sin(a + w)))
    return "M" + "L".join(f"{x:.2f},{y:.2f}" for x, y in inner + outer[::-1]) + "Z"


def svg():
    phases = [-math.pi / 2 + k * 2 * math.pi / 3 for k in range(3)]
    body = "".join(f'<path d="{blade(a + 0.55, 16, 114, 3.3, 1.05)}" fill="url(#deep)"/>' for a in phases)
    body += "".join(f'<path d="{blade(a, 16, 122, 3.3, 0.74)}" fill="url(#light)"/>' for a in phases)
    body += f'<circle cx="{C}" cy="{C}" r="26" fill="url(#core)"/>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256">{DEFS}{body}</svg>'


if __name__ == "__main__":
    text = svg()
    with open(os.path.join(BRAND, "vortex.svg"), "w", encoding="utf-8") as f:
        f.write(text + "\n")
    cairosvg.svg2png(bytestring=text.encode(), write_to=os.path.join(BRAND, "vortex_source.png"), output_width=1024, output_height=1024)
    print("emblem written")
