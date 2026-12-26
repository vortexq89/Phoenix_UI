#!/usr/bin/env python3
"""Writes the WoW Forever TOCs from the retail ones (docs/research/wow-forever.md).

The client picks AddOnName_Forever.toc on WoW Forever (game type "forever", alias "camelot") and falls back to
AddOnName.toc everywhere else, so each addon ships both. The Forever TOCs are generated and never edited by hand:
the interface number differs, and most retail-only features switch themselves off at run time (ns:Supports,
Core/Flavor.lua). A plugin that is a retail feature as a whole (Mythic+, the premade group list, SimulationCraft)
has no Forever TOC and is not installed there, and its settings page and preview are left out of the options list.

  python3 tools/gen_tocs.py          # rewrite the Forever TOCs
  python3 tools/gen_tocs.py --check  # exit 1 if they are out of date (check_api runs this)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FOREVER_INTERFACE = "16001"  # WoW Forever 1.60.1 (warcraft.wiki.gg/wiki/TOC_format; GetBuildInfo on the client)
TOCS = [ROOT / "Vortex_UI.toc", ROOT / "Vortex_UI_Options" / "Vortex_UI_Options.toc",
        ROOT / "Vortex_UI_Data" / "Vortex_UI_Data.toc",
        ROOT / "Phoenix_UI" / "Phoenix_UI.toc"]  # the settings from before the new name (Core/Inherit.lua)
# plugin folders (docs/PLUGIN_SPLIT.md): Vortex_UI_<System>/Vortex_UI_<System>.toc
TOCS += sorted(t for t in ROOT.glob("Vortex_UI_*/Vortex_UI_*.toc")
               if not t.stem.endswith("_Forever") and t not in TOCS)


def retail_only():
    """The plugins whose own feature (Core/Plugins.lua) WoW Forever does not have (Core/Flavor.lua)."""
    features = set(re.findall(r"^\s*(\w+) = \{ retail = true \}", (ROOT / "Core/Flavor.lua").read_text(encoding="utf-8"), re.M))
    out = set()
    for key, spec in re.findall(r'^add\("(\w+)"(.*)$', (ROOT / "Core/Plugins.lua").read_text(encoding="utf-8"), re.M):
        own = re.search(r'feature = "(\w+)"', re.sub(r"descWithout = \{[^}]*\}", "", spec))
        if own and own.group(1) in features:
            out.add("Vortex_UI_" + key)
    return out


RETAIL_ONLY = retail_only()


def forever_path(toc):
    return toc.with_name(toc.stem + "_Forever.toc")


def render(toc):
    text = toc.read_text(encoding="utf-8")
    out, n = re.subn(r"^## Interface:.*$", "## Interface: " + FOREVER_INTERFACE, text, count=1, flags=re.M)
    if n != 1:
        raise SystemExit(f"{toc.name}: no '## Interface:' line")
    for plugin in RETAIL_ONLY:
        out = re.sub(rf"^(Options|Previews)\\{plugin.removeprefix('Vortex_UI_')}\.lua\n", "", out, flags=re.M)
    note = f"# WoW Forever. Generated from {toc.name} by tools/gen_tocs.py; edit that file instead.\n"
    return note + out


def main():
    check = "--check" in sys.argv
    stale = []
    for toc in TOCS:
        want, path = None if toc.stem in RETAIL_ONLY else render(toc), forever_path(toc)
        have = path.read_text(encoding="utf-8") if path.exists() else None
        if have == want:
            continue
        if check:
            stale.append(path.relative_to(ROOT))
        elif want is None:
            path.unlink()
            print(f"removed {path.relative_to(ROOT)}")
        else:
            path.write_text(want, encoding="utf-8", newline="\n")
            print(f"wrote {path.relative_to(ROOT)}")
    for p in stale:
        print(f"{p}: out of date (run python3 tools/gen_tocs.py)")
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
