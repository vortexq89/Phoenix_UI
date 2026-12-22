#!/usr/bin/env python3
"""One made-up player, end to end: install and setup, arrange, fight, log out, log in, and so on, each login a fresh
start on the settings the last one saved (tools/smoke/journey.lua). Then two logins that change nothing: what they save
must be what they loaded, or settings drift a little with every login.

  python3 tools/journey.py [retail|forever] [--sv Phoenix_UI.lua]     --sv: start from a real player's settings
"""
import os
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent


def login(stage, game, sv, out, server, spec):
    env = dict(os.environ, PUI_JOURNEY=stage, PUI_FLAVOR=game, PUI_SV_OUT=str(out), PUI_SERVER=str(server), PUI_SPEC=str(spec))
    env.pop("PUI_SV", None)
    if sv:
        env["PUI_SV"] = str(sv)
    r = subprocess.run(["lua5.1", "tools/smoke/harness.lua", ".", game], cwd=ROOT, env=env, capture_output=True, text=True)
    text = (r.stdout + r.stderr).strip()
    return r.returncode == 0, text


def flat(path):
    """{path: value} of a saved file, read back by Lua itself."""
    code = """
    local function walk(t, p) for k, v in pairs(t) do local q = p .. "/" .. tostring(k)
      if type(v) == "table" then if next(v) == nil then print(q .. "\\t{}") else walk(v, q) end
      else print(q .. "\\t" .. (tostring(v):gsub("\\n", " "))) end end end
    dofile(arg[1]); walk({ PhoenixUIDB = PhoenixUIDB }, "")"""
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(code)
    out = subprocess.run(["lua5.1", f.name, str(path)], capture_output=True, text=True, check=True).stdout
    os.unlink(f.name)
    return dict(line.split("\t", 1) for line in out.splitlines() if "\t" in line)


KEEP = re.compile(r"^/PhoenixUIDB/(profiles|profileKeys|global/(shared|layouts|modules|heldCVars|cvarOriginal|gameLayoutBefore))/")


def drift(before, after):
    a, b = ({k: v for k, v in flat(p).items() if v != "{}"} for p in (before, after))
    return [f"{k}: {a.get(k)} -> {b.get(k)}" for k in sorted(set(a) | set(b))
            if KEEP.match(k) and a.get(k) != b.get(k) and "/history/" not in k]


def main():
    args = sys.argv[1:]
    real = args[args.index("--sv") + 1] if "--sv" in args else None
    games = [a for a in args if a in ("retail", "forever")] or [os.environ.get("PUI_FLAVOR") or "retail"]
    bad = 0
    for game in games:
        with tempfile.TemporaryDirectory() as tmp:
            tmp = pathlib.Path(tmp)
            server, sv, n = tmp / "server.lua", real, 0
            stages = [] if real else [("install", 1), ("arrange", 1), ("back", 2)]
            for stage, spec in stages + [("idle", 2), ("idle", 2), ("look", 2), ("fiddle", 2), ("leave", 2), ("gone", 2)]:
                n += 1
                out = tmp / f"{n}.lua"
                ok, text = login(stage, game, sv, out, server, spec)
                lines = text.splitlines()
                if not ok:
                    bad += 1
                    print(f"{game} {stage}: FAILED")
                    print("\n".join("  " + line[:700] for line in lines[-30:]))
                # the first login after an update may move settings to their new place; after that nothing may
                if ok and stage in ("idle", "look", "fiddle") and sv and not (real and n == 1):
                    moved = drift(sv, out)
                    if stage == "fiddle":  # the game's own values are noted the first time Phoenix changes them
                        moved = [m for m in moved if "/cvarOriginal/" not in m]
                    if moved:
                        bad += 1
                        print(f"{game} {stage}: {len(moved)} settings changed by themselves")
                        print("\n".join("  " + m[:200] for m in moved[:25]))
                if not out.exists():
                    break
                sv = out
            if len(sys.argv) > 1 and "--keep" in args:
                print(open(sv).read()[:6000])
    print(f"journey: {', '.join(games)}, {bad} errors" if bad else f"journey: {', '.join(games)}, 0 errors")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
