# The game screen: one design (23 Dec 2026, turn 69)

The settings window was redrawn in turn 68; this is the same step for what a player looks at all evening. It was judged on
pictures of the whole screen, drawn offline the way the game draws (`PUI_SHOT_HUD=1`, tools/smoke/world.lua).

## What looked weak, worst first

1. **Frames on top of each other on a new install**: the focus cast bar and auras lay over the player frame, the target's
   debuffs over the action bars and the damage meter, the levels over buffs and the class resource.
2. **No common shape**: hard square boxes everywhere, five different borders, beside a rounded settings window.
3. **Class and power colours at full strength**: white text on white (priest), yellow (rogue) and mint (monk) bars.
4. **Black outlines around every letter, in a face whose lightest weight was already bold**: no hierarchy, smeared numbers.
   With ElvUI or EllesmereUI installed, Phoenix even drew in their Expressway.
5. **Two colour names that never existed** (`border.default`, `text.disabled`), answered with white: a white box around the
   chat, white rings around bag slots, and white bars for dead and offline players.
6. **Portraits in boxes**, round pictures with black corners in a square.
7. **Small things**: bags spent half their window on empty slots, reminder labels ran into each other, status icons covered
   raid names, a round minimap had no frame.

## The design

**Signature: every bar burns brightest at its live edge.** A fill runs from a deep tone at its start to full colour at the end
that moves, and a fine line of light sits there. It is the one bold thing; everything around it is quiet. The accent colour on
the game screen means "live or yours": your cast, your row in the meter, your target.

| Part | Rule | Where |
|---|---|---|
| Corners | One radius for the whole screen (4 UI units), cut out of fills, icons and portraits with sliced masks whose corners are drawn pixel for pixel. Meter rows 3 at most, minimap round | `Skin:Clip`, `Skin:SetCorners`, `theme.corners`, a border's `round` |
| Edge | Border style "Phoenix": a dark hairline and a close, faint shadow. Everything follows Appearance; small icons carry no shadow | `Style.Border()` |
| Light | `Skin:LiveEdge(bar, shade, strength)`; bar texture "Light" adds light from above | `theme.liveEdge`, `BarLight` |
| Colour | `U.BarColor(r, g, b)`: 12 % calmer, never brighter than white text can be read on. Names in text keep the game's colours | `theme.softColors` |
| Type | Phoenix Font 2: Sofia Sans Semi Condensed, regular 540, semibold 670, bold 790, tabular figures, box centred on the capitals; Latin, Greek and Cyrillic | tools/media/phoenix_font/build.py |
| Text | On a bar: soft shadow, no outline. On the open world or on an icon: thin outline | `Style.Text(size)` |
| Portrait | "Blended": the unmasked picture runs half its width into the bar and fades; names and numbers keep clear of it | `M.PortraitCoords`, `f.TextArea` |
| Layout | Nothing overlaps on 1366x768 UI units and up, with every sample frame shown. Level on the power bar, status icons under the name | smoke test "default layout" |

**A party or raid button has zones, and nothing lies on anything else** (smoke test "nothing on a button covers anything else", at
all three sizes):

| Where | What |
|---|---|
| top left | the role; a big defensive over it while it lasts |
| top edge | the leader's crown, then the raid marker in the middle |
| right side | your own spells, each always in the same place: top right, bottom right, then beside them |
| bottom left | debuffs |
| middle | the name; under it dead, offline, ready check, summon, another phase |
| around it | aggro (a glow outside), a debuff you can dispel (a line inside) |

**A nameplate too** (smoke test "nothing on a plate covers anything else": the raid marker in all three places, both ways to
show debuffs, all three ends a row can start from):

| Where | What |
|---|---|
| on the bar | the health text, the level; a spell of your choice may colour the bar, or run out along its lower edge |
| over the bar | the name, over it a raid marker (if you want it there), over that your debuffs: from the middle, always in the same order |
| over the debuffs | crowd control, if each of your spells has a fixed place; otherwise it leads the row |
| left of the bar | indicators, the arrow of your target, the raid marker, then an enemy's buffs |
| right of the bar | indicators, the arrow, then badges side by side: elite, quest, enemy forces |
| under it | the cast bar, your class resource |

Two sizes of icons at most: what you look for (debuffs) is larger than what you only notice (buffs, badges).

Everything is a setting: Square corners, a flat bar, the game's own colours and boxed portraits are one click away, and the six
themes differ in shape as well as colour.

## Rules for new parts of the screen

- Name every texture that reaches a frame's edge once with `Skin:Clip` when it is built; `Skin:BorderSpec` does the rest.
- The game's own pictures (spell, item and class icons, atlases) go through `Skin:ClipIcon(frame, icon)`, never `Skin:Clip`:
  under a sliced mask the game draws them blank or as one small tile. `tools/screen.py` fails on one.
- One pixel is `Skin.Pixels(region, 1)`. `PixelUtil.ConvertPixelsToUIForRegion` rounds UI units to whole pixels: it gives two
  pixels at scale 1 on a 1440p screen and none on a very small frame.
- The corners of an icon are never rounder than a quarter of its side (`ns.AuraLooks.FrameIcon`): a small one became a blob.
- Auras are shown by the game's own container (`ns.AuraSet`, UI/Auras/Set.lua), never read: in a fight a read is an error. On an
  enemy yours stand first and others' after them in grey; buffs begin a line of their own beyond the debuffs. Of several things that
  share a place the most urgent lies on top (`over`): crowd control over a big defensive over an important buff.
- A sample in the settings shows icons wherever a frame has some switched on, also on frames that usually have none.
- Shadows and glows are halos (`Skin:Shadow`, `Skin:Glow`, a border's style and shadow): full strength right outside the outline,
  nothing inside it, and round where the frame is round. A frame that only glows, around another one, passes that one's corner:
  `round = Skin:CornerOf(border)`. The sheets come from tools/media/gen_textures.py, and the smoke test "halos" looks at them.
- After giving a clipped icon a new picture call `Skin:ArtChanged(icon)`: a masked picture still loading stays blank.
- A mark laid over a frame (target line, focus line) passes `round = Skin:CornerOf(border)`.
- A colour name must exist in Core/Theme.lua (`tools/check_api.py` fails on an unknown one).
- Look at it in a picture of the whole screen (`tools/screen.py`), over the dusk, dungeon and snow landscapes, before it ships. With
  the references at hand (`PUI_REF`) the pictures carry the game's own icons: spells, roles, markers, ready checks.
