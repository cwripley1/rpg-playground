# RPG Playground

A small top-down game made with Godot 4.8, the Ninja Adventure art, and a hero
made from Liberated Pixel Cup (LPC) art.

Collect all 5 books. Each touch from a guard costs a heart, and you have 3.
Move with the on-screen stick, the arrow keys, or WASD.

The round buttons on the right swing the sword (J or Space) and use the active item (K).
The button on the left opens the item wheel (Tab or I), which pauses the game: tap an
item to make it active. Items you haven't found yet show as empty slots.

## Open it
1. Get Godot 4.8 (standard version): https://godotengine.org/download
2. Clone or download this repository, then in Godot choose Import and pick `project.godot`.
3. Press Play (F5 on a computer).

## Where things are
- `main.tscn`, `main.gd`: the level, and the win and lose rules
- `player/`: walking, animation, hearts
- `enemy/`: guards that walk back and forth
- `book/`: the pickup
- `hud/`: hearts, count, touch stick, sword and item buttons, item wheel, end message
- `items/`: the item list (`items.gd`) and the bomb
- `world/tileset.tres`: the tiles you paint with
- `world/map_layout.txt`: the map as a text picture, one character per tile. `tools/build_map.gd` turns it into the map in `main.tscn` (the key is at the top of that script). The shrine is in the middle, Stone Grove to the west, Gale Cliffs to the north, Tide Lake to the east and Ember Caves to the south, as in `LORE.md`
- `art/`: images, font and music, with credits. `art/ui/` is drawn by `tools/make_ui_art.py`

## Three easy first changes
1. Click `Player` in `main.tscn` and change Speed in the Inspector.
2. Select a book under `Books`, press Ctrl+D, and drag the copy somewhere. The count updates itself.
3. Select `Obstacles` and paint more trees. Everything on that layer's "Solid things" tiles blocks the hero, and so does deep water. For bigger changes, edit `world/map_layout.txt` and run `godot --headless --path . --script tools/build_map.gd`, which repaints the map.

## Shipping

Each pull request is played through by `check.yml`. Each push to `main`, unless it only
changes Markdown files, is tested, signed and published by `release.yml` as a GitHub
Release with `RpgPlayground.apk`. Obtainium installs it from there.

To run the same test yourself on Linux: `tools/install_godot.sh`, then `tools/test.sh`.

The workflow needs two repository secrets: `KEYSTORE_BASE64` (the signing key file, as
base64) and `KEYSTORE_PASSWORD`. Keep a backup of both. Never commit them.

### What must stay the same

Installed apps can only update if these never change:

- **The signing key** (alias `rpgplayground`) **and the app ID**, `io.github.cwripley1.rpgplayground`.
- **The name `release.yml`.** The version code is the workflow's run number. Renaming the file restarts it at 1, and Android rejects lower numbers.
