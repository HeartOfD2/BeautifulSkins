# Changelog

## 0.6.0 (2027-01-02)

- **New: the navigation arrow follows Forever Dungeon Journal.** A route you start there leads our arrow, and the journal's
  golden arrow is hidden. "Switch target" goes back to the guide or quest. Its extra target lines, portraits and click are
  gone with the golden arrow; switch the option off on "Targets & route" to get it back.
- **New skin: Forever Dungeon Journal's step list** and its quest tracker, in the same flat look as the dungeon tracker.

## 0.5.1 (2027-01-01)

- Fixed: with ShortestPathForever 1.62.8 the route and the markers on the minimap and the world map lost the accent colour.
- Fixed: without ShortestPathForever the waypoint marks on the minimap and on OpenMap's map were not in the accent colour.
  The option for it is now always there, on the page "Way on the map".

## 0.5.0 (2026-12-28)

- **New: the overlay map.** A second small map over the game: you on it, the real ground around you and the way to your target.
  Your minimap stays as it is. It is off until you switch it on, and it needs **PathLab** or **ShortestPathForever**.
- Switch it on in the options under "Overlay map", with `/boverlay on`, or on its new page at the end of `/bnav setup`.
- Show it with a key (hold or toggle), only while there is a route, or always. Another key shows the whole route.
- Zoom with the mouse wheel, much further in and out than the minimap. Shift and the left mouse button look around, Shift
  and a right-click bring your default zoom back.
- Round or square, any size and place; line, colours, brightness, opacity, north up or turning with you, and what happens in
  combat are up to you.
- Also on it, if you like: the other targets of the list, your corpse, your group, flight masters, the trail you walked and,
  with OpenMap, the inside of caves.
- It shows neither herbs nor ores, and nothing in dungeons.
- New folder `BeautifulSkins_OverlayMap`: restart the game after the update.

## 0.4.2 (2026-12-28)

- Fixed: with "Skins only", RestedXP's arrow could be missing altogether. That happened when "Hide waypoint arrow" had been
  ticked in RestedXP before. If yours is missing, type `/bnav setup`, choose "Skins only" and switch RestedXP's arrow on.
- RestedXP's arrow is now always in the list of arrows you can show or hide.
- PathLab 3.4: the dotted line keeps up with the route again, with even spacing at gentle corners.

## 0.4.1 (2026-12-27)

- Fixed: the "Continue" button of the new window (and other buttons) could show its text as a black smear. That happened with
  EllesmereUI's font set to an outline and a light accent colour. Dark text now goes without the outline, on the light
  themes too; light text keeps it.

## 0.4.0 (2026-12-26)

- **Skins only is the new default.** Our arrow, the target list and the marker in the world are now an option, and off after
  this update. A small window asks once after login whether you want them; look and place of your arrow are kept. Later:
  Navigation > Targets & route, or `/bnav setup`.
- While the navigation is off, other addons keep their own arrows, targets and settings. The window lists the arrows it finds
  (RestedXP, ShortestPathForever, PathLab, GearQuest), and you can hide the ones you do not want; also in the options.
- The arrows of RestedXP and PathLab in our look, like GearQuest's: shape, accent colour and font (can be switched off).
- With the navigation on, RestedXP's arrow comes back whenever ours has no target, so you are never left without one.
- The arrow no longer gets lost on RestedXP steps whose map the game cannot convert, or on PathLab points without a place.
- PathLab: the marker in the world no longer stays at the goal when a new way has corners before it.
- The target list button is invisible until you point at it.
- Shift-left-click on the arrow goes round all targets: guide, tracked quests, the places of your other addons and your own
  target. Point at the arrow to see which one is next.
- OpenMap together with ShortestPathForever: a waypoint no longer shows two pins, one on top of the other, and its marker on
  OpenMap's map and on the minimap takes the accent colour, whoever set it.
- Attune 16001-54: the new dragon frame of dungeon steps no longer floats on our cards.
- EllesmereUI's Unlock Mode now shows RestedXP's windows too, so you can place them there: guide window, arrow and, when they
  are not docked to the guide window, the item, target and group windows.

## 0.3.0 (2026-12-24)

**Merry Christmas, and thank you for using BeautifulSkins!** Have a wonderful holiday season and happy adventures in Azeroth.

- New navigation: one arrow for everything, always aimed at the next waypoint on the way. It follows the step of RestedXP
  Guides, the quest you track, your corpse or a pin on the map.
- Target list under (or above) the arrow, also by key binding and `/bnav list`: places of the guide's step, tracked quests,
  GearQuest hunts, Forever Dungeon Journal, Blackthornes Tradeskills and BeautifulUnitscan, each with its distance.
  "Automatic" gives the lead back to the guide. The list can stay invisible until you point at it.
- You choose who plans the way: ShortestPathForever, PathLab (new) or a straight line.
- PathLab: the arrow counts down to the next corner, with the whole way and the time below; the marker in the world moves
  from corner to corner. Its line can be drawn as dots, separately for the world map and the minimap.
- Without Waypoint UI, the game's own marker shows the next waypoint in the world, with colour and size of your choice.
- Options: everything is in our own window now, sorted by topic (General, Navigation, Quests & tracker, Chat, OpenMap). The
  section in EllesmereUI's options is gone; accent, font and language still follow EllesmereUI.
- RestedXP group window: a list to pick the player instead of tabs, and the height always follows the steps.
- GearQuest and ShortestPathForever: nothing is left on the screen of their arrows while ours leads.
- Resetting the options reloads the interface reliably.
- New logo.
- New folder `BeautifulSkins_Navigation`: restart the game after the update.

## 0.2.29 (2026-12-22)

- GearQuest 1.5.6: our arrow reads GearQuest's translated distance again, so the distance unit you chose (yards or metres)
  works in every language; zone and hunt names, and the descriptions in the tracker column, follow GearQuest's language.

## 0.2.28 (2026-12-21)

- RestedXP group window: long player names no longer run under the close button. The tabs share the row: the active
  name stays whole, the others are shortened with "...".
- OpenMap: when OpenMap takes over placing Questie's icons a little later, our module steps aside at once.

## 0.2.27 (2026-12-21)

- Attune: works with Attune 16001-52, including its colour-blind mode: progress and dungeon colours follow Attune's setting at once.
- ShortestPathForever 1.59: the walking route, its marks and the numbers on the world map take the accent colour again;
  the blue of stretches under a roof (caves) stays.
- ShortestPathForever's newer options are on our pages: line style, line on the world map and minimap, later stops, size
  of the minimap trail, original map icons, compass without a journey, height of the journey tracker. "Remember your own
  journey" is gone, ShortestPathForever always does that now.
- OpenMap 0.8.19: three new options on their pages (highlight a quest on click, widen the window for the quest log, find
  a place on the title bar). With the new Questie, OpenMap places Questie's icons itself; our module leaves them alone.
- Tested with EllesmereUI 10.2.3 and its own quest tracker.

## 0.2.26 (2026-12-08)

- Waypoint UI: optional ground beam from the pinpoint plate down to the target point, with width and opacity.
- Waypoint UI: hide or resize the chevrons under the plate, set the plate's height above the target, and set the width and
  height of the far-range beam. Defaults keep Waypoint UI's own look.
- OpenMap 0.8.17: per-kind icon sizes and the Questie icon layer follow OpenMap's new code; the 8 new OpenMap options sit on
  their pages (battleground maps, game map pin, TomTom waypoint, distance in meters, lock window, modern trainer icons,
  terrain view); hearthstone button in the map menu and as a quick button.

## 0.2.25 (2026-12-08)

- RestedXP: placement mode (`/brxp place`, or "Place windows" on the RestedXP › General page): placeholders for the item and
  target boxes and the party steps window, so you can dock them without a group or a quest. RestedXP's "Lock Frames" is
  lifted while it runs and given back afterwards. Ends on Done, ESC or when combat starts.
- RestedXP: on the left and right edges of the guide window the party window and the step boxes can sit anywhere on the screen's
  height (beside the step list or below the window), and both may share the same side.
- RestedXP: a party window left free in placement mode goes to that place, also when you are not in a group yet.

## 0.2.24 (2026-12-08)

- RestedXP: the "Active Party Steps" window (your group's steps) and the Leveling Report have the skin look: tabs
  with the player names, step cards with a badge, footer and size grip.
- RestedXP: the party window docks on the guide window like the item and target boxes, right of it by default and
  moving with it. Drag it along an edge or to another edge; drop it away from the window and it moves freely (the
  option "Dock group steps to the window" turns off), drop it next to an edge and it docks again. It never takes the
  top edge (the step list sits there) or the edge of the boxes, and it switches sides when the screen has no room.
- RestedXP: "Hide in combat" and "Hide in instances" of the guide window are set back to off once (both are off by
  default; older versions had saved "Hide in instances" as on). Switch them on again if you want them.
- Options in EllesmereUI: the RestedXP module is called "RestedXP" (was "Guide window"), and the page "General" under
  General is now "Language & integration". Fixed: that page showed the RestedXP options instead of its own.

## 0.2.23 (2026-12-02)

- RestedXP arrow: dead or a ghost, it points to your corpse (along ShortestPathForever's route when it leads, else
  straight) instead of the guide's step.
- RestedXP arrow: when your own journey ends (you arrive, or clear it), the route to the guide's step is planned again
  at once instead of staying empty until you press the switch button.
- Fixed: RestedXP route pins on the world map are found when ShortestPathForever adds its map layer late.
- Fixed: the screen pin of a journey keeps its colour when ShortestPathForever shows it again.
- Fixed: a GearQuest hunt is recognised as ours even when another addon changes the journey at the same moment.
- Fixed: an OpenMap button added since the last change goes to the end of the bar instead of the front.
- Works with Attune 16001-46. Dungeon and raid steps, which Attune now tints orange and red, keep their state colour
  instead of falling back to the neutral look, and show Attune's orange or red edge. The new "Follow up" box under
  dungeon chains gets the same frame as the "Inside the dungeon" box.

## 0.2.22 (2026-11-24)

- RestedXP guide window: "Hide in instances" is now off by default, so the window stays visible in dungeons and
  in combat. Existing settings are kept.

## 0.2.21 (2026-11-22)

- Works with OpenMap 0.8.12. The map menu has OpenMap's five new settings on their own pages: "Arrow size" and "Your
  arrow over everything" (greyed out while "Your arrow" is off) and "Say when OpenMap has an update" (On the map),
  "Show places to explore" (Look), and "Right-click zooms out" (Window and buttons). The page "New in OpenMap" stays
  empty.

## 0.2.20 (2026-11-22)

- RestedXP arrow: works with ShortestPathForever 1.45.0. Its bronze goal pin (a journey that is planned but not guided)
  takes the accent colour like the gold one. Since 1.45.0 a RestedXP journey places no waypoint on its bends, so the
  arrow points straight at the guide's target there; your own journeys still follow every bend.
- RestedXP arrow: on the way to a goal on another continent (boat, zeppelin) it no longer says "Arrived" when you come
  close to a bend; "Switch target" no longer lets an old map pin of yours take the place of the next bend.
- GearQuest: the key "Open or close the GearQuest window" also works while the pack "More skins" is switched off.
- Theme editor: a copy or a rename to a name already taken keeps its number within the name's length limit.

## 0.2.19 (2026-11-21)

- Dungeon Journal: in the boss symbols panel a cut-off boss name shows in full on mouse-over, the hint text never runs
  into the rows, and a click anywhere outside the panel closes it.

## 0.2.18 (2026-11-21)

- New skin for Dungeon Journal's dungeon tracker: flat panel in the accent, the time, mob XP and gold on one band, round
  boss portraits with a ring and a check once killed, and a progress bar of the bosses killed.
- Dungeon Journal: Shift-left-click on a living boss's portrait in the tracker targets it and puts a raid symbol on it,
  when it is in range. Every boss has its own symbol (star, circle, diamond, ... in tracker order; the skull stays with
  the rares), shown as a badge on its portrait. The gear in the tracker's header picks the symbol per boss.

## 0.2.17 (2026-11-19)

- Works with OpenMap 0.8.10. The map menu shows OpenMap's new setting "Dungeon maps inside dungeons" on the page
  Dungeons.
- GearQuest: a key binding "Open or close the GearQuest window" (Game menu > Options > Key Bindings > AddOns >
  BeautifulSkins), the same as /gq.
- Attune: works with Attune 16001-43 (search finds the new dungeon quests).

## 0.2.16 (2026-11-14)

- RestedXP: "Switch target" broke ShortestPathForever's guidance when the journey already led to that place: the route
  stayed on the map, but its next bend and the arrow's aim were gone and further clicks changed nothing. The switch
  now leaves ShortestPathForever's bend alone there and starts its guidance again when it had stopped or given way.
- RestedXP: the arrow shows the distance to the bend it points at and the journey's time left, the same numbers as
  ShortestPathForever's compass.

## 0.2.15 (2026-11-14)

- Theme editor: long names of own themes are shortened without splitting a character, so a name with umlauts no
  longer ends in a broken character.

## 0.2.14 (2026-11-14)

- Works with OpenMap 0.8.9. The map menu has OpenMap's new settings on their own pages: "Map brightness" (Look),
  "Dungeon maps" and "Dungeon maps from the minimap" (Dungeons), "Guild members" next to "Friends" and "Hide world
  markers in instances" (On the map), "Map with the Gamepad UI (test)" (Window and buttons), and "Follow new pins",
  "Send new pins to group" and "Auto-add group's pins" (Pins and quill). The page "New in OpenMap" stays empty.
- RestedXP: works with ShortestPathForever 1.37.1. Numbered stop markers take the accent colour again, the restyled
  compass keeps its look when ShortestPathForever repaints it at a stop, and distances in metres match
  ShortestPathForever's numbers (the game's yards with the unit word "m").

## 0.2.13 (2026-11-13)

- RestedXP: on a RestedXP journey the arrow could point straight at the step's target and Waypoint UI named a
  "Map Pin" of yours instead of the route's next bend. The guide's bend now stays tracked when RestedXP pins its
  quest, so ShortestPathForever keeps writing it. `/brxp nav` shows ShortestPathForever's saved bend.
- RestedXP: while the arrow is on, Waypoint UI's "Auto-Track Pin" (with "from Link") and "Use Waypoint UI Map Pins"
  are switched off too, like "RestedXP support"; switching the arrow off gives your values back.

## 0.2.12 (2026-11-12)

- Fix: the white quest objectives at the edge of the screen (and the missing waypoint) after a RestedXP step
  no longer stay. RestedXP pins the quest of the active step, ShortestPathForever read that as your own click and gave
  up its waypoint; the guide's journey is now set again by itself (your own quest clicks stay yours).

## 0.2.11 (2026-11-10)

- Works with Attune 16001-39.
- Search: attunements in a category you switched off in Attune's options (new in 16001-39) are no longer found, as
  they are no longer in Attune's list.
- Search: with Attune's new "Deadmines as DM" option, the short code shown and searched follows it (VC or DM, and
  "Dire Maul" for the two Dire Maul entries).

## 0.2.10 (2026-11-08)

- Fix: the RestedXP guide window no longer makes a steady stream of garbage that ended in stutters. RestedXP
  updates its steps several times per tick, and the list of upcoming steps was drawn again each time; it now draws
  only when a step it shows changes (its text, the progress, the mouse wheel, a step done). With the world map open,
  the look for ShortestPathForever's map pins no longer goes through every pin of every addon four times a second.
- Fix: OpenMap with Questie: icons Questie draws while the map is open (a townsfolk kind switched off and on
  again, Questie's map icons back on, a new quest) show at once instead of only after closing and reopening the map.
  Questie set them back under OpenMap's map art right after OpenMap had lifted them.
- ShortestPathForever: the route's next bend on the minimap is in the accent colour too. The game draws that waypoint
  itself, so a marker of ours in the accent now sits over it (held on the minimap's rim when the bend is further
  away, as the game does). Your own waypoints keep the game's look.
- Fix: closing GearQuest's arrow cancels only its own hunt. A journey you started after it (a map click, /way, the
  target switch) stays.
- Fix: with Waypoint UI, the arrow follows its navigation only while Waypoint UI tracks it (only then does
  ShortestPathForever hand its bends over). A pin of yours that Waypoint UI just holds is no longer taken for a bend.
- Fix: a waypoint the game keeps hidden (restricted maps) is left alone instead of being read for the minimap marker.
- Settings that ShortestPathForever adjusts when they are set (a slider's step) keep SPF's value, without a /reload
  hint.
- Less work in the background: the world map's pin watch runs only while the map is open, the minimap marker only
  while the route's accent colour is on, and the look for ShortestPathForever's arrow, compass and screen pin only
  during a journey (never without ShortestPathForever).
- With Waypoint UI tracking the route's bends, the minimap marker and OpenMap's waypoint marker take the accent too
  (the arrow, the minimap and OpenMap now share one check for "this waypoint is the route's bend").
- OpenMap: switching map pins or the quill back on puts their buttons back where they were instead of at the end
  of the row.
- OpenMap 0.8.2: the map menu has OpenMap's new settings. Friends and guild and Share where you are (On the map),
  the darkening's colour and its default (Look), Ctrl-click drops a pin (Pins and quill; with map pins off a
  Ctrl-click still does nothing). Reset size and place is OpenMap's own now (greyed while Move Any places the map).
- OpenMap: a gear at the top of the map menu opens OpenMap's own options window. The menu stays open and shows the
  changes made there.
- OpenMap: settings a newer OpenMap brings show up by themselves on a page "New in OpenMap", under OpenMap's own
  names, until BeautifulSkins sorts them in. Tested with OpenMap 0.8.2.
- OpenMap: a size of its own for each kind of icon, on top of OpenMap's icon size (section Size by kind): dungeons,
  flight masters, boats, zeppelins, the quests in your log, party, friends and guild, map pins, map notes and the
  waypoint on the page On the map, each kind of townsfolk on its page. 100 % is as big as every other icon; changes
  show at once. Questie's icons keep the size Questie's options give them.

## 0.2.9 (2026-11-07)

- With Waypoint UI: while the BeautifulRestedXP arrow is on, Waypoint UI's "RestedXP support" is switched off (and
  back on when you switch our arrow off). It made a navigation of its own to every RestedXP target, and while it was
  tracked ShortestPathForever handed its bends to Waypoint UI, where they landed in the map's corner: journeys showed
  no bends after a reload until that waypoint was clicked away.
- ShortestPathForever 1.22.46 and later: its own gold goal pin and, since 1.22.48, its numbered markers for stops
  and turns (world map, minimap, compass, on screen) are in the accent colour again, and with OpenMap the waypoint
  marker of the route's next bend too (your own waypoints keep their gold).
- Switching the target (RestedXP step, your own journey, a GearQuest hunt) first clears a waypoint that was still on
  the map. Such a leftover waypoint made ShortestPathForever skip the bends, and the arrow pointed at the end.

## 0.2.8 (2026-11-07)

- OpenMap fix: with map pins off, Ctrl-click on the map now does nothing at all. Before, it set the game's waypoint or
  planned a ShortestPathForever journey, and during a journey it could leave a stray waypoint behind and break the
  next Shift-click.

## 0.2.7 (2026-11-07)

- New: OpenMap. The OpenMap button on the map opens a new menu in the BeautifulSkins look: search, one row of quick
  buttons and the settings in eight pages (On the map, Dungeons, Townsfolk, Look, Up close, Window and buttons, Pins and
  quill, Other addons) with switches, sliders and choices instead of one long list of tick boxes. The same pages are in
  the BeautifulSkins options (More skins > OpenMap). Switch it off under More skins > Skins.
- OpenMap's map pins and its quill can each be switched off completely (More skins > Skins, or Pins and quill in the
  menu). It works at once; switching on again brings back your pins, drawings and buttons. With pins off, Ctrl-click on
  the map sets nothing; with ShortestPathForever it plans a journey there, as Shift-click does.
- The OpenMap menu has the language choice too (Window and buttons), with a button to reload.

## 0.2.6 (2026-11-07)

- RestedXP fix: after you set your own waypoint (Shift-click on the map), the arrow pointed at the RestedXP target while the
  distance and name were those of your waypoint. ShortestPathForever first gives back the waypoint that stood before
  the guide's journey; the arrow now follows only waypoints ShortestPathForever set itself and otherwise points
  straight at your target until the route's first bend is placed. This also applies with "Arrow to the next map marker".

## 0.2.5 (2026-11-06)

- RestedXP: new option "Show the BeautifulRestedXP arrow" (Navigation > Arrow), on by default. Switch it off when another
  addon such as TomTom shows the way. GearQuest hunts then use GearQuest's own arrow.
- ShortestPathForever's own arrow now stays invisible while this arrow is on, so you always see one arrow. "Show direction
  arrow" in ShortestPathForever stays on, because it gives this arrow the bends of the route; switching this arrow off
  puts your ShortestPathForever setting back. The option "Hide the ShortestPathForever arrow" is gone.

## 0.2.4 (2026-11-06)

- ShortestPathForever: the journey and its markers now follow the accent colour everywhere: the goal pin and ring on
  the minimap, the route, stop buttons and numbers on the world map, the boat and zeppelin lines and the glow of a
  hovered dock, the flight master's tracked mark, and the compass and screen pins. Changing the accent repaints all of
  it at once. Transport and flight master icons keep their look.
- The option is now called "Route and markers in the accent colour" (RestedXP options, Navigation > Map, section Map).

## 0.2.3 (2026-11-06)

- Tested with Attune 16001-37.
- Attune's new "Will not do" checkbox at the bottom right of the chain has the same flat look, and attunements you set
  aside are greyed in the list.
- Attune's Character Progression chains: the cards show the name of each goal, and their counts update while the chain
  is open.
- New: ShortestPathForever's route on the minimap takes the accent colour (RestedXP options, Navigation > Map; on by
  default, off gives the route its own colours back).
- Fix: a character without a second name is recognised by the Attune skin.

## 0.2.2 (2026-11-05)

- Fix: with ShortestPathForever following a RestedXP guide, the target no longer switches on and off several times a
  second in a looping kill area. RestedXP's own arrow is now made invisible instead of being switched off through its
  "Hide waypoint arrow" setting, which disturbed the guide's looping waypoints. The setting is cleaned up on the first
  start.

## 0.2.1 (2026-11-05)

- Fix: the RestedXP guide window no longer jumps when you let go of its size grip. The top edge stays where it is,
  the width stays as dragged, and the height goes back to the height of the rows.

## 0.2.0 (2026-11-05)

BeautifulSkins now also contains the former addons **BeautifulAttune** and **EUI RestedXP Skin**. Update by replacing the
folders; the four folders of the package belong together.

- **Attune** and **RestedXP Guides** skins are part of BeautifulSkins (their settings are taken over on the first
  start). Attune's second window "Attune: Next" is skinned as well, and the Attune header has two new buttons: one
  switches that window on and off, one opens Attune's own options. Tested with Attune 16001-35.
- **Thirteen themes** instead of seven: Standard, Graphite, Midnight, Frost, Nord, Emerald, Ember, High contrast, Light,
  Rosé, Parchment, Classic and, with EllesmereUI, EllesmereUI. A theme gallery shows them side by side.
- **Theme editor**: make your own themes from any theme, pick every colour, see the contrast live, and share a theme
  as a code (export / import).
- Every theme was checked for readable contrast (WCAG 4.5:1); a class or own accent colour is adjusted where it is
  used as text.
- **One arrow for GearQuest Forever and RestedXP**: GearQuest hunts run as ShortestPathForever journeys on the arrow of
  the RestedXP skin; a switch (guide window, tracker, Shift-click on the arrow, key bindings, `/brxp target`) goes back
  and forth between the guide's target and your own journey. While that arrow runs, GearQuest's own arrow options are off.
- New arrow option **Arrow to the next map marker** (the marker tracked right now, as ShortestPathForever's own arrow),
  and the arrow shows the distance to the next bend while the goal is on another continent.
- Own options window when EllesmereUI is not installed: themes, bundled fonts, accent colours, minimap button and quick
  actions; with EllesmereUI the same pages appear in its options window (switchable).
- The skins are separate folders that BeautifulSkins loads; each one can be switched off under General.
- Fixes: dragging the Attune list's scroll bar follows the mouse; the RestedXP guide window keeps its place when its size
  grip is dragged.

## 0.1.0 (beta)

First public version, built for WoW: Forever (Interface 16001). Tested with GearQuest Forever 1.0.4, SkillUp Forever
0.18.13, Whisper Messenger 2.1.0, Waypoint UI 1.7.4 and EllesmereUI 9.6.1.

- GearQuest Forever: tracker in the EllesmereUI quest tracker look, or as a section of the Forever tracker column;
  arrow with four styles, three colour modes, size, yards or metres, distance and hunt name, above the tracker or free
  and movable; flat main window and settings, simulator and filter pages; flat upgrade bar, toast and guide bubble.
- SkillUp Forever: tracked reagents section in the EllesmereUI quest tracker look.
- Whisper Messenger: dark preset, flat frame and EllesmereUI font; chat button in the EllesmereUI chat sidebar (or a
  corner of the chat) with the number of unread whispers and a glow; Whisper Messenger's own icons can be hidden.
- Waypoint UI: accent colour for waypoint, beam, pinpoint and navigator, EllesmereUI font for the texts.
- Options in EllesmereUI's options window or in the game menu; accent from EllesmereUI, class colour or your own colour;
  English and German.
