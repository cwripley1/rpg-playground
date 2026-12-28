extends SceneTree
## Strict input-only playtesting driver for agents and QA scripts.
## Reads newline-delimited JSON commands (from --commands <file.jsonl> or stdin),
## drives the live game ONLY via real player inputs (movement actions, interact,
## attack, use_item, item wheel, map, dialogue advance), and emits JSON responses
## containing structured GameState snapshots (and optional 2.5D screenshots).
##
## Headless fast run:
##   $HOME/godot/godot --headless --fixed-fps 60 --path . --script tools/agent_driver.gd -- --commands script.jsonl
##
## Rendered 2.5D run (with screenshots):
##   xvfb-run -a $HOME/godot/godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --script tools/agent_driver.gd -- --view3d-v2 --commands script.jsonl

const GameState := preload("res://tools/game_state.gd")
const TILE := 16.0
const DIR_MAP := {
	"up": Vector2.UP,
	"down": Vector2.DOWN,
	"left": Vector2.LEFT,
	"right": Vector2.RIGHT,
	"up_left": Vector2(-1, -1),
	"up_right": Vector2(1, -1),
	"down_left": Vector2(-1, 1),
	"down_right": Vector2(1, 1),
}

var _commands_path := ""
var _output_path := ""
var _output_file: FileAccess = null
var _scene_path := "res://main.tscn"
var _save_path := "user://agent_driver_save.json"
var _keep_save := false
var _real_dialogue := false
var _grant_items: Array[StringName] = []
var _start_room := ""            # Rootstone Hollow room to start in (setup only, like --items)
var _start_side := "east"


func _initialize() -> void:
	_parse_args()
	Dialogue.instant = not _real_dialogue
	_run()


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a := args[i]
		match a:
			"--commands":
				if i + 1 < args.size():
					_commands_path = args[i + 1]
					i += 1
			"--output":
				if i + 1 < args.size():
					_output_path = args[i + 1]
					i += 1
			"--scene":
				if i + 1 < args.size():
					_scene_path = args[i + 1]
					i += 1
			"--save-path":
				if i + 1 < args.size():
					_save_path = args[i + 1]
					i += 1
			"--keep-save":
				_keep_save = true
			"--real-dialogue":
				_real_dialogue = true
			"--room":
				if i + 1 < args.size():
					_start_room = args[i + 1]
					i += 1
			"--room-side":
				if i + 1 < args.size():
					_start_side = args[i + 1]
					i += 1
			"--items":
				if i + 1 < args.size():
					for part in args[i + 1].split(",", false):
						_grant_items.append(StringName(part.strip_edges()))
					i += 1
		i += 1


func _run() -> void:
	await process_frame
	if _output_path != "":
		_output_file = FileAccess.open(_output_path, FileAccess.WRITE)

	var progress: Node = root.get_node_or_null("Progress")
	if progress:
		progress.save_path = _save_path
		if not _keep_save:
			progress.reset()
		for item_id in _grant_items:
			progress.give_item(item_id)

	change_scene_to_file(_scene_path)
	await _frames(8)
	if _start_room != "" and current_scene and current_scene.has_method("load_room"):
		# Setup before any command, like --items: the room loads fresh with the hero at its door.
		current_scene.load_room(_start_room, StringName(_start_side))
		await _frames(4)

	if _commands_path != "":
		await _run_file(_commands_path)
	else:
		await _run_stdin()

	_release_move()
	if _output_file:
		_output_file.flush()
		_output_file.close()
	quit(0)


func _run_file(path: String) -> void:
	var txt := FileAccess.get_file_as_string(path)
	if txt == "":
		_emit({"ok": false, "error": "cannot_read_commands_file", "path": path})
		return
	for raw in txt.split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var stop := await _handle_line(line)
		if stop:
			return


func _run_stdin() -> void:
	_emit({"ok": true, "event": "ready", "state": GameState.snapshot(self)})
	var buf := ""
	while true:
		var chunk := OS.read_string_from_stdin(4096)
		if chunk == "":
			break
		buf += chunk
		while "\n" in buf:
			var idx := buf.find("\n")
			var line := buf.substr(0, idx).strip_edges()
			buf = buf.substr(idx + 1)
			if line == "" or line.begins_with("#"):
				continue
			var stop := await _handle_line(line)
			if stop:
				return


func _handle_line(line: String) -> bool:
	var parsed = JSON.parse_string(line)
	if not parsed is Dictionary:
		_emit({"ok": false, "error": "invalid_json", "raw": line})
		return false
	var cmd := String(parsed.get("cmd", ""))
	var res := await _execute(cmd, parsed)
	res["cmd"] = cmd
	_emit(res)
	return cmd == "quit"


func _emit(payload: Dictionary) -> void:
	var s := JSON.stringify(payload)
	print(s)
	if _output_file:
		_output_file.store_line(s)
		_output_file.flush()


func _execute(cmd: String, req: Dictionary) -> Dictionary:
	var grid_opts := {"grid": bool(req.get("grid", true))}
	if req.has("grid_radius"):
		grid_opts["grid_radius"] = int(req["grid_radius"])
	match cmd:
		"state":
			return {"ok": true, "state": GameState.snapshot(self, grid_opts)}
		"wait":
			var n := clampi(int(req.get("frames", 10)), 1, 1800)
			await _frames(n)
			return {"ok": true, "frames": n, "state": GameState.snapshot(self, grid_opts)}
		"start_slot":
			return await _cmd_start_slot(int(req.get("slot", 1)), grid_opts)
		"move":
			return await _cmd_move(req, grid_opts)
		"walk_to":
			return await _cmd_walk_to(req, grid_opts)
		"interact":
			await _press_key(KEY_E)
			await _frames(int(req.get("wait_frames", 4)))
			return {"ok": true, "state": GameState.snapshot(self, grid_opts)}
		"attack":
			if req.has("dir"):
				var d: Vector2 = DIR_MAP.get(String(req["dir"]), Vector2.ZERO)
				if d != Vector2.ZERO:
					await _hold_dir(d, 2)
			await _press_key(KEY_J)
			await _frames(int(req.get("wait_frames", 22)))
			return {"ok": true, "state": GameState.snapshot(self, grid_opts)}
		"use_item":
			if req.has("dir"):
				var d: Vector2 = DIR_MAP.get(String(req["dir"]), Vector2.ZERO)
				if d != Vector2.ZERO:
					await _hold_dir(d, 2)
			await _press_key(KEY_K)
			await _frames(int(req.get("wait_frames", 6)))
			return {"ok": true, "state": GameState.snapshot(self, grid_opts)}
		"choose_item":
			return await _cmd_choose_item(String(req.get("item", "")), grid_opts)
		"talk":
			await _press_key(KEY_T)
			await _frames(4)
			return {"ok": true, "state": GameState.snapshot(self, grid_opts)}
		"advance_dialogue":
			return await _cmd_advance_dialogue(bool(req.get("all", false)), grid_opts)
		"toggle_map":
			await _press_key(KEY_M)
			await _frames(3)
			return {"ok": true, "state": GameState.snapshot(self, grid_opts)}
		"play_again":
			var hud := current_scene.get_node_or_null("HUD") if current_scene else null
			if hud and hud.has_method("_on_play_again_pressed"):
				hud._on_play_again_pressed()
				await _frames(10)
				return {"ok": true, "state": GameState.snapshot(self, grid_opts)}
			return {"ok": false, "error": "no_hud_play_again", "state": GameState.snapshot(self, grid_opts)}
		"screenshot":
			return await _cmd_screenshot(String(req.get("path", "")), grid_opts)
		"quit":
			return {"ok": true, "state": GameState.snapshot(self, {"grid": false})}
		_:
			return {"ok": false, "error": "unknown_cmd", "known": [
				"state", "wait", "start_slot", "move", "walk_to", "interact", "attack",
				"use_item", "choose_item", "talk", "advance_dialogue", "toggle_map",
				"play_again", "screenshot", "quit",
			]}


func _cmd_start_slot(slot_num: int, grid_opts: Dictionary) -> Dictionary:
	if current_scene == null or current_scene.name != "StartScreen":
		return {"ok": false, "error": "not_on_start_screen", "state": GameState.snapshot(self, grid_opts)}
	var btn: BaseButton = current_scene.get_node_or_null("Box/Slots/Slot%d/Play" % clampi(slot_num, 1, 3))
	if btn == null:
		return {"ok": false, "error": "slot_not_found", "state": GameState.snapshot(self, grid_opts)}
	btn.pressed.emit()
	await _frames(10)
	return {"ok": true, "state": GameState.snapshot(self, grid_opts)}


func _cmd_move(req: Dictionary, grid_opts: Dictionary) -> Dictionary:
	var dir_name := String(req.get("dir", ""))
	if not DIR_MAP.has(dir_name):
		return {"ok": false, "error": "invalid_dir", "valid": DIR_MAP.keys()}
	var dir: Vector2 = DIR_MAP[dir_name]
	var max_f := clampi(int(req.get("frames", 20)), 1, 600)
	var stop_transition := bool(req.get("stop_on_transition", true))
	var start_scene := current_scene
	var start_room: String = start_scene.current_dungeon_room() if (start_scene and start_scene.has_method("current_dungeon_room")) else ""
	var stepped := 0
	var transitioned := false
	_apply_move_dir(dir)
	for i in max_f:
		await physics_frame
		stepped = i + 1
		if stop_transition:
			if current_scene != start_scene:
				transitioned = true
				break
			if start_room != "" and current_scene.has_method("current_dungeon_room") and current_scene.current_dungeon_room() != start_room:
				transitioned = true
				break
	_release_move()
	if transitioned:
		await _frames(6)
	return {
		"ok": true,
		"frames": stepped,
		"transitioned": transitioned,
		"state": GameState.snapshot(self, grid_opts),
	}


func _cmd_walk_to(req: Dictionary, grid_opts: Dictionary) -> Dictionary:
	var player: Node2D = current_scene.get_node_or_null("Player") if current_scene else null
	if player == null:
		return {"ok": false, "error": "no_player", "state": GameState.snapshot(self, grid_opts)}
	var target := Vector2.ZERO
	if req.has("tile") and req["tile"] is Array and req["tile"].size() >= 2:
		target = Vector2(float(req["tile"][0]) * TILE + TILE * 0.5, float(req["tile"][1]) * TILE + TILE * 0.5)
	elif req.has("x") and req.has("y"):
		target = Vector2(float(req["x"]), float(req["y"]))
	else:
		return {"ok": false, "error": "missing_target_xy_or_tile"}
	var tol := maxf(1.0, float(req.get("tol", 4.0)))
	var max_f := clampi(int(req.get("max_frames", 240)), 1, 1200)
	var start_scene := current_scene
	var start_room: String = start_scene.current_dungeon_room() if (start_scene and start_scene.has_method("current_dungeon_room")) else ""
	var last_pos := player.position
	var stagnant := 0
	var transitioned := false
	var arrived := false
	var stuck := false
	var stepped := 0
	for i in max_f:
		if current_scene != start_scene:
			transitioned = true
			break
		if start_room != "" and current_scene.has_method("current_dungeon_room") and current_scene.current_dungeon_room() != start_room:
			transitioned = true
			break
		if not is_instance_valid(player):
			break
		var delta := target - player.position
		if delta.length() <= tol:
			arrived = true
			break
		_release_move()
		if absf(delta.x) > 1.5:
			Input.action_press("move_right" if delta.x > 0.0 else "move_left")
		if absf(delta.y) > 1.5:
			Input.action_press("move_down" if delta.y > 0.0 else "move_up")
		await physics_frame
		stepped = i + 1
		if is_instance_valid(player):
			if player.position.distance_to(last_pos) < 0.25:
				stagnant += 1
				if stagnant >= 24:
					stuck = true
					break
			else:
				stagnant = 0
				last_pos = player.position
	_release_move()
	if transitioned:
		await _frames(6)
	return {
		"ok": true,
		"arrived": arrived,
		"stuck": stuck,
		"transitioned": transitioned,
		"frames": stepped,
		"state": GameState.snapshot(self, grid_opts),
	}


func _cmd_choose_item(item_name: String, grid_opts: Dictionary) -> Dictionary:
	var hud: Node = current_scene.get_node_or_null("HUD") if current_scene else null
	if hud == null:
		return {"ok": false, "error": "no_hud", "state": GameState.snapshot(self, grid_opts)}
	await _press_key(KEY_I)
	await _frames(2)
	var slot: BaseButton = hud.get_node_or_null("ItemWheel/Center/" + item_name)
	if slot == null or slot.disabled:
		await _press_key(KEY_I)
		await _frames(2)
		return {"ok": false, "error": "item_not_owned_or_invalid", "item": item_name, "state": GameState.snapshot(self, grid_opts)}
	slot.pressed.emit()
	await _frames(3)
	return {"ok": true, "state": GameState.snapshot(self, grid_opts)}


func _cmd_advance_dialogue(all_lines: bool, grid_opts: Dictionary) -> Dictionary:
	var dlg: Node = current_scene.get_node_or_null("Story/Dialogue") if current_scene else null
	if dlg == null or not dlg.is_open():
		return {"ok": true, "was_open": false, "state": GameState.snapshot(self, grid_opts)}
	var steps := 0
	var limit := 200 if all_lines else 1
	while dlg.is_open() and steps < limit:
		dlg.advance()
		await process_frame
		steps += 1
	return {"ok": true, "was_open": true, "advanced": steps, "state": GameState.snapshot(self, grid_opts)}


func _cmd_screenshot(path: String, grid_opts: Dictionary) -> Dictionary:
	if path == "":
		return {"ok": false, "error": "missing_path"}
	if DisplayServer.get_name() == "headless":
		return {"ok": false, "error": "headless_cannot_render_screenshots", "state": GameState.snapshot(self, grid_opts)}
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	var err := img.save_png(path)
	return {"ok": err == OK, "path": path, "error": "" if err == OK else "save_failed_%d" % err, "state": GameState.snapshot(self, grid_opts)}


func _apply_move_dir(dir: Vector2) -> void:
	_release_move()
	if dir.x < -0.2:
		Input.action_press("move_left")
	elif dir.x > 0.2:
		Input.action_press("move_right")
	if dir.y < -0.2:
		Input.action_press("move_up")
	elif dir.y > 0.2:
		Input.action_press("move_down")


func _release_move() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(act)


func _hold_dir(dir: Vector2, count: int) -> void:
	_apply_move_dir(dir)
	await _frames(count)
	_release_move()


func _press_key(key: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
