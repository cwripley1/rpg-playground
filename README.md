# RPG Playground

A small top-down game made with Godot 4.8, the Ninja Adventure art, and a hero
made from Liberated Pixel Cup (LPC) art.

Collect all 5 books. Each touch from a guard costs a heart, and you have 3.
Move with the on-screen stick, the arrow keys, or WASD.

## Open it
1. Get Godot 4.8 (standard version): https://godotengine.org/download
2. Clone or download this repository, then in Godot choose Import and pick `project.godot`.
3. Press Play (F5 on a computer).

## Where things are
- `main.tscn`, `main.gd`: the level, and the win and lose rules
- `player/`: walking, animation, hearts
- `enemy/`: guards that walk back and forth
- `book/`: the pickup
- `hud/`: hearts, count, touch stick, end message
- `world/tileset.tres`: the tiles you paint with
- `art/`: images, font and music, with credits

## Three easy first changes
1. Click `Player` in `main.tscn` and change Speed in the Inspector.
2. Select a book under `Books`, press Ctrl+D, and drag the copy somewhere. The count updates itself.
3. Select `Obstacles` and paint more trees. Everything on that layer's "Solid things" tiles blocks the hero.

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
