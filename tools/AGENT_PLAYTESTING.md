# Agentic Playtesting Harness

Because 3D rendering (`view3d_v2/`, `dungeon/dungeon_view_3d.gd`) is a read-only mirror of the 2D gameplay tree and all controls flow through Godot's input actions, agents can playtest the real game headlessly (or with rendered 2.5D screenshots) using only real player inputs.

## Components

- [`tools/game_state.gd`](game_state.gd) — Pure read-only observer (`GameState.snapshot(tree, options)`) returning a JSON-serializable snapshot of the active screen (with `cutscene: true` while a dungeon cutscene holds the hero), player pose/health/items/interactable, HUD notes & dialogue, `Progress` flags, live entities (doors, push stones, plates, crystals, pillars, turning stones, guards, Warden boss, books, chests, blockers), and a compact ASCII walkability grid.
- [`tools/agent_driver.gd`](agent_driver.gd) — Strict **input-only** CLI driver reading newline-delimited JSON commands (from `--commands <file.jsonl>` or stdin) and emitting one JSON response per command (to stdout and optionally `--output <file.jsonl>`). It never teleports the player or calls internal puzzle/combat hooks.

## Running

### Fast headless gameplay validation
```bash
$HOME/godot/godot --headless --fixed-fps 60 --path . --script tools/agent_driver.gd -- \
  --scene res://dungeon/rootstone_hollow.tscn \
  --commands /tmp/play.jsonl \
  --output /tmp/out.jsonl
```

### Interactive stdin/stdout loop
Omit `--commands` to stream JSON commands on stdin and read JSON snapshots back on stdout:
```bash
$HOME/godot/godot --headless --fixed-fps 60 --path . --script tools/agent_driver.gd -- \
  --scene res://main.tscn
```

### Visual 2.5D validation with screenshots
Run under `xvfb-run` with `--rendering-driver opengl3` and `--view3d-v2`, then issue `{"cmd": "screenshot", "path": "/tmp/room.png"}` commands to inspect rendered 2.5D frames:
```bash
xvfb-run -a $HOME/godot/godot --path . --rendering-driver opengl3 --resolution 1280x720 \
  --script tools/agent_driver.gd -- \
  --view3d-v2 --scene res://dungeon/rootstone_hollow.tscn \
  --commands /tmp/play.jsonl --output /tmp/out.jsonl
```

## CLI Flags (after `--`)

- `--scene <res://...>` — Initial scene (`res://main.tscn`, `res://dungeon/rootstone_hollow.tscn`, or `res://start/start_screen.tscn`).
- `--save-path <user://...>` — Isolated save file path (defaults to `user://agent_driver_save.json` and resets on start unless `--keep-save` is passed).
- `--keep-save` — Keep existing save file instead of resetting.
- `--items sword,bombs` — Optional comma-separated starting items for targeted room testing.
- `--room <id>` and `--room-side <south|north|east|west>` — With the dungeon scene, start in that Rootstone Hollow room (`1`–`9` or `R`), entering from that side (default `east`). Setup only, like `--items`; everything after it is real input.
- `--real-dialogue` — Keep typewriter dialogue delays instead of `Dialogue.instant = true`.
- `--commands <path.jsonl>` — Batch command file; omit to read from stdin.
- `--output <path.jsonl>` — Mirror JSON responses cleanly to a file (free of Godot startup banners).

## Commands

| Command | Arguments | Behavior |
|---|---|---|
| `state` | `grid?: bool`, `grid_radius?: int` | Return current `GameState` snapshot |
| `start_slot` | `slot: 1\|2\|3` | Tap a save slot on `StartScreen` |
| `move` | `dir`, `frames?`, `stop_on_transition?` | Hold real movement actions (`up`, `down`, `left`, `right`, diagonals) |
| `walk_to` | `tile: [x,y]` or `x, y`, `max_frames?`, `tol?` | Steer toward a point using only movement inputs; reports `arrived` / `stuck` / `transitioned` |
| `interact` | `wait_frames?` | Press `E` (`interact`) |
| `attack` | `dir?`, `wait_frames?` | Optionally turn, press `J` (`attack`) |
| `use_item` | `dir?`, `wait_frames?` | Optionally turn, press `K` (`use_item`) |
| `choose_item` | `item: "boots"\|"bombs"\|"flippers"` | Open item wheel (`I`) and select slot |
| `talk` | — | Press `T` to talk to Kit |
| `advance_dialogue` | `all?: bool` | Advance open dialogue box |
| `toggle_map` | — | Press `M` to open/close the map |
| `play_again` | — | Trigger HUD Play Again after game over |
| `wait` | `frames: int` | Advance simulation by N physics frames |
| `screenshot` | `path: string` | Capture rendered viewport PNG (requires non-headless display / `xvfb-run`) |
| `quit` | — | Exit cleanly |
