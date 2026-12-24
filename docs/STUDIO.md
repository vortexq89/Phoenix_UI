# Phoenix Studio

The owner's brief (4 Dec 2026): a settings design not seen before, stunning and very easy, where players change
what they see by touching it, starting with the Player and Target frames and everything attached to them
(buffs, debuffs, class resource, mana and health bars, their texts), better than EllesmereUI. Concept: the
"Phoenix Studio" board in the design file "Phoenix UI settings redesign".

## What EllesmereUI does (studied 4 Dec, method only)

- **Header preview**: a hand-built replica of each unit frame in the page header (UnitPreview_Options.lua, about
  4,700 lines) kept in step with the live frame by hand. Clicking a part scrolls to and flashes its setting.
- **Click to Edit Anything** (EUI_ClickToEdit.lua and ClickToEdit_Parts/*): a mode over the real game screen;
  hovering an element outlines it with a name tag, a click opens the options at that element's settings, Alt-click
  steps to what lies beneath. It only navigates: nothing is changed on the frame itself.
- **Gaps**: no direct change on the frame (size, place, text, colour), no per-part inspector (the whole page stays),
  no parts list, no scene states beyond a few, no mirror between Player and Target, no keyboard nudge, no before/after.

## Phoenix Studio (target)

One mode of the Unit Frames page ("Studio" | "All settings"), built on what Phoenix already has: previews drawn by
the real frame builder, hot spots that know their setting keys, edge drag (PreviewDrag.lua) and Undo.

| Area | What it does |
|---|---|
| Frame picker | Player + Target (side by side, as in game), Focus, Pet, Boss, Arena |
| Canvas | the frames at real size on a dotted stage; every part is a hot spot: hover outlines and names it, click selects it |
| Direct edits | drag the body to move, drag a handle to resize, mouse wheel over a text sizes it, double-click a text edits its tag, arrows nudge 1 px (Shift 10), right-click: reset, hide, copy to |
| Floating bar | beside the selection: size − / +, colour, the text's tag |
| Parts list | left: every part of each frame as a tree (Frame › Portrait, Health bar › Name, Health text …), hidden parts marked; click selects |
| Inspector | right: only the selected part's settings (rows whose key belongs to it), grouped Shows / Font / Colour / Place |
| Scenes | Idle, Combat, Casting, Low health, Shielded, 12 auras, Out of range: the sample changes at once |
| Mirror | Player ⇄ Target: an edit on one is made on the other, mirrored left / right |
| History | footer: every change as a dot, the last one named; hold Space for before |
| Show in world | the real frames in test mode, to check in the game |

Part → setting keys (first pass): Frame = width, height, scale, texture, point, x, y, strata; Portrait = portrait*;
Health bar = bar.*, absorb.*; Name / Health / Power / Info text = tags.<part>; Mana bar = powerBar.*;
Buffs, Debuffs = auras.*; Cast bar = cast.*; Class resource = the Resources builder's keys; Marker and icons = icons.*.

## Build order

1. **S1** (built 4 Dec, turn 21) Studio shell: the mode switch, the canvas with Player and Target from the real builder, selection on click
   (outline and name), the parts list from the hot spots, the inspector showing the part's rows.
2. **S2** Direct edits: body drag and handles for every part with a size or offset; wheel to size text; nudge keys.
3. **S3** Floating bar and inline tag edit; colour swatches.
4. **S4** Scenes (reuse the preview states, add casting, shielded, aura count); Mirror Player ⇄ Target.
5. **S5** History dots and hold-Space before/after; right-click menu (reset, hide, copy to Focus / Boss …).
6. **S6** (built 24 Dec, turn 80, for Nameplates and Group Frames) One Studio page with a tab for each kind of frame. The two new
   ones have a section for each part on their full page, so there a part is a section and the list is the page's own order; the
   samples wear everything at once (`close = "all"`). The states over a page's sample are under the canvas too (S4 in part).
   Left: Action Bars.
