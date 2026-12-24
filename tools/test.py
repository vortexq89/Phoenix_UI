#!/usr/bin/env python3
"""Phoenix UI's tests. They run here, on this machine; GitHub only stores the code (no Actions).

  python3 tools/test.py            everything, both games (before a push or an install)
  python3 tools/test.py --quick    the same without the long write-every-setting loop (while working)
  python3 tools/test.py retail     one game only (retail | forever)
  python3 tools/test.py --only luacheck,api     some checks only: syntax luacheck api ids locales comments whatsnew screen pages
                                                samples windows smoke journey

Per game: luacheck with that client's generated std, check_api and check_ids against that client's data, and the
smoke harness booted as that client, split in parts that run side by side (one job per processor). Prints one line
per check and the output of the ones that fail; exit code 1 if any fails. A full pass on a clean work tree writes
the git note the pre-push hook looks for (refs/notes/prepush).
Needs lua5.1, luac5.1, luacheck and python3 (on the owner's PC: `. ../pctools/linux/env.sh` first).
"""
import concurrent.futures
import os
import pathlib
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
STD = {"retail": "lua51+wow", "forever": "lua51+wowf"}
CHECKS = ("syntax", "luacheck", "api", "ids", "locales", "comments", "whatsnew", "screen", "pages", "samples",
          "windows", "smoke", "journey")
PARTS = ("sets", "rest", "layout")


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True).stdout.strip()


def lua_files():
    out = git("ls-files", "*.lua") + "\n" + git("ls-files", "-o", "--exclude-standard", "*.lua")
    return [f for f in out.splitlines() if f and (ROOT / f).exists()]


def jobs(games, only, quick):
    """(name, command, extra environment), the longest first so the processors stay busy to the end."""
    py, lua = sys.executable, ["lua5.1", "tools/smoke/harness.lua", "."]
    smoke, short = [], []
    if "smoke" in only:
        for part in PARTS:
            if quick and part == "sets":
                continue
            smoke += [(f"smoke {part}", g, [*lua, g], {"PUI_PART": part}) for g in games]
        short.append(("smoke core only", "retail", lua, {"PUI_NOPLUGINS": "1"}))
    if "journey" in only and not quick:
        smoke += [("journey", g, [py, "tools/journey.py", g], {}) for g in games]
    if "windows" in only and not quick:  # (skips itself without the reference checkouts)
        smoke += [("windows", g, [py, "tools/windows.py", g, "--check"], {}) for g in games]
    if "samples" in only and not quick and "retail" in games:  # (the samples of WoW Forever are the same code)
        some = "GroupFrames,NamePlates,CastBars"  # (about half of the work)
        smoke += [("samples " + how[2:], "retail", [py, "tools/follow.py", "retail", how, some], {}) for how in ("--pages", "--but")]
    if "pages" in only and not quick:
        smoke += [("pages", g, [py, "tools/pages.py", g], {}) for g in games]
    for g in games:
        if "luacheck" in only:
            short.append(("luacheck", g, ["luacheck", "-q", "--no-color", "--std", STD[g], "."], {}))
        if "api" in only:
            short.append(("api", g, [py, "tools/check_api.py"], {}))
        if "screen" in only:
            short.append(("screen", g, [py, "tools/screen.py", g], {}))
        if "ids" in only:
            short.append(("ids", g, [py, "tools/check_ids.py"], {}))
    if "locales" in only:
        short.append(("locales", "both", [py, "tools/check_locales.py"], {}))
    if "comments" in only:
        short.append(("comments", "both", [py, "tools/check_comments.py"], {}))
    if "whatsnew" in only:
        short.append(("whatsnew", "both", [py, "tools/gen_changelog.py", "--check"], {}))
    if "syntax" in only:
        short.append(("syntax", "both", ["luac5.1", "-p", *lua_files()], {}))
    return short + smoke if quick else smoke + short


def run(job):
    name, game, cmd, extra = job
    env = dict(os.environ, **extra)
    if game != "both":
        env["PUI_FLAVOR"] = game
    start = time.time()
    r = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True)
    lines = (r.stdout + r.stderr).strip().splitlines()
    ok = r.returncode == 0
    if name.startswith(("smoke", "journey", "screen", "pages", "samples", "windows")):  # a harness that dies early must not count as a pass
        ok = ok and any(", 0 errors" in line for line in lines)
    return name, game, ok, time.time() - start, lines


def main():
    args = sys.argv[1:]
    if "-h" in args or "--help" in args:
        print(__doc__)
        return 0
    quick = "--quick" in args
    only = CHECKS
    if "--only" in args:
        only = tuple(args[args.index("--only") + 1].split(","))
        unknown = set(only) - set(CHECKS)
        if unknown:
            sys.exit("unknown check: " + ", ".join(sorted(unknown)))
    games = [a for a in args if a in STD] or list(STD)
    missing = [t for t in ("lua5.1", "luac5.1", "luacheck") if not shutil.which(t)]
    if missing:
        print("not installed: " + ", ".join(missing))
        return 2
    head, start, bad = git("rev-parse", "HEAD"), time.time(), []
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 1) as pool:
        for future in concurrent.futures.as_completed([pool.submit(run, j) for j in jobs(games, only, quick)]):
            name, game, ok, took, lines = future.result()
            print(f"{'ok  ' if ok else 'FAIL'} {game:8} {name:16} {took:5.0f}s  {(lines or [''])[-1]}", flush=True)
            if not ok:
                bad.append(f"{name} ({game})")
                print("\n".join("     " + line for line in lines[-25:]), flush=True)
    print(f"\n{'FAILED: ' + ', '.join(bad) if bad else 'all passed'} in {time.time() - start:.0f}s")
    if bad:
        return 1
    if quick or set(only) != set(CHECKS) or len(games) != len(STD):
        return 0
    if git("status", "--porcelain", "--untracked-files=no") or git("rev-parse", "HEAD") != head:
        print("the work tree has uncommitted changes: no push note written")
        return 0
    note = subprocess.run(["git", "notes", "--ref=prepush", "add", "-f", "-m", "ok", head], cwd=ROOT, capture_output=True, text=True)
    if note.returncode:
        print("could not write the push note: " + note.stderr.strip())
        return 1
    print(f"push note written for {head[:8]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
