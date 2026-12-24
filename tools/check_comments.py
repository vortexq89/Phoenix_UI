#!/usr/bin/env python3
"""The comments of the addon's code are for whoever reads it next (AGENTS.md 4): they say what the code does and why. No task or
plan numbers ("t213", "T1-5", "design v4"), and no other addon as the model ("as ElvUI does"). Naming one Phoenix works with
is fine (BigWigs, BugSack, Clique, Details!, LibSharedMedia). Exit code 1 on any find."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
NOTES = re.compile(r"\bt\d{3}\b|\bT[123]-\d+\b|\b(?:design|plan) v\d|\(S\d{1,2}\)|\breview \d+\b|\baudit \d+\b"
                   r"|\b(?:EllesmereUI|WindTools|MoveAny|Leatrix|sArena|Tust_EUI|Danders|Platynator)\b")
# where the name is meant: a font other addons bring along
FINE = {"Core/Media.lua": "Expressway", "Core/Migrations.lua": "ElvUI"}
TOKEN = re.compile(r"""--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'""", re.S)


def comments(source):
    for m in TOKEN.finditer(source):
        if m.group(0).startswith("--"):
            yield source.count("\n", 0, m.start()) + 1, m.group(0)


def main():
    found = 0
    folders = ["Core", "UI", "Modules"] + sorted(p.name for p in ROOT.glob("Phoenix_UI_*") if p.is_dir())
    for path in (p for d in folders for p in sorted((ROOT / d).rglob("*.lua"))):
        rel = path.relative_to(ROOT).as_posix()
        for line, text in comments(path.read_text(encoding="utf-8")):
            hit = NOTES.search(text)
            if hit and not (rel in FINE and FINE[rel] in text):
                found += 1
                print("%s:%d: '%s' says nothing to a reader" % (rel, line + text.count("\n", 0, hit.start()), hit.group(0)))
    print("check_comments: %d notes to rewrite" % found)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
