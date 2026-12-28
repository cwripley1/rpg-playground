extends SceneTree
## Tests the headless agent playtesting harness (tools/game_state.gd and tools/agent_driver.gd):
## 1. Verifies GameState.snapshot() on both the overworld (main.tscn) and Rootstone Hollow
##    (player pose, HUD/dialogue, progress, ASCII grid, doors, push stones, plates, Warden).
## 2. Runs tools/agent_driver.gd in a real subprocess with a strict input-only JSONL command
##    script that walks Room 1, reads the locked bars note, walks into Room 2, pushes the
##    stone onto HeldPlate using only movement commands, and walks into Room 3.
## Run with: godot --headless --fixed-fps 60 --path . --script tests/agent_driver_test.gd

const GameState := preload("res://tools/game_state.gd")

var failures := 0
var Progress: Node


func _initialize() -> void:
	Dialogue.instant = true
	run()


func run() -> void:
	HeartPickup.drop_chance = 0.0       # guards leave no hearts unless a test asks for one
	Progress = root.get_node("Progress")
	Progress.save_path = "user://agent_driver_test_save.json"
	Progress.reset()

	await test_overworld_snapshot()
	await test_dungeon_snapshot()
	test_agent_driver_jsonl_end_to_end()

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func test_overworld_snapshot() -> void:
	change_scene_to_file("res://main.tscn")
	await frames(8)
	var snap: Dictionary = GameState.snapshot(self, {"grid": true, "grid_radius": 6})
	check(snap.get("mode") == "overworld" and snap.get("scene") == "Main",
			"overworld snapshot reports mode=overworld and scene=Main")
	check(snap.get("area") == "Shrine", "overworld snapshot identifies current area (Shrine)")
	var p: Dictionary = snap.get("player", {})
	check(p.get("health") == 3 and p.get("max_health") == 3 and p.get("tile") is Array,
			"overworld snapshot includes player health, max_health, and tile")
	var grid: Dictionary = snap.get("grid", {})
	check(grid.get("width") == 13 and grid.get("height") == 13 and "@" in "".join(grid.get("rows", [])),
			"overworld snapshot builds a local ASCII walkability grid centered on @")
	var json_str := JSON.stringify(snap)
	check(JSON.parse_string(json_str) is Dictionary, "overworld snapshot round-trips cleanly through JSON")


func test_dungeon_snapshot() -> void:
	change_scene_to_file("res://dungeon/rootstone_hollow.tscn")
	await frames(8)
	var snap: Dictionary = GameState.snapshot(self, {"grid": true})
	check(snap.get("mode") == "dungeon" and snap.get("dungeon_room") == "1" and snap.get("room_name") == "Mossgate",
			"dungeon snapshot reports mode=dungeon, room 1, and room name")
	var grid: Dictionary = snap.get("grid", {})
	check(grid.get("width") == 19 and grid.get("height") == 11 and grid.get("rows", []).size() == 11,
			"dungeon snapshot includes full 19x11 ASCII room grid")
	var entities: Dictionary = snap.get("entities", {})
	check(entities.get("doors", []).size() == 4, "Room 1 snapshot lists all 4 doors with open/locked state")
	# Check Room 8 snapshot includes full Warden state
	current_scene.load_room("8", &"south")
	await frames(3)
	var snap8: Dictionary = GameState.snapshot(self, {"grid": true})
	var warden = snap8.get("entities", {}).get("warden")
	check(warden is Dictionary and warden.get("health") == 6 and warden.get("phase") == 1
			and warden.get("knot_exposed") == false and "W" in "".join(snap8.get("grid", {}).get("rows", [])),
			"Room 8 snapshot exposes Warden HP, phase, knot state, and W on the ASCII grid")


func test_agent_driver_jsonl_end_to_end() -> void:
	var cmd_path := "/tmp/agent_driver_test_cmds.jsonl"
	var out_path := "/tmp/agent_driver_test_out.jsonl"
	# Strict input-only script: inspect Room 1, press E on west bars, walk east to Room 2,
	# walk above PushStone, push it down 2 tiles, walk left of it, push it right 5 tiles onto
	# HeldPlate, then walk south through the opened stone door into Room 3!
	var cmds := [
		{"cmd": "state", "grid": true},
		{"cmd": "walk_to", "tile": [1, 5]},
		{"cmd": "interact"},
		{"cmd": "walk_to", "tile": [17, 5]},
		{"cmd": "move", "dir": "right", "frames": 45, "stop_on_transition": true},
		{"cmd": "walk_to", "tile": [5, 2]},
		{"cmd": "move", "dir": "down", "frames": 38},
		{"cmd": "wait", "frames": 14},
		{"cmd": "walk_to", "tile": [4, 2]},
		{"cmd": "walk_to", "tile": [4, 5]},
		{"cmd": "move", "dir": "right", "frames": 102},
		{"cmd": "wait", "frames": 14},
		{"cmd": "state", "grid": true},
		{"cmd": "walk_to", "tile": [9, 9]},
		{"cmd": "move", "dir": "down", "frames": 45, "stop_on_transition": true},
		{"cmd": "quit"},
	]
	var f := FileAccess.open(cmd_path, FileAccess.WRITE)
	for c in cmds:
		f.store_line(JSON.stringify(c))
	f.close()
	if FileAccess.file_exists(out_path):
		DirAccess.remove_absolute(out_path)

	var godot_bin := OS.get_executable_path()
	var project_dir := ProjectSettings.globalize_path("res://")
	var output := []
	var code := OS.execute(godot_bin, [
		"--headless", "--fixed-fps", "60",
		"--path", project_dir,
		"--script", "tools/agent_driver.gd",
		"--",
		"--scene", "res://dungeon/rootstone_hollow.tscn",
		"--save-path", "user://agent_driver_subproc_save.json",
		"--commands", cmd_path,
		"--output", out_path,
	], output, true)
	var raw_log := "\n".join(output)
	check(code == 0 and not ("SCRIPT ERROR" in raw_log),
			"agent_driver.gd exits 0 cleanly without script errors")

	var lines := FileAccess.get_file_as_string(out_path).strip_edges().split("\n", false)
	check(lines.size() == cmds.size(), "agent_driver.gd writes one JSON response per command (%d/%d)" % [lines.size(), cmds.size()])
	if lines.size() < cmds.size():
		return

	var res := []
	for line in lines:
		res.append(JSON.parse_string(line))

	check(res[0].get("ok") == true and res[0]["state"].get("dungeon_room") == "1",
			"driver initial state starts in Room 1")
	check("Iron bars" in String(res[2]["state"]["hud"].get("note", "")),
			"driver interact command triggers Room 1 locked west bars HUD note")
	check(res[4].get("transitioned") == true and res[4]["state"].get("dungeon_room") == "2",
			"driver move command walks through Door_East into Room 2")
	var room2_state: Dictionary = res[12]["state"]
	var plates: Array = room2_state["entities"].get("plates", [])
	var doors: Array = room2_state["entities"].get("doors", [])
	var south_open := false
	for d in doors:
		if d.get("side") == "south" and d.get("is_open") == true:
			south_open = true
	check(plates.size() == 1 and plates[0].get("pressed") == true and south_open,
			"driver solves Room 2 push-block puzzle purely through movement inputs")
	check(res[14].get("transitioned") == true and res[14]["state"].get("dungeon_room") == "3",
			"driver walks through opened Room 2 south door into Room 3")


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1
