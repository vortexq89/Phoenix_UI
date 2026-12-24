#!/usr/bin/env python3
"""Blizzard's own windows with Phoenix's look on them, offline: built from the pinned UI source (tools/smoke/blizzard_xml.py,
blizzard.lua, blizzard_scenes.lua) and drawn with the game's art from the reference checkouts.

  python3 tools/windows.py retail|forever --out DIR [--windows groupfinder,character|all] [--theme moonlight] [--plain] [--game 2560x1440@0.8]
  python3 tools/windows.py retail|forever --check|--art [--windows …]

--plain: the windows as Blizzard made them, for a before and after. --check: no pictures; every window is dressed and undressed
again (tools/smoke/blizzard_check.lua: old art still in sight, the game's font, dark words, tabs, anything that does not come back).
--art: no pictures; the names of the game's own art still in sight, with its size and where it is: what looks old among them goes
into the lists of Phoenix_UI_Skins/Art.lua.
Needs PUI_REF (AGENTS.md 2) with wow-ui-textures and db2; without them it is skipped."""
import argparse
import concurrent.futures
import os
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "smoke"))
import game_art  # noqa: E402

TEMPLATES = {
    "PVEFrame": ["LFGListSearchEntryTemplate"], "CalendarFrame": ["CalendarDayButtonTemplate", "CalendarDayEventButtonTemplate"],
    "GameMenuFrame": ["MainMenuFrameButtonTemplate"], "ReadyCheckListenerFrame": ["ReadyCheckFrame"],
    "CharacterFrame": ["CharacterStatFrameTemplate", "ReputationHeaderTemplate", "ReputationEntryTemplate", "TokenHeaderTemplate", "TokenEntryTemplate"],
    "GossipFrame": ["GossipGreetingTextTemplate", "GossipTitleButtonTemplate"],
    "QuestFrame": ["QuestInfoFrame", "QuestInfoRewardsFrame", "QuestInfoObjectivesFrame", "LargeQuestRewardItemButtonTemplate"],
    "AchievementFrame": ["AchievementTemplate", "AchievementCategoryTemplate", "AchievementStatTemplate", "SummaryAchievementTemplate",
                         "AchievementComparisonTemplate"],
    "CollectionsJournal": ["MountListButtonTemplate", "CompanionListButtonTemplate", "HeirloomSpellButtonTemplate",
                           "HeirloomHeaderTemplate", "WardrobeSetsScrollFrameButtonTemplate"],
    "PlayerSpellsFrame": ["TabSystemButtonTemplate", "SpellBookHeaderTemplate", "SpellBookItemTemplate", "ClassSpecContentFrameTemplate"],
    "EncounterJournal": ["NavButtonTemplate", "EncounterInstanceButtonTemplate", "EncounterBossButtonTemplate", "EncounterItemTemplate",
                         "MonthlyActivitiesButtonTemplate", "MonthlyActivitiesFilterListButtonTemplate", "RenownCardButtonTemplate",
                         "JourneyCardButtonTemplate", "JourneyProgressRewardCardTemplate", "LootJournalItemSetButtonTemplate"],
    "AuctionHouseFrame": ["AuctionCategoryButtonTemplate", "AuctionHouseTableHeaderStringTemplate", "AuctionHouseItemListLineTemplate"],
    "ProfessionsFrame": ["ProfessionsRecipeListCategoryTemplate", "ProfessionsRecipeListRecipeTemplate"],
    "CommunitiesFrame": ["CommunitiesListEntryTemplate", "CommunitiesMemberListEntryTemplate"],
    "SettingsPanel": ["SettingsCategoryListButtonTemplate", "SettingsListElementTemplate", "SettingsCheckboxTemplate", "WowStyle2DropdownTemplate"],
    "LootFrame": ["LootFrameItemElementTemplate"], "ChatConfigFrame": ["ChatConfigWideCheckboxWithSwatchTemplate"],
    "ContainerFrameCombinedBags": ["ContainerFrameItemButtonTemplate", "BagItemSearchBox", "BagItemAutoSortButton", "BackpackTokenFrame",
                                   "BackpackTokenTemplate"],
    "BankFrame": ["BankItemButtonTemplate", "BankPanelTabTemplate", "TabSystemButtonTemplate", "CamelotBankItemButtonTemplate",
                  "BankItemButtonBagTemplate", "BankPageTabTemplate"],
    "HeroTalentsSelectionDialog": ["HeroTalentSpecContentTemplate"], "FriendsFrame": ["FriendsListButtonTemplate", "FriendsTabTemplate"],
    "HousingDashboardFrame": ["HousingDashboard_InitiativeTaskTemplate", "HousingDashboard_InitiativeTaskActivityEntryTemplate"],
}
# the map has a switch of its own (WorldMap.lua), and is built from these
MAP = ["WorldMapFrame", "QuestMapFrame", "WorldMapNavBarTemplate", "NavButtonTemplate", "WorldMapFloorNavigationFrameTemplate",
       "WorldMapTrackingOptionsButtonTemplate", "WorldMapTrackingPinButtonTemplate", "WorldMapSidePanelToggleTemplate", "QuestLogHeaderTemplate",
       "QuestLogTitleTemplate", "QuestLogObjectiveTemplate", "CampaignHeaderTemplate"]
# WoW Forever's own windows
CAMELOT = {
    "CharacterFrame": ["CharacterStatFrameCategoryScrollBoxElementTemplate", "CharacterStatFrameScrollBoxLabelElementTemplate", "ReputationHeaderTemplate",
                       "ReputationEntryTemplate", "SkillsHeaderTemplate", "SkillsEntryTemplate"],
    "LFGBrowseFrame": ["LFGBrowseSearchEntryTemplate", "LFGBrowseSearchEntryGroupingTemplate", "LFGListingCategoryTemplate",
                       "LFGListingActivityRowTemplate", "LFGWhoListButtonTemplate"],
    "LegacySystemFrame": ["LegacyChallengeTemplate", "LegacyChallengeCategoryTemplate", "LegacyRewardCardTemplate", "LegacyTreeButtonTemplate"],
}


def frames(game):
    """Every window Phoenix dresses (M.WINDOWS), by its frame's name."""
    templates = dict(TEMPLATES, **CAMELOT) if game == "forever" else TEMPLATES
    text = (ROOT / "Phoenix_UI_Skins" / "Skins.lua").read_text(encoding="utf-8")
    block = text[text.index("M.WINDOWS = {"):text.index("local ART")]
    names = ["LFGParentFrame"] * (game == "forever") # (the window around three pages of the list)
    names += [n for f in re.findall(r"frames = \{([^}]*)\}", block) for n in re.findall(r'"(\w+)"', f)]
    names += ["TransmogFrame"] # (it has a switch of its own: Transmog.lua)
    return names + [t for n in names for t in templates.get(n, [])] + MAP


def run(cmd, env=None):
    return subprocess.run(cmd, cwd=ROOT, env=dict(os.environ, **(env or {})), capture_output=True, text=True)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("game", choices=("retail", "forever")), p.add_argument("--out")
    p.add_argument("--windows", default="all"), p.add_argument("--theme"), p.add_argument("--plain", action="store_true")
    p.add_argument("--game", dest="screen", default="2560x1440@0.8")
    p.add_argument("--check", action="store_true"), p.add_argument("--art", action="store_true")
    a = p.parse_args()
    if not (a.out or a.check or a.art):
        p.error("--out DIR is needed for pictures")
    if not game_art.ready():
        print("windows: skipped, the reference checkouts are not here, 0 errors")
        return 0
    scratch = tempfile.TemporaryDirectory() if (a.check or a.art) and not a.out else None
    out = pathlib.Path(a.out or scratch.name)
    out.mkdir(parents=True, exist_ok=True)
    for f in out.glob("blizzard_*"):
        f.unlink()
    tmp = out / ".data"
    tmp.mkdir(exist_ok=True)
    r = run([sys.executable, "tools/smoke/blizzard_xml.py", a.game, str(tmp / "windows.lua"), *frames(a.game)])
    print((r.stdout + r.stderr).strip()[-300:])
    atlases = tmp / (a.game + "_atlases.lua")
    if not atlases.exists():
        game_art.write_atlases(a.game, atlases)
    run([sys.executable, "tools/smoke/shot_metrics.py", str(tmp / "metrics.lua")])
    env = {"PUI_SHOT_OUT": str(out), "PUI_SHOT_GAME": a.screen, "PUI_SHOT_METRICS": str(tmp / "metrics.lua"), "PUI_SHOT_BLIZZARD": a.windows,
           "PUI_BLIZZARD_DATA": str(tmp / "windows.lua"), "PUI_BLIZZARD_ATLASES": str(atlases),
           "PUI_BLIZZARD_STRINGS": str(game_art.REF / "bir/Resources/GlobalStrings/enUS.lua"),
           "PUI_BLIZZARD_WIDGETS": str(game_art.REF / "bir/Resources/WidgetAPI.lua"),
           "PUI_BLIZZARD_SOURCE": str(game_art.REF / ("wow-ui-source" if a.game == "retail" else "wow-ui-source-forever"))}
    if a.theme:
        env["PUI_SHOT_THEME"] = a.theme
    if a.plain:
        env["PUI_BLIZZARD_PLAIN"] = "1"
    if a.check:
        env["PUI_BLIZZARD_CHECK"] = "1"
    if a.art:
        env["PUI_BLIZZARD_ART"] = "1"
    r = run(["lua5.1", "tools/smoke/harness.lua", ".", a.game], env)
    text = (r.stdout + r.stderr).strip()
    if a.check:
        found = [line for line in text.splitlines() if re.match(r"\s*(check|error): ", line)]
        names = run([sys.executable, "tools/audit/art_files.py", "--check"])
        if names.returncode:
            found.append("  error: " + (names.stdout + names.stderr).strip()[-300:])
        seen = re.search(r"windows seen: (\d+)", text)
        if r.returncode or not seen:
            found.append("  error: it stopped before the end: " + text[-1500:])
        print("\n".join(found[:200]))
        print("windows: %s looked at, %d errors" % (seen.group(1) if seen else "?", len(found)))
        return 1 if found else 0
    if a.art:
        art = {}
        for scene, name, w, h, where in re.findall(r"  art: (\S+)\t(.*?)\t(\d+)\t(\d+)\t(.*)", text):
            e = art.setdefault(name, [0, int(w), int(h), where, set()])
            e[0] += 1
            e[4].add(scene)
        for name, (n, w, h, where, scenes) in sorted(art.items()):
            print("%-60s %4d x  %4dx%-4d %-28s %s" % (name, n, w, h, ",".join(sorted(scenes))[:28], where))
        print("windows: %d pictures of the game's in sight" % len(art))
        return 0 if art and "error:" not in text else 1
    print(text[-3000:] if not os.environ.get("PUI_SCENES") else text)
    bad = r.returncode or "error:" in text
    def paint(s):
        q = run([sys.executable, "tools/smoke/shot_render.py", str(s), str(s.with_suffix(".png"))], {"PUI_SHOT_ART": a.game})
        return "" if q.returncode == 0 else s.name + ": " + (q.stdout + q.stderr).strip()[-600:]
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 1) as pool:
        for line in pool.map(paint, sorted(out.glob("blizzard_*.json"))):
            if line:
                bad = True
                print(line)
    print("windows: %d drawn, %d errors" % (len(list(out.glob("blizzard_*.png"))), 1 if bad else 0))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
