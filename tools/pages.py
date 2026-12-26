#!/usr/bin/env python3
"""Every page and tab of the settings window, offline, laid out as the game does it (tools/smoke/shot.lua).

  python3 tools/pages.py retail|forever               check all: each can be drawn, no text lies on another or outside the window,
                                                      and the sample of a page lies on the window and stays in its band
  python3 tools/pages.py retail --out DIR             the same, and a picture of each
     --pages Bags,UnitFrames__tab2   only these       --focus units.@.health.font   scrolled to that setting
     --theme moonlight               in that theme    --locale deDE                 in that language
     --unit raid                     with that element picked   --lua "ns.modules.Bags.db.x = 1"   after running that

tools/test.py runs the check for both games (about three minutes each). Pictures need Pillow, numpy and fontTools."""
import argparse
import os
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "smoke"))


def run(cmd, env=None):
    return subprocess.run(cmd, cwd=ROOT, env=dict(os.environ, **(env or {})), capture_output=True, text=True)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("game", choices=("retail", "forever"))
    for name in ("--out", "--pages", "--focus", "--theme", "--locale", "--unit", "--lua"):
        p.add_argument(name)
    a = p.parse_args()
    try:
        import fontTools  # noqa: F401
        import PIL  # noqa: F401
    except ImportError as e:
        print("pages: skipped, %s is not installed here, 0 errors" % e.name)
        return 0
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        out = pathlib.Path(a.out) if a.out else tmp / "pages"
        out.mkdir(parents=True, exist_ok=True)
        run([sys.executable, "tools/smoke/shot_metrics.py", str(tmp / "metrics.lua")])
        env = {"VUI_SHOT_PAGES": a.pages or "ALL", "VUI_SHOT_OUT": str(out), "VUI_SHOT_METRICS": str(tmp / "metrics.lua")}
        for key, value in (("FOCUS", a.focus), ("THEME", a.theme), ("LOCALE", a.locale), ("UNIT", a.unit), ("LUA", a.lua)):
            if value:
                env["VUI_SHOT_" + key] = value
        r = run(["lua5.1", "tools/smoke/harness.lua", ".", a.game], env)
        lines = (r.stdout + r.stderr).splitlines()
        drawn = [line.split()[1].rstrip(":") for line in lines if line.startswith("  shot ")]
        bad = [line.strip() for line in lines if "error:" in line]
        if r.returncode and not bad:
            bad = lines[-15:]
        lint = run([sys.executable, "tools/smoke/layout_lint.py", str(out), "--strict"])
        if lint.returncode:
            bad += (lint.stdout + lint.stderr).splitlines()[-40:]
        if a.out:
            import game_art
            art = game_art.drawing_env(a.game)
            wanted = [n for n in drawn if not a.pages or n in a.pages.lower().split(",")]
            for name in wanted:
                r = run([sys.executable, "tools/smoke/shot_render.py", str(out / (name + ".json")), str(out / (name + ".png"))], art)
                print((r.stdout + r.stderr).strip())
    print("pages: %d drawn, %d errors" % (len(drawn), len(bad)))
    for line in bad:
        print("  " + line)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
