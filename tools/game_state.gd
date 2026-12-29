extends RefCounted
## Read-only game-state observer for agentic playtesting and validation.
## Produces a JSON-serializable Dictionary summarizing the active screen, player,
## HUD/dialogue, persistent progress, live entities (doors, puzzles, enemies, boss),
## and a compact ASCII walkability grid.
##
## Intentionally avoids referencing Godot autoload singletons by global name so it
## can be preloaded cleanly from `--script` headless tools before autoloads compile.

const TILE := 16.0
const FACING_NAMES := ["up", "left", "down", "right"]
const DOOR_KINDS := ["open", "stone", "bars", "root_door", "exit"]
const BLOCKER_KINDS := ["shrub", "hole", "deep_water", "cracked_rock"]
const WARDEN_STATES := ["idle", "stomp_windup", "stomp_slam", "charge_windup", "charging", "stunned", "defeated"]


static func snapshot(tree: SceneTree, options := {}) -> Dictionary:
	var scene := tree.current_scene
	var progress: Node = tree.root.get_node_or_null("Progress")
	var out := {
		"scene": String(scene.name) if scene else "",
		"paused": tree.paused,
	}
	if scene == null:
		return out

	if scene.has_method("current_dungeon_room"):
		var room_id: String = scene.current_dungeon_room()
		out["mode"] = "dungeon"
		out["area"] = scene.current_area() if scene.has_method("current_area") else ""
		out["dungeon_room"] = room_id
		out["cutscene"] = bool(scene.get("cutscene_playing"))   # the hero waits while one plays
		var info_dict = scene.get("ROOM_INFO")
		if info_dict is Dictionary and info_dict.has(room_id):
			out["room_name"] = String(info_dict[room_id].get("name", ""))
	elif scene.has_method("current_area"):
		out["mode"] = "overworld"
		out["area"] = scene.current_area()
	else:
		out["mode"] = "menu"

	var player: Node2D = scene.get_node_or_null("Player")
	if player:
		out["player"] = _player_state(player, progress)

	out["hud"] = _hud_state(scene)
	if progress:
		out["progress"] = _progress_state(progress)

	if out["mode"] == "dungeon":
		out["entities"] = _dungeon_entities(scene)
		if options.get("grid", true):
			out["grid"] = _dungeon_ascii_grid(scene, player)
	elif out["mode"] == "overworld":
		var radius: int = int(options.get("entity_radius", 160))
		out["entities"] = _overworld_entities(scene, player, radius)
		if options.get("grid", true):
			out["grid"] = _overworld_ascii_grid(scene, player, int(options.get("grid_radius", 8)))

	return out


static func _tile_of(pos: Vector2) -> Array:
	return [floori(pos.x / TILE), floori(pos.y / TILE)]


static func _pos_of(pos: Vector2) -> Array:
	return [snappedf(pos.x, 0.1), snappedf(pos.y, 0.1)]


static func _str_array(arr) -> Array:
	var res := []
	if arr is Array:
		for x in arr:
			res.append(String(x))
	return res


static func _player_state(player: Node2D, progress: Node) -> Dictionary:
	var facing_idx: int = int(player.get("facing")) if player.get("facing") != null else 2
	var interact_node: Node = player.interactable_in_reach() if player.has_method("interactable_in_reach") else null
	var interact_info = null
	if is_instance_valid(interact_node):
		interact_info = {
			"name": String(interact_node.name),
			"pos": _pos_of(interact_node.global_position) if interact_node is Node2D else [0.0, 0.0],
		}
	return {
		"pos": _pos_of(player.position),
		"tile": _tile_of(player.position),
		"facing": FACING_NAMES[clampi(facing_idx, 0, FACING_NAMES.size() - 1)],
		"health": int(player.get("health")),
		"max_health": int(player.get("max_health")),
		"held": bool(player.get("held")),
		"is_swinging": player.is_swinging() if player.has_method("is_swinging") else false,
		"is_jumping": player.is_jumping() if player.has_method("is_jumping") else false,
		"is_falling": player.is_falling() if player.has_method("is_falling") else false,
		"shield_up": player.is_shield_up() if player.has_method("is_shield_up") else false,
		"shield_down_time": snappedf(float(player.get("shield_down_time")), 0.01) if player.get("shield_down_time") != null else 0.0,
		"items": _str_array(progress.get("items")) if progress else [],
		"active_item": String(progress.get("active_item")) if progress else "",
		"gems": _str_array(progress.get("gems")) if progress else [],
		"coins": int(progress.get("coins")) if progress else 0,
		"interactable": interact_info,
	}


static func _hud_state(scene: Node) -> Dictionary:
	var res := {
		"note_visible": false,
		"note": "",
		"message_visible": false,
		"message": "",
		"map_open": false,
		"wheel_open": false,
		"dialogue_open": false,
		"dialogue_text": "",
		"dialogue_recent": [],
	}
	var hud: Node = scene.get_node_or_null("HUD")
	if hud:
		var note: Label = hud.get_node_or_null("Note")
		if note:
			res["note_visible"] = note.visible and note.modulate.a > 0.05
			res["note"] = note.text
		var msg: CanvasItem = hud.get_node_or_null("Message")
		if msg:
			res["message_visible"] = msg.visible
			var lbl: Label = hud.get_node_or_null("Message/Box/Label")
			if lbl:
				res["message"] = lbl.text
		var map_node: CanvasItem = hud.get_node_or_null("MapScreen")
		if map_node:
			res["map_open"] = map_node.visible
		var wheel_node: CanvasItem = hud.get_node_or_null("ItemWheel")
		if wheel_node:
			res["wheel_open"] = wheel_node.visible
	var dlg: Node = scene.get_node_or_null("Story/Dialogue")
	if dlg:
		res["dialogue_open"] = dlg.is_open() if dlg.has_method("is_open") else false
		res["dialogue_text"] = String(dlg.get("text")) if dlg.get("text") != null else ""
		var hist = dlg.get("history")
		if hist is Array and not hist.is_empty():
			var start_i := maxi(0, hist.size() - 3)
			var recent := []
			for i in range(start_i, hist.size()):
				var entry = hist[i]
				if entry is Array and entry.size() >= 2:
					recent.append([String(entry[0]), String(entry[1])])
			res["dialogue_recent"] = recent
	return res


static func _progress_state(progress: Node) -> Dictionary:
	var books_by_area := {}
	for area in ["StoneGrove", "GaleCliffs", "TideLake", "EmberCaves"]:
		books_by_area[area] = progress.books_found_in(StringName(area)) if progress.has_method("books_found_in") else 0
	var books_arr = progress.get("books")
	var cleared_arr = progress.get("cleared")
	return {
		"slot": int(progress.get("slot")),
		"items": _str_array(progress.get("items")),
		"active_item": String(progress.get("active_item")),
		"gems": _str_array(progress.get("gems")),
		"books_count": books_arr.size() if books_arr is Array else 0,
		"books_by_area": books_by_area,
		"dungeon_flags": _str_array(progress.get("dungeon")),
		"dungeon_visited": _str_array(progress.get("dungeon_visited")),
		"cleared_count": cleared_arr.size() if cleared_arr is Array else 0,
	}


static func _dungeon_entities(scene: Node) -> Dictionary:
	var entities := {
		"doors": [],
		"push_stones": [],
		"plates": [],
		"crystals": [],
		"pillars": [],
		"turning_stones": [],
		"enemies": [],
		"warden": null,
		"interactables": [],
		"blockers": [],
		"standing_stones": [],
	}
	var room: Node = scene.get_node_or_null("Room")
	if room == null:
		return entities
	for child in room.get_children():
		if not is_instance_valid(child) or child.is_queued_for_deletion() or not child is Node2D:
			continue
		var base := {
			"name": String(child.name),
			"pos": _pos_of(child.position),
			"tile": _tile_of(child.position),
		}
		if child.is_in_group(&"dungeon_doors"):
			var k_idx: int = int(child.get("kind"))
			base["side"] = String(child.get("side"))
			base["kind"] = DOOR_KINDS[clampi(k_idx, 0, DOOR_KINDS.size() - 1)]
			base["is_open"] = bool(child.get("is_open"))
			base["glowing"] = bool(child.get("glowing"))
			base["target_room"] = String(child.get("target_room"))
			entities["doors"].append(base)
		elif child.is_in_group(&"push_stones"):
			base["sliding"] = bool(child.get("sliding"))
			entities["push_stones"].append(base)
		elif child.is_in_group(&"floor_plates"):
			var cover = child.get("covered_by")
			base["latching"] = bool(child.get("latching"))
			base["pressed"] = bool(child.get("pressed"))
			base["covered"] = is_instance_valid(cover) and not cover.is_queued_for_deletion()
			entities["plates"].append(base)
		elif child.is_in_group(&"root_crystals"):
			base["state"] = int(child.get("state"))
			base["order_mark"] = int(child.get("order_mark"))
			base["lit"] = bool(child.get("lit"))
			entities["crystals"].append(base)
		elif child.is_in_group(&"toggle_pillars"):
			base["group_state"] = int(child.get("group_state"))
			base["raised"] = bool(child.get("raised"))
			entities["pillars"].append(base)
		elif child.is_in_group(&"turning_stones"):
			base["facing_dir"] = int(child.get("facing_dir"))
			base["target_dir"] = int(child.get("target_dir"))
			base["aligned"] = child.is_aligned() if child.has_method("is_aligned") else false
			entities["turning_stones"].append(base)
		elif child.is_in_group(&"wardens"):
			var st_idx: int = int(child.get("state"))
			var fvec: Vector2 = child.get("facing_vec") if child.get("facing_vec") is Vector2 else Vector2.DOWN
			var cdir: Vector2 = child.get("charge_dir") if child.get("charge_dir") is Vector2 else Vector2.DOWN
			base["health"] = int(child.get("health"))
			base["phase"] = int(child.get("phase"))
			base["state"] = WARDEN_STATES[clampi(st_idx, 0, WARDEN_STATES.size() - 1)]
			base["facing_vec"] = [snappedf(fvec.x, 0.01), snappedf(fvec.y, 0.01)]
			base["charge_dir"] = [snappedf(cdir.x, 0.01), snappedf(cdir.y, 0.01)]
			base["knot_exposed"] = child.is_knot_exposed() if child.has_method("is_knot_exposed") else false
			if child.has_method("knot_global_position"):
				base["knot_pos"] = _pos_of(child.knot_global_position())
			base["broken_stones"] = int(child.get("broken_stones"))
			base["clangs"] = int(child.get("clangs"))
			entities["warden"] = base
		elif child.is_in_group(&"guards"):
			base["health"] = int(child.get("health"))
			base["max_health"] = int(child.get("max_health"))
			base["stunned"] = snappedf(float(child.get("stunned")), 0.01) if child.get("stunned") != null else 0.0
			if child.is_in_group(&"spear_guards"):
				base["kind"] = "spear_guard"
				base["vulnerable"] = child.is_vulnerable() if child.has_method("is_vulnerable") else false
			entities["enemies"].append(base)
		elif child.is_in_group(&"sword_stones"):
			base["kind"] = "sword_stone"
			base["is_taken"] = bool(child.get("is_taken"))
			entities["interactables"].append(base)
		elif child.is_in_group(&"root_gem_stands"):
			base["kind"] = "gem_stand"
			base["is_taken"] = bool(child.get("is_taken"))
			entities["interactables"].append(base)
		elif child.is_in_group(&"warp_pads"):
			base["kind"] = "warp_pad"
			base["active"] = bool(child.get("active"))
			entities["interactables"].append(base)
		elif child.is_in_group(&"chests"):
			base["kind"] = "chest"
			base["is_open"] = child.is_open() if child.has_method("is_open") else false
			entities["interactables"].append(base)
		elif child.is_in_group(&"interactables"):
			base["kind"] = "carving" if child.get("lines") != null else "interactable"
			entities["interactables"].append(base)
		elif child.is_in_group(&"cuttable") or child.is_in_group(&"blastable"):
			var bk: int = int(child.get("kind"))
			base["kind"] = BLOCKER_KINDS[clampi(bk, 0, BLOCKER_KINDS.size() - 1)]
			entities["blockers"].append(base)
		elif child.is_in_group(&"standing_stones"):
			base["warden_stone"] = child.is_in_group(&"warden_stones")
			entities["standing_stones"].append(base)
	return entities


static func _overworld_entities(scene: Node, player: Node2D, radius: int) -> Dictionary:
	var entities := {
		"books": [],
		"chests": [],
		"enemies": [],
		"blockers": [],
		"landmarks": [],
	}
	var origin := player.position if player else Vector2.ZERO
	var books_root := scene.get_node_or_null("Books")
	if books_root:
		for grp in books_root.get_children():
			for b in grp.get_children():
				if is_instance_valid(b) and b is Node2D and b.position.distance_to(origin) <= radius:
					entities["books"].append({
						"name": "%s/%s" % [grp.name, b.name],
						"area": String(grp.name),
						"pos": _pos_of(b.position),
						"tile": _tile_of(b.position),
					})
	var chests_root := scene.get_node_or_null("Chests")
	if chests_root:
		for c in chests_root.get_children():
			if is_instance_valid(c) and c is Node2D and c.visible and c.position.distance_to(origin) <= radius:
				entities["chests"].append({
					"name": String(c.name),
					"pos": _pos_of(c.position),
					"tile": _tile_of(c.position),
					"is_open": c.is_open() if c.has_method("is_open") else false,
					"item": String(c.get("item")),
					"gem": String(c.get("gem")),
				})
	var enemies_root := scene.get_node_or_null("Enemies")
	if enemies_root:
		for e in enemies_root.get_children():
			if is_instance_valid(e) and e is Node2D and e.position.distance_to(origin) <= radius:
				entities["enemies"].append({
					"name": String(e.name),
					"pos": _pos_of(e.position),
					"tile": _tile_of(e.position),
					"health": int(e.get("health")),
				})
	var blockers_root := scene.get_node_or_null("Blockers")
	if blockers_root:
		for bl in blockers_root.get_children():
			if is_instance_valid(bl) and bl is Node2D and bl.position.distance_to(origin) <= radius:
				var bk: int = int(bl.get("kind"))
				entities["blockers"].append({
					"name": String(bl.name),
					"kind": BLOCKER_KINDS[clampi(bk, 0, BLOCKER_KINDS.size() - 1)],
					"pos": _pos_of(bl.position),
					"tile": _tile_of(bl.position),
				})
	var gate: Node2D = scene.get_node_or_null("Mossgate")
	if gate and gate.position.distance_to(origin) <= radius * 2.0:
		entities["landmarks"].append({
			"name": "Mossgate",
			"pos": _pos_of(gate.position),
			"tile": _tile_of(gate.position),
			"is_open": bool(gate.get("is_open")),
		})
	var stands: Node2D = scene.get_node_or_null("GemStands")
	if stands and stands.position.distance_to(origin) <= radius * 2.0:
		entities["landmarks"].append({
			"name": "GemStands",
			"pos": _pos_of(stands.position),
			"tile": _tile_of(stands.position),
			"is_lit": bool(stands.get("is_lit")),
		})
	return entities


static func _dungeon_ascii_grid(scene: Node, player: Node2D) -> Dictionary:
	var rw: int = int(scene.get("ROOM_W")) if scene.get("ROOM_W") != null else 19
	var rh: int = int(scene.get("ROOM_H")) if scene.get("ROOM_H") != null else 11
	var walls = scene.get("room_walls")
	var rows: Array = []
	for y in rh:
		var line := []
		for x in rw:
			line.append("#" if (walls is Dictionary and walls.has(Vector2i(x, y))) else ".")
		rows.append(line)

	var room: Node = scene.get_node_or_null("Room")
	if room:
		for child in room.get_children():
			if not is_instance_valid(child) or child.is_queued_for_deletion() or not child is Node2D:
				continue
			var cx := clampi(floori(child.position.x / TILE), 0, rw - 1)
			var cy := clampi(floori(child.position.y / TILE), 0, rh - 1)
			var ch := ""
			if child.is_in_group(&"floor_plates"):
				ch = "*" if bool(child.get("pressed")) else "_"
			elif child.is_in_group(&"warp_pads"):
				ch = "O" if bool(child.get("active")) else "o"
			elif child.is_in_group(&"toggle_pillars"):
				ch = "^" if bool(child.get("raised")) else "v"
			elif child.is_in_group(&"dungeon_doors"):
				ch = "D" if bool(child.get("is_open")) else "d"
			elif child.is_in_group(&"push_stones"):
				ch = "P"
			elif child.is_in_group(&"root_crystals"):
				ch = "C"
			elif child.is_in_group(&"turning_stones"):
				ch = "T"
			elif child.is_in_group(&"sword_stones"):
				ch = "!" if not bool(child.get("is_taken")) else "s"
			elif child.is_in_group(&"root_gem_stands"):
				ch = "G" if not bool(child.get("is_taken")) else "g"
			elif child.is_in_group(&"cuttable") or child.is_in_group(&"blastable"):
				ch = "b"
			elif child.is_in_group(&"standing_stones"):
				ch = "S"
			elif child.is_in_group(&"chests"):
				ch = "H"
			elif child.is_in_group(&"guards"):
				ch = "E"
			elif child.is_in_group(&"wardens"):
				ch = "W"
			if ch != "":
				rows[cy][cx] = ch

	if player:
		var px := clampi(floori(player.position.x / TILE), 0, rw - 1)
		var py := clampi(floori(player.position.y / TILE), 0, rh - 1)
		rows[py][px] = "@"

	var lines := []
	for r in rows:
		lines.append("".join(r))
	return {
		"origin_tile": [0, 0],
		"width": rw,
		"height": rh,
		"rows": lines,
		"legend": "@=player #=wall .=floor D/d=open/locked_door P=push_stone _/*=plate C=crystal ^/v=pillar_up/down T=turning_stone S=stone b=shrub/rock !=sword G=gem O=warp E=guard W=warden",
	}


static func _overworld_ascii_grid(scene: Node, player: Node2D, radius: int) -> Dictionary:
	var ground: TileMapLayer = scene.get_node_or_null("Ground")
	var walls_layer: TileMapLayer = scene.get_node_or_null("Walls")
	if ground == null or player == null:
		return {}
	var pc := Vector2i(floori(player.position.x / TILE), floori(player.position.y / TILE))
	var x0 := pc.x - radius
	var y0 := pc.y - radius
	var w := radius * 2 + 1
	var h := radius * 2 + 1
	var rows := []
	for dy in h:
		var row := []
		for dx in w:
			var c := Vector2i(x0 + dx, y0 + dy)
			var ch := "."
			if walls_layer and walls_layer.get_cell_source_id(c) != -1:
				ch = "#"
			elif ground.get_cell_source_id(c) == -1:
				ch = " "
			row.append(ch)
		rows.append(row)

	var blockers := scene.get_node_or_null("Blockers")
	if blockers:
		for bl in blockers.get_children():
			if is_instance_valid(bl) and bl is Node2D:
				var c := Vector2i(floori(bl.position.x / TILE), floori(bl.position.y / TILE))
				if c.x >= x0 and c.x < x0 + w and c.y >= y0 and c.y < y0 + h:
					var bk: int = int(bl.get("kind"))
					rows[c.y - y0][c.x - x0] = "~" if bk == 2 else ("o" if bk == 1 else "b")
	var gate: Node2D = scene.get_node_or_null("Mossgate")
	if gate:
		var gc := Vector2i(floori(gate.position.x / TILE), floori(gate.position.y / TILE))
		if gc.x >= x0 and gc.x < x0 + w and gc.y >= y0 and gc.y < y0 + h:
			rows[gc.y - y0][gc.x - x0] = "M"
	var books := scene.get_node_or_null("Books")
	if books:
		for grp in books.get_children():
			for b in grp.get_children():
				if is_instance_valid(b) and b is Node2D:
					var bc := Vector2i(floori(b.position.x / TILE), floori(b.position.y / TILE))
					if bc.x >= x0 and bc.x < x0 + w and bc.y >= y0 and bc.y < y0 + h:
						rows[bc.y - y0][bc.x - x0] = "k"
	var enemies := scene.get_node_or_null("Enemies")
	if enemies:
		for e in enemies.get_children():
			if is_instance_valid(e) and e is Node2D:
				var ec := Vector2i(floori(e.position.x / TILE), floori(e.position.y / TILE))
				if ec.x >= x0 and ec.x < x0 + w and ec.y >= y0 and ec.y < y0 + h:
					rows[ec.y - y0][ec.x - x0] = "E"
	rows[radius][radius] = "@"
	var lines := []
	for r in rows:
		lines.append("".join(r))
	return {
		"origin_tile": [x0, y0],
		"width": w,
		"height": h,
		"rows": lines,
		"legend": "@=player #=wall .=floor ~=water o=hole b=shrub/rock M=mossgate k=book E=guard",
	}
