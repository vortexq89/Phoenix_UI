# tools/audit — API verification toolchain

Generates the luacheck std (`.luacheck/wow_std_12.1.7.lua`) that defines **every global that exists in the
Retail 12.1.7 client** and nothing else, so luacheck reports removed/renamed/invented APIs as W113/W143.

Inputs (clone once into `$PUI_REF`, default `/workspace/ref`):

| Dir | Source | Branch |
|---|---|---|
| `wow-ui-source/` | https://github.com/Gethe/wow-ui-source | `live` (must say `12.1.7 (71263)` or newer) |
| `bir/` | https://github.com/Ketho/BlizzardInterfaceResources | `live` |

Steps (repo root as cwd):

```bash
export PUI_REF=/workspace/ref
lua5.1 tools/audit/dump_api.lua $PUI_REF/wow-ui-source/Interface/AddOns/Blizzard_APIDocumentationGenerated $PUI_REF/api_dump.tsv  # C API/events/enums + Secret* flags from Blizzard_APIDocumentationGenerated
python3 tools/audit/mainline_files.py                      # resolve files the *mainline* client loads (TOC + XML includes)
python3 tools/audit/gen_globals.py                         # -> $PUI_REF/wow_std_12.1.7.lua (+ json)
cp $PUI_REF/wow_std_12.1.7.lua .luacheck/
luacheck .                                                 # uses .luacheckrc
```

`.luacheck/deprecated_12.1.7.json` maps 371 names that only exist in `Blizzard_Deprecated*` (not loaded by default
since 12.1.7 / only with `loadDeprecationFallbacks`) to their replacement — treat them as **unavailable**.

Look up a single symbol quickly:

```bash
grep -P "\tC_Spell\.GetSpellInfo\t" $PUI_REF/api_dump.tsv          # exists? secret flags?
rg -n "SetTimerDuration" $PUI_REF/wow-ui-source/Interface/AddOns/Blizzard_APIDocumentationGenerated
jq '.["GetSpellInfo"]' .luacheck/deprecated_12.1.7.json
```

Known limits: widget methods (`StatusBar:SetTimerDuration` …) are not in the std. Verify them in
`Blizzard_APIDocumentationGenerated/*APIDocumentation.lua`. Colour globals (`*_FONT_COLOR`) come from the C colour DB
and are whitelisted by pattern.

## The game's picture files

`python3 tools/audit/art_files.py` writes `Phoenix_UI_Skins/ArtFiles.lua`: every picture file of both games that a list in
`Phoenix_UI_Skins/Art.lua` knows. A texture that was given a file tells only its file ID; in the game `GetFileIDFromPath` turns these
paths into IDs. It reads the names of the files from `$PUI_REF/wow-ui-textures` (https://github.com/Gethe/wow-ui-textures, branches
`live` and `forever`; a clone without contents is enough: `git clone --filter=blob:none --no-checkout`). Run it after a change of
those lists; `tools/windows.py <game> --check` fails while the file is out of date.

## WoW Forever (1.60.1)

The same scripts generate Forever's data when `PUI_FLAVOR=forever` (`tools/audit/flavor.py` picks the inputs,
the `[Game]` value `Camelot`, the game types that load, and the output names):

| Dir | Source | Branch |
|---|---|---|
| `wow-ui-source-forever/` | https://github.com/Gethe/wow-ui-source | `forever` (1.60.1 (71139) or newer) |
| `bir_forever/` | https://github.com/Ketho/BlizzardInterfaceResources | `forever` |

```bash
export PUI_REF=/workspace/ref PUI_FLAVOR=forever
lua5.1 tools/audit/dump_api.lua $PUI_REF/wow-ui-source-forever/Interface/AddOns/Blizzard_APIDocumentationGenerated $PUI_REF/api_dump_forever.tsv
python3 tools/audit/mainline_files.py                      # -> $PUI_REF/mainline_files_forever.txt
python3 tools/audit/gen_globals.py                         # -> $PUI_REF/wow_std_forever_1.60.1.lua
python3 tools/audit/gen_reference.py                       # -> .luacheck/reference_forever_1.60.1.json
cp $PUI_REF/wow_std_forever_1.60.1.lua .luacheck/
python3 tools/ids/refresh.py --flavor forever --ui-source $PUI_REF/wow-ui-source-forever --enum-source $PUI_REF/bir_forever
unset PUI_FLAVOR
python3 tools/test.py                             # every check, retail and Forever
```

`.luacheckrc` defines both stds (`wow`, `wowf`); `luacheck --std lua51+wowf .` checks against Forever.
`PUI_FLAVOR=forever` also switches `tools/check_api.py` and `tools/check_ids.py` to Forever's reference and ID
snapshot, and `lua5.1 tools/smoke/harness.lua . forever` boots the harness as a 16001 client.

## Blizzard's own windows (tools/windows.py)

It builds the windows from the UI source above and draws them with the game's art. Besides the two source checkouts and `bir/` it needs,
in `$PUI_REF`:

| Dir | Source |
|---|---|
| `wow-ui-textures/` | https://github.com/Gethe/wow-ui-textures, branches `live` and `forever` (a blobless clone is enough) |
| `db2/retail/`, `db2/forever/` | `UiTextureAtlas`, `UiTextureAtlasMember`, `UiTextureAtlasElement` and `ManifestInterfaceData` as CSV from wago.tools for that build |
| `art/<game>/` | filled by itself: single pictures from wago.tools, each fetched once |

After a new game build: refresh the tables, set `BUILD` in `tools/smoke/game_art.py`, run `tools/windows.py <game> --check` and look at the
pictures. The art is for looking only; none of it may enter the addon or this repository.
