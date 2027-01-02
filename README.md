# BeautifulSkins

![BeautifulSkins](docs/logo.png)

A modern, flat look for **Attune**, **RestedXP Guides**, **GearQuest Forever**, **SkillUp Forever**, **Whisper
Messenger**, **Waypoint UI** and **OpenMap** on **World of Warcraft: Forever**, in one addon. It contains BeautifulAttune and
BeautifulRestedXP (formerly EUI RestedXP Skin): install BeautifulSkins and you have them all.

BeautifulSkins restyles the windows, trackers and markers of these addons while you play. Their data and logic stay
exactly as they are; BeautifulSkins only changes how things look. Every skin switches itself on when its addon is
loaded and stays silent otherwise, so install only the addons you use.

> Unofficial. Not affiliated with or endorsed by the authors of Attune, RestedXP, GearQuest Forever, SkillUp Forever,
> Whisper Messenger, Waypoint UI, OpenMap or EllesmereUI. The skinned addons are installed separately. EllesmereUI is optional. No code, graphics or
> texts from these addons are included.

![target list](docs/screenshots/01-target-list.png)

![dotted route](docs/screenshots/02-dotted-route.png)

![arrow ring](docs/screenshots/03-arrow-ring.png)

![arrow pill](docs/screenshots/04-arrow-pill.png)

![arrow transport](docs/screenshots/05-arrow-transport.png)

![options targets](docs/screenshots/06-options-targets.png)

![options arrow](docs/screenshots/07-options-arrow.png)

![openmap menu](docs/screenshots/08-openmap-menu.png)

![options openmap](docs/screenshots/09-options-openmap.png)

![attune window](docs/screenshots/10-attune-window.png)

![restedxp guide](docs/screenshots/11-restedxp-guide.png)

![tracker column](docs/screenshots/12-tracker-column.png)

![gearquest hunts](docs/screenshots/13-gearquest-hunts.png)

![themes](docs/screenshots/14-themes.png)

![theme light](docs/screenshots/15-theme-light.png)

![theme parchment](docs/screenshots/16-theme-parchment.png)

![theme editor](docs/screenshots/17-theme-editor.png)

## One arrow, if you like

Out of the box BeautifulSkins only skins your addons. On request it also brings one **navigation arrow** for everything, always
aimed at the next waypoint on the way to your target. A small window asks once after login; later you find the switch under
Navigation > Targets & route, or type `/bnav setup`. Without it every addon keeps its own arrow, and you can hide the ones you
do not want.

- **Targets:** the step of RestedXP Guides, the quest you track, your corpse, a pin on the map, or whatever you pick from
  the **target list** under the arrow: places of the guide's step, tracked quests, GearQuest hunts, DungeonJournal,
  Blackthornes Tradeskills and BeautifulUnitscan, each with its distance. "Automatic" gives the lead back to the guide.
  Shift-left-click on the arrow goes round all of them; its tooltip names the next one.
- **Forever Dungeon Journal:** a route you start there leads the arrow, and the journal's golden arrow stays hidden.
- **Route:** planned by **ShortestPathForever** or **PathLab**, you choose which; without either the arrow points straight
  at the target. The other addons' own arrows stay hidden meanwhile and come back when you switch ours off.
- **PathLab** next to it: the distance to the next corner on the arrow, and its line as dots on the world map or minimap.
- **In the world:** the next waypoint is marked by Waypoint UI, or by the game's own marker in your colour and size.
- Four styles (Chevron, Ring, Pill, Classic), distance, arrival time, name, and boats, zeppelins and portals on the way.

## Overlay map, if you like

A second small map over the game, with you, the real ground around you and the way to your target on it. Your minimap stays as it
is. It is off until you switch it on (options, `/boverlay on` or the last page of `/bnav setup`), and it needs **PathLab** or
**ShortestPathForever**, whose way it shows.

- **When:** while you hold a key, switched by a key, only while there is a route, or always. Another key shows the whole route.
- **Zoom:** with the mouse wheel, much further in and out than the minimap. Shift and the mouse look around.
- **Look:** round or square, any size and place, turning with you or north up, line, colours, brightness and opacity.
- **Also on it:** the other targets of the list, your corpse, your group, flight masters, the trail you walked and, with
  OpenMap, the inside of caves. It shows neither herbs nor ores, and nothing in dungeons.

## Skins

- **Attune** – a flat window, tidy list and readable chain cards, plus a **search with filters** (attunements, quests,
  NPCs, items, zones) and a **zoom bar** from 10 to 150 %. Its second window, **Attune: Next**, gets the same look, and
  two header buttons switch that window on and off and open Attune's own options. Attune keeps doing all the work.
- **RestedXP Guides** – the guide window in a compact, flat look (header with step counter, progress bar, current step
  and upcoming steps), pinned item and target boxes, the group's steps window and RestedXP's own arrow in the same look.
- **ShortestPathForever** – the route on the maps, its journey in the tracker column and its compass in your accent colour.
- **GearQuest Forever**
  - **Tracker** in the look of the EllesmereUI quest tracker: accent heading with a divider, background, readable hunt
    names and descriptions, flat "Enable Guide" boxes.
  - **Or one tracker for everything:** the hunts as a section of the Forever tracker column, together with Shortest Path
    Forever's journey and SkillUp's reagents (left click: arrow on/off, right click: open the hunt).
  - **Arrow** with four styles (Chevron, Ring, Pill, Classic), colour by accent, by direction or your own colour, size,
    yards or metres, the distance and the hunt's name. Above the tracker or free and movable. With the navigation arrow
    on, your hunts run on that **same arrow**, and one switch goes back and forth between hunt and guide.
  - **Window**: dark flat panels instead of metal edges and parchment, flat buttons, check boxes and scroll bars, light
    text, the accent instead of the classic gold. Item quality colours stay.
  - **Popups and toasts**: the upgrade bar at the character panel, "Hunt obtained" and the portrait guide's bubble.
- **Forever Dungeon Journal** – the dungeon tracker and the quest tracker with the route's steps in a flat look, and a
  raid symbol for every boss.
- **SkillUp Forever** – the tracked reagents section in the Forever tracker column in the EllesmereUI quest tracker look.
- **Whisper Messenger**
  - Its dark preset, flat frame and the EllesmereUI font.
  - A **chat button**: with EllesmereUI Chat it sits in the chat sidebar below the last icon and looks like the other
    sidebar icons (Shift-drag with "Free Move Icons"); without it, in a corner of the chat window. It shows the number of
    unread whispers and glows while one waits. Whisper Messenger's own floating and minimap icons can be hidden.
- **Waypoint UI** – waypoint, beam, pinpoint and navigator arrow in the accent colour, the texts in the EllesmereUI font.
  Or keep Waypoint UI's quest state colours.
- **OpenMap** – a new map menu instead of OpenMap's own: the place search on top, one row of quick buttons (find me,
  quest log, pins, quill, report a problem, what's new) and every setting sorted into clear pages with switches,
  sliders and choices; settings that depend on another are greyed until they apply. The same pages are in the
  BeautifulSkins options. **Map pins** and the **quill** can each be switched off completely, and on again with
  everything you had.

## Look and options

Thirteen themes (Standard, Graphite, Midnight, Frost, Nord, Emerald, Ember, High contrast, Light, Rosé, Parchment,
Classic and, with EllesmereUI, EllesmereUI) with a gallery, a **theme editor** for your own themes (every colour free,
live contrast check, export and import as a code), bundled fonts (Inter, Fira Sans, Barlow) or the game font, and an
accent colour from the theme, your class or your own choice. All options live in one window: General (appearance,
theme editor, skins, language), Navigation, Overlay map, Quests & tracker, Chat and OpenMap.

With **EllesmereUI** (optional) the skins follow its accent colour (live), font and language; the options stay in our own
window. Settings of BeautifulAttune and EUI RestedXP Skin are taken over on the first start; switch those addons off
afterwards.

## Commands

- `/bskins` – options
- `/bskins status` – state of every skin
- `/bskins minimap` – show or hide the minimap button
- `/bskins reset` – reset all settings
- `/battune` – Attune skin (`/battune diag` for bug reports)
- `/brxp` – RestedXP skin (`/brxp probe` for bug reports)
- `/bnav` – navigation (`/bnav setup` switch it on or off, `/bnav list` target list, `/bnav target`, `/bnav lock`, `/bnav debug` for bug reports)
- `/boverlay` – overlay map (`/boverlay on`, `off`, `toggle`, `lock`, `unlock`, `/boverlay info` for bug reports)

Each skin can be switched off on its own (takes effect after `/reload`).

## Install

Install it through CurseForge, or copy the folders `BeautifulSkins`, `BeautifulSkins_Extras`, `BeautifulSkins_Attune`,
`BeautifulSkins_RestedXP`, `BeautifulSkins_Navigation` and `BeautifulSkins_OverlayMap` into `World of Warcraft\_forever_\Interface\AddOns` (WoW: Forever). Restart the game after
adding folders.

## Languages

English and German.

## License

MIT, see `LICENSE`.
