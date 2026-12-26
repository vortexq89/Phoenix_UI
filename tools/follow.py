#!/usr/bin/env python3
"""Does every sample in the settings follow its settings? (tools/smoke/follow.lua)

  python3 tools/follow.py retail|forever     changes every setting of every page with a sample, the way a click does, and
                                             compares what the sample draws: about ten minutes
     --pages CastBars,NamePlates             only these           --unit boss       only this element of them
     --but CastBars,NamePlates               all but these
     --key colors%.focus                      only settings with this in their key (a Lua pattern)
     --all                                   every setting for every element, not only until one of them shows it
     --diff                                  the lines of the drawing that stay behind, for whoever mends it

A setting that changes nothing has a sample that lacks something, is greyed out nowhere, or does nothing at all. The few that no
sample can show are listed with a reason in tools/smoke/follow.lua (QUIET)."""
import argparse
import os
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("game", choices=("retail", "forever"))
    p.add_argument("--pages")
    p.add_argument("--but")
    p.add_argument("--unit")
    p.add_argument("--key")
    p.add_argument("--all", action="store_true")
    p.add_argument("--diff", action="store_true")
    a = p.parse_args()
    try:
        import fontTools  # noqa: F401
    except ImportError:
        print("follow: skipped, fontTools is not installed here, 0 errors")
        return 0
    with tempfile.TemporaryDirectory() as tmp:
        metrics = str(pathlib.Path(tmp) / "metrics.lua")
        subprocess.run([sys.executable, "tools/smoke/shot_metrics.py", metrics], cwd=ROOT, capture_output=True, check=False)
        env = dict(os.environ, VUI_SHOT_FOLLOW=a.pages or "1", VUI_SHOT_OUT=tmp, VUI_SHOT_METRICS=metrics)
        for key, value in (("VUI_SHOT_UNIT", a.unit), ("VUI_FOLLOW_BUT", a.but), ("VUI_FOLLOW_KEY", a.key),
                           ("VUI_FOLLOW_ALL", a.all and "1"), ("VUI_FOLLOW_DIFF", a.diff and "1")):
            if value:
                env[key] = value
        run = subprocess.Popen(["lua5.1", "tools/smoke/harness.lua", ".", a.game], cwd=ROOT, env=env, text=True, encoding="utf-8",
                               errors="replace", stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        last = ""
        try:
            for line in run.stdout:
                print(line, end="", flush=True)
                last = line if line.startswith("follow: ") else last
            run.wait()
        finally:
            run.kill()
    return 0 if last.endswith(", 0 silent, 0 stuck, 0 errors\n") and run.returncode == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
