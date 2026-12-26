# Vortex UI changelog

Until 26 December 2026 this addon was called **Phoenix UI**. Entries from before then use the new name too.

## 2.0.0-beta2 (in progress, 30–31 Oct 2026)

### Changed
- **Phoenix UI is now Vortex UI** (26 Dec), VUI for short: a new name, a new logo and a look of its own, bright aqua over deep violet. The Phoenix theme stays, one click on the Home page.
- **Your settings come along** (26 Dec) at the first login, with profiles, places and share codes. The small Phoenix_UI folder in the download is only there for that; the old settings file is copied, not changed.
- **`/vortex` or `/vui`** (26 Dec) opens the settings; `/pui` still works.
- **A new menu for the settings** (26 Dec): eight entries instead of a long list: Home, Layout, Frames, Bars and cooldowns, Combat, Windows, Helpers, Look and profiles. A click opens one and folds the other.
- **The same tabs in the same order** (26 Dec) on the big pages: Size and place, Look, Text, what only that page has, More. Unit Frames, one very long page until now, has six tabs.
- **Simple first** (26 Dec): the settings start with what most players use. The end of a page says how many more it has, and one click shows them. Nothing was removed. Your own choice, if you made one, stays.
- **Home asks what you want to change** (26 Dec): move something, colours, bigger texts, party and raid, copy or share a setup, run the setup again.

### Fixed
- **"This week" on the Home page and the window for something shared with you** (26 Dec) change their colours with the theme. They kept those of the theme before.
- **Buffs and debuffs on your target, focus, boss, party and raid frames** (25 Dec): in the real game they did not show at all since the day before, and the bug window got an error each time such a frame came up. Found by looking at the game itself; they show again.
- **Seven errors at login** (25 Dec) are gone: the window of the game's shop, which no addon may touch, and pages of text (a letter, a book, a quest) whose headings have no font of their own. Those windows wear the Vortex look in full again, switching the look off gives a letter its own font back, and Shift-drag moves the game's windows again.
- **Search in the settings** (25 Dec): the results stand alone. In the game the title, the tabs and the sample of the page that was open showed through them, and a result's name ran into the line under it.
- **"/vortex report full"** (25 Dec) works right after a login. Until the settings had been open once it said it was checking and did nothing.
- **Combat Text, power gains** (25 Dec): the row for an Evoker's Essence is called Essence, not ESSENCE.
- **The sample of the main tanks** (25 Dec) in the settings shows one more tank while "Every tank" is on.
- **The away screen** (25 Dec) goes at any key, as it says, and when the mouse moves. It stayed over the settings and Layout mode until your character moved or you clicked on it.
- **The two handles under a sample in the settings** (25 Dec) stay in the corner of the sample's box. Beside a small sample they stood in the middle of nothing.
- **Settings pages open faster and take less memory** (26 Dec): a page makes the settings of a tab when you open that tab. Nameplates, Group Frames, Action Bars, Cast Bars and Buffs & Debuffs make less than half of what they did.
- **Buff and debuff rows** (26 Dec) of a frame are made over several pictures, so a new target or the first pull after a login does not hold the game up.
- **The first `/vortex` after a login or a reload** (26 Dec) opens the settings. It built the window and closed it again in the same moment, so you had to type it twice; the minimap button did the same.
- **Keys while the settings are open** (25 Dec): on a page with a key to bind (Action Bars > Extra bars, the damage meter's keys, the Layout page) Enter did not open the chat and no key reached the game, until you left that page. Layout mode did the same until the pointer had been on a box. A key is taken now only while you are binding one, and in Layout mode only while the pointer is on a box. Found in the game itself.
- **Unusable tint on the action bars** (25 Dec): switched on, it is the grey its colour box shows. It was the game's own grey until you picked a colour, so the switch alone did nothing.
- **Action Bars > Extra bars** (25 Dec) no longer shows a bar above settings that are not about a bar: the extra button, the vehicle exit, the game menu, the bags, the item bar and the ring.
- **Undo after changing the profile** (24 Dec) no longer writes a value of the last profile into the new one.
- **Many enemies at once** (24 Dec): their buff and debuff icons are made over a few pictures instead of all in one, so a large pull no longer makes the game stutter.
- **The game's windows in the Vortex look** (24 Dec): on some characters one window without a font stopped the whole look, and every window kept the game's own. One that fails no longer stops the others.
- **Settings of boss, arena and small frames** (24 Dec): "Settings" on their box in Layout mode opens their own tab. It opened the player's.
- **Notes in the settings** (24 Dec) show only when they are true. Some told you about Edit Mode or a missing folder when nothing was wrong. If quest places are switched off in the AddOns list, one button turns them on again.
- **Heals past full health** (24 Dec) on unit frames are visible again: they were cut off at the frame's edge.
- **Rows in the Cooldown Manager settings** (24 Dec): the number of rows counts for Utility and tracked buffs too, once you choose to hide extra icons.
- **Arena frames** (24 Dec): the colour you pick for your focus is the one you see. The time on diminishing returns and on totems stands where you put it.
- **The bug window** (24 Dec): the line at the bottom no longer runs under "Export", and the picked report can be read.
- **The colour of keys on the action bars** (24 Dec): the one you pick stays. The game wrote its own grey or red over it each time it looked at the range.
- **A text's colour set back to its default** (24 Dec) is back at once, not after a reload.
- **Cast bars** (24 Dec): the name of the spell's target takes the colour you pick. Without one it wears its class colour.
- **Size and move handles under a sample** (24 Dec) are there from the start. They came only after you had changed a setting.
- **Rows that do nothing just now** (24 Dec) are grey: border and shadow size with a border style that has no use for them, the font of a text that shows nothing, a fixed colour while another way of colouring is picked.
- **Tabs that count for every element** (24 Dec) say so, instead of offering "Edit all" and "Copy settings from…" for something that is the same for all. Weapon enchants and private auras no longer vanish from their tab while you have Debuffs picked.
- **Boss warnings** (24 Dec): two at once stand in rows of their own, each with its icon right beside the words.
- **Damage meter** (24 Dec): the colours you pick for names and values are the ones you see.
- **Time and stacks on buff and debuff icons** (24 Dec): the time stands where you put it, and the number of stacks keeps clear of it. "2" and "2" no longer read as 22.
- **Glow on an aura icon** (24 Dec) goes when you switch it off, not at the next reload.
- **Dragging a slider in the settings** (24 Dec) runs smoother: a sample that has to shrink repaints itself, not everything Vortex has on the screen.
- **Raid marker bar** (24 Dec): the signs for "clear" and "ready check" are sharp at every size.
- **Reminders in Mythic+** (24 Dec): between two pulls they no longer ask for a flask or food you have. The game keeps your buffs to itself in a run, so Vortex says nothing instead of guessing.
- **The bar of your specialization** (24 Dec): Ironfur, Ignore Pain, Sweeping Strikes, Soul Fragments and Ebon Might run on in fights.
- **Boss frames** (24 Dec): a raid marker no longer lies on the cast bar of the boss above. A boss's second power bar lies along the bottom of its health, not under the cast bar.
- **Paladin blessings** (24 Dec): the window follows in fights, with the picture and the time of the blessing that lasts longest.
- **The sample nameplate in the settings** (24 Dec) shows every change at once. It kept its old size and colours until you switched between enemy and friendly plates.
- **Icons on a nameplate** (24 Dec): debuffs no longer lie on the name. The raid marker, the elite and quest signs, the arrows of your target and an enemy's buffs stand side by side, not on top of each other.
- **Four signs you never saw** (24 Dec): the red glow around whoever has aggro, the glow around your target's nameplate, the one on important casts and the marks of a ready check were switched on and stayed invisible. You see them now. On your target frame the red glow shows when it turns to you, or when it leaves you if you are the tank. While you are alone it stays dark.
- **Shadows and glows with round corners** (24 Dec): they go around a rounded frame without a gap at its corners. The Vivid theme and the "Glow" border show what they were meant to look like.
- **Clicks on icons of the raid frames** (24 Dec): a click or a mouseover heal on a buff or debuff icon reaches the player under it.
- **Icons on party and raid frames** (24 Dec): size, number and place change at once, not after a reload, and the six aura indicators follow the fight.
- **A big defensive over the debuffs** (24 Dec): role and defensive stand above the debuffs now, and your own spells on the right. Nothing on a party or raid button covers anything else.
- **Borders after changing the UI scale** (24 Dec): square ones kept their old thickness until a reload.
- **Item slots in the character and inspect windows** (24 Dec): one fine border around each piece. The game's own square one showed behind it.
- **The arrow that folds a section of the settings** (24 Dec) takes a click itself now, not only the title beside it.
- **Group Frames settings** (24 Dec): the sample group was drawn behind the window, so its page showed an empty space. You see your group now while you change it. The arena sample no longer runs over the buttons above it, and every sample stands in the middle of its light.
- **Names in other alphabets** (24 Dec): a Russian, Korean or Chinese name is written out on frames, nameplates, cast bars, meters, keystones, tooltips, friends and mail, whatever font you picked.
- **Item level numbers** (24 Dec): blue and purple ones are brighter, so you can read them on a busy icon.
- **Thin lines** (24 Dec) in Vortex's windows are one pixel everywhere. Some were two, by where they fell on the screen.
- **Two tabs lit at once** (24 Dec): in Dungeons & Raids, friends, mail and other windows of the game, the tab you left stayed lit beside the new one. One tab is lit now, and all of a window's tabs have one text size.
- **The leader's score over the dungeon's name** (24 Dec) in the group finder: it has its own place on the last line.
- **An x on the word Close** (24 Dec) in the game's Settings window, and greyed-out buttons that shone in your accent.
- **Switching a window's look off** (24 Dec) brings back every piece of the game's own at once. Some borders stayed away until a reload.
- **Moving the PvP page** (24 Dec): Shift+drag on it moves the whole window instead of pulling the page out of it.
- **Cash-on-delivery mail** (24 Dec): the red mark stands on the right letters when you turn the page of the inbox.
- **Blank icons on action bars, buffs, cooldowns and the character window** (23 Dec): the last build cut the game's icons to round corners in a way the game answers with an empty or tiny picture. Every icon shows again, rounded.
- **White boxes around buffs and lines twice as thick** (23 Dec): buffs have no white frame, and a line is exactly one pixel at every UI scale.
- **Cooldown rows over the action bars** (23 Dec): if your Edit Mode layout has the cooldown rows where Vortex's bars are, they stand above the bars instead of on top of them.
- **Group Finder filters** (23 Dec): "Mythic+" no longer lies over the next heading.
- **Three settings that did nothing** (23 Dec): "Who pinged" on the minimap, the Banner style of reminders and the dividers of the data bar work now.
- **Raid and party frames** (23 Dec): names stand at one height with or without a power bar, and ready checks, summons and phases have their own line under them. The crown of an elite target no longer lies on its cast bar.
- **Texts on top of each other** (23 Dec) in Vortex's own calendar, reputation, friends, achievements, collections and Adventure Guide windows.
- **Debuff borders** (23 Dec): the coloured border follows the round corners instead of stopping before them.
- **Very round corners** (23 Dec): pictures and bars are cut to the same corner as their outline, up to the roundest setting.
- **Shared looks** (23 Dec): a friend's Moonlight or Crimson arrives exactly as they wear it.
- **Damage meter "Reset" and "..."** (23 Dec) are icons with a tooltip now, so long mode names have room.
- **Frames no longer lie on top of each other on a new install** (23 Dec): the focus cast bar over your own frame, the target's debuffs over the action bars and the damage meter, and levels over buffs. Checked with every frame shown, from the smallest screens up.
- **White boxes** (23 Dec): chat windows, bag slots and two small lists had a hard white border, and dead or offline players a white bar. Both were colours that did not exist.
- **Damage meter title** (23 Dec): it stayed orange when you picked another theme.
- **Bag window** (23 Dec): it opens clear of the damage meter and of bars 4 and 5.
- **Reminder labels** (23 Dec): "Weapon oil or stone" and its neighbours ran into each other. Each label keeps under its own icon now.
- **Raid status icons** (23 Dec): ready checks, summons and phases sit under the player's name instead of covering it.
- **No more pixelated corners and icons** (23 Dec): rounded corners, switches, slider knobs and small icons were squeezed out of larger pictures, and the game drops pixels when it does that. Each one is now drawn for its exact size on your screen, at any resolution and UI scale.
- **Slider knobs** (23 Dec): the track was painted over the knob.
- **Layout mode's toolbar** (23 Dec): Redo and "Show hidden frames" sat on top of each other. The boxes over your frames are now see-through glass, so you can see what you are moving.
- **Hard white lines** (23 Dec): the ones under page titles and between the setup's rows are soft hairlines now.
- **Finish in the setup** (23 Dec): the game blocked the reload after the new settings were written. Vortex now always asks for one more click: at the end of the setup, after picking modules, in General > Display and when you turn Vortex off.
- **Cut-off names in the settings** (23 Dec): a setting whose name or choices do not fit in half a line now gets the whole line, so nothing ends in "…". The Fonts, Textures and Glows pages have a section per module with short names.
- **Bars 4 and 5 and the second meter** (23 Dec): they stand a little higher, clear of the game's bags.
- **Layout mode** (23 Dec): small boxes show only their name instead of a name and a cut-off position.
- **Import: Merge or Replace** (23 Dec): the choice stood outside the window, so it could not be changed.
- **Sending bug reports to a player** (23 Dec): long lists lost parts on the way, because the game takes only about one message a second.
- **The setup's texts and buttons** (23 Dec): the scale step no longer writes over its own buttons, every explanation has the room it needs, and no button is cut short in the longer languages.
- **Two looks that lied** (23 Dec): "Clean" promised cool blue and "Vivid" violet, but both stayed orange. They now wear their colours.
- **General and Combat Text pages** (22 Dec): their title and description are back, and their Reset button is in the corner instead of over the sidebar.
- **Features that stayed off after a login** (22 Dec): parts of 16 modules only started after you touched a setting or changed zone. Now they start with the game: the vehicle exit button, the threat window, minimap, tooltip, quest, bag, chat and cooldown extras among them.
- **Two damage meters** (22 Dec): the game's own meter no longer comes back beside Vortex's at every login.
- **Exporting a profile** (22 Dec): an export or a profile copy no longer disturbs the settings in use (Home could raise an error afterwards).
- **Empty button boxes gone from the middle of the screen** (22 Dec): action bars 6 to 8 that you use in the game's own settings now come over to Vortex, instead of staying behind as rows of empty boxes.
- **Damage meter clock and rates** (22 Dec): a fight the game left open over a logout no longer shows a clock of days and "(0.0)" beside every name.
- **Short key names from the first login** (22 Dec): action buttons show S-M4 instead of a cut "s-Mi..." right after logging in, not only after a reload.
- **Settings window errors** (22 Dec): opening a search result whose setting is hidden, and changing the UI scale while the window is open, no longer raise an error.
- **Casts on me** (22 Dec): the number of bars starts at 4 on a new profile (it was empty).
- **The Home button opens Vortex's Layout mode** (22 Dec): it opened Blizzard's Edit Mode, which cannot move a Vortex frame.
- **Vortex no longer damages the game's own interface** (6 Dec, owner): the world map and quest log are no longer covered by a backdrop; talent borders keep their colours; the calendar, premade group finder and currency tab are no longer overlapped by Vortex additions; the objective tracker, Blizzard's fonts, the tooltip fonts, the micro menu and the minimap stay as the game draws them unless you turn Vortex's restyle on; Blizzard nameplates no longer show through under Vortex's; totems show in combat; the player cast bar can no longer disappear; turning a Vortex unit frame or action bar off gives Blizzard's back; settings Vortex changes (damage meter, boss timeline, cooldown text) are restored exactly.

### New
- **The sample of your action bars shows the moment you are changing** (25 Dec): pick the look of a pressed, pointed-at or switched-on button and one button of the sample wears it. The green frame of an item you wear and the colour of its quality show on an item, the size of cooldown numbers on a spell that cools down, the global cooldown on every button. On your own bar a slot with a spell in it wears them. "In combat" adds a key held down, a spell that is switched on and the number on a cooldown.
- **Before and after** (24 Dec): hold "Before" at the bottom of the settings window to see your screen as it was before your changes, and let go to see them again. A right-click on "Undo" lists your last changes, so you can take back any one of them.
- **Pinned players** (24 Dec): right-click a player of your party or raid and pin them, or type /vortex pin for your target. They get a small group of frames of their own, in the order you pinned them, wherever they are in the raid. Group Frames > Layout > Pinned players says who.
- **Every tank** (24 Dec): the main tank frames can show everybody with the tank role, not only those the raid leader has set.
- **Put a text where you want it** (24 Dec): drag the name, health or any other text of a sample to its place, and buffs and debuffs too. It hangs on the nearest corner or edge from then on, so it stays there when the frame gets another size.
- **Studio for nameplates and group frames** (24 Dec): the Unit Frames Studio is now one page, Studio, with a tab for unit frames, nameplates and party and raid frames. Click any part of the sample, or pick it from the list, and only its settings open beside it. The sample can be shown with low health, as your target, out of range and more.
- **Buffs you can purge or steal** (24 Dec): on your target, your focus, bosses, arena enemies and nameplates such a buff has a border in the colour of its type, in fights too. Unit Frames can also show nothing but those.
- **Tooltips of buffs and debuffs** (24 Dec): the tooltip over an icon on a unit frame or nameplate has the background, border and corners of your other tooltips. The game drew that one its own way.
- **Sounds for buffs and debuffs** (24 Dec): Buffs & Debuffs > Sounds plays a sound of your choice when a spell you pick appears, gains a stack or ends, on you, your target, your focus, your pet, a boss or somebody in your party. In fights too.
- **Samples as large as the real thing** (24 Dec): every sample in the settings stands at its true size, its own Scale included, and follows every setting you change. Change something for a moment the sample is not in, such as the ready check, a dead player or your resource bars, and it shows you that moment. Weapon enchants, totems and the arena's dampening line are on it too, and Test for the cooldown rows shows the very same. The action bar sample shows keys, charges and a macro name, and with "In combat" what only a fight shows: out of range, no power, a proc. The Group Frames sample stands in the order you set, with group names, main tanks, pets and the raid marker bar. The Nameplates sample is a small scene: one plate for each case with its name under it, such as aggro, tapped, quest mob, a cast you cannot stop or one that was interrupted. Click a plate to get to its settings. Target, focus, boss and arena samples carry their cast bar.
- **Easier settings pages** (24 Dec): everything about one text stands together under its own heading, and no name is written twice. Name, health, power and extra text of group frames and nameplates have a section each.
- **Buffs and debuffs in fights** (24 Dec): since patch 12.1 the game no longer tells an addon who carries what while you fight, so the icons on target, focus, boss, arena, party and raid frames stood still or stayed away. They follow every fight now, from the pull to the last hit: the game itself fills them in.
- **Your debuffs first on every frame** (24 Dec): on an enemy yours come first, always in the same order, and each glows from the moment you can cast it again without losing time. Others' follow in grey. Unit Frames > Auras also has a list of what you never want to see.
- **Dispels and big defensives in fights** (24 Dec): a party or raid button takes the colour of a debuff you can remove, and a big defensive lies over the role icon, in the middle of a fight too.
- **What matters on an arena enemy** (24 Dec): crowd control, a big defensive or an important buff covers the class icon while it lasts, in fights too.
- **Aura bars with their time** (24 Dec): the aura bars of the Cooldown Manager say how long an aura lasts, keep your order and run through fights. A cooldown you tied to an aura lights up in fights too.
- **Your debuffs on nameplates keep their order** (24 Dec): the same one always comes first, in fights too, from the middle of the plate. Each glows from the moment you can cast it again without losing time.
- **Each spell in its own place on nameplates** (24 Dec): Nameplates > Auras > "Which debuffs" gives every spell you fight with a fixed spot, if you like in grey on an enemy that doesn't have it. The game's Cooldown Manager says which spells those are, so there is nothing to type in.
- **Signs of your own on nameplates** (24 Dec): four indicators for any spell, crowd control or a buff you can remove. An icon, a coloured square, a bar that runs out, an outline, or the colour of the whole health bar.
- **Debuffs you never want to see** (24 Dec): pick them from a list and they stay off the nameplates.
- **Nameplates up close** (24 Dec): the tabs Target, Cast bar, Text and icons, and Auras show one large plate. Click a part to change it, turn the wheel to size it, drag it to where you want it.
- **Missing spells on raid frames** (24 Dec): an indicator can show its spell in grey on everybody who does not have it.
- **Your heals on the raid frames** (24 Dec): each heal and shield of yours has its own place on the party and raid buttons, in fights too, and its time runs. Hide one in the game's Cooldown Manager, among the group buffs, and it is gone here as well.
- **Spells you pick** (24 Dec): six indicators show any spell as an icon, a coloured square, a bar that runs out, the colour of the health bar or an outline. They can glow when a new cast loses no time and flash when the spell lands.
- **Raid frames up close** (24 Dec): the Text, Auras and Status icons tabs show three players, large. Click a part to change it, turn the wheel to size it, drag an indicator to where you want it.
- **WoW Forever** (24 Dec): Mythic+, Group Finder and SimulationCraft are not in that game, so Vortex no longer installs their folders there. Your addon list has three lines less.
- **A calmer settings window** (24 Dec): the "copy to all" arrows beside a setting are faint until you point at the row, and parts that were built and never shown are gone.
- **Plain words in the settings** (24 Dec): about 90 explanations were written for programmers. They say now what a setting does for you, in all ten languages, and Layout mode has one name everywhere (it had up to six).
- **Your bags as a list** (24 Dec): an item to a line, with its name, its number or its item level, under the same categories. Bags > Bag window > "Vortex, as a list". The bank follows; one that is too full for your screen stays in tiles.
- **Your characters** (24 Dec): a button in the bags and the bank opens a window with everything your characters wear, carry and have in the bank, and what lies in the Warband bank. One search looks through all of them at once. Each character joins when you play it, its bank when you open it. Right-click one to forget it.
- **Who else has it** (24 Dec): an item's tooltip lists your other characters that have it, worn, in their bags or in the bank, and the number in all. Tooltip > "Your other characters too" switches it.
- **The damage meter at a new instance** (24 Dec): it keeps its fights, starts anew by itself, or asks you. Damage Meter > Behaviour. When it asks, it leaves you alone when you come back after a death or a reload.
- **Whole numbers in the damage meter** (24 Dec): 1,234,567 instead of 1.2M. Damage Meter > Appearance > "Number style". Unit frames set to "Full" keep whole numbers in a fight now, too.
- **Vortex UI and Reload UI on the game's Escape menu** (24 Dec), in a section of their own. General > Behaviour switches them. The menu's rows look like Vortex's buttons.
- **Bags, drawn again** (24 Dec): small sections stand side by side, so the window is much lower, and nothing moves under your pointer while it is open. Click a heading to fold its section away, right-click it to move it.
- **Categories of your own** (24 Dec): drag an item onto "New category" at the foot of the bags, or onto any heading, and it lives there from now on, for all your characters. Also under Bags > Categories.
- **Keep an item** (24 Dec): Alt-click it in your bags, or drag it to "Keep this item". Vortex never sells, deletes or disenchants it, and a click at a merchant doesn't sell it. An item dropped on the Junk heading is sold with the grey ones (gear can't be).
- **Vortex's bank** (24 Dec): your character's bank and the Warband's in the same look, everything at once by category or one tab at a time, with deposit, gold and each tab's settings. In WoW Forever too, with its bank bags: drop a bag on the row of tabs to use it.
- **The game's own bags and bank** (24 Dec) wear Vortex's look as well, if you prefer them: Bags > Bag window. Skins > "Bags and bank" switches it.
- **Quest items** (24 Dec) have a yellow border, and an exclamation mark when they start a quest.
- **The game's own windows, redrawn** (24 Dec): character, Dungeons & Raids, PvP, map and quest log, talents, professions, mail, friends, guild, auction house, collections, achievements, the Adventure Guide and all the others, on every page, wear Vortex's frame, buttons, tabs, lists and font instead of metal, marble and gold. They stay the game's windows: same place, same size, same clicks. Skins > Appearance > Window style goes back to the game's metal.
- **About 70 more windows and dialogs** (24 Dec): trainers, macros, guild bank, sockets, item upgrades, the clock, flight map, dressing room, petitions, help, chat settings, talent loadouts, archaeology, the stable and more. Most have one switch, "Other windows", under Skins; a dialog goes with its window.
- **Dark quest pages** (24 Dec): quests, conversations and books in light writing on a dark page instead of parchment. A switch under Skins > Appearance; parchment comes back with it.
- **WoW Forever's own windows** (24 Dec): its character, skills, talents, spellbook, collections, professions, group finder and legacy window are redrawn too.
- **Skins page** (24 Dec): the switches for the game's windows and for Vortex's own versions of them are on separate tabs.
- **Home** (23 Dec) greets you with your own frame, live, and all six themes: point at one to see it, click to wear it. Under it: your week, the health of the addon and what is new.
- **Vortex's versions of the game's windows** (23 Dec): merchant, mail, character, friends, guild, collections, achievements, calendar and the others share one new head, quiet tabs and clean rows. Skins > pick the ones you want.
- **Chat tabs** (23 Dec) stand on the chat window: the open one is lit with a line in your colour, the others are quiet words.
- **Quick ring** (23 Dec): a dark plate behind it, the name of the spell under your pointer in the middle, cooldowns on the icons, and your action bars' own button shape.
- **Damage Meter page** (23 Dec) has a live preview like the other pages.
- **Crimson and Moonlight** (23 Dec) got a shape of their own: Crimson tight with a glowing edge, Moonlight round with a soft shine.
- **Rounded everywhere** (23 Dec): damage meter, Mythic+ timer, threat list, interrupt icons, flight timer, pickers and small windows follow Appearance > Corners.
- **Settings read easier** (23 Dec): every page says what it does in one short line, controls end on one edge, and buttons are one size.
- **A smaller download** (23 Dec): 22 MB of old pictures are gone. "Window medallions" and "Micro menu style" went with them.
- **The whole game screen, redrawn** (23 Dec): unit frames, raid frames, nameplates, cast bars, action bars, buffs, damage meter, timers, bags, chat and tooltips are one design now: the same soft corners, the same fine edge and shadow, the same light. Appearance > Themes sets all of it at once.
- **Ember edge** (23 Dec): every bar runs from a deep tone to full colour at its moving end, with a fine line of light there. A switch under Appearance > Colours turns it off.
- **Round corners everywhere** (23 Dec): from square to very round for the whole screen with one choice, and each element can have its own. The six themes now differ in shape too.
- **Portraits that melt into the bar** (23 Dec): the picture runs into the health bar and fades instead of standing in a box. "Square" and "Circle" are still there.
- **A new Vortex font** (23 Dec): lighter, clearer, with real weights and numbers that never jump. It covers Russian and Greek too. Vortex no longer borrows Expressway from other addons unless you ask for it.
- **Calm bar colours** (23 Dec): white, yellow and light green classes no longer drown the text on their bars. One switch brings the game's full colours back.
- **Bags** (23 Dec): quality colours stand out, and all free slots are one slot with their number, so the window is half as tall.
- **A redrawn settings window** (23 Dec): switches, checkboxes, sliders, buttons, lists, tabs, chips, cards and the sidebar are one family now, with clean round shapes, bolder icons, plain titles instead of capitals, and smooth graphite behind them in place of the grainy stone and sparks. The setup, the small dialogs and Layout mode wear it too, in all six themes.
- **Share your look in chat** (23 Dec): Profiles > Share puts a link into your chat box, for your look, your whole profile or chosen modules. Another player with Vortex clicks it, sees a picture of it and how much it would change, and uses it with one button. Nothing is sent before somebody clicks, only what you shared can be fetched, and Stop sharing ends it.
- **A look on its own** (23 Dec): colours, fonts, textures and borders without anything being moved. Putting one on can be undone like a theme.
- **Appearance, one page for the whole look** (23 Dec): six complete themes (Ember, Clean, Vivid, Grove, Crimson, Moonlight), each with its own colours, bar texture, fonts and borders. Rest the mouse on one and the window fades into it, click to use it, and Undo brings your old look back. Colours, Fonts, Textures, Glows and Sounds are tabs of the same page now.
- **Borders and shadows everywhere at once** (23 Dec): the border style, size and colour and the shadow strength of everything that follows Appearance, under Appearance > Themes.
- **Themes in the setup** (23 Dec): the setup's theme step shows the same six themes and fades the same way.
- **Settings per specialization** (22 Dec, Retail): in Profiles, light the modules that should differ, then just play and change them. What you change belongs to the specialization you are in and comes back with it: frame places, bar sizes, anything. What you never changed stays the same for all, "Copy to all" makes them equal again, and each settings page says whose settings you are looking at. No second profile needed.
- **Frames that move together** (22 Dec): in Layout mode, click the cog on a frame's box and pick another frame under "Moves with". From then on it keeps its distance when you move, scale or resize that frame: a cast bar under your player frame, a bar beside another bar, or a whole chain. Undo brings everything back, and "Nothing" lets it go again.
- **One click for the game's own pieces** (22 Dec): "Use the Vortex layout" in General > Display adds an Edit Mode layout made for Vortex. The quest tracker fits under the minimap, the cooldown rows sit clear of Vortex's frames, the micro menu and bags go to the corner, and the experience bar to the top edge. Your own layouts and your chat window stay as they are, and one button takes you back. A first setup offers it on its last step.
- **A much smaller download** (22 Dec): painted art that no setting could show any more is no longer installed. Vortex is about 185 MB smaller and loads less at login.
- **A tidier settings window** (22 Dec): soft lines on Home, section icons in line with their rows, the version badge inside the sidebar, only the damage meter windows you use, and page descriptions that say what each page does today.
- **Cooldown ready sound** (6 Dec): each Cooldown Manager row can play a sound when a spell comes off a real cooldown.
- **Healer layout set** (6 Dec): party and raid frames in the middle of the screen above the cooldown rows, fitted to the screen width. Fixed: the Low profile set now really makes the player and target frames slimmer.
- **Same settings in every profile** (6 Dec): Profiles lets you pick modules (chat, minimap, bags ...) whose settings are shared by all profiles. Section titles and hint texts are easier to read.
- **Restore the game** (6 Dec): General > Behaviour shows how many game settings Vortex changed and puts them all back with one button, so Vortex can be removed cleanly.
- **Search shows what each setting is now** (6 Dec): results show On/Off, the chosen option or the value, and mark settings that need a reload.
- **Layout sets and a safer setup** (6 Dec): pick the whole layout in one go (Classic, Wide for ultrawide screens, Low profile) in General or in the setup. The setup can be cancelled to put everything back, and a first setup interrupted by a reload or crash picks up where it stopped.
- **Layout mode undo** (6 Dec): every move, size, opacity and reset can be undone and redone (toolbar or Ctrl+Z / Ctrl+Y over a box). Changing a frame's anchor keeps it where it is, and boxes snap to the screen's centre and edges.
- **Click a frame to edit it** (6 Dec): `/vortex edit` opens Layout mode; double-click any frame's box to open its settings already on that frame (Target, Bar 4, the boss warnings ...). `/vortex editmode` opens Blizzard's Edit Mode. VUI Mount's mounts are picked from your collection.
- **No more codes in spell lists** (6 Dec): click a spell in a list to set what goes with it: show a custom cooldown bar entry only with or without a talent (picked from your talents), a channel's tick count (a slider), the aura that makes a cooldown glow (picked from the buffs on you), or which role or class a reminder is for.
- **Keys are pressed, not typed** (6 Dec): every key setting (item bar, quick ring, damage meter toggle and reset, unlock mode) is a button: click it and press the key or combination you want; right-click clears it. Click casting picks its spell from your spellbook, the minimap buttons to keep out of the bin are picked from the buttons you have, and the tooltip's Best in slot list shows the items with their icons.
- **Shorter settings pages** (6 Dec, T1-1): long element rows come in families: Action Bars (Bars 1-5, Bars 6-8, Pet, stance and items), Cast Bars (You and pet, Target and focus, Boss and arena) and the Cooldown Manager (Game's viewers, Your bars); the page's tabs stay as they were. Damage Meter and Automation, one long list each, now have tabs. The mouse wheel over any part of a preview sizes it, on every page with a preview.
- **The game's own windows first** (5 Dec, owner): Vortex no longer replaces Blizzard's quest log, achievements, character, guild and other windows with its own by default, and no longer draws medallions over their corners. Its skin now keeps each window's own frame, border and portrait, tints the border to the Vortex colour and puts the Vortex background behind the content, without moving or covering anything. Vortex's replacement windows are still there, one switch each under Skins.
- **Screen fit: any UI scale, and a compact layout** (5 Dec, owner): General › Display shows your screen and the room Vortex has to lay out frames. The interface scale is one choice: the game's own (Blizzard's slider), Pixel perfect, or Custom (any size from 40% to 115%). For short screens, such as 1080p at the game's scale, a Compact layout fit narrows buffs and debuffs and moves the boss warnings and timeline so nothing overlaps, without touching anything you set yourself. The setup wizard offers the same. The boss warnings banner width is now a setting.
- **A clean layout on a new install** (5 Dec, T1-5): Vortex's frames no longer start on top of each other. The defaults are laid out for the screens a new install sees, from 1080p at the game's own scale up to 1440p and ultrawide, on Retail and Forever, and they leave room for Blizzard's Cooldown Manager at its default place: bars, cast bar and cooldown rows in one centre column, player and target beside the bars, focus above the player, boss frames between your debuffs and the damage meter (bottom right), raid frames top left, private auras centre screen. Frames you already moved stay where you put them. A smoke test checks the default layout on five screen sizes on both games.
- **More textures, and other addons' textures by name** (4 Dec, owner): sixteen new status bar faces, drawn by Vortex's own generator in the spirit of the classic UI packs: Aluminium, Steel, Clean, Crystal, Silk, Velvet, Smoke, Stone, Marble, Wood, Plasma, Waves, Grid, Checker, Weave and Brick (52 in all, with a new Classic group in the picker). Textures, fonts and sounds that other installed addons share (ElvUI, SharedMedia, texture packs) were already in the pickers; they now say which addon each comes from ("Smooth · ElvUI"), and typing the addon's name in the picker's search finds them. Licences checked: EllesmereUI and ElvUI are all rights reserved, so Vortex never ships their files; it shows them only when those addons are installed. Details in Media/CREDITS.md.
- **Settings window, design v3, step 2** (4 Dec): the Home page in the new style: the Vortex brand on the page (no banner box or watermark), four quiet status tiles, then the modules in two columns under HUD, Interface, Utility and Vortex, each a plain row with its switch (no icon tiles, counts or filter chips; the sidebar already groups the pages), then health, the week and what's new. Built-in pages such as Profiles no longer show a Layout button.
- **Settings window, design v3, step 1** (4 Dec, owner): the window is reorganised and made calm, in EllesmereUI's manner and Vortex's colours. The painted background, ember sparks and accent washes are off by default (General > Window art brings them back). The sidebar is one list: Home, Layout and Profiles at the top, then every page under four plain headings, HUD, Interface, Utility and Vortex, with no icons; a module that is off says Off. The page header is the title, one line under it, and Reset, Layout and the on/off switch at the right (no icon tile, no breadcrumb). Section titles are plain small caps without counts. The live preview is a rounded stage inside the page margins. The footer holds the profile, Undo, Simple view and the window scale; the status line appears only for a warning. No setting changed.
- **Audit wave 0, part 1** (4 Dec): five of the audit's verified bugs are fixed.
  - **Bags in combat (C1, critical)**: the Vortex bag window created and moved its item buttons whenever the bags changed, also while you were in combat (looting in a dungeon), which the game blocks. The buttons are now built out of combat (at login and when the bags change size); in combat each existing button only repaints its own slot, and the full layout runs when combat ends. The bank window waits for the end of combat in the same way.
  - **Bank window on Forever (C10)**: the Vortex bank window is built on Retail's tabbed bank, and on Forever it opened empty over Blizzard's bank. It is now a Retail-only feature; Forever keeps Blizzard's bank and the setting is hidden there.
  - **Settings upgrades (C12)**: an upgrade step that fails is no longer marked as done. It is reported on the Bugs page, runs again at the next login, and later steps wait for it. Old saved settings are kept on disk until their import has succeeded.
  - **Pings on Vortex frames (C2)**: the game's ping reads a field named `unit` on a unit frame, and Vortex wrote that field on its own player, target, party and raid frames, which can make the game block the ping. Vortex now keeps the unit in a private field and sets the hover tooltip itself.
  - **Automation starts off (C14)**: auto repair and auto sell junk are off for a new install, as the plan requires for anything that acts for you. Profiles that already exist keep doing what they did.
- **Game update: Retail 12.1.7 and Forever 1.60.1.71139** (4 Dec, owner): the Retail client moved to patch 12.1.7 (build 71263) while Vortex UI still declared 12.1.5, so the game listed it as out of date. Every addon file now declares Interface 120107. The API references, the lint standard and the game ID snapshots were rebuilt from the two builds the clients run, and the whole addon was checked against them: one removed function on Retail (the classic taxi window's hover hook, already guarded, now looked up safely), no other removed or renamed API in use. The 12.1.7 rules were checked by hand: creature and cast GUIDs are now scrambled per session (Vortex never saves or shares one), and TOC `[Game]` variables are gone (Vortex uses none). The Forever reference was too generous: it counted Retail-only interface files that Forever does not load; the builder now honours the game's own exclusions and the addon still passes. Found that way: on Forever the Who list is not in the Friends window but in the group finder, so its rows are now skinned there and the false "not found" report is gone.
- **Build loop turn 15: first findings from the game** (4 Dec): the diagnostic saved by the Forever client on 20 Nov (build 1.60.1.70862) showed no Lua errors and one fault of its own: the audit stopped on a visibility answer the game keeps secret (`Core/DevDiag.lua`). Every visibility test in the audit now treats a secret answer as "not visible". A frame that is enabled but hidden right now (pet bar without a pet, weapon imbues with none applied) is listed as a note and no longer as a fault. The page header grows with the font scale, which ends the last overlap of the polishing sweep (Glows page at font scale 1.3).
- **Polishing sweep** (11 Nov, owner): every page and tab was rendered at two window sizes, at font scale 1.3 and in German, French, Russian and Spanish, and what the sweep found is fixed. The footer's "changes save automatically" sentence ran into the window scale label at the smallest window in German and French: it now gives way when the bar has no room (the tick stays and shows the sentence as a tooltip). Slider value boxes grow with the font scale, so "100%" is no longer cut at 1.3. The preview's Size & position button fits its text. English texts use one spelling throughout (colour, behaviour, centre, grey). The descriptions of the eight spell and item lists describe the tiles and the picker instead of typed IDs. The item bar's list accepts IDs separated by spaces again. German: two long labels shortened ("Buffs & Debuffs", "Übernehmen von"). The offline text measurer now uses the fonts' missing-glyph width for Cyrillic, which had produced false overlap reports in Russian.
- **Build loop turn 13** (10 Nov): every page and tab was rendered again after today's changes (98 views): no overlapping text and none outside the window. Description rows are anchored by their top corners. The spell list texts are translated in all nine other languages.
- **Simple view** (10 Nov, build loop turn 12): a Simple view button in the footer hides the fine-tuning settings on every page (offsets, layering, zoom, gaps, text formats, growth directions and the like), so each page shows the essentials. It is off by default. Search and the live preview still jump to a hidden setting and show it; Show all settings brings everything back.
- **Build loop turns 10 and 11** (10 Nov): a custom Cooldown Manager bar can be edited in its preview: right-click an icon to take it out, drag it onto another to reorder, click it to jump to the list (Undo takes each change back). The Data texts, Tooltip, Cooldown text and Mythic+ timer previews are hot spots to their size settings, so every remaining preview can be clicked and edge-dragged.
- **Search: highlighted words and keyboard** (10 Nov, build loop turn 9): the words you type are shown in the accent colour inside each result, the up and down arrows move through the results, and Enter opens the picked one (the first when none is picked).
- **Build loop turns 7 and 8** (10 Nov): Group Frames and Buffs and debuffs previews have hot spots (frame size, name and health text; icon size). No page has more than six tabs now, and a test keeps it so: Nameplates went from nine to six (health joined Plates, the two aura tabs are one, zones and game settings are one), Group Frames from eight to five (health and power are one tab, markers and auras joined Icons and auras, click casting is last), Unit Frames from seven to six (health and power are one tab). Every section and setting is still there, under the same section names.
- **Build loop turns 4 to 6** (10 Nov): the last three typed-ID fields have the picker (cast bar custom ticks, the unit frames' range spell, the combat text trigger spell, which stores the spell's name). A custom Cooldown Manager bar's preview shows the bar's own spells and items, and clicking it jumps to the list. The Cast Bars preview runs its casts live (still with Reduce motion or the interrupted state), and its icon, spell name and timer are hot spots to their settings.
- **Spell and item lists you can see** (10 Nov, build loop turn 3): lists that were a box of typed IDs are now a row of tiles with the real icon of each spell or item (name and full tooltip on hover). Right-click a tile to take it out, drag it onto another to reorder, and click the + tile to pick from your own spellbook (or the usable items in your bags) with a search box. The picker also shows the list as text, so names, item:ID, trinket1, talent conditions and pairs can still be typed. Used by the Cooldown Manager's custom bars (replaces the old picker row), aura glows, wanted auras and aura bars, and the Action Bars' item bar and ring.
- **Your own spells in the previews, and every part clickable** (10 Nov, owner): the samples in the live previews and the Test frames now wear the spells from your own action bars (icons, and the cast bar names the real spell) instead of stock art; with fewer than four spells on the bars the stock art stays. On the Nameplates and Unit Frames previews every part is a hot spot: clicking the name, health text, power text, portrait, raid marker, an aura, the cast bar or the class resource jumps to that part's settings, and dragging a part's edge sizes it where the page has a size setting. `docs/BUILD_LOOP.md` is the new standing brief: mission, the loop each session follows, the page checklist, the backlog.
- **Live preview only where it helps** (10 Nov, owner; the EllesmereUI rule): a preview now sits only on pages that style something drawn on screen: Action Bars, Unit Frames, Group Frames, Nameplates, Cast Bars, Auras & Cooldowns, Buffs and debuffs, Data texts, the Mythic+ timer, Tooltip, Combat text, Cooldown text and Encounters. It is gone from the 17 pages where it was decoration (Chat, Bags, Minimap, Damage Meter, Quests, Group Finder, Skins, Item level, Quality of life, AFK, PvP, Spell history, Automation, Movers, Bugs, Sim, General); those pages start with their settings. On the pages that keep it, tabs that change nothing on the sample (zones, game settings, sounds, behaviour, click casting, boss modules) hide it too.
- **Nameplate preview: one full plate** (10 Nov, owner): the Nameplates preview showed four small plates side by side. It now shows one plate, the kind picked in the scope bar (Enemy or Friendly), centred at its real size and drawn by the code that draws the real plates, with every part on it: name, health text, the cast bar filling live (icon, spell name, timer, interrupt mark), debuffs with stacks and timers, buffs, the raid marker, enemy forces and the class resource. The state buttons (low health, targeted, raid marker, quest mob, absorb) act on that plate. Clicking the health bar or the cast bar jumps to its settings. With Reduce motion on, the cast bar stands still.
- **GUI polish, step 4** (10 Nov): tooltips open beside the pointer (below and right of it, above it near the foot of the screen) instead of on top of the row they explain. Scroll bars are a 4 px rounded thumb in their own gutter: brighter while you point at the list, accent while dragged, and they can now be dragged or clicked to jump. Buttons ease into a clearer hover. Jumping to a setting (search, preview clicks) lands it just under the preview band instead of too far down.
- **GUI polish, step 3** (10 Nov, English first):
  - **Undo**: the footer has an Undo button that takes back the last change made in the settings window (up to 50 steps; a slider drag counts as one step). Its tooltip names the setting it will undo.
  - **A module that is off says so**: one banner at the top of its page ("Nameplates is off. Its settings are kept and apply as soon as you turn it on.") with a Turn on button, instead of a page of settings that seem to do nothing.
  - **Previews at real size**, as in EllesmereUI: small samples are no longer zoomed up; large ones still scale down to fit.
  - **Texture pickers** show the chosen texture as a small neutral swatch beside its name, instead of an orange bar under the whole label.
  - **Readable hints**: muted text (hints, captions) is brighter, so every text colour now reads at 4.5:1 or better on every surface; a test keeps it that way.
  - **Same idea, same range**: the duplicate scan now also lists settings that mean the same thing but move over different ranges; the nameplate cast bar's hold time (now up to 3 s) and the unit frames' aura distance (now up to 30) match their twins.
- **Live preview in the EllesmereUI layout** (8 Nov, owner): the preview is no longer a card inside the page that scrolls away. It is a fixed band across the whole content width between the editing toolbar and the settings, as in EllesmereUI: a faint dark wash with a hairline under it, no title, the real frame centred with 20 px of air above and below, and one muted line "Click a part of the preview to jump to its setting" under it, which goes away for good after the first such click. Vortex's extras stay in a slim row at the top of the band: the preview states (Low health, Targeted …) on the left, and Size & position, Show in world and fold on the right. Every sample is centred, however its preview lays it out.
- **Chips redesigned** (8 Nov, owner's screenshot): the element, filter and preview-state chips (Bar 1 … Item bar, Enemy / Friendly, Low health …) are smooth rounded segments drawn with crisp corner pieces instead of the stretched pill texture that looked jagged at small UI scales. Slightly taller (26 px) with clearer text: no shadow, white at 70 % idle, full white when picked; the picked chip has an accent-tinted fill and an accent border. Drag-to-reorder chips (Data Texts, bag categories) get the same rounded corners.
- **GUI polish, step 2** (8 Nov, English first):
  - **Editing toolbar:** the element chips (Bar 1…, Enemy / Friendly, Player / Target…) sit in one smooth glass toolbar: what you edit and the Shift hint on top, the chips on the left, and on the right "Copy settings from…" and an "Edit all" switch (no label stacked over the dropdown any more).
  - **Fonts / Textures / Glows pages** name each row by its section ("Nameplates › Cast bar · Bar texture"), so rows no longer look like duplicates.
  - **Performance budget:** a test fails when a settings page builds more than its frame budget, when opening a page again builds anything new (pages are reused), or when anything in the settings window runs an OnUpdate while idle. `/vortex dev perf` prints the memory and the game's per-frame CPU time of every loaded Vortex addon.
  - **Duplicate scan:** `tools/check_dupes.py` lists game options set from more than one page (none today) and the same idea set separately per frame family (unit frames, group frames, nameplates), for the unification review.
- **GUI polish, step 1: measured layout** (8 Nov, GUI polish plan): a layout lint now lays out every page and every tab of the settings window with the real font files and reports text that runs into other text, text cut off with "…" and text outside the window (`tools/smoke/layout_lint.py`, scenes from `VUI_SHOT_PAGES=ALL`); `tools/smoke/layout_matrix.sh` repeats it at other window sizes, font scales and languages, and `tools/smoke/contact_sheet.py` renders every page into contact sheets and before/after pictures. The first run found 492 overlaps; fixed:
  - **Tabs** are measured and never overlap: when they do not fit they tighten, then the rest go into a "More" menu, and the open tab always stays on the strip. Idle tabs are easier to read.
  - **Page header**: the summary has its own line under the title (full text in its tooltip) instead of wrapping into the breadcrumb and the buttons.
  - **Sidebar**: a closed group is one clean line (name, count, chevron); its page list is the tooltip, no longer wrapped lines running into the next group.
  - Bags › Categories grows with its chips; look cards keep their description to two lines and "Use this look" / "Duplicate" buttons fit their labels; the Mythic+ timer's best time no longer falls onto the chest timers; the Item Level preview's samples no longer overlap; a cast bar's spell name stops before its timer (nameplates included).
- **Settings window design v2 "Forge"** (7 Nov, owner's Forever screenshots): the settings window gets its own art, in the spirit of EllesmereUI's painted window backgrounds but made entirely by Vortex (`tools/media/gen_window_art.py`, files in `Media/Window/`): a graphite stone surface with the Vortex wings as a faint grey watermark behind the pages, a darker brushed rail behind the sidebar, an accent line under every page header that fades in and flares on the right, accent light rising from the bottom corners and slowly drifting embers (still with Reduce motion). Sections are smooth-cornered glass cards over the art with 12 px between them, and buttons, fields, dropdowns, checkboxes, slider boxes, the open tab, the sidebar's selected page and the Home banner all get smooth corners; switches are pills with a round knob, slider thumbs are round. Everything takes its colour from the theme, so class and custom accents light the window too. The content area is graphite, never pure black, and the Home banner is no longer a brown wash. General > Accessibility > Window art turns it off (plain graphite); it is separate from the old picture art kit, which stays off.
- **Fix: empty band above the settings on every page** (7 Nov): the live preview card was hidden at the top of every page (it counted as "scrolled away" at scroll 0), which left its empty space above the first section. It shows again and only hides once it really scrolls away.
- **Fix: "Arrange my UI" closed the installer and did nothing** (7 Nov): the button now opens Layout mode (Vortex's movers, or Blizzard's Edit Mode when the Layout module is off); in combat it says so and keeps the installer open; and when a module change needs a reload first, Layout mode opens by itself right after the reload.
- **Fix: Damage Meter errors on WoW Forever** (7 Nov, bug reports from Forever 1.60.1): the spec icon, class and "this is me" fields can be secret there; the meter no longer compares them (the icon goes to the texture untouched, a secret class or "me" counts as unknown) and a row with no name no longer breaks its tooltip.
- **Vortex colours** (7 Nov): Vortex now uses its own colours instead of EllesmereUI's. The default accent is Vortex ember (orange, `#FF7D0A`) instead of green, and the settings window, cards, inputs, dropdowns, buttons and checkboxes sit on neutral graphite surfaces (`#0E0E10`, `#161618`, `#1E1E22`) instead of warm brown. Sizes, spacing, borders and controls are unchanged. Controls now take their fill from the theme, so any accent or future palette repaints them live. Profiles on the old green default move to the new default once (migration step 9, also for imported profile strings); a class or custom accent you picked is kept.
- **Constitution 2.0.0** (7 Nov, owner): Principle I is now "EllesmereUI quality, Vortex colours, own code": EllesmereUI's sizes, spacing and polish stay the bar to meet or beat, but the colours are Vortex's (graphite surfaces, ember accent), never EllesmereUI's green or warm brown. Principle II's one theme is the Vortex tokens, and widgets take every colour from them.
- **Arena: dampening and range icons** (3 Nov, specs/029 and 014): the arena frames show "Dampening: N%" while a match runs, and each enemy can show a check mark in range and a red cross out of range (both, or just one), with size and place. sArena Reloaded's options are listed in specs/014; the ones sArena itself turns off on 12.x (dispel cooldowns, trinket sound and glow) are marked not possible on retail.
- **Pet happiness and target border colour** (3 Nov, specs/023-028): on Forever the pet frame shows a hunter pet's happiness (happy, content, unhappy). The "this is my target" border on any frame (boss, arena …) has its own colour. Target of target, focus, focus target, pet, party and boss are checked against EllesmereUI and Blizzard in specs/023-028.
- **Bugs: Vortex error sounds and a quiet time** (3 Nov, t230): four new original sounds (Error, Glitch, Fatal, Blip) in the Bugs sound picker, with a Test button. The sound waits for a set quiet time (default 10 seconds) with no new error, so a burst of errors makes one sound; combat mute and the Master channel still apply.
- **Player frame: when it shows, bar opacity, highlight colour** (3 Nov, specs/021): every Vortex unit frame can now be shown or hidden when solo, in a party, in a raid, while mounted and in a vehicle (the game switches it at once, also in combat; test frames always show). Health and power bars have their own opacity, and the mouse-over highlight has a colour and strength. All 235 EllesmereUI player options are checked in specs/021.
- **Bugs: BugSack in full, plus send, export and one-click upload** (3 Nov, specs/006): the viewer can open by itself on a new error (never in combat, at most every N seconds), the sound can be silent in combat and play on the master channel, the report text size is settable, and Alt+click on the minimap indicator clears the session. Send gives the listed reports to another Vortex user in game (they accept first; up to 50). Export selects every listed report with your Vortex version, build, locale and addon list for Ctrl+C or the app's .txt; Copy adds the same details. Upload, when off, asks once and turns sharing on.
- **Plan: one spec per plugin and feature** (3 Nov, t229): constitution 1.2.0 adds Principle VII, a mandatory per-feature checklist (every original option, basics, configuration, size/position/scale, colours/fonts/textures, live preview, Layout, profiles, live apply, retail and Forever, 10 locales, edge cases, unmentioned gaps against EllesmereUI and Blizzard's UI), also as `.specify/templates/feature-checklist-template.md`. specs/006–049 hold one spec, plan, tasks and checklist per plugin (13 plugins, the EllesmereUI umbrella) and per feature (each EllesmereUI module, and nine unit frames), and specs/INDEX.md lists them all with status and the build order.
- **Settings sections without boxes, and Quickdraw** (3 Nov, t228, specs/004 T012): settings pages follow EllesmereUI's measured layout: no box behind a section, its title 8 px over a 1 px line in a 40 px band, rows flush under it with only the alternating bands (no hairlines), no gap between sections, and one 45 px pad under the last row. Automation › Quickdraw: drop a spell or item on the button to make a character macro for it, pick any macro and press a key to bind it (saved to your bindings, out of combat).
- **Social page and a Resource bars shortcut** (3 Nov, specs/004 T010, T011): QoL › Social gathers the friends window, the friends and guild data texts and the group rules (auto-accept invites, decline duels, pet duels and guild invites, accept resurrection) that were spread over Skins, Data Texts and Automation; settings stay where they were saved. Home's quick actions get Resource bars, which opens Unit Frames on that section.
- **Previews without a box** (3 Nov, t228): following EllesmereUI, a preview no longer draws its own dark panel with the sample squeezed inside and clipped. The real frame is drawn straight on the preview card, the preview is as tall as what it shows (even 6 px above and below, up to 320 px, larger samples scale down) and nothing is cut off; the unit frame sits exactly centred and the scale note no longer counts as content. Gaps inside the preview card are 8 px. Unit frame parts were already 1 px apart (health, power, portrait).
- **Layout is the one way to move Vortex frames** (3 Nov, t227): Vortex's own frames (encounter bars and warnings, M+ timer, spell history, XP bar, data text panels) are no longer in Blizzard Edit Mode, only in Layout, at the spots they already had. The Layout page gets a searchable frame list grouped Vortex / Blizzard / added (pick one, Move it), layout profiles (spots follow the Edit Mode layout in use; copy another layout's spots here), twenty more of MoveAny's windows (macros, calendar, socketing, item upgrade, keystone, transmogrify, renown, crafting orders and more), and the window drag code now lives in Layout (Modules/Movers/Windows.lua) with the saved spots left where they were (specs/005 T002, T005, T007, T008).
- **Plan: plugin audit** (1 Nov, t227): docs/research/PLUGIN_AUDIT/ audits Vortex one plugin at a time against EllesmereUI, BugSack, SimulationCraft, MoveAny, BigWigs/LittleWigs, AutoQueue, Premade Groups Filter, MSBT, TrufiGCD, sArena Reloaded, Auctionator, idTip, Questie and RareScanner, with parity tables, overlaps, one frame-moving model, the 22 issues from the owner's screenshots and a priority order. The constitution (1.1.0) now states the goal: better than EllesmereUI, every plugin in full. The first spec, specs/003-gui-polish, covers the screenshot fixes. No code yet.
- **Plan: Spec Kit** (1 Nov, t223): the repo uses GitHub Spec Kit 1.2.5 (`.specify/`, with the Grok skills in `.grok/skills/`, PowerShell scripts). `.specify/memory/constitution.md` holds the standing rules. The first feature, `specs/001-settings-window/` (spec, plan, tasks and checklist), is build step 1 of the rebuild map: the settings window and its controls in the EllesmereUI look.
- **Plan: rebuild in the EllesmereUI look and structure** (1 Nov, t222): docs/research/ELLESMERE_REBUILD_MAP.md maps every EllesmereUI module, page, section and setting (1 830 rows, listed in docs/research/ellesmere_inventory/) to Vortex. It covers the new settings tree with simple and advanced options, the build order module by module, what is kept or merged, the saved-settings migration, libraries, Forever, the WindTools and idTip features Vortex lacks, MoveAny's window moving with Shift + wheel scale, a one-click sim of your equipped gear, and Premade Groups Filter's features. No code yet.
- **Plan: shared libraries audit** (1 Nov): docs/research/LIBRARIES.md lists every library bundled by the installed retail and Forever addons and by the reference copies in I:\ (EllesmereUI first), with version, licence found in the files and whether Vortex may bundle it, plus which ones to adopt. Nothing is added to the addon yet.
- **Plan: one theme with the EllesmereUI look** (1 Nov): the settings window, widgets, colours, borders and unit frames will follow EllesmereUI's look with one theme, and the separate accent, skin, preset, appearance and texture choices will be merged into it. The only extra is an optional vortex border around the Player and Target portraits. The measured values are in docs/research/AUDIT_T213.md.
- **Plan: the user's 24-point fix list** (1 Nov): every point, with its cause and files, is in docs/research/AUDIT_T213.md, with the order of work in the roadmap (broken behaviour first, then one settings system, then the GUI rework and its new style).
- **Paladin blessings** (1 Nov): Automation > Paladin blessings shows paladins a small window with you and your group and your blessing on each, its time left or Missing; click a row to target that member (NaowhForever's paladin blessings). Off by default.
- **Gear swap bar** (1 Nov): Automation > Gear swap bar puts a button for each equipment set (click to wear it, the worn one glows) and your two trinkets (click to use, with cooldowns) on a small movable bar (NaowhForever's gear and trinkets bar). Off by default.
- **Recipes to learn** (1 Nov): Automation > Recipes to learn lists the recipes of a profession you have not learned yet, from your last visit to its trainer, the ones you can learn now first with their cost (NaowhForever's professions).
- **Training planner** (1 Nov): Automation > Training planner remembers what your class trainer teaches each visit and shows what you can learn now with the total cost, then what comes next by level, per character (NaowhForever's training planner).
- **Dungeon journal on its own** (1 Nov): Encounters > Dungeon journal opens Vortex's dungeon and raid journal (every instance, bosses, loot, ability tree) without the game's Adventure Guide, so WoW Forever, which has none, gets a journal window too (NaowhForever's Forever journal).
- **Group item levels** (1 Nov): Damage Meter > Group item levels shows a small window with you and your group, highest item level first in class colours with the group average on top; members are inspected out of combat, one at a time (NaowhForever's group inspect window). Off by default; movable in Layout mode.
- **v11 game-frame art** (1 Nov): the v11 painted portrait frames (level, class and elite / rare / boss), power bar fills and per-power frames, class pips, cast bar and nameplate frames and data bar icons (clock, gold, bugs, fps, latency), all with mipmaps. General > Appearance: art version (v11, v10.3, v8.1 pieces only), portrait frames (automatic or plain ring) and power bar frame (current power or specialization). Any missing piece keeps the v8.1 art.
- **Wide vendor window** (1 Nov): Skins > Wide vendor window shows Vortex's vendor items in four columns, two pages side by side, so you page less (WindTools' extra merchant pages). Off by default; applies live.
- **Group finder: leader's realm** (1 Nov): a group's tooltip now shows the leader's realm when it is not yours, next to the leader's score and PvP rating (Tust_EUI's LFG region badge).
- **Combat text: triggers on your casts** (1 Nov): Triggers > When now has Your casts, so a spell you cast (by name) can show your own message with its colour, area and sound (MSBT's spell cast condition).
- **Combat text: name of your last cast** (1 Nov): an option adds the spell you cast just before to outgoing damage, heal and power lines, like "1 234 (Fireball)" (MSBT-style attribution worked out from your own casts; the game does not say which spell hit). Off by default.
- **Turn off Vortex UI** (1 Nov): About > Tools turns every Vortex UI addon off for this character with a second click and reloads to the game's own interface, switching back on any sound a boss fight muted; your settings stay for when you turn it on again.
- **Profiles per place** (1 Nov): Profiles > Places picks a profile for the open world, dungeons, raids, arenas and battlegrounds; it switches as you enter (after combat if you are fighting), wins over the specialization profile, and your profile from before comes back in a place without one (EllesmereUI's conditional overrides).
- **Boss mods: role options** (1 Nov): with the game's Hide abilities for other roles on, Vortex bars now also hide tank-only abilities for non-tanks, healer-only ones for non-healers and tank / healer ones for damage dealers, from the role in Vortex's boss data (BigWigs' role options). Your own choice for an ability always wins.
- **Settings window: flat black background** (31 Oct): the settings window is plain black again, with only the small Vortex UI By VortexQ8 fire logo in the middle. The vortex wings picture, its drifting ash and its bottom logo are no longer shown (the art files stay, so this can be undone).
- **Boss data for every expansion** (31 Oct, 2968391, t201): per-boss ability roles and emphasis for about 960 raid and dungeon bosses, gathered as facts from the public BigWigs / LittleWigs boss lists by a script the daily sync reruns; abilities they emphasise or count in are emphasised or counted in on Vortex's bars unless you chose otherwise.
- **Announce important casts** (31 Oct): Cast bars > Important casts > Announce puts casts the game marks important on the Encounters warning banner, once per cast (LittleWigs-style trash warnings, no extra module).
- **Boss mod bars, own sections** (31 Oct, cd2a305, t202): emphasised bars and pull / break bars each have their own size, stack, texture, colour, border and fonts, and their own anchor in Layout mode (pull / break: Own anchor). The live preview shows messages, bars, emphasised bars and pull / break bars as separate parts; click one to jump to its settings.
- **Journal reader shared** (31 Oct, a945e2b): the journal window and the boss modules now read the Encounter Journal through one core reader (no duplicate code).
- **Encounters: boss modules** (31 Oct, ea85372, BigWigs / LittleWigs parity step 1): Encounters > Boss modules lists every raid and dungeon of every expansion from the game's journal; pick a boss and set each ability to emphasise, sound, count in or hide on the bars. Structured data file for daily ability updates.
- **Rare alert: loot marks** (31 Oct, 794d6e1): rares you loot remember their collectible drops (mounts, pets, toys, appearances) account-wide; the toast then says how many you still miss.
- **Nameplates: simpler minor enemies** (31 Oct, 3ac841e): weak trash (the game's minor class) gets smaller, dimmer plates so the mobs that matter stand out; size and opacity sliders, on by default.
- **CVar editor** (31 Oct, dfbef35): Automation > CVar editor: type any console variable's name, see and change its value, or put the game's default back; out of combat, no console.
- **Quiet mode: instance list and boss fight sound** (31 Oct, review 32, BigWigs BossBlock parity): Where to hide gains Only listed instances, with Add this instance and Remove from the list buttons; Quality of Life can mute music, ambience, sound effects and error speech from a boss pull to the kill or wipe. Only channels that were on are turned off, they are written to a ledger first, and a fight cut short by a disconnect or crash is put right at the next login.
- **Resource bars review** (31 Oct, review 31, EllesmereUI parity): a spark on each fill, an optional gradient, damage and heal absorbs on the health row, a power threshold colour (the bar lights up from a chosen percent, also in combat), and show rules (always, in combat, with a hostile target, either, in a group, in instances; hide while mounted) that fade the block to a chosen opacity.
- **Reminders review** (31 Oct, review 30, EllesmereUI parity): reminder icons are clickable: a left click casts the missing buff or uses the best flask, food, rune or oil from your bags (oil goes on the main hand), and the icon shows that item and its count; a right click hides a reminder until you change zone; class buffs (rogue poisons, shaman shields, Holy paladin Beacon on the tank); glow and name options; the tooltip says what a click does.
- **Minimap review** (31 Oct, review 29, EllesmereUI / ElvUI parity): an info line (frame rate, latency) whose tooltip lists the Great Vault and saved lockouts (also on the clock's tooltip), difficulty as text (N / H / M / M+12 / LFR with raid size), a Great Vault button, right-click tracking menu and middle-click calendar (work with those buttons hidden), fade in combat or while mounted, zone text and coordinates on mouse-over only.
- **Encounters review** (31 Oct, review 28, BigWigs parity): Move emphasised bars (their own bigger stack with its own place), bar direction (drain or fill), a spark on each bar, the voice counts abilities in (spellID=count, or every emphasised one), banner lines (1-5) and a red screen-edge flash on critical warnings.
- **Layout mode for every Vortex frame** (31 Oct, review 28): the encounter bars and warnings, Mythic+ timer, spell history, XP bar and data text panels were only in Blizzard's Edit Mode; they now also have a Layout mode box with the same saved place (plus scale and opacity), and the encounter frames show samples while you move them.
- **Quiet mode for instances** (31 Oct, BigWigs BossBlock idea): Quality of Life > Hide boss emotes (boss emotes and whispers stay in chat; raid warnings stay), and Where to hide (everywhere, dungeons and raids, raids only) for talking heads, zone text, the boss banner and boss emotes.
- **Gold ledger** (31 Oct, EllesmereUI idea): the gold tooltip shows what this character earned and spent this session and its net change today (green / red); Data Texts > Gold can forget a deleted or transferred character.
- **Combat text: per-event always sticky, message and icon** (31 Oct, MSBT parity): each event's cog now has Always sticky, Show the icon, Font (one of the six combat faces) and Message (%a = the number, for example (%a) or +%a; %s = the word on lines without one); the MSBT import also takes always sticky and %a messages.
- **Layout mode: hide a frame, a scale per window** (31 Oct, MoveAny level): the cog popup on a Layout mode box has Hide this frame (faded out, kept hidden when the game sets its opacity, shown with a (hidden) label while unlocked so you can bring it back); Movers > Blizzard windows gives each window its own scale on top of the shared one.
- **Announcements** (31 Oct, WindTools idea): Automation > Announcements tells your group your new keystone after a run, that an instance reset worked, and your own thank-you after a key; each off by default.
- **Rare alert: killed and seen today** (31 Oct, 2711acd): the toast says when you already killed or saw that rare today on this character; the list clears at the daily reset.
- **Layout mode: any frame** (31 Oct, 0ecfd2a): Movers > Any frame adds any named frame by clicking it on screen or typing its name; it then moves, scales and fades like the built-in entries, per profile.
- **Combat text: import from MikScrollingBattleText** (31 Oct, 6b6732b): one button on the Triggers tab copies MSBT's area styles, directions, alignment and height, event colours, areas and on/off, and its ability substitutions; MSBT is only read.
- **Combat text: your own triggers** (31 Oct, 1b81f2b): on the Triggers tab, show your message (%s = the name) with a colour, area and sound when you gain or lose a named aura or a reactive spell lights up; all in the GUI.
- **Combat text: money and experience notifications** (31 Oct, 343cb59): money gained (off by default, as Loot feed already shows it) and experience gained in the notification area, each with its own colour, size, area and sound.
- **Macro editor** (31 Oct, e9df41f): Automation > Macro editor: account and character macros, name, icon picker, body with a live character count, a conditionals helper that inserts at the cursor, New / Save / Delete / Pick up; never in combat, no /macro needed.
- **Combat text: substitutions** (31 Oct, 60a33fe): rename or shorten spell, aura and miss words before they are drawn ("from = to; ..."), MSBT style; amounts are never touched.
- **Combat text: combat font pick** (31 Oct, 6502bc8): Vortex Font Bold (default), Bebas Neue, Oswald, Russo One, Black Ops One or Grenze Black, applied live.
- **Combat text: no double text** (31 Oct, 6a71fb6): while the scroll is on, the game's own text over your character is hidden (it still feeds the scroll) and returns when the scroll or the switch is off.
- **Combat text: an icon on every line** (31 Oct, cfb8ed8): lines without a spell icon (incoming hits, misses, honor, reputation, power) get a Vortex glyph in the line colour on the area's left or right icon side; switch under Combat text.
- **Combat text: MSBT styles on built-in animations** (31 Oct, 3aac2fb): horizontal and pow join straight, parabola, angled and static; every line now moves with the game's own animations (no per-frame Lua), merged hits restart their flight.
- **Combat text: your own scroll areas** (31 Oct, e3473f7): add, name, rename and remove areas and route any event to them; every area, on or off, is always shown and draggable (with snapping) in Layout mode.
- **Gamepad** (31 Oct, f802454, d0d2ab2): Automation > Gamepad: controller support switch and camera turn and tilt speed, no console needed.
- **Party mode** (31 Oct, 935031c, 4130082): edge lights with a start/stop button; celebrations on boss kills, finished keys and level ups; sound, length and strength; a session you start is never ended by a trigger.
- **Loadouts** (31 Oct, 363cc17): per spec, a talent loadout and equipment set for raid, dungeon, arena, battleground and open world; offered (or applied) when you enter, plus an apply-now button.
- **Loot council** (31 Oct, 4082ba5): this session's boss drops and who got them; Want tells the group with your equipped item level in that slot; auto-open and raids-only switches.
- **What's new and full changelog** (31 Oct, 126e7cb): About > Full changelog lists every version; the popup has a Full changelog button and can be switched off.
- **Upgrade calculator** (31 Oct, 78d720c): crests per track and in total, average item level gain, cost and item-level-per-step sliders, refreshes when gear changes.
- **Macros from the GUI** (31 Oct, 09d76c9): Pick up buttons for each VUI macro and a Macro window button.
- **Everything in the GUI** (31 Oct, 7889c9f, 323fdf5): every former slash feature has a control (About > Tools: Layout mode, setup wizard, What's new, game AddOns settings, diagnostics, reset window, debug; Bugs test error; arena surrender; waypoint box); the settings window opens from the Esc menu, the minimap icon and the AddOns list on both clients; no text tells you to type a command.
- **Quickdraw** (30 Oct, f9b36d3): quick ring hold-and-release mode, open at the cursor, v9 ring art.
- **Data texts v9.1 art** (30 Oct, 214e405): ember strip, feather caps (kept on screen), dividers, Time / Gold / Bugs icons; Time (12/24 h, local/server), Gold and Bugs sections at the top of the page; the bug count updates live.
- **Movement alert** (30 Oct, 487f657): your class movement spell's cooldown as a movable icon.
- **Auto combat logging** (30 Oct, d45461f): turns combat logging on in Mythic+, raids and dungeons (your pick) and off when you leave; never stops a log you started.
- **Minimap button bin as a bar** (30 Oct, d3310d8): flyout or a bar under the minimap.
- **Mythic+ timer art** (30 Oct, 282a04a): v9 bar, chest marks, skull, affix and forces art; clock position.
- **Aura reminders and aura bars** (30 Oct, a888acd): custom reminders by class or role, group buffs, banner style; aura bars for the auras you pick.
- **Cooldown Manager** (30 Oct, 200014e): spell picker, bar display for custom bars, cooldown icon art.
- **Vortex art kits v7.1, v8.1 and v9.1** (30 Oct, e072648, 83231bc, 0ce5b9d): background, logo, meter art, vortex-wings default look (portrait rings, action/stance/cast borders, resource gems, nameplates, party/raid), v9.1 portraits, compact boss ring, gold-coin greed roll; Grenze Black and Metamorphous fonts (OFL).
- **Ember Bevel chrome** (30 Oct, f18a001, 33f5b93, b68f9af): 76 icons and 28 window medallions in four states and themes (ember, frost, fel, arcane).
- **Group frame aura indicators** (30 Oct, 8f33ac8): six placeable indicators per profile.
- **Resource bars** (30 Oct, ee3b916): row order, power ticks, colour modes, smooth fill.

### Fixed
- **Buffs links to buff reminders; empty previews explain themselves** (3 Nov, specs/004 T001, T005–T007, T009): Buffs has a new "Buff reminders" row that opens the Cooldown Manager Reminders tab, where missing flask, food, rune, oil, pet, healthstone and class or raid buff icons are set up (click an icon to use the item or cast the buff). A preview panel that has nothing to draw now says so and suggests Test frames, instead of staying blank, and notes it for Diagnostics. The audit was corrected: reminders and the "Cooldown Manager" name already existed.
- **Home, sidebar, About, Movers and previews polish** (3 Nov, specs/003 T002, T003, T007, T010): on Home the vortex emblem sits in the top-right corner of the welcome card, so its glow no longer covers "Open Edit Mode". The "This week" squares show earned (accent), open (grey) and no-data (faint) slots instead of blank squares, and the page leaves room under the last card. In the sidebar a closed group lists its pages on up to two lines instead of cutting them off, and a module that is off has a clearly dimmer dot. The footer no longer prints the pixel-perfect scale; it is in the window-scale tooltip. About shows the full CurseForge, Wago and GitHub addresses. In unlock mode, big boxes (combat text areas, banners) get a faint fill and their name at the top edge, so overlapping boxes no longer stack names in one spot, and the toolbar is wider. The QoL preview shows the whole "+ Combat" word, and the AFK preview shows your own character instead of a grey circle.
- **Settings pages: no Reload badges, nothing cut or covered** (3 Nov, specs/003 T001, T004, T006, T009): the orange "Reload" badges are gone from rows at rest. The few switches that hand whole Blizzard frames over (Buffs, Cast Bars, Group Frames "drawn by" and similar) say so in their tooltip, and only after you change one does a "Reload needed" button appear beside its name. Page summaries in the header wrap to two lines instead of being cut off. Long help lines (Unit Frames tags) take the height they need, so they no longer run over the rows below, and status lines refresh when the page is shown again. Pages leave more room under the last section, so nothing sits under the footer. Row tooltips open beside the setting name instead of over the rows above.
- **Blank sound pickers, BigWigs "not loaded", greyed crits** (3 Nov, specs/003 T005, T008): every sound picker now starts with "None (silent)", so a setting with no sound (PvP queue pop, Combat Text crit sound) shows that instead of an empty box. Encounters > BigWigs retries the bar style each time the page opens and, when BigWigs is installed but not loaded yet (it loads in raids and dungeons), says so instead of "not loaded". The Combat Text crits tab explains it is greyed because Vortex scroll areas are off. Slider number boxes show the start of their value, so "150%" no longer appears as "0%".
- **Profiles in three tabs** (1 Nov, specs/002 T008): the Profiles page now has Profile (the active profile, new, copy, delete, looks), Automatic (which profile each character, specialization and place loads) and Share (export and import) tabs. Its looks button opens General › Looks.
- **General › Looks and the Vortex group order** (1 Nov, specs/002 T005–T007): the three looks, Undo and the setup buttons from the Presets page are now General's Looks tab (Home's Presets button opens it), and the Presets page is gone from the sidebar. General keeps Display (scale, spec icons), Looks and Behaviour (minimap button, sound, accessibility). The Vortex group reads General, Colors, Fonts, Textures, Glows, Sounds, Profiles, Layout, Plugins, Bugs, Diagnostics, About. Every setting is still found and counted once. The Glows check allows Forever's four glow settings (retail has five).
- **Vortex › Colors, Fonts, Textures and Glows** (1 Nov, specs/002 T002–T004): the accent and the class, power and dispel colours moved from General to a new Colors page. Fonts now starts with the global font settings (UI and unit font, size, outline, Expressway, Blizzard fonts) and Textures with the global bar texture, above the per-module rows. A new Glows page lists every module's glow setting with an arrow to its module. They are the same saved settings as before, so profiles and presets are unchanged.
- **Plan: global pages** (1 Nov, specs/002): the Spec Kit spec, plan and tasks for build step 2, the Colors, Fonts, Textures and Glows pages, General with the looks, and the Vortex group order. Settings on a global page can now belong to another module and still save, reset and count there.
- **Sync to all** (1 Nov, specs/001 T014): a setting shared by several frames can carry a ⇄ button that copies its value to all of them, like the element pages' apply-to-all (EllesmereUI's sync icon).
- **No OnUpdate in the settings window** (1 Nov, specs/001 T015): dragging chips and the combat text preview now run on C_Timer tickers, and a smoke test keeps OnUpdate out of the widgets, window and previews.
- **Advanced settings behind the cog** (1 Nov, specs/001 T013): any settings row can now be marked advanced, and it then moves behind the cog of the setting above it, so pages show the main settings and the details are one click away (EllesmereUI's cog). Search and the settings counts still find every setting. Modules start using it in step 2.
- **Settings pages as EllesmereUI sections** (1 Nov, specs/001 T012): a settings page is now one column of sections with dim white capital titles. Settings sit two to a line (two 350 wide halves, 42 apart) when there is room, every line is at least 50 high, and lines alternate a faint dark band (0.1 / 0.2) so long pages are easy to follow. Home keeps its columns.
- **Footer without "reload to apply"** (1 Nov, specs/001 T011): the footer keeps the profile, Layout mode, Test frames and window scale, and no longer shows a Reload UI button or a "reload the UI to apply" status, and setting tooltips no longer say "Takes effect after /reload". The three texts are gone from every language, with the old sidebar group names.
- **Page tabs in the header** (1 Nov, specs/001 T010): a page's sub-pages are now tabs along the bottom of its header (a 40 high bar, the open tab white with an accent underline) instead of rows under it in the sidebar. The tab you last opened on each page opens again.
- **Sidebar in EllesmereUI's order** (1 Nov, specs/001 T009): the settings sidebar now has five groups, Home, Core (bars, nameplates, unit frames, auras, cooldowns, cast bars, group frames, encounters, PvP), Quality of Life (quality, automation, AFK, combat text, data bars, item level, sim), UI Reskin (skins, tooltip, group finder, meters, Mythic+, quests, minimap, chat, bags) and Vortex (general, fonts, textures, sounds, profiles, presets, layout, plugins, bugs, about). The old sub-headings are gone. Settings are not changed.
- **Settings window in EllesmereUI proportions** (1 Nov, specs/001 T008): the window opens at 1300 × 946 (scaled down to fit smaller screens), with a 295 wide sidebar, a 138 high brand and search head, an 82 high footer and 45 of padding around the page content.
- **Colour swatches, segmented choices and tabs in the EllesmereUI look** (1 Nov, specs/001 T007):
  - Colour swatches fill their box inside a thin white border.
  - Segmented choices show the picked one in flat accent and the rest in button grey.
  - Page tabs drop their fills: the open tab is white with a thin accent underline, and the others are dim until you point at them.
- **Dropdowns in the EllesmereUI look** (1 Nov, specs/001 T005): the box is flat warm grey with a faint white border and soft white text, and both brighten on hover or while open. The list has taller rows, shows up to 7 at a time with a thin 4 px scroll bar, and marks the hovered and chosen rows with a faint white band instead of the accent.
- **Checkbox in the EllesmereUI look** (1 Nov, specs/001 T003): a new 18 px checkbox for the settings. It is a warm dark box with a faint border, and when ticked it fills with an accent square. It will appear in the advanced (cog) rows.
- **Sliders and buttons in the EllesmereUI look** (1 Nov, specs/001 T004, T006): sliders have a flat thin track, an accent fill, a square accent handle and a small dark value box. Dragging follows the mouse on a timer instead of a per-frame script. Buttons are flat warm-grey with a faint white border and soft white text that brighten on hover; main buttons are filled with the accent. The picture art is gone from both.
- **Switches in the EllesmereUI look** (1 Nov, specs/001 T001–T002): every on/off switch in the settings is now EllesmereUI's flat 40 × 20 switch with a square knob. It is grey with a dim knob when off, and the accent colour with a white knob when on. It slides and blends in under a tenth of a second (instantly with reduced motion), with no picture art. All of EllesmereUI's measured control sizes and alphas now sit in one table that the next controls will use.
- **One theme** (1 Nov, t213 #5): Vortex now has one look, EllesmereUI's: warm near-black surfaces, faint white borders and white text, and one accent colour (EllesmereUI green by default, your class colour, or a colour you pick). The Ember, Frost, Fel and Arcane accents, the picture art kit, the bevel chrome icons and the global border, shadow, glow and window opacity settings are gone from General, so nothing fights the theme any more. Your saved profiles are moved over once: those settings go back to the theme's values, and your fonts, scale and a custom or class accent are kept.
- **Group and raid frames stay on screen** (1 Nov): no size, spacing or growth setting can push the party or raid frames off the screen any more. A new Group numbers option (on by default) shows "Group 1", "Group 2" and so on above each raid group.
- **Talent node borders** (1 Nov): round and octagonal talent nodes no longer get a square border; their own edge is tinted in the theme colour (accent when the node has points).
- **Frame positions kept after /reload** (1 Nov): frames you placed in Layout mode no longer jump back to their default spots when the game re-applies its Edit Mode layout after a login or /reload.
- **No more odd icons** (1 Nov): the settings window no longer switches to the game's spell icons after a diagnostics run, and Tools > Diagnostics no longer has the icon source picker. Vortex's own icons are always used.
- **Bug upload explains itself** (1 Nov): Upload in the Bugs window now tells you whether sending is on, how many reports are ready, and that the Vortex Uploader app sends them after /reload or logout and shows whether they were sent.
- **Borders drawn in code** (1 Nov): every box, dialog and group in the settings window now has a clean 1 px border in the theme's border colour instead of a picture frame. It changes with your colours and its corners fit any size. Tooltips lost their inner picture frame; their border sits on the edge.
- **Micro menu and bag bar keep their skin after /reload** (1 Nov): Vortex now skins them again after the game lays them out, so the Blizzard art no longer comes back.
- **Moving spells on the action bars** (1 Nov): dragging a spell to another slot no longer makes the bars flicker, and bars that hide empty slots now show them while you drag, so you can drop it anywhere.
- **AFK preview closes with the mouse** (1 Nov): the AFK screen's Preview now closes as soon as you move the mouse or click, and a click also closes the real AFK screen.
- **Settings window moves from its top** (1 Nov): you can now drag the window by its whole top border and by the page title band, not only by the logo; it stays where you leave it.
- **Action bars preview no longer shrinks** (1 Nov): opening the Action bars tab again kept making the live preview smaller; the bars now fit the preview once and stay that size.
- **Screen review fixes** (1 Nov): the bug counter says "1 bug" for one, the game menu's NEW label no longer covers the Options text, and the tooltip frame art no longer covers the tooltip's first line.
- **Quest arrow with a map pin** (1 Nov): the waypoint arrow no longer errors ("attempt to call a nil value", Arrow.lua) when you have a map pin placed; it reads the pin's position directly.
- **Live errors** (1 Nov): the quest progress sounds and the Vortex quest log no longer error in zones with many quests ("base out of range", the quest count's second value was read as a number base), and changing a Skins setting no longer errors on a window piece this game build does not have (Skin restore).
- **Settings text fits** (31 Oct, t204 screenshot review): the version badge in the sidebar drops its build suffix when it would run past the rail (full version in its tooltip); a row's Reload badge no longer sits on top of a long label; labels of rows with a description take a second line before they are cut (Fonts and Textures cards); the This week card keeps the Mythic+ rating column clear of the vault rows and wraps a long runs line; menu arrows in texts are plain '>' in every locale (the Vortex font had no arrow glyph, it showed a box); dropdowns with nothing chosen read None instead of an empty box and show a cut-off choice in full on hover; red buttons (Clear all reports) are readable: dark with red text, solid red with white text on hover.
- **Self-test on WoW Forever** (31 Oct): the review 28 Layout mode check no longer expects a Mythic+ timer box on Forever (it has no Mythic+, so that box is never made there) and checks that it really is absent.
- **Combat text: crit size with sticky crits** (31 Oct): the Crit size slider was greyed out for the sticky crit style although sticky crits use it; it is now live for sticky and grow.
- **Combat state and Combat alert** (31 Oct): both switches now name the other, so the two "entering / leaving combat" messages are not shown twice by accident.
- **Code review fixes** (30 Oct, 80aef95, 6ae60cf, cfce46c, 728cdee, c7c1413, 887fadd, 180e254, 44b185a, 0b7f321, fd50673, f7582fc, c59e539): secret numbers in "full" format, plugin dependency loading, event registration failures, third-party plugin keys, IsSecret fallback, PvP timers on C_Timer, plugin API 1.2 docs, mover queueing, sample plugin TOC, Forever TOC docs.
- **QA fixes** (30 Oct, 0ce5b9d, e559187, 7be2326): undressed art stays hidden, no new holders on secure frames in combat, waypoints turn on and off live, a Russian profile import crash.
- **Settings and spec icons** (30 Oct, 67332c2, a07b0b2, 248ea30, a43f3da): even ring strokes, whole-pixel columns, preview scrolls away unless kept, damage meter value fade.

### Docs
- **Plan: specs 004 and 005** (3 Nov): specs/004-eui-parity-plus (live previews on every frame page, buff reminders, Cooldown Manager naming, a Social page, a data bar that fits, Quickdraw) and specs/005-layout-model (Edit Mode owns its frames, Vortex Layout owns everything else, every Move button opens Layout, Skins window moving merges into it) each have a spec, plan and tasks. Not built yet.
- **Coverage and parity** (31 Oct, 55c2ebd): FEATURE_COVERAGE refreshed for every studied addon, combat text review against the real code, duplicate checks before building.

## 2.0.0-beta1

### New
- **Spec icon styles** (t163): 15 looks for every spec icon Vortex draws (damage meter, arena frames, group finder
  applicants): Blizzard, zoomed, bordered, class outline, round, round with ring, hexagon, diamond, shield, octagon,
  squircle, glossy 3D, ember frame, monochrome, class tint. Pick one in General (live gallery) or per meter.
- **Damage meter, round 3** (t163): item level per player (after the name or in the tooltip; read from the game's inspect
  data out of combat), a standalone big fight timer (movable, combat-only option), name and value text offsets, icon
  borders (theme or class colour) and header colours (accent, class, custom or none, with a fill strength).
- **Plugins** (t163): every optional system (25 of them: bars, frames, nameplates, skins, meter, chat, bags ...) is now its own
  load-on-demand addon folder, `Vortex_UI_<System>`, loaded only while it is on. New Vortex > Plugins page: state
  (Loaded / Off / Not installed / Needs reload), memory, switches, Enable all and Minimal. A plugin turned on loads
  live (systems that take over Blizzard frames at login ask for a reload); off is live too, and its code leaves memory
  at the next reload. Install every folder in the zip; a missing one simply shows as Not installed.
- **Public plugin API** (t162): global read-only `VortexUI` table, versioned (API 1.0) — register plugins with
  settings pages, Layout-mode movers, theme/font access, events and after-combat queueing. Guide and a sample
  plugin in docs/PLUGIN_API.md and docs/samples/Vortex_UI_Hello.
- **Vortex damage meter** (both clients, t158): Vortex's own meter windows, read from Blizzard's damage meter data
  (C_DamageMeter, the same source EllesmereUI uses), replacing Blizzard's window while on. Up to three windows, each
  a Layout-mode mover with its own mode (damage, DPS, healing, HPS, absorbs, interrupts, dispels, deaths, damage
  taken, avoidable, enemy) and segment (current, overall, any recorded fight); a click on a player opens their
  spells. Rank, spec icon, class colour, your row outlined, fight clock, out-of-combat fade, visibility rules; every
  setting live. Combat values stay secret and only reach the bars and text. Damage Meter > Meter
  (docs/DAMAGE_METER.md). The plugin now also switches on and off without a reload.
- **Damage meter, round 2** (t160): per-target lists (shift-click), compare two players (ctrl-click two), death recap
  tooltips, top-spell tooltips, report to chat, a per-fight graph, role filters, pin yourself, role presets, window
  lock, keybinds (show / hide, reset), four number formats, bar colour class / accent / custom with opacity and
  background, class-coloured text, header height, and the settings preview now draws the real meter rows.
- **Map reveal** (WoW Forever): zone maps also show the parts you have not explored yet, tinted in the accent colour
  (switch and opacity on Minimap > World map). The pieces are the client's own map overlays, generated from its
  WorldMapOverlay tables by tools/mapreveal/build.py; explored parts stay Blizzard's.
- **Event tracker** (both clients): a new Data Texts segment, Events, counts the world events running on your
  continent and today's holidays; its tooltip lists each one with its zone and time left (soonest first) and a click
  opens the world map on the next one. All from the game's own event markers and calendar, no shipped schedules.
  Data Texts > Events.
- **Drag the live preview** to size and place a module: grips in the preview's corner resize (width / height, or
  size / scale) and move (X / Y); highlighted parts also take edge drags (right = width, bottom = height, corner =
  both) and body drags. Values go through the same rows as the sliders: live, clamped, snapped, multi-select aware.
  Works on every module page whose settings have a size (20 of 30 previews; the rest have no size settings).
- **Settings navigation**: compact grouped list with section icons and page counts, hairline section headings, and
  a segmented tab strip with an icon per tab.
- **Share strings v2**: export the whole profile or picked modules with a title; the string carries author, client,
  version, date and a checksum, plus a short code (PX-XXXX-XXXX) that names it on vq8s.com/phoenix/profiles. Import shows
  each module with its change count and the first changed settings (old > new), then Merge or Replace the picked modules,
  or import as a new profile. Old !VUI1! strings still import.
- **New Vortex emblem** (Flame Crest) on the addon list, compartment, minimap, Game Menu, settings, installer and
  AFK screen, with a breathing glow and rising embers (General > Emblem effects; never in combat, no OnUpdate).
- **Installer** (both clients): one window with nine steps (welcome, look, UI scale, accent, action bars, unit
  frames, chat, windows, finish), a step rail, a live preview, Back / Next / Skip. Choices apply at once; a module
  that only switches at load makes Finish reload once. Replaces the three-popup wizard; reopen with /vortex install.
- **Junk window** (both clients): at a vendor a Vortex window lists your grey items with real icons and value;
  Sell all, or click a row to sell it; away from a vendor two clicks on a row destroy it. Automation > Junk.
- **Fishing helper** (both clients): effects volume up, auto loot on and (optionally) music and ambience muted while
  you fish; everything goes back when the cast ends. Automation > Fishing.
- **Simplified stats** (WoW Forever): the Vortex Character window lists the five attributes, armour, attack power,
  spell power, healing, hit, crits, dodge, parry and block instead of retail's haste / mastery / versatility.
- **Vortex inspect window** (both clients, on by default): name in class colour, level, specialization, guild and
  average item level, and every gear slot as a card (real icon in its quality frame, item level, enchanted and gem
  marks) around the player's model; shift-click links, ctrl-click previews. The arrow opens Blizzard's window (talents,
  PvP) for that visit. Skins > Vortex inspect window off: Blizzard's window, restyled; applies live.
- **Zone levels on the world map** (both clients, on by default): on a continent map each zone shows its name and
  level range at its middle, the range coloured by how hard it is for you; the levels come from the game, the labels
  stay a fixed size when you zoom. Minimap > Zone levels on the world map; applies live.
- **Loot feed** (both clients, off by default): a short-lived stack of Vortex item cards for what you gain:
  looted, received and crafted items (real icon in its quality frame, count, item level and slot, how many you carry),
  money (outside vendors, mail, trade and the auction house) and currencies; the same thing again adds to its card.
  Read from your own loot lines with the client's localized formats (secret lines are skipped). Quality of Life >
  Loot feed: lowest quality, seconds, rows, width, grow up or down; movable in Layout mode.
- **Auto summon pet** (both clients, off by default): when the game takes your companion away (loading screen,
  death, flight, vehicle) Vortex summons a random favourite or your last pet a moment later. A pet you put away
  yourself stays away until you summon one; never in combat, instances, pet battles, while mounted, stealthed or
  casting. Automation > Companion pet.
- **Flight timer** (both clients): while you ride a flight path a Vortex bar shows the destination, a progress fill
  in the accent colour and the time left, with a Land button. Vortex learns each route's time from your own landed
  flights (account-wide); routes not flown yet are estimated from their length and a speed learned from your flights
  (shown with a ~). The flight map's node tooltips show the same time. A reload mid-flight keeps the bar. Quality of
  Life > Travel; movable in Layout mode (it shows a sample there).
- **Vortex quest window**: Vortex's own window for all four quest pages: the NPC's quest list (in progress first),
  offers with every reward (items and currencies with their real icons in quality frames, spells, gold, experience,
  honor, title, renown), what you still need, and turn-in with reward cards to pick (the best vendor value carries
  the Quests page's coin; a quest that costs gold asks for a second click). PvP-flagged offers keep Blizzard's window.
  Skins > Vortex quest window off brings back Blizzard's, live.
- **Vortex gossip window**: Vortex's own NPC dialog: portrait (optional), greeting text that scrolls when long, then
  Available quests, Quests in progress (ready ones marked) and Options, each with the game's own icon; Goodbye. Opens
  on Blizzard's spot or its own place. Skins > Vortex gossip window off brings back Blizzard's dialog, live.
- **Vortex loot window**: Vortex's own loot window stands in for Blizzard's (also in combat): each item's real icon
  framed in its quality colour, item level and slot for gear, quest tags, locked slots marked, gold first and best
  quality next (or as dropped), Loot all. It opens where Blizzard's would (your Edit Mode spot or under the mouse) or
  at its own place. Skins > Vortex loot window off brings back Blizzard's loot window, live.
- **Tabs on General and Skins**: General is split into Appearance (theme, scale, borders), Text, Colours and
  Behaviour (launcher, sound, accessibility); Skins into Blizzard windows, Appearance and Behaviour (moving windows).
- **PvP scoreboard skin**: the battleground / arena scoreboard and match results in the Vortex look (dense table,
  team-coloured rows, your row in the accent, Vortex Leave / Requeue); Skins > PvP scoreboard, live.
- **Diminishing returns in stat tooltips**: crit, haste, mastery, versatility, leech, avoidance and speed tooltips on
  the character sheet show what diminishing returns cost and what the next 100 rating adds (Item Level page).
- **Teleport prompt**: joining a premade group for a dungeon whose teleport you know offers it in a small popup with
  a secure spell button (Group Finder page).
- **Process items** (retail): a Process chip on the bags (and a button on the Vortex bag window) lists what you can
  disenchant, mill, prospect or unlock; one click on an item casts the spell on it (secure buttons of ours).
- **VUI Mount rules**: name a flyer, a ground mount and a swimmer and the smart mount macro picks by place.
- **Quest progress**: sounds when an objective is done and when a quest is ready to turn in; optional party-chat steps.
- Fixed: a saved scale of 0, a negative number or NaN can no longer reach `SetScale` (data texts, movers, bags,
  extra buttons, minimap button bin); a quick ring item entry without an item ID no longer errors.
- **Unit Frames II, arena and resource bars** (plan v2 stage S18).
  - *Arena frames* (retail, off by default): 9 layout presets (Vortex, mirrored, compact, tall, wide, slim, class
    portrait, gladiator, cropped icons) that set size, power height, portrait, mirroring and icon crop; 2–5 Test
    frames. Diminishing returns come from the game itself: Vortex takes Blizzard's own DR tray for each foe
    (`SpellDiminishStatusTray`, fed by the secret `UNIT_SPELL_DIMINISH_CATEGORY_STATE_UPDATED`) onto its frame and
    restyles it (size, spacing, zoom, border, countdown text, red immune edge, *only what I can apply*). The PvP
    trinket comes from the game's `CcRemoverFrame` the same way; racials (14 races) show with a cooldown on seen casts.
    Class icon with crowd-control / big-defensive / important auras over it and a coloured glow; healer badge, focus
    mark, targeted-by pips; unseen-foe opacity, an optional range spell; left / right / middle click actions (target,
    focus, menu, a spell or a macro with `@unit`); arena pet frames beside their owner. No sArena code is used
    (sArena Reloaded has no licence file); only its feature list was compared.
  - *Resource bars*: a detached block for the player with health, power, druid mana while shapeshifted, the class
    resource and a spec bar (Ironfur, Ignore Pain, Sweeping Strikes, Soul Fragments, Ebon Might; retail); rows close
    up when unused; texture, border, background, strata, scale, out-of-combat fade, Layout-mode mover. Class power:
    orientation, separators, highlight from N points, fade when idle, count text.
  - *Totem bar*: Vortex buttons (size, spacing, growth, zoom, border, time text, mover); right-click destroys a
    totem through a secure button. Blizzard's totem frame or none are the other choices.
  - *Frame look*: frame background texture, health share of the frame, power bar width / fill direction / gradient,
    own and others' incoming heals in two colours, class ring and elite / rare art on portraits, a text strip under the
    frame, nicknames, `[threat]`, `[level:color]`, `[spec]` and `[target]` tags; modifier-click quick focus with an
    optional raid marker.
  - *Cast Bars*: a standalone GCD bar (own width and mover); swing timer hand labels and an out-of-melee range cue.
  - *PvP*: arena Shadowsight timer from the match clock (retail), with its own font and mover.
  - Previews: the whole arena stack (2–5) with sample DR, trinket, racial and class-icon auras; the resource block
    and totems for any class you pick; GCD and swing samples; the Shadowsight line.
- **NPC locations and the open gap rows** (plan v2 stage S17).
  - *Quests › NPCs*: where quest givers, vendors, profession NPCs / trainers, flight masters and rares stand, from
    AllTheThings (MIT) facts in Vortex_UI_Data (712 Midnight, 987 War Within, 2,113 WoW Forever NPC spots). One NPC
    index serves an NPC search (`/vortex quests npc <name>`, a search box on the world map), `/way` (`/pway` when TomTom
    owns `/way`), the giver's place in quest tooltips and townsfolk / rare pins (Vortex glyphs) on the
    map and minimap.
  - *Record NPC positions* (Quests › Automation, opt-in, off by default): NPC ID (`UnitCreatureID`), map and your
    position when you talk to an NPC, and vignette positions; open world, out of combat, never a secret value; no
    names, realms or GUIDs; kept in your SavedVariables only, never uploaded. A clear button empties it.
    `tools/questdata/merge_collected.py` folds a maintainer's own file into `NPCs_Collected.lua`.
  - *Unit Frames*: overheal past the frame end, spell cost prediction on the player power bar, class power pip shape
    (bar, square, round), portrait size, `[npctitle]` and `[guild:title]` tags; a link to Blizzard's click casting.
  - *General*: power colours (16 power types) and dispel colours (magic, curse, disease, poison, bleed) used by unit,
    group and Blizzard frames.
  - *Nameplates*: friendly NPC titles (default friendly info tag `[guild:title]`).
  - *Chat*: timestamp colour, an emote picker on the chat bar.
  - *Tooltip*: vendor price (only when the game shows none), already known / collected (toys, mounts, pets,
    appearances), keystone timer and season best (retail); a link to the Group Finder page.
  - *Data Texts*: currency picker, honor bar, data bar texture, fill direction, smooth fill and gradient.
  - *Cooldown Manager*: buff bar gradient. *Minimap*: windowed world map scale (retail). *Bags*: a bag bar in the
    Vortex window (hover a bag to dim the others). *Item Level*: character sheet stats panel look. *Skins*:
    alerts and toasts.
  - Not possible with the 12.x API (listed as `api` in the gap matrix): buff bar smooth / stack fill (the Cooldown
    Manager owns the timer and stack counts are secret), remembering the last chat channel and hiding the combat
    log tab (both taint chat), moving the group finder eye (Edit Mode / menu bar). Deferred: world map reveal (S25),
    raid progression in tooltips and the skyriding vigor skin (S24), Mythic+ teleport buttons (S28).
- **Remaining modules** (plan v2 stage S16): every page now reaches its plan v2 target.
  - *Damage Meter*: bar texture, reverse fill, shading, name and value fonts, window background and border (style
    library, with shadow size) for Blizzard's meter; what Edit Mode already owns (bar size, class colours, value
    format, rank/spec icons, auto show, second window) is linked, not duplicated.
  - *Combat Text*: Vortex scroll areas for your own events (incoming, target, notifications) with font, merge of
    rapid hits (×N), crit grow/flash, position, height and direction, a test button; amounts stay secret-safe; the
    damage-number font.
  - *Spell History*: icon border and zoom, interrupted/failed casts marked.
  - *Item Level*: inspect window, equipment flyout, loot and roll windows, merchants; font, quality colour, place;
    upgrade track, enchant and empty-socket notes; average item level decimals.
  - *Mythic+*: +2/+3 chest timers, affix icons, deaths by player, timer width, bar texture/fill/smoothing/shading,
    colours, a party keystones window beside the dungeon list.
  - *Movers*: snap to other frames, arrow-key nudge (Shift = 10 px), coordinates while dragging, an unlock key, one
    scale for Blizzard windows.
  - *Quality of Life*: hide zone text and boss banners, a raid markers bar (movable), a cursor ring, a combat
    enter/leave alert with sound, known items tinted at merchants, camera distance and turn speed, and a curated
    list of safe game settings (spell queue window, auto dismount, compare items, clear AFK, error speech, glow and
    death effects, screenshot quality).
  - *Automation*: faster auto loot, confirm bind-on-pickup loot when solo, pick a single gossip option (Shift
    pauses), decline pet-battle duels and guild invites, a low-health sound.
  - *AFK screen*: model on/off and spin, guild, a stats line (item level, Mythic+ rating, vault), dimming, timer
    font, off in instances. *PvP*: a styled queue countdown and a queue sound, links to arena frames, objective
    movers and auto release. *Sim*: bank and Great Vault items can join the picker.
  - *General*: UI scale with pixel perfect, window surface opacity, a global outline, theme fonts on Blizzard
    text, default border style/colour/shadow, class colour overrides (used by every page), sound channel and a
    mute list.
- **Settings window consistency pass** (S16): one owner per game setting (the countdown-numbers and Cooldown
  Manager switches now live only on Cooldown Text and Cooldown Manager; Action Bars and Quality of Life link to
  them), every border row gains a *shadow size*, Content gets sub-headings (Questing & groups / Dungeons, raids &
  PvP / Gear), Cooldown Text sits next to Action Bars, refreshed page descriptions and search words on every new
  row. Gap matrix re-audited against the shipped pages, with rows owned elsewhere (`link`) or impossible in 12.x
  (`api`) listed but no longer counted in a target.
- **Group Finder** (plan v2 stage S15, new page under Content, retail): a Vortex filter panel beside the premade
  group list. Presets (push score, relaxed keys, needs my role, fresh or in-progress raid, friends and guild,
  rated PvP); the game's own filters (difficulty, needs my role, has tank/healer, minimum rating) written to
  Blizzard's advanced filter only when you change one; Vortex filters for free tank/healer/damage places, leader
  score, the leader's best key in that dungeon (min/max), members, age, required item level, PvP rating range,
  friends or guild, voice chat, raid bosses defeated (fresh / in progress), Bloodlust, battle res, leavers and
  groups that declined you; an advanced *filter expression* in Vortex's own small language (`tankfree > 0 and
  score >= 2000 and age < 15`, 39 words, live match count, errors explained). Groups that fail are dimmed (or only
  flagged in the tooltip) — never removed from Blizzard's list, which would taint it; matches get an Ember
  outline, and the panel lists the best matches sorted by fit, age, score, best key, item level, members or PvP
  rating (click one to find it). Entries show the leader's score and best key and a class-colour strip; group
  tooltips add score, best key, PvP rating, Bloodlust / battle res, your raid lockout and why a group is dimmed.
  Leaders see each applicant's best key in the listed dungeon, a spec icon and a class tint from a score line.
  Sign-up helpers that always start from your click or key: click a selected group again to sign up, Enter signs
  up, and a key accepts role checks. Nothing signs up or accepts on its own. 57 settings (target 14). Not on
  WoW Forever (its client has no premade group list).
- **Quests** (plan v2 stage S14, new page under Content): the objective tracker restyled — header/title and
  objective fonts (size, outline, shadow, colour), progress-bar texture, titles coloured by difficulty, a level and
  tag prefix ([82+G]), width and maximum height (out of combat), collapse in instances and/or fade in combat, and a
  click on a quest title focuses it. Quest helper: a movable waypoint arrow (three styles, size, distance, ETA)
  to a pin you clicked, your map pin or the focused quest; Vortex pins on the world map and minimap for the
  game's available quest lines, for every quest you can pick up now from the new data addon (not done,
  prerequisites met, your side, race, class and level; low-level quests hidden if you like) and for turn-in spots
  of finished quests (retail); an expansion filter; NPC tooltips list the quests they offer, pin tooltips show
  giver, level and objective progress. Automation: auto-accept and auto-turn-in (Shift pauses, never pays gold),
  reward choice off / highest vendor value / best Sim upgrade (retail). Quest item buttons stay the Action Bars
  item bar (mirrored here). An opt-in *Contribute quest positions* switch (UI only; nothing is recorded yet).
  38 settings on retail, 36 on WoW Forever (target 27).
- **Vortex_UI_Data** (S14): a new load-on-demand addon folder with quest givers, prerequisites and turn-ins —
  facts from AllTheThings (MIT) and Blizzard's QuestPOI tables, built by `tools/questdata/build_questdata.py`.
  First slice: Midnight and The War Within (retail), Azeroth (WoW Forever). Install it next to Vortex_UI.
- **Bags** (plan v2 stage S13b): an optional Vortex bag window (*Bag window*: Blizzard's or Vortex; Blizzard's stays
  the default). One combined grid or category sections (new, equipment, consumables, reagents, quest, junk, other)
  you reorder and hide by dragging chips, sorted by bag order, quality, item level or name; columns, slot size,
  spacing, scale, the reagent bag as its own section, empty slots shown or not. Search box, sort button (and the
  game's sort direction), gold and currency footer, free-slot count, a Layout-mode mover. Slots: border from the
  style library, quality colours, junk coin (or dimmed junk), new-item glow, bind-on-equip/warbound label,
  cooldowns, count font and place, upgrade arrows and item levels. Blizzard's bank and warband bank get the same
  slot styling. Opens with the auction house and trade if you like; selling junk and repairs stay in Automation
  (mirrored here). The old *Count size* moves into the count font (migration 6). 53 settings on retail, 52 on WoW
  Forever (target 47).
- **Data Texts** (S13b): a second panel; drag texts between panels and reorder them. New texts: specialization and
  loot specialization (click opens talents), Mythic+ key (retail), coordinates, volume (mouse wheel). Tooltips for
  each text (durability per slot, gold per character plus the warband bank and total, local and realm time,
  friends and guild online, bags, key and rating), hidden in combat if you like. Panel width, text alignment,
  mouseover only; gold with silver/copper, account-wide totals, realm clock, durability warning level. An
  experience/reputation bar with rested overlay, size, text font and when to show the text, movable in Edit Mode.
  67 settings on retail, 66 on WoW Forever (target 47).
- **Skins** (S13b): 24 Blizzard windows and dialogs in the Vortex look, each on or off: background and border from
  the style library, a title strip (Vortex, minimal or Blizzard), a Vortex close glyph and Vortex tabs.
  Load-on-demand windows are styled when they load. 34 settings on retail, 32 on WoW Forever (target 28).
- **Chat** (plan v2 stage S13a): styled chat windows (background and border from the style library), fade after N
  seconds, lines kept, hide in combat (the window you type in stays), Blizzard's side buttons on/off, a jump-to-bottom
  arrow; tabs fade when idle and can take a selected-tab colour. The game's own timestamp, class-colour and
  whisper-mode settings on the page. Messages: short channel names ([2. Trade] → [2]), item levels and icons on
  links, role icons on group members' names, keyword highlight (your name plus a list) with a sound, a spam filter
  for repeats, all through Blizzard's addon-safe chat filters (restricted messages pass untouched). Edit box above
  the window, styled, its own font, history length. A chat bar (Say, Party, Instance, Raid, Guild, roll, ready
  check, pull countdown) and a raid-marker picker; an extra whisper sound. 58 settings (target 51).
- **Minimap** (S13a): round, square or rectangle (50-90 % band) with a border from the style library, zone text
  (PvP colours or your colour), clock and coordinates in your fonts (coordinates placeable, 0-2 decimals), each
  Blizzard button (calendar, tracking, mail, crafting orders, difficulty, expansion, addon compartment, zoom) on or
  off, mouse wheel zoom and auto zoom-out, the button bin with columns, button size, a keep-on-minimap list and
  show-on-hover, who-pinged names and world map player/cursor coordinates (retail). The old *Square minimap*
  setting moves to *Map shape*. 47 settings on retail, 45 on WoW Forever (target 41).
- **Tooltip** (S13a): anchor at the cursor (right, left, above, with offsets) or a Layout-mode mover, scale;
  hide in combat with a chosen modifier and for units or every tooltip; class-coloured player names and
  reaction-coloured NPC names, guild rank, realm, targeted by (group), item level and specialization from a
  throttled inspect, mount (and whether you own it), PvP line hidden, health percent on the bar, item counts in
  bags, bank and warband bank, and IDs for spells, items, NPCs, auras, currencies, quests, achievements and mounts.
  Everything secret is skipped. 54 settings on retail, 52 on WoW Forever (target 45).
- **Cooldown Manager** (plan v2 stage S12; was *Auras & Cooldowns*, settings kept): Blizzard's Cooldown Manager in
  Vortex style **and layout**. Per viewer (*Essential*, *Utility*, *Buff icons*, *Buff bars*): icon size, icons per
  row, rows, a size step for later rows, spacing, growth and wrap, centred short rows, *Keep places*, extra icons
  hidden, moved in front of Utility or added as rows; bars with width, height, wrap, icon left/right/off and reverse
  fill; placed by Edit Mode or by a Vortex mover with scale (Layout mode). Proc glows (Blizzard's, pixel, autocast,
  button, with colour) and a ready glow when a real cooldown ends; grey-out on cooldown, no GCD swipe, swipe
  darkness, out-of-range tint, **keybinds** from your action bars. Countdown numbers stay Cooldown Text's (one owner)
  unless a viewer takes them with its own font. Visibility: always, in combat, with a target, either or never, hide
  mounted or in vehicles, per specialization, plus the out-of-combat fade and a link to per-spec profiles. **Three
  custom bars** for spells the Cooldown Manager cannot show, items and on-use trinkets (IDs or names), secret-safe in
  combat: cooldown and charge rings, charge counts, grey-out, *show always / on cooldown / when ready*, ready and
  proc glows, tooltips. **Reminders** out of combat: flask, food, augment rune, your raid buff (retail), weapon oil,
  pet, healthstone and low mana on ready checks, with a sound. **Test** shows samples where everything sits; the page
  has a live pinned preview. Buffs & Debuffs stays the separate page for every aura on you. 91 settings on retail,
  87 on WoW Forever (target 59).
- **Group frames** (plan v2 stage S11): Vortex now draws its own party, raid, main tank/assist and pet frames from
  secure group headers (Group Frames → *Group frames*: *Vortex frames*, the default; *Blizzard frames, restyled*
  keeps the game's compact frames with the 1.x style). Three layouts that switch by group size: *Party (5)*,
  *Raid (10-20)* and *Large raid (25-40)* (chips with Shift multi-edit and *Apply to: All*), each with its own size,
  scale, unit growth and spacing, group growth and spacing, units per column, sorting (group, role, class, name or
  join order, ascending or descending, four role orders), show yourself, show when solo, groups shown and *Groups
  1-4 in Mythic* (retail). Separate frames for main tanks (and main assists) and, opt-in, pets, each on its own
  mover. Every frame is a Unit Frames button (no second copy): health with absorbs and incoming heals, class or
  custom colours, range fade, dead/offline/ghost states, power bar **by role** (tanks, healers, damage dealers),
  name/health/status tags from the Unit Frames tag engine, role icon (optionally hidden in combat), leader,
  raid marker, ready check, incoming summons and resurrections, aggro border and a new **phase icon**. **Dispel
  highlight** as border, overlay or gradient in the debuff type's colour (optionally only what you can dispel).
  Auras asked of the game with filter words only: buffs in the corners or a row (my heals over time, buffs I can
  cast, or all), debuffs in a row or the centre (all, dispellable by me, by the group, crowd control), a **big
  defensive** icon and **private auras** drawn by the game in slots on each frame. Click-cast addons (Clique and
  others) get every button through `ClickCastFrames`. **Test group** shows a fake party of 5 or raid of 20 or 40
  where the frames sit (combat ends it); the page has a live pinned preview; Layout mode moves the party, raid,
  main tank and pet frames. Blizzard's party and raid frames are parked out of combat (the raid manager only when
  *Hide the raid manager* is on). 191 settings on retail, 190 on WoW Forever (target 68).
- **Nameplates** (plan v2 stage S10): Vortex now draws its own nameplates (Nameplates → *Plates drawn by*:
  *Vortex*, the default; *Blizzard (restyled)* keeps the game's plates with the 2.0 restyle). Separate *Enemy* and
  *Friendly* styles (chips with Shift multi-edit and *Apply to: All*): size, names only (friendly), bar texture,
  reverse and smooth fill, shading, colour by reaction, class, health left or a fixed colour, class colours for
  players, absorb shields, border and background. Colours: reaction colours (hostile, neutral, friendly, tapped),
  threat colours by role (automatic from your spec, tank or damage/healer, with an off-tank colour when another
  tank holds the mob), quest mobs in their own colour with a quest badge, and an **execute range** colour with a
  threshold mark. Target: glow, border or arrows (or arrows on top), target and focus colours, a focus stripe, a
  mouseover highlight, your class resource under the target plate, and the game's target scale, non-target alpha
  and occluded alpha. Cast bars on plates come from the S9 cast bar engine (no second copy): fill and state colours,
  interrupt-ready tick, **important-cast colour** (also new on every Cast Bars bar), shield, icon, time format,
  name length, hold and flash. Texts use Unit Frames tags (name, health, level with classification, an info line
  such as the new `[guild]` tag) with their own fonts, plus Mythic+ enemy forces. Auras: debuff rows (yours,
  important or all, crowd control first) and enemy buff rows (purgeable, important or all) asked of the game with
  filter words only. Indicators: raid marker (left, top or right), quest, elite and rare badges. **Per zone**: open
  world, dungeons and raids, battlegrounds and arenas each get a scale, friendly players as plates, names or hidden,
  hide enemies out of combat and enemy minions. The *Game* tab gathers stacking for enemy and friendly plates,
  overlap spacing, max distance and every nameplate visibility CVar; the click area (enemy and friendly width and
  height, click-through friendly plates) is set out of combat. **Test plates** shows three samples mid-screen; the
  page has a live pinned preview (target, low health, marker, quest, absorbs). Built for 12.1.5's nameplate rules:
  forbidden plates are never touched, target/focus/mouseover are found by comparing plate frames, secret health,
  threat, reaction and aura data only reach the game's drawing functions. 272 settings on retail, 266 on WoW
  Forever (target 100).
- **Cast bars** (plan v2 stage S9): Vortex now draws its own cast bars for the player, target, focus, pet, boss
  1–5 and arena 1–5 (Cast Bars → *Bars drawn by*: *Vortex*, the default; *Blizzard (skinned)* keeps the game's
  bars with the 1.x skin). The player bar replaces Edit Mode's. Each bar sits on its Vortex unit frame's cast bar
  anchor (Unit Frames → *Cast bar*) or on its own mover in Layout mode. Per bar (chips with Shift multi-edit and
  *Apply to: All*): show, size, placement, texture, border, background, reverse and smooth fill, class colour for
  your own casts; fill colours for interruptible casts, channels and casts that cannot be interrupted, plus
  kick-not-ready, interrupted and finished colours; spark; spell icon left, right, outside the bar or off, with a
  shield on locked casts; spell name (length limit), time (left, elapsed, left/total, elapsed/total or none) and
  spell target texts with their own fonts; hold time and an interrupted/finished flash. Player extras: latency
  zone, channel ticks (built-in counts plus your own `spellID:ticks` list), empower stages, a global cooldown bar
  (retail) and a **swing timer** with off-hand bar (WoW Forever). Enemy bars: an interrupt-ready tick where your
  interrupt comes off cooldown, a glow on casts the game marks as important and a red edge on casts aimed at you.
  **Test casts** loops a sample on every bar; the page has a live preview (casting, channel, empower, locked,
  interrupted). Built for 12.x secret values: timing comes from `UnitCastingDuration` duration objects
  (`SetTimerDuration`), colours from `SetVertexColorFromBoolean`/`EvaluateColorFromBoolean`, the time text from
  duration text bindings, never a compare in addon code. 100 settings on retail, 110 on WoW Forever (target 55).
- **Buffs & debuffs** (plan v2 stage S9): Vortex shows your buffs, debuffs and weapon enchants on its own aura
  containers (Buffs & Debuffs → *Auras drawn by*: *Vortex*, the default; *Blizzard (skinned)* keeps BuffFrame and
  DebuffFrame with the 1.x skin). Per block (Buffs / Debuffs): show, icon size, square or wide icons, icons per
  row, rows, spacing, grow direction and where new rows go, sort by time left / name / order applied, ascending or
  descending, your own auras first or mixed in; borders by debuff type (also on buffs if you like), cooldown
  swipe (reversible), grey debuff art; timer format (short, clock, seconds), tenths under a threshold and colours
  by time left (a game colour curve, secret auras too), stack and timer fonts; right-click cancels buffs (in combat
  too); tooltips always or out of combat. Weapon enchants with the buffs, as their own block or hidden. Private
  aura anchors (boss mechanics the game draws itself) with count, swipe and countdown numbers. Every block moves in
  Layout mode; **Test auras** fills them with samples; the page has a live preview. **Test frames** in the top bar
  now also starts test casts and test auras.
- **Unit frames** (plan v2 stage S8): Vortex now draws its own player, target, target of target, focus, focus
  target, pet and boss 1–5 frames, plus optional arena 1–5 frames (Unit Frames → *Unit frames*: *Vortex frames*,
  the default; *Blizzard frames, reskinned* keeps the game's frames with the 1.x skin after a reload). Per frame
  (chips with Shift multi-edit and *Apply to: All*): show, size, scale, strata, position, stacking for boss/arena,
  bar texture, any border style, background, mouseover highlight, a target mark on boss/arena frames, unit
  tooltips always / out of combat / never, range fade and fade out of combat. Health: class, reaction, by health
  left (three-step colour curve), fixed or theme colour, dark mode, shading, smooth bars, fill from the right,
  vertical bars, background style; absorb shields (striped or solid, after health or from the right edge), heal
  absorbs and incoming heals; state colours (tapped, dead, offline). Power: always / mana users only / off, inside
  or below the frame, height, gap, texture, colour, smooth, and the encounter (alternate) power bar. Class
  resource on the player: combo points (charged ones coloured), holy power, soul shards, chi, arcane charges,
  essence, runes (sorted by time left) and a Brewmaster stagger bar, attached or on its own mover, pip border,
  spacing, empty opacity, hide when idle. **Text tags**: four texts per frame (name, health, power, extra) written
  with tags such as `[name]`, `[health:current-percent]`, `[power:percent]`, `[status]` (20 tags, up to 8 per
  text), each with its own font, size, outline, colour and position; name length and colour, hide health text at
  full, number style (12.3K, 12,345 or 万/億) and decimals. Portraits: 2D, live 3D model, class icon or none, left,
  right or behind the health bar, square or circle, opacity and border. Icons: raid marker (size and place),
  leader, role, PvP, combat, resting, elite/rare star, threat glow and ready check. Auras: buffs and debuffs above
  or below (all / mine / raid), size, per row, most, spacing, grow direction, dispel-type colours, grey for other
  players' debuffs on enemies, icon zoom and border, time-left sweep and text, stack count, tooltips. Arena: PvP
  trinket and specialization. A cast bar anchor per frame (below / above / not attached) where Blizzard's own
  target, focus and boss cast bars sit until Vortex cast bars arrive (S9). Every frame moves in **Layout** mode;
  **Test frames** shows all of them with sample data; the page has a live pinned preview with low-health,
  out-of-range and combat states. Frames are secure unit buttons (left click targets, right click opens the unit
  menu, Clique and Blizzard click bindings work) and are built for 12.x secret values: health colour and
  percentages come from `UnitHealthPercent` curves and every number goes straight into the game's text and bar
  functions, never compared or added in addon code. 200 settings (target 150).
- **Action bars** (plan v2 stage S7): Vortex now owns its action bars (Action Bars → *Bars owned by*: *Vortex*, the
  default; *Blizzard (Edit Mode)* hands them back to Edit Mode after a reload). Bars 1–8, pet, stance and a new **item bar**
  (usable quest items in your bags plus any item IDs you list). Per bar: buttons, lines, width/height or square,
  spacing, grow and wrap direction, order, show empty buttons, click-through, anchor, scale, strata, backdrop and
  border; show in combat / out of combat, fade out of combat, mouseover only (with linked bars), reveal while
  dragging a spell or with the spellbook open, hide in vehicles, or your own visibility macro. Bar 1 pages for forms
  and stances, skyriding, vehicles/possession and Shift/Ctrl/Alt pages, with optional page arrows that work in
  combat. Buttons: square, rounded, circle or hexagon shapes (icon, swipe, highlight and border all follow), icon
  zoom, any border style, out-of-range / not-enough-power / unusable tints on the icon, hotkey or both, pressed /
  mouseover / active looks, proc glow and assisted highlight as Blizzard, pixel lines, sparks or soft glow, grey
  icons on cooldown, swipe opacity, ready flash, global-cooldown swipe, equipped and quality borders, tooltips off
  in combat or always, Blizzard's lock setting. Text: hotkey (with short names like S-1, M4, N5), macro and count
  fonts and positions, cooldown number size and charge numbers. Extra: extra/zone ability style, scale and art,
  a movable vehicle exit button, game-menu and bag buttons always / on mouseover / hidden. Every bar moves in
  **Layout** mode. Secure and taint safe: Vortex never calls a Blizzard button's methods; layouts run as
  restricted snippets out of combat. 116 settings (target 114).
- **Cooldown Text**: font, size, outline, shadow and colour; scale with the icon; tenths below N seconds; shortest
  cooldown with numbers; hide on buff/debuff icons; optional colour by time left (almost ready / seconds / minutes)
  on action buttons. 15 settings (target 12).
- **WoW Forever** (interface 16001, launches 4 Nov 2026): Vortex loads on Blizzard's new level 1–60 game through
  its own `Vortex_UI_Forever.toc` files, same code, same settings format. What Forever does not have is not shown
  rather than left broken: no Mythic+ or Sim pages, no Great Vault card, no Mythic+ rating, enemy forces or Sim
  switches, and the Encounters page keeps pull and break timers, their bars and the countdown voice (Forever has no
  boss timeline or warnings; Run test shows a pull bar). Per-spec profiles appear only where a class can choose a
  specialization. A retail profile imports as is; settings for retail-only modules are kept for when you go back.
  Vortex → Diagnostics names the game. Checked against Forever 1.60.1's own API, UI source and game data
  (`tools/check_flavors.py`).
- **Game ID audit**: every hard-coded icon path, atlas, spell ID, sound and enum fallback was checked against
  build 12.1.5.70448 (wago.tools DB2 + Blizzard UI source). One was wrong: the Bugs page game-icon fallback
  (`INV_Misc_Bug_01` does not exist) now uses `INV_Misc_Bugsprayer`. `tools/check_ids.py` keeps it that way.
- **Settings window v2** (plan v2 stage S6): a 1280×800 window (resizable 900×560 to 1800×1200) with an icon rail
  of seven groups (Home, Frames, Bars, Combat, Interface, Content, Vortex), the open group's pages beside it with
  sub-headings and a depth meter (settings now against the plan target), the page, a **preview dock** on the right
  (from 1100 px wide; narrower windows keep the preview in the page) and a footer with auto-save, status, the
  pixel-perfect UI scale, window scale and Reload. The top bar has search ("Search 607 settings…"), a profile
  switch, **Layout** (unlock frames) and **Test frames**. Every module and option kept its saved place; only the
  menu moved, and every option is still reachable (smoke-tested).
- **Widget kit**: compact rows pair two to a line on wide cards; a card's first switch can sit in its header and
  turn the whole card off (Cast bar, Auras, Threat, countdown voice, Tooltip and Cast Bars skins…); element chips
  (Player, Target, Bar 1 …) with Shift-click to edit several, **All** to edit every element, **Apply all settings
  from**, and a ⇄ button on each row that sends that one setting to every element; right-click any row to reset it.
- **Style library** (Appearance → Borders & shadows): border styles Follow Appearance, None, Pixel, Solid, Thick,
  Inset, Shadow, Glow and **Ember**; shadows Soft, Hard and Glow; backdrops Solid, Gradient and Glass, all picked
  from visual cards. Set the border style, size, colour, shadow depth and glow colour once and every border set to
  Follow Appearance follows. Colours can follow your **Class** or the **Theme**.
- **Search** understands players' words: `hp`, `cd`, `colour`/`color`, `bg`, `np`, `m+`, `ilvl` …, and finds pages
  by their rail group or sub-heading.
- **Profiles**: which profile each of your characters loads; export the whole profile or only the modules you pick;
  an import shows what it changes ("4 modules, 23 settings change", per module) and can be **merged** into the
  active profile instead of making a new one; a link to Presets.
- **Home**: module tiles filtered by group (or Off), each with its on/off switch and depth meter; the side panel
  (health checks, quick actions, what's new) sits in the dock.
- 7 new icons (109 in the atlas), all 10 languages translated.
- **Previews**: every visual module has one; it stays pinned while you scroll, folds away, and Unit Frames,
  Nameplates and Cast Bars can show low health, out of range, targeted or interrupted. Hovering a font, texture or
  dropdown choice previews it before you pick.
- **Card pickers** for fonts, textures and sounds, with search and style filters; 100 fonts (SIL OFL), new bar
  textures, alert sounds and a countdown voice (CC0) — credits in `Media/*/*.md`.
- **Appearance & Media** pages: every font and texture setting of every module on one page, with Apply to all.
- **Auras & Cooldowns** (Combat): the Vortex take on WeakAuras within Midnight's rules. Blizzard's Cooldown
  Manager viewers get square cropped icons (or keep the round ones), borders, Vortex fonts for timers, stacks and
  bar names, your bar texture and colour, and an optional fade out of combat.
- **Encounters** (Combat): Vortex's boss-mod layer for Midnight, built on the game's own encounter timeline and
  boss warnings. Boss abilities as Vortex bars (sorted, emphasised in their last seconds, paused or blocked casts
  faded, the game's "hide long/queued" settings followed) and boss alerts in a Vortex banner with a sound per
  severity, both movable in Edit Mode. Every Blizzard setting for them on one page (master switch, minimum level,
  cast counts, role and effect icons by type). **Run test** plays the game's sample encounter on the real bars.
  Pull timer (button or `/vortex encounters pull 10`, the game's group countdown) and break timer
  (`/vortex encounters break 5`) that DBM and BigWigs users see and send; the countdown voice moved here from Auras &
  Cooldowns (your settings come along). With BigWigs or DBM loaded Vortex draws nothing twice, and BigWigs and
  LittleWigs get a **Vortex bar style** through BigWigs' public style API. Spell names, icons and texts stay
  secret: they are only displayed, never read.
- **Sim** (Tooltips & Items): SimulationCraft for your character without leaving the game, run by the Vortex app
  on your PC (1.2.0). A paperdoll and a list of the gear in your bags you could wear (click a slot to filter, tick
  what to try), four modes (gear, compare items, best set of the ticked items, stat weights) and the fight
  (style, targets, length). **Prepare sim**, then **Reload to send**; the app runs it in seconds (about 2.5 s for
  six items on a single-target fight) and the answer appears after your next reload: DPS per set with the
  difference to what you wear, the sim time, stat weights, and the last 10 sims (click to show, right-click to
  delete). Item tooltips get a "Sim: +1.2% (+2,640)" line and the bag upgrade arrows follow the sim instead of
  the item level (both can be switched off). **Test** fills the page with a sample. The exporter follows the
  SimulationCraft addon's item format (Unlicense, credited); spec and profession names come from the game data.
- **Module picker**: after the welcome looks, new installs choose which modules to run (Apply, or Apply and reload
  when one needs it); reopen it from Vortex → Presets.
- **Unit Frames**: Boss 1–5 frames, class-icon or hidden portraits, leader/raid-marker/PvP icon switches, a range
  fade for group members you target or focus, cropped aura icons, and **test frames** shown where the real frames
  sit (they close in combat).
- **Nameplates**: target and focus colours, role-aware threat colours (tank or damage/healer), a styled plate cast
  bar, and cropped, bordered debuff/buff icons with Vortex fonts.
- **Presets** (Tools): three complete looks — Ember, Clean, Vivid — in one click with Undo; new installs are offered
  them once in a welcome window.
- **Vortex → Diagnostics**: the media check, icon source (falls back to Blizzard icons if the Vortex sheet fails)
  and a copyable report.
- `/vortex diag`: checks that every Vortex texture and icon atlas loads in your client and records what the
  settings window's icons look like to the game; the result is kept in the SavedVariables for support. It also
  runs quietly once per version after login and only speaks up if something failed.
- **Mythic+ timer**: ahead/behind against your best timed run of the dungeon and level for every boss and the forces,
  the time to beat beside bosses still alive, and the current pull added to the forces line when the game lets
  addons read it (otherwise it stays silent).
- **Party keystones** on the Mythic+ page: your group's keys, dungeons and ratings over the LibKeystone protocol, so
  BigWigs and DBM users show up too. Sent only outside instances, never during chat lockdown.
- **This week** on Home: Great Vault progress for dungeons, raid and world, Mythic+ rating, runs and best key.
- **Chat**: unread tabs glow in the accent colour; whisper tabs use the whisper colour.
- **Bags** (Tooltips & Items): Vortex bag windows (separate and combined), cropped icons with quality-coloured
  borders, a stack-count size, and a green arrow on gear you can use that beats what you wear in that slot.
- **Data bar**: drag the segments into any order; new free bag slots, item level, friends online, guild online and
  mail segments (off by default) with tooltips and click-to-open out of combat.
- **Minimap button bin**: addon minimap buttons (LibDBIcon) gathered into one Vortex flyout on the minimap corner.
- **Every settings row explains itself on hover**: description, default value, right-click to reset, and whether it
  needs a reload or waits for combat to end. `/vortex help` lists every command.
- **Settings load on demand**: the settings window is a second folder, `Vortex_UI_Options`, loaded the first time
  you open it (`/vortex`, the minimap/compartment entry or the game's AddOns settings), so it costs no memory or load
  time until then. Install both folders.
- **Translations**: deDE, frFR, esES/esMX, ptBR, ruRU, itIT, koKR, zhCN and zhTW, for every string.
- `/vortex testerror` raises a harmless, clearly labelled error to try the bug catcher and the uploader.
- `docs/TESTING.md`: the in-game checklist for this beta.
- **Send error reports to the author** (Bugs page, on by default, account-wide): whether Vortex Uploader may send
  this account's reports. `/vortex bugs share [on|off]`. A one-time chat line on first login says it is on and how to
  turn it off. Vortex Uploader 1.1.0 honours it.
- **Privacy**: reports no longer carry your character name or realm, player GUIDs, BattleTags, Windows user or
  account folder names; text-like string locals (chat lines and the like) are reduced to their length.

### Fixed
- Minimap: the shape (Round / Square / Rectangle) applies live; Round puts the game's mask and compass back, and
  `GetMinimapShape()` now follows the shape (it always said SQUARE, so button addons laid out a round map wrong).
- Preview drag grips show on all 30 previews; where nothing can be sized they are dimmed and say why.
- Theme: nameplate health background, texture swatches, mail attachment counts and Group Finder result rows use
  theme tokens and fonts instead of fixed greys and Blizzard fonts.
- Dev self-test also drags each preview one step and back, walks the installer and round-trips a share string.
- Vortex_UI warns once if the `Vortex_UI_Options` folder is from a different version (one folder updated, the other
  not); Vortex → Diagnostics shows the same.
- Less background work: Spell History's fade timer, the data bar and the minimap coordinates stop polling while
  idle or hidden; nameplates ignore health events while the health text is off; bag and roster events are coalesced.
- Every settings card has an icon; the Data Bar and Minimap descriptions name their new features.
- **Tooltip**: no more "attempt to call a nil value" when an item, unit or spell tooltip is not a standard game
  tooltip (seen 43 times in testing); the item quality border reads the tooltip data first.
- Texture pickers draw each texture in a neutral tint so its shading is visible; the chosen one keeps the accent.
- The version no longer reads `@project-version@` in an unpackaged checkout: the source TOC carries `2.0.0-beta1`
  and only packaged builds use the packager token.
- **Bugs caught nothing next to BugGrabber.** BugGrabber 12.x dropped CallbackHandler and announces captures through
  `EventRegistry` (`BugGrabber.BugGrabbed`); Vortex listened for the old callback, so with BugGrabber installed its
  sack stayed empty. Vortex now reads every BugGrabber capture (repeats count once each), imports what BugGrabber
  caught before Vortex loaded, and keeps errors, blocked actions and warnings apart. Without BugGrabber, errors from
  addons that loaded before Vortex are taken over from Blizzard's error window. The Bugs page and the viewer say
  which way errors are being caught (and warn if another addon replaced the error handler).
- **Bugs viewer**: filter by addon and by any past session, delete a report, mark one as reported; option to catch
  only Vortex UI's own errors; two more notification sounds; with BugGrabber but no BugSack, BugGrabber's own chat
  line gives way to Vortex's notice.
- **No icons in game.** The icon atlases were RLE-compressed TGAs, the largest 1024×2048. They are now uncompressed
  32-bit TGAs with no edge over 1024 px (tiers 24/48/64 px; brand art uncompressed too). New file names need a full
  game restart once, not just `/reload`.
- **`/vortex diag` crashed** ("Diag.lua:54: attempt to call a nil value"): textures have no `GetEffectiveAlpha`. The
  self-test now guards every probe, always saves its report and never throws, so the automatic game-icon fallback
  can kick in when Vortex's atlases do not load.
- **Tooltip**: every hook is guarded (a fault is reported once, not on every hover) and target, rating and item
  quality are checked for secret values before use.


## 2.0.0 — Midnight rebuild (Interface 120105, WoW 12.1.5)

A ground-up rewrite for the 12.x interface. Settings from 11.x are imported once where they still mean something;
everything else starts from fresh defaults.

### New
- **Standalone settings window** (`/vortex`): sidebar by category, instant search across every option, live changes,
  "reload" and "out of combat" badges, resizable and remembered between sessions.
- **Vortex Ember theme** with Frost, Fel, Arcane, Class and Custom accents, font scaling and a reduce-motion option.
- **Fonts and textures**: 89 font files in 36 families (SIL OFL 1.1, Ubuntu Font Licence; see `Media/Fonts/FONTS.md`)
  and 24 original statusbars, registered with LibSharedMedia as "Vortex …" so other addons can use them. Pickers
  show every font in its own face and every bar as a strip, grouped, with type-to-filter.
- **Options 2.1**: two-column pages, tabs, live previews built from each module's own styling code (Nameplates,
  Unit Frames with a unit selector, Group Frames, Cast Bars, Action Bars, Buffs & Debuffs, Data Bar, Tooltip, Chat and the theme),
  cog popovers for per-text font, size, outline, shadow, colour and position, border style/size/colour,
  background opacity/colour, icon zoom and slot placement, "Apply to" This / All / Multiple, "Apply all settings
  from", a window scale slider and Reload UI / Close in the footer. Search also finds options inside cogs.
- **Profiles**: create, duplicate, rename, reset, delete, per-specialization switching, and export/import strings
  with a preview before anything is changed.
- **Damage Meter** skin for Blizzard's built-in meter, plus an optional one-click style for Details!.
- **Combat Text** page that gathers Blizzard's floating combat text options in one place.
- **Cooldown Text** uses Blizzard's countdown numbers with the Vortex font and color.
- **Spell History** strip of your recent casts, movable in Edit Mode.
- **Nameplates** health percent that keeps working in restricted content, and Mythic+ enemy forces per mob.
- **Mythic+ timer**: level, affixes, clock against the limit with +2/+3 thresholds, enemy forces, boss splits,
  deaths with their time penalty and your best time per dungeon and level. Movable in Edit Mode, where it shows a
  sample run.
- **Tooltip** Mythic+ rating line for players, colored like Blizzard's rating.
- **Chat** arrow-key history of what you typed, kept across reloads (32 lines), and fast scrolling: Shift + wheel
  jumps to the top or bottom, Ctrl + wheel pages.
- **Minimap** page shows the size set in Edit Mode and opens Edit Mode to change it.
- Blizzard Settings landing page and an Addon Compartment entry.
- **Bugs**: an error catcher in the spirit of BugGrabber + BugSack. Lua errors, blocked actions and Lua warnings
  from every addon are captured from load time, with stack and locals, deduplicated with counts, attributed to
  the addon and protected against floods. A Vortex-styled viewer (search, session filter, prev/next, copy,
  clear), a data-bar count, a minimap indicator and the Addon Compartment entry flash on new errors; optional chat
  notice and sound; a switch for Blizzard's error window. Blizzard's handler and BugGrabber keep working. Reports
  are stored in `VortexUIBugsDB` for the Vortex Uploader app (VQ8S.com).
- **Movers** (`/vortex movers`): move, scale and fade the frames Edit Mode does not manage (zone text, error
  messages, alerts, top-center widgets, boss banner, event toasts, ready check) with a grid, snapping, arrow-key
  nudging and per-profile positions. Locks itself in combat and never touches Edit Mode frames.
- **One icon set everywhere**: 88 Phosphor duotone icons (MIT) in the sidebar, page and section headers,
  search results, buttons, toggles, dropdowns, profile lists, home tiles, the About page, popups, the footer
  status, the data bar and the PvP queue timer. They follow the accent color and stay sharp at 4K.
- New high-resolution Vortex emblem and logo (addon list, Addon Compartment, window header, home, About,
  Settings landing page, AFK screen).

### Changed
- **Movers is now called Layout** (3 Nov, specs/005 T008): the page, the footer button and the Move buttons all use one name, "Layout", in every language. Its description says what it covers: every Vortex frame, Blizzard windows and the screen elements Edit Mode does not manage.
- **Moving Blizzard windows is on the Layout page** (3 Nov, specs/005 T002, T003, T005): the "Move Blizzard windows" switch and its reset button moved from Skins to Layout › Blizzard windows, next to the window scale, so there is one place for windows. Your saved window spots are kept. Eight more windows can have their own scale: Inspect, Trade, Loot, Trainer, Flight map, Guild bank, Dressing room and the AddOns list.
- **"Move" buttons open Layout on that frame** (3 Nov, specs/005 T001, T004): the Move buttons for Spell History, the experience bar and the Mythic+ timer now open Vortex Layout with that frame already selected, instead of Blizzard Edit Mode. The Mythic+ timer shows its sample run in Layout too, so you can see what you are placing. The Damage Meter, Minimap and Chat buttons still open Edit Mode, because those are Blizzard frames.
- Layout belongs to Edit Mode: Vortex no longer moves Edit Mode frames. The data bar and spell history are
  Edit Mode frames with per-layout positions; the old MoveAny mover is replaced by Movers, which only covers a
  verified list of frames Edit Mode does not manage.
- Action bars, unit frames, group frames, cast bars, auras, tooltip, minimap, item level, chat, AFK screen,
  automation, Mythic+ and PvP were rewritten on top of Blizzard's 12.x frames and handle secret values.
- `/gg` (arena surrender) now asks for confirmation through Blizzard's own dialog.

### Removed
- Bundled copies of other addons: MoveAny, MikScrollingBattleText, Premade Groups Filter, BuffOverlay and the
  others. Use the maintained originals where they still exist (see the README) or the Blizzard features that
  replace them.
- Combat-log features (scrolling battle text, spell notifications, cooldown tracking from the log, arena
  dampening): addons can no longer read the combat log in 12.x.
- Chat emoji and the separate minimap size slider (the size now lives in Edit Mode).

### Upgrading from 11.x
- Your old profiles are imported on first login and a chat message says how many settings came across. The old
  SavedVariables are read once and then cleared.
