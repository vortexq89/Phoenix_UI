#!/usr/bin/env python3
"""Phoenix UI error reports from the game's own saved files, for every flavour and account at once.

Phoenix_UI keeps every error it catches in PhoenixUIBugsDB (WTF/Account/<account>/SavedVariables/Phoenix_UI.lua).
The game writes that file on /reload, logout or exit (or `/pui report`, which reloads for you). This reads it for
_retail_ and _forever_ under every WoW folder given (or found), and writes one list, newest first:

  <out>/reports.json   every report with its flavour, build, version, count, times, message and stack
  <out>/reports.md     the same, readable: Phoenix errors first, then other addons' errors seen with Phoenix

  python3 tools/pui_reports.py [--wow DIR ...] [--out DIR] [--since UNIX] [--all]

Read-only on the game folder. No third-party modules (runs in the PC shell and in the cloud workspace).
"""
import argparse, glob, json, os, re, sys, time

DEFAULT_WOW = [
    os.path.expanduser("~/mnt/World of Warcraft"),     # the PC shell's mount of D:\Games\World of Warcraft
    "/mnt/user-data/uploads/World of Warcraft",          # files staged into the cloud workspace
    "D:/Games/World of Warcraft",
]
FLAVORS = ("_retail_", "_forever_")


# ---------------------------------------------------------------- the subset of Lua that WoW writes
class Reader:
    NUM = re.compile(r"-?(?:\d+\.?\d*(?:[eE][-+]?\d+)?|\.\d+)|-?nan|-?inf")

    def __init__(self, s):
        self.s, self.i = s, 0

    def ws(self):
        s = self.s
        while self.i < len(s):
            c = s[self.i]
            if c in " \t\r\n,;":
                self.i += 1
            elif s.startswith("--", self.i):
                e = s.find("\n", self.i)
                self.i = len(s) if e < 0 else e
            else:
                break

    def value(self):
        self.ws()
        c = self.s[self.i]
        if c == "{":
            return self.table()
        if c == '"':
            return self.string()
        for word, v in (("true", True), ("false", False), ("nil", None)):
            if self.s.startswith(word, self.i):
                self.i += len(word)
                return v
        m = self.NUM.match(self.s, self.i)
        if not m:
            raise ValueError("unexpected token at %d: %r" % (self.i, self.s[self.i:self.i + 30]))
        self.i = m.end()
        t = m.group(0)
        try:
            return int(t) if re.fullmatch(r"-?\d+", t) else float(t)
        except ValueError:
            return 0

    def string(self):
        s, out = self.s, []
        self.i += 1
        while True:
            c = s[self.i]
            if c == '"':
                self.i += 1
                return "".join(out)
            if c == "\\":
                self.i += 1
                n = s[self.i]
                if n.isdigit():
                    d = re.match(r"\d{1,3}", s[self.i:]).group(0)
                    out.append(chr(int(d)))
                    self.i += len(d)
                    continue
                out.append({"n": "\n", "t": "\t", "r": "\r", "\n": "\n"}.get(n, n))
                self.i += 1
                continue
            out.append(c)
            self.i += 1

    def table(self):
        self.i += 1
        arr, obj = [], {}
        while True:
            self.ws()
            if self.s[self.i] == "}":
                self.i += 1
                break
            if self.s[self.i] == "[":
                self.i += 1
                k = self.value()
                self.ws()
                self.i += 1  # ]
                self.ws()
                self.i += 1  # =
                obj[k] = self.value()
            else:
                arr.append(self.value())
        if obj and not arr:
            return obj
        if arr and not obj:
            return arr
        for n, v in enumerate(arr, 1):
            obj[n] = v
        return obj


def read_global(text, name):
    m = re.search(r"^%s = " % re.escape(name), text, re.M)
    if not m:
        return None
    r = Reader(text)
    r.i = m.end()
    return r.value()


# ---------------------------------------------------------------- collect
def saved_files(roots):
    seen = set()
    for root in roots:
        for fl in FLAVORS:
            for f in glob.glob(os.path.join(root, fl, "WTF", "Account", "*", "SavedVariables", "Phoenix_UI.lua")):
                real = os.path.realpath(f)
                if real not in seen:
                    seen.add(real)
                    yield fl.strip("_"), f


def collect(roots, since=0):
    out, files = [], []
    collect.dev = []
    for flavor, path in saved_files(roots):
        try:
            text = open(path, encoding="utf-8", errors="replace").read()
            db = read_global(text, "PhoenixUIBugsDB") or {}
        except (OSError, ValueError, IndexError) as e:
            files.append({"file": path, "flavor": flavor, "error": str(e)})
            continue
        # the in-game diagnostics (/pui dev on, /pui dev pages or selftest): layout, text cuts, overlaps, taint, perf
        # measured by the real game engine, the part the offline harness cannot see
        devdb = read_global(text, "PhoenixUIDevDB") or {}
        runs = devdb.get("runs") if isinstance(devdb.get("runs"), dict) else {}
        last = devdb.get("last")
        if isinstance(last, dict) and last.get("reason") not in runs:
            runs = dict(runs, **{str(last.get("reason")): last})
        # every kind of run (pages from /pui report full, logout, audit), newest first
        for dev in sorted((r for r in runs.values() if isinstance(r, dict) and r.get("text")),
                          key=lambda r: r.get("time") or 0, reverse=True):
            collect.dev.append({"flavor": flavor, "time": dev.get("time"), "reason": dev.get("reason"),
                                "summary": dev.get("summary"), "text": dev.get("text")})
        reports = db.get("reports") or []
        if isinstance(reports, dict):
            reports = [reports[k] for k in sorted(reports, key=lambda k: (isinstance(k, str), k))]
        files.append({"file": path, "flavor": flavor, "written": int(os.path.getmtime(path)), "reports": len(reports)})
        for r in reports:
            if not isinstance(r, dict) or (r.get("lastSeen") or 0) < since:
                continue
            r = dict(r)
            r["flavor"] = r.get("flavor") or flavor
            out.append(r)
    out.sort(key=lambda r: r.get("lastSeen") or 0, reverse=True)
    return out, files


def when(t):
    return time.strftime("%Y-%m-%d %H:%M", time.localtime(t)) if t else "?"


def is_phoenix(r):
    # a Blizzard error raised through Phoenix code (its stack passes our files) is ours too
    return str(r.get("source", "")).startswith("Phoenix") or "Phoenix_UI" in str(r.get("stack", ""))


def markdown(reports, files, phoenix_only):
    lines = ["# Phoenix UI error reports", "", "Read %s." % time.strftime("%Y-%m-%d %H:%M"), ""]
    for f in files:
        if "error" in f:
            lines.append("- %s: could not read (%s)" % (f["file"], f["error"]))
        else:
            lines.append("- %s %s: %d reports, file written %s" % (f["flavor"], f["file"], f["reports"], when(f["written"])))
    lines.append("")
    for d in getattr(collect, "dev", []):
        lines += ["## In-game diagnostics (%s, %s, %s)" % (d["flavor"], when(d.get("time")), d.get("reason")), "", "```",
                  d["text"], "```", ""]
    groups = [("Phoenix UI", [r for r in reports if is_phoenix(r)])]
    if not phoenix_only:
        groups.append(("Other addons", [r for r in reports if not is_phoenix(r)]))
    for title, rs in groups:
        lines += ["## %s (%d)" % (title, len(rs)), ""]
        for r in rs:
            lines.append("### %s x%s · %s %s · v%s · last %s" % (r.get("kind", "error"), r.get("count", 1), r.get("flavor"),
                         r.get("build", ""), r.get("addonVersion", ""), when(r.get("lastSeen"))))
            lines.append("")
            lines.append("    " + str(r.get("message", "")).replace("\n", "\n    "))
            stack = [s for s in str(r.get("stack", "")).split("\n") if s.strip()][:6]
            if stack:
                lines.append("")
                lines += ["    " + s for s in stack]
            lines.append("")
    return "\n".join(lines)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--wow", action="append", help="a World of Warcraft folder (holds _retail_ / _forever_)")
    ap.add_argument("--out", default=None, help="folder for reports.json and reports.md")
    ap.add_argument("--since", type=int, default=0, help="only reports last seen at or after this unix time")
    ap.add_argument("--all", action="store_true", help="include other addons' errors in reports.md")
    a = ap.parse_args(argv)
    roots = [r for r in (a.wow or DEFAULT_WOW) if os.path.isdir(r)]
    if not roots:
        print("no World of Warcraft folder found; pass --wow DIR", file=sys.stderr)
        return 2
    reports, files = collect(roots, a.since)
    phoenix = [r for r in reports if is_phoenix(r)]
    for f in files:
        print("%-8s %s  %s" % (f["flavor"], f.get("reports", "-"), f["file"]))
    print("%d reports (%d from Phoenix UI)" % (len(reports), len(phoenix)))
    for d in collect.dev:
        print("in-game diagnostics %s %s: %s" % (d["flavor"], when(d.get("time")), d.get("summary")))
    if a.out:
        os.makedirs(a.out, exist_ok=True)
        with open(os.path.join(a.out, "reports.json"), "w", encoding="utf-8") as fh:
            json.dump({"read": int(time.time()), "files": files, "reports": reports, "dev": collect.dev}, fh, indent=1,
                      ensure_ascii=False)
        with open(os.path.join(a.out, "reports.md"), "w", encoding="utf-8") as fh:
            fh.write(markdown(reports, files, not a.all))
    else:
        for r in phoenix[:20]:
            print("- %s x%s %s v%s %s: %s" % (r.get("flavor"), r.get("count", 1), when(r.get("lastSeen")),
                  r.get("addonVersion", ""), r.get("source"), str(r.get("message", "")).split("\n")[0][:160]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
