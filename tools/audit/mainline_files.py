#!/usr/bin/env python3
"""Resolve the set of Blizzard UI files actually loaded by the Retail (mainline) client
from wow-ui-source TOCs + XML includes. Writes $VUI_REF/mainline_files[_forever].txt (see flavor.py)"""
import os, re
from flavor import UI, OK, GAME, FILES
SRC = f"{UI}/Interface/AddOns"
idx = {}
for r, _, fs in os.walk(SRC):
    for f in fs:
        p = os.path.join(r, f); idx[p.lower()] = p
# The game types this client is, for [ExcludeLoadGameType ...]: Forever is the Mainline family but its own type is
# camelot, so a line excluded for camelot (the Mainline Friends window, for one) is not loaded there.
OWN = set(OK) - ({"mainline"} if "camelot" in OK else set())
def allowed(tag):
    x = re.search(r'\[ExcludeLoadGameType\s+([^\]]+)\]', tag)
    if x and any(t in OWN for t in re.split(r'[,\s]+', x.group(1).strip())): return False
    m = re.search(r'\[AllowLoadGameType\s+([^\]]+)\]', tag)
    if not m: return True
    return any(t in OK for t in re.split(r'[,\s]+', m.group(1).strip()))
files = set()
def visit(p):
    real = idx.get(os.path.normpath(p).lower())
    if not real or real in files: return
    files.add(real)
    if real.endswith(".xml"):
        s = re.sub(r'<!--.*?-->', '', open(real, errors="ignore").read(), flags=re.S)
        for m in re.finditer(r'<(?:Include|Script)\s+file\s*=\s*"([^"]+)"', s):
            visit(os.path.join(os.path.dirname(real), m.group(1).replace("\\", "/")))
for addon in sorted(os.listdir(SRC)):
    d = os.path.join(SRC, addon)
    if not os.path.isdir(d): continue
    tocs = [f for f in os.listdir(d) if f.endswith(".toc")]
    pick = None
    for cand in (f"{addon}_Mainline.toc", f"{addon}.toc"):
        if cand in tocs: pick = cand; break
    if not pick: continue
    lines = open(os.path.join(d, pick), errors="ignore").read().splitlines()
    types = {k: {x.strip() for l in lines if l.startswith(f"## {k}LoadGameType:") for x in l.split(":", 1)[1].split(",")}
             for k in ("Allow", "Exclude")}
    if types["Allow"] and not types["Allow"] & set(OK) or types["Exclude"] & OWN: continue
    for l in lines:
        l = l.strip()
        if not l or l.startswith("#"): continue
        if not allowed(l): continue
        f = re.sub(r'(\s+\[[^\]]*\])+\s*$', '', l).replace("[Family]", "Mainline").replace("[Game]", GAME).replace("\\", "/")
        visit(os.path.join(d, f))
open(FILES, "w").write("\n".join(sorted(files)))
print(len(files), "files ->", FILES)
