# RPG Playground

A small top-down game made with Godot 4.8, the Ninja Adventure art, and a hero
made from Liberated Pixel Cup (LPC) art.

It tells the story of "The Keeper of Lanternvale" (see `game design/LORE.md`; puzzle ideas for later rooms are in `game design/PUZZLE_PRIMITIVES.md`, combat rules are in `game design/COMBAT.md`, and dungeon designs are in `game design/dungeon design/`). The game starts in a forest
glade at the Life Tree, whose leaves are grey while the Spirit Gems are gone and turn green as
they come home. Maren, the old Keeper, stands turned to stone at the shrine door. Kit, a grumpy
wisp of pale green smoke who lives in her lantern, floats beside the hero and talks in a pop-up
box: the quest at the start, each of Maren's journal pages (the books), each gem, Corvin inside
the shrine, and the ending. Tap the Talk button under the map button, press T, or tap Kit to
ask what to do next. Alone, the game pauses while the box is open; in co-op it doesn't, and
only your own hero waits. Each story moment shows once per save file.

Each area has 5 books. Find all 5 and two chests appear there: one holds the area's Spirit Gem,
the other the item that opens the next area (see `game design/LORE.md`). Bring all four gems to the inner
shrine in the middle to light it and win. Guards are solid, so you bump into them. A guard
with you in reach growls and strikes once a second, and each strike that lands takes a heart.
The sword fights back: each hit flashes the guard, knocks it back and stops its strike for a
moment, and two hits defeat it, until the level starts again. You start with 3 hearts, and each Spirit Gem adds one more and fills them all again (7 with all
four). Walking into a hole drops you in: you lose a heart and start again at its edge, on the
side you came from, so the jump boots are still the way across. A few pits sit off the paths
too. Losing the last heart ends the run; Play again starts back at the shrine, keeping
everything found.
Move with the on-screen stick, the arrow keys, or WASD.

The game opens on a start screen with three save files. Each shows its Spirit Gems, books
found and items, or "New game" if it's empty: tap one to play it. A used one has a Delete
button that asks first. The cog's **Save files** button goes back to the start screen. Games
saved before there were three files are in save file 1.

The round buttons on the right swing the sword (J or Space), use the active item (K), and open
a chest you're standing next to (the chest button, or E). It lights up when a chest is in reach.
The button on the left opens the item wheel (Tab or I), which pauses the game: tap an
item to make it active. Items you haven't found yet show as empty slots.
The map button under the settings cog (or M) pauses the game and shows the whole map, with a
blinking red dot where the hero is, a small book for each book still to find, each area's gem once
it's found, and a red X on each blocker still in the way. Tap an area to open its own map, drawn
with the real tiles: pinch (or use the mouse wheel) to zoom in and out, drag to move around, and
press Back (or Escape) for the whole map. Tap outside the areas (or M) to go back to the game.

## Open it
1. Get Godot 4.8 (standard version): https://godotengine.org/download
2. Clone or download this repository, then in Godot choose Import and pick `project.godot`.
3. Press Play (F5 on a computer).

## Where things are
- `main.tscn`, `main.gd`: the level, and the win and lose rules
- `player/`: walking, animation, hearts
- `enemy/`: guards that walk back and forth, growl and strike when a hero is in reach, and
  take two sword hits to defeat (`Items.GUARD_SWORD_HITS`)
  (`art/sfx/growl.wav`, `art/sfx/hit.wav` and the hit burst `art/fx/hit_burst.png`, made by
  `tools/make_combat_art.py`, which also makes the hero's falling sound `art/sfx/fall.wav`;
  the burst itself is `fx/hit_burst.tscn`)
- `book/`: the pickup, grouped by area under `Books/` in `main.tscn`, with a reward beep (`art/sfx/book_beep.wav`, made by `tools/make_reward_sound.py`)
- `shrine/`: the inner shrine with its four gem stands; it lights up and wins the game once the hero walks in with all four gems
- `chests/`: the item and gem chests, two per area, hidden until the area's books are found. They're solid; opening one raises what's inside into the air with a four-second fanfare (`art/sfx/chest_fanfare.wav`, made by `tools/make_reward_sound.py`), and the music pauses until it ends
- `hud/`: hearts, count, touch stick, sword and item buttons, item wheel, end message, settings cog,
  and the map screen (`map_screen.gd`, drawn from the level's own tiles each time it opens)
- `items/`: the item list (`items.gd`) and the bomb
- `blockers/`: the shrub (the sword cuts it), the hole (the jump boots jump it), deep water (the flippers swim it) and cracked rock (a bomb breaks it) that close the paths, from `game design/LORE.md`. Their art in `art/world/`, and the small bush that fills gaps too small for a whole tree, is drawn by `tools/make_world_art.py`
- `story/`: the story. `story.gd` adds Maren's statue (solid, beside the shrine door), a Kit
  beside every hero (`kit.gd`), Corvin, the Talk button and the story's moments; `dialogue.gd`
  is the pop-up box with N64-style talking voices (`art/sfx/kit_talk_*.wav`, `corvin_talk_*.wav`,
  `page_tick_*.wav`, made with Piper TTS by `tools/make_story_sounds.py`); every line is in
  `story_lines.gd`. The portraits and Kit's pictures in `art/story/` are drawn by
  `tools/make_story_art.py`. In the 2.5D view, `view3d_v2/glade_v2.gd` draws the Life Tree glade
  and `view3d_v2/story_3d_v2.gd` the statue, Kit and Corvin
- `start/`: the start screen with the three save files (`start_screen.gd`)
- `progress/`: what the hero has found (items, Spirit Gems, opened chests, cleared blockers), saved after every change in save file 1, 2 or 3 (`user://save_<n>.json`) and kept through Play again
- `updates/`: asks GitHub for the newest release when the game opens and from settings
- `net/`: co-op on the same Wi-Fi. `coop.gd` hosts, finds and joins games (see Co-op below)
- `world/tileset.tres`: the tiles you paint with
- `art/world/water.png`: the deep water, with foam along the shore and ripples and sparkles that move (8 frames, 4 a second). `tools/make_water_art.py` draws it (from scratch, so no credit line), `tools/build_water_tiles.gd` puts it in the tileset, and `tools/build_map.gd` paints it on the Water layer. The water is only a picture: the solid copy of the nearby ground under it is what stops the hero
- `world/map_layout.txt`: the map as a text picture, one character per tile. `tools/build_map.gd` turns it into the map in `main.tscn` (the key is at the top of that script). The shrine is in the middle, Stone Grove to the west, Gale Cliffs to the north, Tide Lake to the east and Ember Caves to the south, as in `game design/LORE.md`
- `art/`: images, font, music and sounds, with credits. `art/ui/` is drawn by `tools/make_ui_art.py`,
  the sword sounds in `art/sfx/` are made by `tools/make_sounds.py`, and the hero's walk and
  slash sheets are built from LPC parts by `tools/build_hero.py`. The shrine, where a new game
  starts, has its own music, `art/music/castle_theme.ogg`, an original minuet made by
  `tools/make_music.py` (change `BPM` or `LEAD_DUTY` there and run it again); the other areas
  play `art/theme_plain.ogg`, and `main.gd` fades between them as the hero walks in

## Three easy first changes
1. Click `Player` in `main.tscn` and change Speed in the Inspector.
2. Select a book under `Books`, press Ctrl+D, and drag the copy somewhere. The count updates itself.
3. Select `Obstacles` and paint more trees. Everything on that layer's "Solid things" tiles blocks the hero, and so does deep water. For bigger changes, edit `world/map_layout.txt` and run `godot --headless --path . --script tools/build_map.gd`, which repaints the map.

## Co-op

Two phones on the same Wi-Fi can play together. On the first phone, tap the cog, then
**Play together**, then **Host a game**. On the second, tap the cog, **Play together**,
**Join a game**, and pick the first phone from the list (or type the address the host
screen shows). The screens are in `net/coop_menu.gd`. `net/coop.gd` (the `Coop` autoload)
does the connecting: one phone hosts on UDP port 24680 and says "a game is here" on
the Wi-Fi about once a second on port 24681, and the other phone lists what it hears
and joins. Typing the host's address also works, for Wi-Fi that hides phones from each
other. Both phones must run the same version of the game.

The host plays from one of its save files. The friend can join from the start screen's
**Join a friend**, with no save file: the host sends what it has found, the friend plays
that, and nothing is written to the friend's own save files. When the friend leaves co-op
(or the host goes), the friend goes back to the start screen.

When a friend joins, both phones start the level fresh. `net/coop_level.gd` then sends
this phone's hero (place, facing and look) about 20 times a second, and shows the
friend's hero, with their phone's name over it, gliding between updates. The friend's
hero has no collision: pickups on each phone only see that phone's own hero, and nothing
bumps into the friend's hero.

The host phone owns everything shared. Guards walk on the host, and the joiner's
guards follow them (they're in the `Coop.FOLLOW_GROUP` group). The host's guards decide
every strike, on either hero (`Coop.enemy_growl` and `Coop.enemy_hit`): the joiner hears the
growl, sees the burst, and loses the heart when its own hero was hit. Each player keeps their
own hearts. A sword hit on a guard also goes through the host (`Coop.strike_guard`), which
tells the joiner to flash it or burst it (`Coop.guard_hurt`). Winning, getting caught
and Play again happen on both phones together, and in co-op the item wheel and settings
don't pause the game. A one-time change, like picking up a book, goes through
`Coop.shared(node, method)`: alone it just calls the method; in co-op the host decides
and it happens once on both phones. To share a new thing, like a chest, put it in the
`Coop.SHARED_GROUP` group and call `Coop.shared(self, &"open")` where it would have
called `open()` itself. It must sit in `main.tscn`, so it has the same path on both
phones.

`tools/coop_test.sh` (run by `tools/test.sh`) starts two copies of the game on one
computer and checks that they find each other, connect, refuse a different version,
see each other's heroes walk, share guards and books, end and restart together, and
notice leaving. `tests/coop_screenshots.gd` and `tests/start_screenshots.gd` record
the co-op screenshots (run it under `xvfb-run`, like the settings ones).

## The 2.5D look

The game is drawn in 2.5D by `view3d/`: a 3D world built from `world/map_layout.txt`, a tilted camera, sun shadows, glow and swaying grass, with every 2D sprite (hero, guards, chests, books, blockers, bombs) mirrored as an upright 3D picture by `view3d/sprite_mirror.gd`, and 3D chests, bushes, rocks and bombs from `view3d/things_3d.gd`. The game itself stays 2D underneath, so saves, co-op and the tests didn't change.

The app turns it on with the export feature tag `view3d` (export preset "Android"). On a computer, add `-- --view3d` to the Godot command to see it; without it the editor shows the plain 2D level. `tools/test.sh` runs the play test, the route test and the co-op test both ways. Plan: [feature #32](https://github.com/cwripley1/agent-workers/issues/32).

## Shipping

Each pull request is played through by `check.yml`. Each push to `main`, unless it only
changes Markdown files, is tested, signed and published by `release.yml` as a GitHub
Release with `RpgPlayground.apk`. Obtainium installs it from there.

The game checks for a newer release itself: once when it opens, and from the cog's
**Check for updates**. `build_apk.sh` writes the version (`1.0.<run number>`, the same as
the release tag) into `project.godot`, and **Get the update** opens the release page;
Obtainium installs it. The game doesn't download or install updates itself: versions
1.0.21 to 1.0.2x did, with the install-apps permission, and Play Protect blocked them as
harmful. `build_apk.sh` fails the release if that permission comes back. Builds run from
the editor are called `dev` and don't check by themselves.

To run the same test yourself on Linux: `tools/install_godot.sh`, then `tools/test.sh`.

The workflow needs two repository secrets: `KEYSTORE_BASE64` (the signing key file, as
base64) and `KEYSTORE_PASSWORD`. Keep a backup of both. Never commit them.

### What must stay the same

Installed apps can only update if these never change:

- **The signing key** (alias `rpgplayground`) **and the app ID**, `io.github.cwripley1.rpgplayground`.
- **The name `release.yml`.** The version code is the workflow's run number. Renaming the file restarts it at 1, and Android rejects lower numbers.

### Screens and Lighter graphics

Every screen (start screen, settings, Play together, the map, the item wheel, the end message, and the plate behind the hearts and gems) takes its look from `hud/ui_style.gd`, so changing a color there changes them all. `tools/make_ui_art.py` draws the round buttons and the wheel in the same colors.

Settings has a Graphics button, Full or Lighter, for slower phones. Lighter (`view3d/lighter.gd`) keeps a quarter of the grass blades and turns off the sun's shadows, the glow and the drifting sparkles. The choice is kept in `user://settings.cfg` (`settings/graphics.gd`), apart from the save files. `tests/screens_screenshots.gd` records every screen, phone-shaped, in `tests/screenshots/screens/view3d` (run it under `xvfb-run` with `--resolution 1600x720` and `-- --view3d`).
