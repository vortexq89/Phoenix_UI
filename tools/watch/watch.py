#!/usr/bin/env python3
"""Phoenix UI watch: what changed in the world since the last look, so the build loop stays current.

  - WoW builds (wago.tools): retail `wow` and Forever `wowf`, against the build Phoenix was checked on (AGENTS.md)
  - Blizzard UI source (Gethe/wow-ui-source `live` and `forever`): new commits against the local references
  - The addons Phoenix is measured against: their newest release tag (or HEAD) on GitHub, and the version installed
    in the game folders (the copy we study), so a stale study copy shows up
  - New Phoenix error reports (tools/pui_reports.py) when the game folder is reachable

Writes tools/watch/report.md (what is new first) and keeps tools/watch/state.json (what was seen). Read-only on
everything else. No third-party modules; runs in the PC shell and in the cloud workspace.

  python3 tools/watch/watch.py [--wow DIR] [--ref DIR] [--quiet]
"""
import argparse, json, os, re, subprocess, sys, time, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
STATE = os.path.join(HERE, "state.json")
REPORT = os.path.join(HERE, "report.md")
UA = {"User-Agent": "PhoenixUI-watch/1.0"}

# The benchmark set: (display name, GitHub repo, AddOns folder whose TOC holds the installed version)
ADDONS = [
    ("EllesmereUI", "EllesmereGaming/EllesmereUI", "EllesmereUI"),
    ("ElvUI", "tukui-org/ElvUI", "ElvUI"),
    ("ElvUI WindTools", "wind-addons/ElvUI_WindTools", "ElvUI_WindTools"),
    ("Plater", "Tercioo/Plater-Nameplates", "Plater"),
    ("Details!", "Tercioo/Details-Damage-Meter", "Details"),
    ("BigWigs", "BigWigsMods/BigWigs", "BigWigs"),
    ("DBM", "DeadlyBossMods/DeadlyBossMods", "DBM-Core"),
    ("Cell", "enderneko/Cell", "Cell"),
    ("Bartender4", "Nevcairiel/Bartender4", "Bartender4"),
    ("Masque", "SFX-WoW/Masque", "Masque"),
    ("Baganator", "plusmouse/Baganator", "Baganator"),
    ("Platynator", "plusmouse/Platynator", "Platynator"),
    ("Chattynator", "plusmouse/Chattynator", "Chattynator"),
    ("Raider.IO", "RaiderIO/raiderio-addon", "RaiderIO"),
    ("Premade Group Filter", "0xbs/premade-group-filter", "PremadeGroupsFilter"),
    ("Questie", "Questie/Questie", "Questie"),
]
SOURCE_BRANCHES = {"live": "wow-ui-source", "forever": "wow-ui-source-forever"}
DEFAULT_WOW = [os.path.expanduser("~/mnt/World of Warcraft"), "/mnt/user-data/uploads/World of Warcraft",
               "D:/Games/World of Warcraft"]
DEFAULT_REF = [os.path.join(os.path.dirname(ROOT), "ref"), os.path.expanduser("~/ref"), "/home/claude/ref"]


def git_remote(args, timeout=30):
    try:
        out = subprocess.run(["git", "-c", "versionsort.suffix=-", "ls-remote"] + args, capture_output=True,
                             text=True, timeout=timeout)
        return out.stdout if out.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def latest_tag(repo):
    out = git_remote(["--tags", "--sort=-v:refname", "https://github.com/%s" % repo])
    for line in out.splitlines():
        ref = line.split("\t")[-1]
        if not ref.endswith("^{}"):
            return ref.replace("refs/tags/", "")
    head = git_remote(["https://github.com/%s" % repo, "HEAD"]).split("\t")[0]
    return ("HEAD " + head[:10]) if head else None


def builds():
    try:
        req = urllib.request.Request("https://wago.tools/api/builds/latest", headers=UA)
        data = json.loads(urllib.request.urlopen(req, timeout=15).read())
        return {k: data[k]["version"] for k in ("wow", "wowf") if k in data and isinstance(data[k], dict)}
    except Exception as e:  # network refused or format changed: report it, never stop the watch
        return {"error": str(e)}


def checked_builds():
    text = open(os.path.join(ROOT, "AGENTS.md"), encoding="utf-8").read()
    m = re.search(r"Build \| \*\*(\d+\.\d+\.\d+\.\d+)\*\*.*?Forever \*\*(\d+\.\d+\.\d+\.\d+)\*\*", text)
    return {"wow": m.group(1), "wowf": m.group(2)} if m else {}


def local_head(path):
    try:
        out = subprocess.run(["git", "-C", path, "rev-parse", "HEAD"], capture_output=True, text=True, timeout=10)
        return out.stdout.strip() if out.returncode == 0 else None
    except OSError:
        return None


def installed_version(roots, folder):
    for root in roots:
        for fl in ("_retail_", "_forever_"):
            d = os.path.join(root, fl, "Interface", "AddOns", folder)
            if not os.path.isdir(d):
                continue
            for name in sorted(os.listdir(d)):
                if name.lower().endswith(".toc"):
                    try:
                        m = re.search(r"^## Version:\s*(.+)$", open(os.path.join(d, name), encoding="utf-8",
                                                                      errors="replace").read(), re.M)
                    except OSError:
                        m = None
                    if m:
                        return m.group(1).strip()
    return None


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--wow", action="append")
    ap.add_argument("--ref", action="append")
    ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args(argv)
    wow = [r for r in (a.wow or DEFAULT_WOW) if os.path.isdir(r)]
    refs = [r for r in (a.ref or DEFAULT_REF) if os.path.isdir(r)]
    state = json.load(open(STATE)) if os.path.exists(STATE) else {}
    new, lines = [], []

    b, done = builds(), checked_builds()
    lines.append("## WoW builds")
    for k, label in (("wow", "Retail"), ("wowf", "Forever")):
        live = b.get(k)
        mark = ""
        if live and done.get(k) and live != done[k]:
            mark = "  **newer than the build Phoenix was checked on (%s): run the Game update prompt**" % done[k]
            if state.get("build_" + k) != live:
                new.append("%s build %s is out (Phoenix checked on %s)" % (label, live, done[k]))
        lines.append("- %s: %s%s" % (label, live or b.get("error", "?"), mark))
        if live:
            state["build_" + k] = live

    lines += ["", "## Blizzard UI source"]
    heads = git_remote(["https://github.com/Gethe/wow-ui-source", "refs/heads/live", "refs/heads/forever"])
    for line in heads.splitlines():
        sha, ref = line.split("\t")
        br = ref.split("/")[-1]
        localdir = next((os.path.join(r, SOURCE_BRANCHES[br]) for r in refs
                         if os.path.isdir(os.path.join(r, SOURCE_BRANCHES[br]))), None)
        lh = local_head(localdir) if localdir else None
        stale = lh and lh != sha
        lines.append("- %s: %s%s" % (br, sha[:10], "  **local copy %s is behind: refresh references**" % lh[:10]
                                      if stale else ""))
        if stale and state.get("src_" + br) != sha:
            new.append("Blizzard UI source `%s` has new commits (local %s, remote %s)" % (br, lh[:10], sha[:10]))
        state["src_" + br] = sha

    lines += ["", "## Benchmark addons", "", "| Addon | Newest release | Installed (study copy) | Note |", "|---|---|---|---|"]
    seen = state.setdefault("addons", {})
    for name, repo, folder in ADDONS:
        tag = latest_tag(repo)
        inst = installed_version(wow, folder) if wow else None
        note = ""
        if tag and seen.get(repo) and seen[repo] != tag:
            note = "new since last look (was %s)" % seen[repo]
            new.append("%s released %s (was %s): compare its changes with Phoenix" % (name, tag, seen[repo]))
        if tag and inst and inst.lstrip("v") not in tag:
            note = (note + "; " if note else "") + "study copy is %s" % inst
        lines.append("| %s | %s | %s | %s |" % (name, tag or "unreachable", inst or "-", note))
        if tag:
            seen[repo] = tag

    report = ["# Phoenix UI watch", "", "Checked %s." % time.strftime("%Y-%m-%d %H:%M"), "", "## New since last look", ""]
    report += ["- " + n for n in new] or ["- nothing new"]
    report += [""] + lines
    pr = os.path.join(ROOT, "tools", "pui_reports.py")
    if wow and os.path.exists(pr):
        out = subprocess.run([sys.executable, pr] + sum([["--wow", w] for w in wow], []), capture_output=True,
                             text=True, timeout=120).stdout.strip()
        report += ["", "## Phoenix error reports", "", "```", out, "```"]
    state["checked"] = int(time.time())
    json.dump(state, open(STATE, "w"), indent=1, sort_keys=True)
    open(REPORT, "w", encoding="utf-8").write("\n".join(report) + "\n")
    if not a.quiet:
        print("\n".join(report[:12 + len(new)]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
