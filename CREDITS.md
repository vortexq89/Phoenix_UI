# Credits

Phoenix UI is original code. It bundles these third-party assets, each under its own licence (texts in the
folders named).

## Fonts

- **Phoenix Font** (Regular, SemiBold, Bold) - the default UI font. A modified version of
  **Sofia Sans Semi Condensed** by Lettersoup (Copyright 2019 The Sofia Sans Project Authors): three weights chosen for
  the game's text rendering, tabular figures by default, 7 % larger and centred on the capitals, built by
  `tools/media/phoenix_font/build.py`. Licence: `Media/Fonts/Licenses/OFL-PhoenixFont.txt`.
- **PT Sans Narrow** by ParaType (SIL OFL 1.1) - used on Russian clients in place of fonts without Cyrillic.
- The other bundled families and their licences are listed in `Media/Fonts/FONTS.md`.
- **Expressway** (Typodermic Fonts) is **not** part of Phoenix UI. When another addon already installed on the
  player's PC provides it (ElvUI, EllesmereUI or a LibSharedMedia pack), Phoenix UI can use that copy at run time
  (Settings > Appearance > Fonts > "Use Expressway when installed", off by default). Nothing of Expressway is copied, traced or shipped.

## Icons and media

- Phosphor icons (MIT) - `Media/Icons/LICENSE`.

## Spec icon styles

The spec icon styles (UI/SpecIcon.lua) use the game's own spec icons as the client draws them; nothing is
redistributed. Every mask, ring, frame and effect on top (diamond, shield, octagon, squircle masks and rings, gloss,
inner shade, ember frame) is Phoenix's own, procedurally drawn by tools/media/gen_spec_icons.py (MIT). No third-party
icon set is used: none of the WoW class/spec icon sets we found is CC0 or permissively licensed.

## Phoenix's own art

The logo, the emblem, the window backgrounds, the bar textures, the corner, ring and disc shapes and every mask are original
Phoenix art, drawn by the scripts in `tools/media/` or by VortexQ8, under `Media/LICENSE.md`.

## Combat text fonts
- Grenze Black (Media/Fonts/Grenze-Black.ttf): © 2019 The Grenze Project Authors, SIL OFL 1.1, no Reserved Font Name;
  a static wght 900 instance, subset by tools/media/gen_fonts.py. Licence: Media/Fonts/Licenses/OFL-Grenze.txt.
- Metamorphous (Media/Fonts/Metamorphous-Regular.ttf): © 2011-2012 Sorkin Type Co, SIL OFL 1.1 with the Reserved Font
  Name "Metamorphous"; shipped unmodified. Licence: Media/Fonts/Licenses/OFL-Metamorphous.txt.
