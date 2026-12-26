<p align="center">
  <img src="docs/pictures/hero.jpg" alt="Vortex UI on the game screen" width="100%">
</p>

<h1 align="center">🌀 Vortex UI</h1>

<p align="center">
  <b>One interface for World of Warcraft that looks like it was made in one go.</b><br>
  ⚔️ Retail 12.1.7 &nbsp;·&nbsp; 🛡️ WoW Forever 1.60.1 &nbsp;·&nbsp; 🌍 10 languages &nbsp;·&nbsp; 👤 by <b>VortexQ8</b>
</p>

<p align="center">
  <a href="https://vq8s.com/vortex-ui">🌐 Website</a> ·
  <a href="https://www.curseforge.com/projects/1242528">📦 CurseForge</a> ·
  <a href="https://addons.wago.io/addons/jK8XQjKy">📦 Wago</a> ·
  <a href="CHANGES.md">📜 Changes</a>
</p>

---

## ✨ Why Vortex

- 🎨 **One design.** Every bar burns brightest at its live edge, every corner and icon is drawn pixel for pixel, and seven themes
  change the shape as well as the colour.
- 🧭 **Easy to set up.** Pick a look, press done. Every page opens on a live preview: click a part of it and its settings open.
- 🧱 **Nothing overlaps.** A fresh install is a finished layout on every screen from 1366 x 768 up. Move anything in Layout mode.
- 🪶 **Pay for what you use.** Each system is its own small addon that loads only while it is on.
- 🔒 **Made for today's game.** Built for the secret values of 12.x, no combat log, no taint, no libraries you have to install.
- 🧪 **Tested before you get it.** Every release is played through offline for both games, drawn on the screen and checked.

## 🖼️ How it looks

| 🏠 Settings | 🎯 In a raid |
|---|---|
| ![Home page of the settings](docs/pictures/home.jpg) | ![Raid frames, meter and cast bars](docs/pictures/raid.jpg) |
| 🧩 **Unit frames page** | 🎒 **Bags and tooltip** |
| ![Unit frames settings with a live preview](docs/pictures/unitframes.jpg) | ![Bags sorted by category](docs/pictures/town.jpg) |

![Seven themes](docs/pictures/themes.jpg)

## 🧰 What is inside

| | |
|---|---|
| ❤️ **Frames** | Player, target, focus, pet, boss and arena frames, class resources, totems; party, raid, tank and pet frames; nameplates; cast bars with ticks, kick marker and swing timer; buffs and debuffs |
| ⌨️ **Bars** | Eight action bars, stance and pet bar, item bar, quick ring, quick keybinds, range and power colours, glows |
| ⚔️ **Combat** | Cooldown Manager with your own bars and reminders, boss timers and warnings, damage meter with breakdowns, combat text, cooldown numbers, threat (Forever) |
| 🗺️ **World** | Minimap and button bin, quest tracker, arrow and map pins, group finder filters, Mythic+ timer and keystones (Retail) |
| 💬 **Every day** | Chat, bags and bank, tooltip, item levels, data bar, automation, AFK screen, 24 game windows in the Vortex look |
| 🐞 **Care** | Catches errors from every addon, profiles per character and specialization, sharing by code in chat, undo |

Whatever WoW Forever does not have is left out there instead of shown broken.

## 📥 Install

> Coming from **Phoenix UI**? This is the same addon with a new name. Put all folders in, `Phoenix_UI` too: it hands your settings
> over at the first login.

1. Download the newest [release](https://github.com/vortexq89/Vortex_UI/releases): the Retail zip or the Forever zip.
2. Put **every** folder of the zip (`Vortex_UI` and all `Vortex_UI_*`) into `World of Warcraft/_retail_/Interface/AddOns`, or into
   `_forever_/Interface/AddOns`.
3. Log in. The setup asks how you want it to look and which parts you want.

Open the settings with `/vortex`, from the Esc menu or from the minimap button.

## 🐞 Something wrong?

Vortex writes errors down by itself: the **Bugs** page shows them, ready to copy. With the
[Vortex app](https://vq8s.com/vortex-ui) for Windows they can be sent to the author; names, realms and chat are removed first, and
one switch turns it off. What is stored and sent: [docs/BUG_REPORTS.md](docs/BUG_REPORTS.md).

## 🛠️ For developers

```bash
python3 tools/test.py               # everything, for both games, on this machine (--quick while working)
python3 tools/screen.py retail --out pictures   # the game screen as pictures, without the game
python3 tools/package.py --out dist  # the two zips players download, from the last commit
tools/install_hooks.sh              # once per clone: only a commit that passed can be pushed
```

| 📄 | |
|---|---|
| [AGENTS.md](AGENTS.md) | the rules of this repository |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | how the code is built |
| [docs/WINDOW_DESIGN.md](docs/WINDOW_DESIGN.md), [docs/SCREEN_DESIGN.md](docs/SCREEN_DESIGN.md) | how it looks, and why |
| [docs/PLUGIN_API.md](docs/PLUGIN_API.md) | write your own plugin |
| [docs/TESTING.md](docs/TESTING.md) | the check in the game before a release |

GitHub stores the code and runs nothing.

## 🙏 Credits and licence

Libraries: LibStub, CallbackHandler, LibSharedMedia, LibEditMode. Icons: [Phosphor](https://phosphoricons.com) (MIT). Fonts under the
SIL Open Font License, the Ubuntu Font Licence or Apache 2.0. All of it is listed in [CREDITS.md](CREDITS.md) and
[Media/Fonts/FONTS.md](Media/Fonts/FONTS.md).

Code: [MIT](LICENSE) © 2024-2026 VortexQ8. Artwork, name and logo: [Media/LICENSE.md](Media/LICENSE.md).
