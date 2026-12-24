#!/usr/bin/env python3
"""Blizzard's own windows as data: reads the XML of the pinned UI source (PUI_REF, AGENTS.md 2) and writes what
tools/smoke/blizzard.lua needs to build them in the harness, so tools/windows.py can look at Phoenix's look on them.

  python3 tools/smoke/blizzard_xml.py retail|forever out.lua PVEFrame CharacterFrame ...

Frames, templates, layers, sizes, anchors, art, fonts and key values are kept; scripts are not. Nothing of it is
committed: the output lives in a temporary folder."""
import os
import pathlib
import sys
import xml.etree.ElementTree as ET

REF = pathlib.Path(os.environ.get("PUI_REF", "/home/claude/ref"))
FRAMES = {"Frame", "Button", "CheckButton", "EditBox", "ScrollFrame", "StatusBar", "Slider", "Cooldown", "ModelScene", "PlayerModel",
          "DressUpModel", "Model", "CinematicModel", "TabardModel", "SimpleHTML", "MessageFrame", "ScrollingMessageFrame", "ColorSelect",
          "GameTooltip", "Browser", "Minimap", "POIFrame", "ArchaeologyDigSiteFrame", "QuestPOIFrame", "UnitPositionFrame", "MovieFrame",
          "FogOfWarFrame", "Checkout", "OffScreenFrame", "WorldFrame", "ContainedAlertFrame"}
STATES = {"NormalTexture", "PushedTexture", "HighlightTexture", "DisabledTexture", "CheckedTexture", "DisabledCheckedTexture",
          "ThumbTexture", "BarTexture"}
COLORS = {"NORMAL_FONT_COLOR": (1, .82, 0), "HIGHLIGHT_FONT_COLOR": (1, 1, 1), "WHITE_FONT_COLOR": (1, 1, 1), "GRAY_FONT_COLOR": (.5, .5, .5),
          "DISABLED_FONT_COLOR": (.5, .5, .5), "GREEN_FONT_COLOR": (.1, 1, .1), "RED_FONT_COLOR": (1, .1, .1), "BLACK_FONT_COLOR": (0, 0, 0),
          "PANEL_BACKGROUND_COLOR": (.07, .07, .08, .9)}


def tag(e):
    return e.tag.split("}")[-1]


def num(v, d=0.0):
    try:
        return float(v)
    except (TypeError, ValueError):
        return d


def true(v):
    return str(v).lower() == "true"


def xy(e):
    """x and y of a Size or Offset element, written as attributes or as AbsDimension."""
    for c in e:
        if tag(c) == "AbsDimension":
            e = c
    return num(e.get("x")), num(e.get("y"))


class Reader:
    def __init__(self, game):
        self.game, self.known, self.fonts, self.tops, self.intrinsic = game, {}, {}, [], set()
        self.closed = set()  # frames the game keeps for itself (its shop, the token window): addons may ask them nothing
        listing = REF / ("mainline_files.txt" if game == "retail" else "mainline_files_forever.txt")
        for line in listing.read_text().split():
            if line.endswith(".xml"):
                self.read(pathlib.Path(line))

    def read(self, path):
        try:
            root = ET.parse(path).getroot()
        except (ET.ParseError, OSError):
            return
        for e in root:
            self.top(e)

    def top(self, e, closed=False):
        t, name = tag(e), e.get("name")
        if t in ("ScopedModifier", "Ui"):
            for c in e:
                self.top(c, closed or true(e.get("forbidden")))
        elif t in ("Font", "FontFamily"):
            self.fonts[name] = e
        elif name and (true(e.get("virtual")) or true(e.get("intrinsic"))):
            self.known[name] = e
            if true(e.get("intrinsic")):
                self.intrinsic.add(name)
        elif t in FRAMES or t in self.intrinsic:
            self.tops.append(e)
            if closed:
                self.closed.add(id(e))

    # ---- fonts: name -> size, colour, alignment, outline, shadow
    def named(self, name):
        return dict(self.font(name), name=name)

    def font(self, name, depth=0):
        e = self.fonts.get(name)
        out = {"size": 12, "color": (1, 1, 1)}
        if e is None or depth > 12:
            return out
        if tag(e) == "FontFamily":
            for m in e:
                if m.get("alphabet") == "roman":
                    for f in m:
                        return self.fontof(f, depth)
            return out
        return self.fontof(e, depth)

    def fontof(self, e, depth):
        out = self.font(e.get("inherits"), depth + 1) if e.get("inherits") else {"size": 12, "color": (1, 1, 1)}
        if e.get("height"):
            out["size"] = num(e.get("height"), 12)
        for k in ("justifyH", "justifyV", "outline"):
            if e.get(k):
                out[k] = e.get(k)
        for c in e:
            if tag(c) == "FontHeight":
                for v in c:
                    out["size"] = num(v.get("val"), 12)
            elif tag(c) == "Color":
                out["color"] = self.color(c)
            elif tag(c) == "Shadow":
                out["shadow"] = True
        return out

    @staticmethod
    def color(c):
        if c.get("color"):
            return COLORS.get(c.get("color"), (1, 1, 1))
        return tuple(num(c.get(k), 1) for k in ("r", "g", "b", "a"))

    # ---- one element -> plain data
    def node(self, e):
        t = tag(e)
        n = {"t": t}
        a = e.attrib
        for k, to in (("name", "n"), ("parentKey", "pk"), ("parentArray", "pa"), ("atlas", "atlas"), ("file", "file"), ("text", "text"),
                      ("frameStrata", "strata"), ("alphaMode", "blend"), ("justifyH", "jh"), ("justifyV", "jv"), ("mixin", "mixin"),
                      ("parent", "parent")):
            if a.get(k):
                n[to] = a[k]
        for k, to in (("hidden", "hidden"), ("setAllPoints", "all"), ("useAtlasSize", "uas"), ("useParentLevel", "ulp"),
                      ("horizTile", "th"), ("vertTile", "tv")):
            if k in a:
                n[to] = true(a[k])
        for k, to in (("alpha", "alpha"), ("scale", "scale"), ("frameLevel", "lvl"), ("id", "id"), ("maxLines", "maxl")):
            if k in a:
                n[to] = num(a[k])
        if a.get("wordwrap"):
            n["wrap"] = true(a["wordwrap"])
        inh = [s.strip() for s in (a.get("inherits") or "").split(",") if s.strip()]
        if t in self.intrinsic:
            inh.insert(0, t)
            n["t"] = tag(self.known[t])
        if inh:
            n["inh"] = inh
        if t == "FontString" or t == "ButtonText":
            for i in inh:
                if i in self.fonts:
                    n["font"] = self.named(i)
        if a.get("font") and a["font"] in self.fonts:
            n["font"] = self.named(a["font"])
        anchors, layers, frames, kv, states, masked = [], [], [], [], [], []
        for c in e:
            ct = tag(c)
            if ct == "Size":
                n["size"] = xy(c)
            elif ct == "Anchors":
                for p in c:
                    x, y = num(p.get("x")), num(p.get("y"))
                    for o in p:
                        if tag(o) == "Offset":
                            x, y = xy(o)
                    anchors.append({"p": p.get("point"), "to": p.get("relativeTo"), "key": p.get("relativeKey"),
                                    "rp": p.get("relativePoint"), "x": x, "y": y})
            elif ct == "KeyValues":
                for k in c:
                    kv.append({"k": k.get("key"), "v": k.get("value"), "ty": k.get("type") or "string"})
            elif ct == "Layers":
                for la in c:
                    for r in la:
                        if tag(r) in ("Texture", "FontString", "MaskTexture", "Line"):
                            rn = self.node(r)
                            rn["layer"], rn["sub"] = la.get("level") or "ARTWORK", num(la.get("textureSubLevel"))
                            layers.append(rn)
            elif ct == "Frames":
                frames += [self.node(f) for f in c if tag(f) in FRAMES or tag(f) in self.intrinsic]
            elif ct == "ScrollChild":
                for f in c:
                    fn = self.node(f)
                    fn["scrollchild"] = True
                    frames.append(fn)
            elif ct in STATES:
                rn = self.node(c)
                rn["state"] = ct
                states.append(rn)
            elif ct == "ButtonText":
                rn = self.node(c)
                rn["state"] = "ButtonText"
                states.append(rn)
            elif ct in ("NormalFont", "HighlightFont", "DisabledFont"):
                if c.get("style"):
                    n[ct] = self.named(c.get("style"))
            elif ct == "TexCoords":
                n["tc"] = tuple(num(c.get(k), d) for k, d in (("left", 0), ("right", 1), ("top", 0), ("bottom", 1)))
            elif ct == "Color":
                n["color"] = self.color(c)
            elif ct == "MaskedTextures":
                masked = [m.get("childKey") or m.get("target") for m in c]
        for k, v in (("anchors", anchors), ("layers", layers), ("frames", frames), ("kv", kv), ("states", states), ("masked", masked)):
            if v:
                n[k] = v
        return n


def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(round(v, 6))
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    if isinstance(v, dict):
        return "{" + ",".join("%s=%s" % (k, lua(x)) for k, x in v.items() if x is not None) + "}"
    return "{" + ",".join(lua(x) for x in v) + "}"


def main():
    game, out, names = sys.argv[1], sys.argv[2], sys.argv[3:]
    r = Reader(game)
    byname = {e.get("name"): e for e in r.tops if e.get("name")}
    want, windows = [byname[n] for n in names if n in byname], []
    seen = set()
    while want:  # a window and every top-level frame whose parent is part of it
        e = want.pop(0)
        if id(e) in seen:
            continue
        seen.add(id(e))
        if id(e) in r.closed:
            windows.append({"n": e.get("name"), "closed": True})
            continue
        node = r.node(e)
        windows.append(node)
        inside = {e.get("name")} - {None}

        def collect(n, own):
            nm = n.get("n")
            if nm:
                own = nm.replace("$parent", own or "")
                inside.add(own)
            for f in n.get("frames", []):
                collect(f, own)
        collect(node, e.get("name") or e.get("parent"))
        want += [t for t in r.tops if t.get("parent") in inside]
    used, queue = {}, list(windows)
    queue += [{"inh": [n]} for n in names if n in r.known]  # templates the game's scripts make rows from
    while queue:
        n = queue.pop()
        for i in n.get("inh", []):
            if i in r.known and i not in used:
                used[i] = r.node(r.known[i])
                queue.append(used[i])
        for k in ("layers", "frames", "states"):
            queue += n.get(k, [])
    with open(out, "w", encoding="utf-8") as f:
        f.write("return {windows=" + lua(windows) + ",\ntemplates={\n")
        for k, v in used.items():
            f.write("[%s]=%s,\n" % (lua(k), lua(v)))
        f.write("},\nfonts={\n")
        for k in r.fonts:
            if k:
                f.write("[%s]=%s,\n" % (lua(k), lua(r.named(k))))
        f.write("}}\n")
    print("%s: %d frames, %d templates" % (", ".join(names), len(windows), len(used)))


if __name__ == "__main__":
    main()
