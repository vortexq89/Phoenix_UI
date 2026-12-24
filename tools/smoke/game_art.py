"""The game's own window art for the offline pictures of Blizzard's windows (tools/windows.py), from PUI_REF: the tables in
db2/<game>/*.csv (wago.tools: UiTextureAtlas, UiTextureAtlasMember, UiTextureAtlasElement, ManifestInterfaceData), the pictures of
this very build from wago.tools, fetched once each into art/<game>, and Gethe's wow-ui-textures for any that fails. For looking only: none of it is
copied into the addon or the repository."""
import csv
import io
import os
import pathlib
import struct
import subprocess
import urllib.request

from PIL import Image

REF = pathlib.Path(os.environ.get("PUI_REF", "/home/claude/ref"))
REPO = REF / "wow-ui-textures"


BUILD = {"retail": "12.1.7.71586", "forever": "1.60.1.71619"}


def branch(game):
    return "origin/live" if game == "retail" else "origin/forever"


def ready():
    return (REPO / ".git").exists() and (REF / "db2" / "retail" / "UiTextureAtlasMember.csv").exists()


def drawing_env(game):
    """For shot_render.py: draw the game's own icons where the references are there (else stand-ins are painted)."""
    return {"PUI_SHOT_ART": game} if ready() else {}


def members(game):
    """name -> (atlas ID, width, height, left, right, top, bottom, flags, canvas): the 1x piece where there are two, and of two
    with the same name the one that was added last (Forever has its own art under names Retail has too)."""
    out = {}
    with open(REF / "db2" / game / "UiTextureAtlasElement.csv", encoding="utf-8") as f:
        names = {r["ID"]: r["Name"] for r in csv.DictReader(f)}
    with open(REF / "db2" / game / "UiTextureAtlas.csv", encoding="utf-8") as f:
        sheets = {r["ID"]: int(r["UiCanvasID"] or 0) for r in csv.DictReader(f)}
    with open(REF / "db2" / game / "UiTextureAtlasMember.csv", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            name = names.get(r["UiTextureAtlasElementID"], r["CommittedName"])
            canvas, sheet = int(r["UiCanvasID"] or 0) or sheets.get(r["UiTextureAtlasID"], 0), int(r["UiTextureAtlasID"])
            if name in out and (out[name][8], -int(out[name][0])) < (canvas, -sheet):
                continue
            w, h = int(r["OverrideWidth"] or 0) or int(r["Width"]), int(r["OverrideHeight"] or 0) or int(r["Height"])
            if canvas == 2:
                w, h = w / 2, h / 2
            out[name] = (r["UiTextureAtlasID"], w, h, int(r["CommittedLeft"]), int(r["CommittedRight"]), int(r["CommittedTop"]),
                         int(r["CommittedBottom"]), int(r["CommittedFlags"] or 0), canvas)
    return out


def write_atlases(game, path):
    """For tools/smoke/blizzard.lua, by name and by lower-case name: width, height, flags, the sheet's file and the part of it."""
    with open(REF / "db2" / game / "UiTextureAtlas.csv", encoding="utf-8") as f:
        sheets = {r["ID"]: (r["FileDataID"], int(r["AtlasWidth"]) or 1, int(r["AtlasHeight"]) or 1) for r in csv.DictReader(f)}
    with open(path, "w", encoding="utf-8") as f:
        f.write("return {\n")
        seen = set()
        for name, m in members(game).items():
            file, w, h = sheets.get(m[0], ("", 1, 1))
            for n in (name, name.lower()):
                if n not in seen:
                    seen.add(n)
                    f.write('[%s]={%g,%g,%d,"%s",%g,%g,%g,%g},\n' % (
                        '"' + n.replace("\\", "\\\\").replace('"', '\\"') + '"', m[1], m[2], m[7], file,
                        m[3] / w, m[4] / w, m[5] / h, m[6] / h))
        f.write("}\n")


class Art:
    def __init__(self, game):
        self.game, self.ref = game, branch(game)
        self.cache, self.members = {}, {k.lower(): v for k, v in members(game).items()}
        names = subprocess.run(["git", "ls-tree", "-r", "--name-only", self.ref], cwd=REPO, capture_output=True, text=True).stdout
        self.index = {n.lower(): n for n in names.splitlines()}
        self.byid = {}
        with open(REF / "db2" / game / "ManifestInterfaceData.csv", encoding="utf-8") as f:
            for r in csv.DictReader(f):
                self.byid[r["ID"]] = (r["FilePath"] + r["FileName"])
        self.ids = {}
        for i, path in self.byid.items():
            q = path.replace("\\", "/").lower()
            self.ids[(q[len("interface/"):] if q.startswith("interface/") else q).rsplit(".", 1)[0]] = i
        with open(REF / "db2" / game / "UiTextureAtlas.csv", encoding="utf-8") as f:
            self.sheets = {r["ID"]: r["FileDataID"] for r in csv.DictReader(f)}

    def file(self, path):
        p = str(path).replace("\\", "/").lower()
        if p.isdigit():
            if p not in self.byid:  # (a picture the tables give no name)
                if p not in self.cache:
                    self.cache[p] = self.fetch(p)
                return self.cache[p]
            p = self.byid[p].replace("\\", "/").lower()
        p = p[len("interface/"):] if p.startswith("interface/") else p
        p = p.rsplit(".", 1)[0] if p.endswith((".blp", ".tga", ".png")) else p
        if p not in self.cache:
            name, img = self.index.get(p + ".png"), None
            if p in self.ids:  # this very build's picture first (an atlas moves its parts between builds)
                img = self.fetch(self.ids[p])
            if img is None and name:
                show = ["git", "show", "%s:%s" % (self.ref, name)]
                raw = b""
                for _ in range(3):  # (a picture not here yet is fetched now, and the line may drop)
                    raw = raw or subprocess.run(show, cwd=REPO, capture_output=True).stdout
                if raw:
                    img = Image.open(io.BytesIO(raw)).convert("RGBA")
            self.cache[p] = img
        return self.cache[p]

    def fetch(self, fid):
        at = REF / "art" / self.game / (fid + ".blp")
        if not at.exists():
            at.parent.mkdir(parents=True, exist_ok=True)
            url = "https://wago.tools/api/casc/%s?version=%s" % (fid, BUILD[self.game])
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Phoenix_UI-windows"}), timeout=60) as r:
                    at.write_bytes(r.read())
            except OSError:
                return None
        raw = at.read_bytes()
        if raw[:4] == b"BLP2" and raw[8] == 3:  # plain BGRA pixels, which Pillow does not read
            w, h, start = struct.unpack_from("<III", raw, 12)
            return Image.frombytes("RGBA", (w, h), raw[start:start + w * h * 4], "raw", "BGRA")
        try:
            return Image.open(at).convert("RGBA")
        except (OSError, NotImplementedError):
            return None

    def atlas(self, name):
        """(picture, tiles across, tiles down, logical width, logical height) or None"""
        m = self.members.get(str(name).lower())
        if not m:
            return None
        key = "atlas:" + str(name).lower()
        if key not in self.cache:
            sheet = self.file(self.sheets.get(m[0], ""))
            self.cache[key] = sheet.crop((m[3], m[5], m[4], m[6])) if sheet else None
        img = self.cache[key]
        return img and (img, m[7] % 8 >= 4, m[7] % 4 >= 2, m[1], m[2])
