#!/usr/bin/env python3
"""The whole game screen, offline: every sample frame, the action bars, bags, chat, the meter, a tooltip, in a made-up world
(tools/smoke/world.lua), checked and, when asked, drawn as the game draws it.

  python3 tools/screen.py retail|forever              check: the scenes build without an error and no text lies on another
  python3 tools/screen.py retail --out /tmp/pictures  the same, and a picture of each scene
     --theme moonlight    in that theme              --scene dusk|dungeon|snow   the landscape behind it
     --scenes solo,raid,dungeon,town                    --game 2560x1440@0.65       screen and UI scale

tools/test.py runs the check at two screens for both games. Pictures need Pillow, numpy and fontTools."""
import argparse
import os
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "smoke"))
SCREENS = ("2560x1440@0.65", "1920x1080@0.71")
SCENES = "solo,raid,dungeon,town"


def run(cmd, env=None):
    return subprocess.run(cmd, cwd=ROOT, env=dict(os.environ, **(env or {})), capture_output=True, text=True)


def shoot(game, out, screen, scenes, theme, metrics):
    env = {"VUI_SHOT_HUD": "1", "VUI_SHOT_GAME": screen, "VUI_SHOT_SCENES": scenes, "VUI_SHOT_OUT": str(out), "VUI_SHOT_METRICS": str(metrics)}
    if theme:
        env["VUI_SHOT_THEME"] = theme
    r = run(["lua5.1", "tools/smoke/harness.lua", ".", game], env)
    text = r.stdout + r.stderr
    missing = [s for s in scenes.split(",") if not (out / ("hud_%s.json" % s)).exists()]
    if r.returncode or missing or "error:" in text:
        print(text[-3000:])
        return "not drawn: " + (", ".join(missing) or "an error on the way")
    lint = run([sys.executable, "tools/smoke/layout_lint.py", str(out), "--strict"])
    if lint.returncode:
        print(lint.stdout[-3000:] + lint.stderr[-1500:])
        return "text on text or outside the screen"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("game", choices=("retail", "forever"))
    p.add_argument("--out"), p.add_argument("--theme"), p.add_argument("--game", dest="screen")
    p.add_argument("--scene", default="dusk"), p.add_argument("--scenes", default=SCENES)
    a = p.parse_args()
    try:
        import fontTools  # noqa: F401
        import PIL  # noqa: F401
    except ImportError as e:
        print("screen: skipped, %s is not installed here, 0 errors" % e.name)
        return 0
    bad = []
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        run([sys.executable, "tools/smoke/shot_metrics.py", str(tmp / "metrics.lua")])
        screens = [a.screen or SCREENS[0]] if a.out or a.screen else SCREENS
        for screen in screens:
            out = pathlib.Path(a.out) if a.out else tmp / screen
            out.mkdir(parents=True, exist_ok=True)
            fault = shoot(a.game, out, screen, a.scenes, a.theme, tmp / "metrics.lua")
            if fault:
                bad.append("%s: %s" % (screen, fault))
        if a.out:
            import game_art
            env = dict(game_art.drawing_env(a.game), VUI_SHOT_SCENE=a.scene)
            for s in a.scenes.split(","):
                name = str(pathlib.Path(a.out) / ("hud_" + s))
                r = run([sys.executable, "tools/smoke/shot_render.py", name + ".json", name + ".png"], env)
                print((r.stdout + r.stderr).strip())
    print("screen: %d scenes at %s, %d errors" % (len(a.scenes.split(",")), " and ".join(screens), len(bad)))
    for line in bad:
        print("  " + line)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
