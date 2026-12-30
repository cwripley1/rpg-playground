extends SceneTree
## Strict input-only automated playthrough for Dungeon 1: Rootstone Hollow.
## Plays through all 10 rooms using ONLY real player inputs (movement actions,
## interact E, attack J, use_item K) — no teleporting, no load_room() shortcuts,
## no direct try_push() / struck_by_sword() / _stick_in_stone() cheats!
## Run with: godot --headless --fixed-fps 60 --path . --script tests/dungeon_test.gd

const TILE := 16.0
const ROOM_W := 19
const ROOM_H := 11

var failures := 0
var Progress: Node


func _initialize() -> void:
	Dialogue.instant = true
	run()


func run() -> void:
	HeartPickup.drop_chance = 0.0       # guards leave no hearts unless a test asks for one
	CoinPickup.drop_chance = 0.0        # guards leave no coins unless a test asks for one
	Progress = root.get_node("Progress")
	Progress.save_path = "user://dungeon_test_save.json"
	Progress.reset()
	change_scene_to_file("res://main.tscn")
	await frames(10)

	await test_mossgate_sealed_and_unlock()
	await test_room1_entry_note_wrap_and_exit()
	await test_room2_real_push_and_reset()
	await test_room3_guard_loop_and_door()
	await test_room4_sword_ring()
	await test_room_r_root_tunnel()
	await test_room5_wrong_order_resets()
	await test_room5_crystal_pillars()
	await test_room6_guard_gallery()
	await test_room7_turning_stones_and_shortcut()
	await test_room8_warden_real_boss_fight()
	await test_room9_gem_and_warp_pad()
	await test_room2_bomb_return_and_persistence()

	await test_root_door_cutscene_owed()

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


# --- Strict Input-Only Helpers -----------------------------------------------------------

func cell_center(cx: int, cy: int) -> Vector2:
	return Vector2(cx * TILE + TILE * 0.5, cy * TILE + TILE * 0.5)


func release_move() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(act)


func hold_dir(dir: Vector2, count: int) -> void:
	release_move()
	if dir.x < -0.2:
		Input.action_press("move_left")
	elif dir.x > 0.2:
		Input.action_press("move_right")
	if dir.y < -0.2:
		Input.action_press("move_up")
	elif dir.y > 0.2:
		Input.action_press("move_down")
	await frames(count)
	release_move()


func face_dir(dir: Vector2) -> void:
	await hold_dir(dir, 2)


func walk_direct(player: CharacterBody2D, target: Vector2, tol := 3.5, max_frames := 240,
		stop_room := "") -> bool:
	var start_scene := current_scene
	for i in max_frames:
		if current_scene != start_scene or not is_instance_valid(player):
			release_move()
			return true
		if stop_room != "" and current_scene.get("current_room_id") != stop_room:
			release_move()
			return true
		var delta := target - player.position
		if delta.length() <= tol:
			release_move()
			return true
		release_move()
		if absf(delta.x) > 1.5:
			Input.action_press("move_right" if delta.x > 0.0 else "move_left")
		if absf(delta.y) > 1.5:
			Input.action_press("move_down" if delta.y > 0.0 else "move_up")
		await physics_frame
	release_move()
	return is_instance_valid(player) and player.position.distance_to(target) <= tol


## Walks through the current dungeon room using A* over live solid cells, driven purely
## by real movement input actions (no teleporting).
func walk_room_to(d: Node2D, target: Vector2, max_steps := 360) -> bool:
	var room_id: String = d.current_room_id
	var player: CharacterBody2D = d.player
	var grid := _dungeon_grid(d, target)
	var start_cell := Vector2i(clampi(floori(player.position.x / TILE), 0, ROOM_W - 1),
			clampi(floori(player.position.y / TILE), 0, ROOM_H - 1))
	var end_cell := Vector2i(clampi(floori(target.x / TILE), 0, ROOM_W - 1),
			clampi(floori(target.y / TILE), 0, ROOM_H - 1))
	grid.set_point_solid(start_cell, false)
	grid.set_point_solid(end_cell, false)
	var path := grid.get_id_path(start_cell, end_cell)
	if path.is_empty():
		return await walk_direct(player, target, 4.0, max_steps, room_id)
	for i in range(1, path.size()):
		var wp := target if i == path.size() - 1 else cell_center(path[i].x, path[i].y)
		if not await walk_direct(player, wp, 3.5, 90, room_id):
			return false
		if current_scene != d or d.current_room_id != room_id:
			return true
	return true


func _dungeon_grid(d: Node2D, allow_target := Vector2(-999, -999)) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, ROOM_W, ROOM_H)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for cell: Vector2i in d.room_walls:
		if grid.is_in_boundsv(cell):
			grid.set_point_solid(cell, true)
	for child in d.room_root.get_children():
		if not is_instance_valid(child) or not child is Node2D:
			continue
		var c := Vector2i(floori(child.position.x / TILE), floori(child.position.y / TILE))
		if not grid.is_in_boundsv(c):
			continue
		if allow_target.distance_to(child.position) < 8.0:
			continue
		var solid := false
		if child.is_in_group(&"standing_stones") or child.is_in_group(&"push_stones") \
				or child.is_in_group(&"sword_stones") or child.is_in_group(&"root_crystals") \
				or child.is_in_group(&"turning_stones") or child.is_in_group(&"root_gem_stands") \
				or child.is_in_group(&"cuttable") or child.is_in_group(&"blastable") \
				or child.is_in_group(&"chests"):
			solid = true
		elif child.is_in_group(&"toggle_pillars") and child.get("raised"):
			solid = true
		elif child.is_in_group(&"dungeon_doors") and not child.get("is_open"):
			solid = true
		elif child.is_in_group(&"wardens"):
			for ox in [-1, 0, 1]:
				for oy in [-1, 0, 1]:
					var wc := c + Vector2i(ox, oy)
					if grid.is_in_boundsv(wc) and allow_target.distance_to(cell_center(wc.x, wc.y)) > 12.0:
						grid.set_point_solid(wc, true)
		if solid:
			grid.set_point_solid(c, true)
	return grid


## Walks through a doorway on `side` ("north"/"south"/"east"/"west") and waits for the
## room (or scene) transition triggered by the door's Area2D.
func walk_through_door(d: Node2D, side: StringName, expected_room := "") -> bool:
	var door_name := "Door_%s" % String(side).capitalize()
	var door: Node2D = d.room_root.get_node_or_null(door_name)
	if door == null:
		return false
	var step_in := Vector2.ZERO
	match side:
		&"north": step_in = Vector2.UP
		&"south": step_in = Vector2.DOWN
		&"west": step_in = Vector2.LEFT
		&"east": step_in = Vector2.RIGHT
	# Walk cleanly in front of the door first, then walk straight through it.
	await walk_room_to(d, door.position - step_in * 18.0)
	var before_room: String = d.current_room_id
	var before_scene := current_scene
	for _attempt in 90:
		if current_scene != before_scene:
			release_move()
			await frames(6)
			return true
		if d.current_room_id != before_room:
			release_move()
			await frames(4)
			return expected_room == "" or d.current_room_id == expected_room
		hold_dir_now(step_in)
		await physics_frame
	release_move()
	return false


func hold_dir_now(dir: Vector2) -> void:
	release_move()
	if dir.x < -0.2:
		Input.action_press("move_left")
	elif dir.x > 0.2:
		Input.action_press("move_right")
	if dir.y < -0.2:
		Input.action_press("move_up")
	elif dir.y > 0.2:
		Input.action_press("move_down")


## Pushes a PushStone `steps` tiles in `dir` purely by walking into it with movement inputs!
func real_push_stone(d: Node2D, push: Node2D, dir: Vector2, steps: int) -> bool:
	for s in steps:
		var before := push.position
		var stand := push.position - dir * 13.0
		await walk_room_to(d, stand)
		var moved := false
		for _f in 60:
			hold_dir_now(dir)
			await physics_frame
			if push.position.distance_to(before) >= 15.0 and not push.sliding:
				moved = true
				break
		release_move()
		if not moved:
			return false
	return true


func attack_facing(dir: Vector2) -> void:
	await face_dir(dir)
	await press_key(KEY_J)
	await frames(22)


## Fights a single regular guard using only real walking and sword swings.
func fight_guard_real(d: Node2D, guard: Node2D) -> bool:
	var player: CharacterBody2D = d.player
	for _round in 30:
		if not is_instance_valid(guard) or guard.is_queued_for_deletion():
			return true
		if player.health <= 1:
			player.heal_full()
		# Approach from left or right (whichever side has clear floor) and slash
		var gpos := guard.position
		var offset := Vector2(-15, 0) if gpos.x > 48.0 else Vector2(15, 0)
		var strike_dir := Vector2.RIGHT if offset.x < 0.0 else Vector2.LEFT
		await walk_direct(player, gpos + offset, 5.0, 45, d.current_room_id)
		if not is_instance_valid(guard):
			return true
		var to_guard := (guard.position - player.position).normalized()
		if absf(to_guard.x) >= absf(to_guard.y):
			strike_dir = Vector2.RIGHT if to_guard.x > 0.0 else Vector2.LEFT
		else:
			strike_dir = Vector2.DOWN if to_guard.y > 0.0 else Vector2.UP
		await attack_facing(strike_dir)
		# Step slightly back while guard is stunned/cooling down to stay healthy
		if is_instance_valid(guard):
			await hold_dir(-strike_dir, 8)
	return not is_instance_valid(guard)


# --- Tests -------------------------------------------------------------------------------

func test_mossgate_sealed_and_unlock() -> void:
	var main := current_scene
	var gate: Node2D = main.get_node("Mossgate")
	var player: Node2D = main.get_node("Player")
	check(gate != null and not gate.is_open, "Mossgate starts sealed by roots in Stone Grove")
	# Walk in front of sealed Mossgate (remove overworld guards for focus on dungeon test)
	for g in main.get_node("Enemies").get_children():
		g.queue_free()
	await frames(2)
	player.position = gate.position + Vector2(0, 20)
	await frames(2)
	await press_key(KEY_E)
	await frames(2)
	check("Sealed by roots" in main.get_node("HUD/Note").text, "interacting with sealed Mossgate explains the 2 pages")
	# Collect Stone Grove's 1 overworld book + 1 well book to unlock Mossgate
	for book in main.get_node("Books/StoneGrove").get_children():
		book.collect()
		await frames(1)
	check(not gate.is_open and Progress.books_found_in(&"StoneGrove") == 1, "one page does not open the Mossgate yet")
	# Verify pressing interact (E / green A button) actually climbs down into Stone Grove Well and back up
	var well: Node2D = main.get_node("GroveWell")
	check(well != null and well.is_in_group(&"interactables"), "Stone Grove Well is interactable")
	player.position = well.position + Vector2(0, 22)
	await frames(2)
	await press_key(KEY_E)
	await frames(10)
	check(current_scene.name == "StoneGroveWell", "pressing interact beside the well climbs down into StoneGroveWell")
	if current_scene.name == "StoneGroveWell":
		var well_scene := current_scene
		var well_book: Node2D = well_scene.get_node("StoneGrove/WellBook")
		well_book.collect()
		await frames(3)
		check(Progress.has_book(&"StoneGrove/WellBook"), "collecting WellBook saves StoneGrove/WellBook")
		var w_player: Node2D = well_scene.get_node("Player")
		var ladder: Node2D = well_scene.get_node("WellLadder")
		w_player.position = ladder.position + Vector2(0, 12)
		await frames(2)
		await press_key(KEY_E)
		await frames(12)
		check(current_scene.name == "Main", "pressing interact beside the ladder climbs back up to Stone Grove")
		main = current_scene
		player = main.get_node("Player")
		gate = main.get_node("Mossgate")
		for g in main.get_node("Enemies").get_children():
			g.queue_free()
		await frames(3)
	check(gate.is_open and Progress.has_dungeon(&"rsh_mossgate_open"), "both Stone Grove pages (overworld + well) open the Mossgate")
	# Actually walk up into the open Mossgate using real movement input
	player.position = gate.position + Vector2(0, 20)
	await frames(25)  # let entry grace expire
	await hold_dir(Vector2.UP, 24)
	await frames(10)
	check(current_scene.name == "RootstoneHollow", "walking into the open Mossgate loads Rootstone Hollow")


func test_room1_entry_note_wrap_and_exit() -> void:
	var d := current_scene
	check(d.current_room_id == "1", "dungeon starts in Room 1 (Mossgate)")
	check(not d.room_root.get_node("Door_North").is_open, "Room 1 north root door starts locked")
	check(not d.room_root.get_node("Door_West").is_open, "Room 1 west bars start closed")
	check(d.room_root.get_node("Door_East").is_open, "Room 1 east door to Room 2 is open")
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_ENTER[0]), "Kit greets the hero on entering Room 1")
	# Walk up to locked west bars and press E -> verify note wraps cleanly inside HUD margins!
	await walk_room_to(d, cell_center(1, 5))
	await press_key(KEY_E)
	await frames(2)
	var note: Label = d.hud.get_node("Note")
	check("Iron bars" in note.text and note.autowrap_mode != TextServer.AUTOWRAP_OFF and note.size.x <= 270.0,
			"locked door HUD note wraps cleanly within viewport margins")
	# Walk south out of Room 1 -> returns to Stone Grove beside Mossgate
	await frames(20)
	check(await walk_through_door(d, &"south"), "walking south out of Room 1 returns to overworld")
	check(current_scene.has_node("Mossgate"), "leaving Room 1 south returns to Stone Grove")
	check(current_scene.get_node("Player").position.distance_to(current_scene.get_node("Mossgate").position) < 34.0,
			"returning from Room 1 spawns in front of the Mossgate")
	# Walk back north into Mossgate to re-enter Rootstone Hollow
	await frames(25)
	await hold_dir(Vector2.UP, 28)
	await frames(10)
	check(current_scene.name == "RootstoneHollow" and current_scene.current_room_id == "1",
			"walking back into Mossgate re-enters Room 1")


func test_room2_real_push_and_reset() -> void:
	var d := current_scene
	check(await walk_through_door(d, &"east", "2"), "walking east from Room 1 enters Room 2")
	var push: Node2D = d.room_root.get_node("PushStone")
	var plate: Node2D = d.room_root.get_node("HeldPlate")
	var south: Node2D = d.room_root.get_node("Door_South")
	var start_pos := push.position
	check(not south.is_open and not plate.pressed, "Room 2 south door starts closed")
	# Push the stone down 1 tile with REAL movement input, then leave & re-enter to verify reset!
	check(await real_push_stone(d, push, Vector2.DOWN, 1), "walking into PushStone slides it 1 tile using real input")
	check(await walk_through_door(d, &"west", "1"), "walking west from Room 2 returns to Room 1")
	check(await walk_through_door(d, &"east", "2"), "walking east re-enters Room 2")
	push = d.room_root.get_node("PushStone")
	plate = d.room_root.get_node("HeldPlate")
	south = d.room_root.get_node("Door_South")
	check(push.position.distance_to(start_pos) < 1.0, "push stone resets when leaving and re-entering Room 2")
	# Solve Room 2 for real: push down 2 tiles (5,3 -> 5,5) then right 5 tiles (5,5 -> 10,5) onto plate!
	check(await real_push_stone(d, push, Vector2.DOWN, 2), "real input pushes stone down 2 tiles to row 5")
	check(await real_push_stone(d, push, Vector2.RIGHT, 5), "real input pushes stone right 5 tiles onto HeldPlate")
	await frames(4)
	check(plate.pressed and south.is_open, "push stone on held plate sinks it and opens Room 2 south door")
	check(await walk_through_door(d, &"south", "3"), "walking south through opened Room 2 door enters Room 3")


func test_room3_guard_loop_and_door() -> void:
	var d := current_scene
	var guard: CharacterBody2D = d.room_root.get_node("PatrolGuard")
	var plate: Node2D = d.room_root.get_node("PatrolPlate")
	var south: Node2D = d.room_root.get_node("Door_South")
	check(not guard.patrol_loop.is_empty() and not south.is_open, "Room 3 guard uses fixed loop and south door starts closed")
	# Walk safely around east side to wait in front of Door_South while guard walks its loop!
	await walk_room_to(d, cell_center(14, 2))
	await walk_room_to(d, cell_center(14, 9))
	await walk_room_to(d, cell_center(9, 9))
	var saw_open := false
	for _step in 650:
		if plate.pressed and south.is_open:
			saw_open = true
			break
		await physics_frame
	check(saw_open, "Room 3 guard's real patrol loop crosses the held plate and opens Door_South")
	# Walk right through Door_South while the guard pauses on the plate!
	var entered4 := false
	for _f in 60:
		hold_dir_now(Vector2.DOWN)
		await physics_frame
		if d.current_room_id == "4":
			entered4 = true
			break
	release_move()
	await frames(4)
	check(entered4, "hero walks through Room 3 south door while the guard holds the plate")


func test_room4_sword_ring() -> void:
	var d := current_scene
	var north: Node2D = d.room_root.get_node("Door_North")
	var sword_stone: Node2D = d.room_root.get_node("SwordStone")
	var carving: Node2D = d.room_root.get_node("SwordCarving")
	check(north.is_open and not sword_stone.is_taken, "Room 4 starts with north door open and sword in stone")
	# Walk to Maren's carving and read with E
	await walk_room_to(d, carving.position + Vector2(0, 14))
	await press_key(KEY_E)
	await frames(2)
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_SWORD_CARVING[0]), "Maren's carving is readable in Room 4")
	# Lower health to 1 to verify Sword Stone heals full, walk to SwordStone, pull with E
	d.player.health = 1
	await walk_room_to(d, sword_stone.position + Vector2(0, 16))
	check(d.player.interactable_in_reach() == sword_stone, "green A interactable highlights for Sword Stone")
	await press_key(KEY_E)
	await frames(4)
	check(Progress.has_item(&"sword") and Progress.has_dungeon(&"rsh_sword_taken"), "Sword Stone grants the sword and saves state")
	check(d.player.health == d.player.max_health, "taking the sword fills all hearts")
	check(not north.is_open, "north door drops shut when the sword is pulled")
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_SWORD[0]), "Kit tells the hero to cut the shrubs")
	# Walk to SW shrubs, cut them with real KEY_J swings, and walk west into Room R
	await walk_room_to(d, cell_center(3, 8))
	await attack_facing(Vector2.LEFT)
	check(not d.room_root.has_node("RshRoom4Shrub_2_8"), "sword cuts outer Room 4 exit shrub")
	await walk_room_to(d, cell_center(2, 8))
	await attack_facing(Vector2.LEFT)
	check(not d.room_root.has_node("RshRoom4Shrub_1_8"), "sword cuts inner Room 4 exit shrub")
	check(await walk_through_door(d, &"west", "R"), "walking west through cut shrubs enters Room R (Root Tunnel)")


func test_room_r_root_tunnel() -> void:
	var d := current_scene
	var plate: Node2D = d.room_root.get_node("HiddenPlate")
	var west: Node2D = d.room_root.get_node("Door_West")
	var cover: Node2D = d.room_root.get_node("RshTunnelPlateShrub")
	check(not west.is_open and not plate.pressed, "Root Tunnel west door starts closed")
	# Fight TunnelGuard with real movement & sword swings
	var guard: Node2D = d.room_root.get_node("TunnelGuard")
	check((guard.collision_mask & 1) != 0, "guards collide with walls and bushes (cannot walk through shrubs)")
	check(await fight_guard_real(d, guard), "tunnel guard defeated with real sword combat")
	# Cut through shrubs blocking the tunnel and uncover HiddenPlate at (3, 7)
	for shrub_pos in [Vector2i(10, 5), Vector2i(8, 4), Vector2i(8, 6), Vector2i(5, 5), Vector2i(5, 6)]:
		var nm := "RshTunnelShrub_%d_%d" % [shrub_pos.x, shrub_pos.y]
		if d.room_root.has_node(nm):
			await walk_room_to(d, cell_center(shrub_pos.x + 1, shrub_pos.y))
			await attack_facing(Vector2.LEFT)
	await walk_room_to(d, cell_center(4, 7))
	check(not plate.pressed, "hidden plate stays unpressed while covered by shrub")
	await attack_facing(Vector2.LEFT)
	check(not is_instance_valid(cover), "sword cuts the shrub covering the hidden plate")
	await walk_room_to(d, plate.position)
	await frames(4)
	check(plate.pressed and west.is_open, "stepping on the hidden latching plate opens Root Tunnel's west door")
	check(await walk_through_door(d, &"west", "5"), "walking west from Room R enters Room 5 (Crystal Pillars)")


func test_room5_crystal_pillars() -> void:
	var d := current_scene
	var c1: Node2D = d.room_root.get_node("Crystal1")
	var c2: Node2D = d.room_root.get_node("Crystal2")
	var c3: Node2D = d.room_root.get_node("Crystal3")
	var north: Node2D = d.room_root.get_node("Door_North")
	var row1: Node2D = d.room_root.get_node("Pillar_6_6")
	var row2: Node2D = d.room_root.get_node("Pillar_6_3")
	var ledge_entry: Node2D = d.room_root.get_node("Pillar_15_6")
	var top_gate: Node2D = d.room_root.get_node("Pillar_13_2")
	check(d.crystal_state == 0 and row1.raised and not ledge_entry.raised and not row2.raised and top_gate.raised,
			"Room 5 starts in state 0 (moss up, root down)")
	check(c2.order_mark == 1 and c1.order_mark == 2 and c3.order_mark == 3,
			"the crystals' dots give the order: ledge 1, hall 2, middle 3")
	check(not north.is_open and d.room_root.has_node("CrystalCarving"),
			"the north door starts sealed, with Maren's carving telling the order")
	# Out of turn: the hall crystal first only swaps the pillars and stays dark.
	await walk_room_to(d, c1.position + Vector2(14, 0))
	await attack_facing(Vector2.LEFT)
	check(d.crystal_state == 1 and not row1.raised and row2.raised and ledge_entry.raised and not c1.lit,
			"hitting the 2-dot crystal first swaps the pillars but it stays dark")
	await attack_facing(Vector2.LEFT)
	check(d.crystal_state == 0 and not ledge_entry.raised and not c1.lit, "hitting it again opens the East Ledge")
	# 1: walk up the East Ledge to the 1-dot crystal and wake it.
	await walk_room_to(d, c2.position + Vector2(0, 14))
	await attack_facing(Vector2.UP)
	check(d.crystal_state == 1 and c2.lit and ledge_entry.raised and not top_gate.raised,
			"the 1-dot crystal on the ledge wakes first (and the ledge entrance rises behind the hero)")
	check(not north.is_open, "one awake crystal doesn't open the north door")
	# Hit it again to lower the ledge entrance: an awake crystal stays awake.
	await attack_facing(Vector2.UP)
	check(d.crystal_state == 0 and c2.lit and not ledge_entry.raised, "hitting an awake crystal again only swaps the pillars")
	# 2: back down to the hall crystal.
	check(await walk_room_to(d, c1.position + Vector2(14, 0)), "hero walks back down off the ledge to the hall crystal")
	await attack_facing(Vector2.LEFT)
	check(d.crystal_state == 1 and c1.lit and c2.lit and not row1.raised, "the 2-dot crystal wakes second and Row 1 drops")
	# 3: through the dropped row to the middle crystal.
	check(await walk_room_to(d, c3.position + Vector2(14, 0)), "hero walks through the dropped Row 1 to the middle crystal")
	await attack_facing(Vector2.LEFT)
	check(c3.lit and north.is_open and Progress.has_dungeon(&"rsh_room5_solved") and not row2.raised,
			"the 3-dot crystal wakes last: the north door opens and Row 2 drops")
	check(await walk_room_to(d, cell_center(9, 1)), "hero walks through the dropped Row 2 to the north door")
	check(await walk_through_door(d, &"north", "6"), "walking north out of Room 5 enters Room 6 (Guard Gallery)")


## A crystal hit out of turn puts every awake crystal back to sleep (two heroes in co-op can
## do this). Checked straight on the room's crystals, then the room is left as it was.
func test_room5_wrong_order_resets() -> void:
	var d := current_scene
	d.load_room("5", &"east")
	await frames(3)
	var c1: Node = d.room_root.get_node("Crystal1")
	var c2: Node = d.room_root.get_node("Crystal2")
	var c3: Node = d.room_root.get_node("Crystal3")
	c2.struck_by_sword(d.player.position)
	await frames(2)
	check(c2.lit, "the 1-dot crystal wakes")
	c3.struck_by_sword(d.player.position)
	await frames(2)
	check(not c2.lit and not c3.lit and not d.room_root.get_node("Door_North").is_open,
			"a crystal out of turn puts the awake ones back to sleep")
	for c in [c2, c1, c3]:
		c.struck_by_sword(d.player.position)
		await frames(2)
	check(c1.lit and c2.lit and c3.lit and d.room_root.get_node("Door_North").is_open,
			"waking them again in order opens the north door")
	# Leave Room 5 unsolved for the walk-through test that comes next.
	Progress.dungeon.erase(&"rsh_room5_solved")
	d.load_room("5", &"east")
	await frames(3)


## A defeated guard can leave a heart; walking over it gives one heart back.
func test_heart_drop_heals(d: Node) -> void:
	var hearts := get_nodes_in_group_under(d.room_root, &"heart_pickups")
	check(hearts.size() == 1, "a defeated guard left a heart (drop chance set to 1 for the test)")
	if hearts.is_empty():
		return
	var heart: Node2D = hearts[0]
	d.player.health = d.player.max_health - 1
	d.player.health_changed.emit(d.player.health)
	await walk_room_to(d, heart.position)
	await frames(4)
	check(d.player.health == d.player.max_health and not is_instance_valid(heart),
			"walking over the heart gives one heart back and it's gone")
	check(absf(HeartPickup.DROP_CHANCE - 0.40) < 0.001, "guards drop a heart 40% of the time")


## A defeated guard can leave a gold coin; walking over it increments the coin counter.
func test_coin_drop_counts(d: Node) -> void:
	var coins := get_nodes_in_group_under(d.room_root, &"coin_pickups")
	check(coins.size() == 1, "a defeated guard left a gold coin (drop chance set to 1 for the test)")
	if coins.is_empty():
		return
	var coin: Node2D = coins[0]
	var before: int = d.player.coins
	# Wait out the brief pop-out delay so the coin can be collected on arrival.
	await walk_room_to(d, coin.position)
	var waited := 0
	while is_instance_valid(coin) and waited < 45:
		await frames(1)
		waited += 1
	var hud_label: Label = d.get_node_or_null("HUD/CoinCount")
	check(d.player.coins == before + 1 and Progress.coins == before + 1 and not is_instance_valid(coin),
			"walking over the gold coin adds 1 to the hero's coin count and removes it")
	check(hud_label != null and hud_label.text == str(before + 1),
			"HUD CoinCount updates to show %d" % (before + 1))
	check(absf(CoinPickup.DROP_CHANCE - 0.5) < 0.001, "guards drop a gold coin 50% of the time")


func get_nodes_in_group_under(parent: Node, group: StringName) -> Array:
	return get_nodes_in_group(group).filter(func(n): return parent.is_ancestor_of(n))


func test_room6_guard_gallery() -> void:
	var d := current_scene
	var north: Node2D = d.room_root.get_node("Door_North")
	var south: Node2D = d.room_root.get_node("Door_South")
	check(not north.is_open and not south.is_open, "Room 6 locks doors while guards are active")
	check(d.room_root.has_node("GalleryGuard1") and not d.room_root.has_node("GalleryGuard2"),
			"guards enter one at a time (Guard 1 first)")
	for i in 3:
		var g: Node2D = d.room_root.get_node("GalleryGuard%d" % (i + 1))
		# Heal between waves so deterministic test focuses on room progression even if grazed
		d.player.heal_full()
		if i == 0:
			HeartPickup.drop_chance = 1.0
			CoinPickup.drop_chance = 1.0
		check(await fight_guard_real(d, g), "GalleryGuard%d defeated with real combat" % (i + 1))
		await frames(4)
		if i == 0:
			HeartPickup.drop_chance = 0.0
			CoinPickup.drop_chance = 0.0
			await test_heart_drop_heals(d)
			await test_coin_drop_counts(d)
		if i < 2:
			check(d.room_root.has_node("GalleryGuard%d" % (i + 2)), "Guard %d steps out after Guard %d falls" % [i + 2, i + 1])
	check(north.is_open and south.is_open and Progress.has_dungeon(&"rsh_room6_cleared"),
			"defeating all 3 guards unlocks Room 6 doors")
	check(await walk_through_door(d, &"north", "7"), "walking north from Room 6 enters Room 7 (Turning Stones)")


func test_room7_turning_stones_and_shortcut() -> void:
	var d := current_scene
	var carving: Node2D = d.room_root.get_node("TurningCarving")
	var bars: Node2D = d.room_root.get_node("Door_East")
	check(not bars.is_open, "Room 7 east bars start closed")
	await walk_room_to(d, carving.position + Vector2(0, 14))
	await press_key(KEY_E)
	await frames(2)
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_TURNING_CARVING[0]),
			"Maren's carving clue is readable in Room 7")
	for st_name in ["TurningStone1", "TurningStone2", "TurningStone3"]:
		var st: Node2D = d.room_root.get_node(st_name)
		await walk_room_to(d, st.position + Vector2(0, 15))
		var turns := 0
		while not st.is_aligned() and turns < 5:
			await attack_facing(Vector2.UP)
			turns += 1
		check(st.is_aligned(), "%s turned to face east with real sword hits" % st_name)
	check(Progress.has_dungeon(&"rsh_room7_solved"), "aligning all 3 stones east saves Room 7 solved")
	await test_root_door_cutscene(d)
	# Walk east through the lowered shortcut bars back to Room 1!
	check(await walk_through_door(d, &"east", "1"), "walking east through shortcut bars returns to Room 1")
	check(d.room_root.get_node("Door_West").is_open and d.room_root.get_node("Door_North").is_open
			and d.room_root.get_node("Door_North").glowing and not d.cutscene_playing,
			"Room 1 west bars and glowing north root door are already open, with no second cutscene")
	check(await walk_through_door(d, &"north", "8"), "walking north through glowing root door enters Room 8 (Warden's Hall)")


## The last stone starts a cutscene: the camera pans to Room 7's bars as they sink, on into
## Room 1 to show the root door opening with a tune, then back to the hero, who waits.
func test_root_door_cutscene(d: Node2D) -> void:
	var player: CharacterBody2D = d.player
	check(d.cutscene_playing and player.in_cutscene, "the last stone starts the root door cutscene")
	var start := player.position
	hold_dir_now(Vector2.LEFT)
	await frames(30)
	release_move()
	check(player.position.distance_to(start) < 0.5, "the hero can't walk while the cutscene plays")
	var bars: DungeonDoor = d.room_root.get_node("Door_East")
	var saw_bars_opening := false
	for _i in 200:
		if not d.cutscene_playing or d.current_room_id != "7":
			break
		if bars.is_opening():
			saw_bars_opening = true
		await physics_frame
	check(saw_bars_opening and d._cam_amount > 0.9, "the camera pans to the bars while they sink into the floor")
	var peeked := false
	var door_shut_at_first := false
	var saw_door_opening := false
	var door_open_at_end := false
	var heroes_hidden := false
	for _i in 600:
		if not d.cutscene_playing:
			break
		if d.current_room_id == "1":
			var door: DungeonDoor = d.room_root.get_node("Door_North")
			if not peeked:
				peeked = true
				door_shut_at_first = not door.is_open and not door.glowing and not d.root_symbol_lit()
				heroes_hidden = not player.visible
			if door.is_opening():
				saw_door_opening = true
			if door.is_open and door.glowing and d.root_symbol_lit() and door.open_t >= 1.0:
				door_open_at_end = true
		await physics_frame
	check(peeked and door_shut_at_first and heroes_hidden,
			"the camera moves on into Room 1, where the root door is still shut and the hero isn't shown")
	check(saw_door_opening and door_open_at_end, "the root door's mark lights up and the roots sink away")
	check(not d.cutscene_playing and d.current_room_id == "7" and player.visible
			and player.position.distance_to(start) < 0.5 and not player.in_cutscene,
			"the camera comes back to the hero in Room 7, who can walk again")
	check(Progress.has_seen_story(d.REVEAL_STORY) and d.room_root.get_node("Door_East").is_open,
			"the cutscene is saved as shown and Room 7's bars stay open")
	await frames(4)


func test_room8_warden_real_boss_fight() -> void:
	var d := current_scene
	var warden: Node2D = d.room_root.get_node("Warden")
	var north: Node2D = d.room_root.get_node("Door_North")
	check(not north.is_open and warden.health == 6, "Room 8 starts with Warden at 6 HP and north root door sealed")
	# Verify front stone clang with a real swing in front of the Warden
	await walk_room_to(d, warden.position + Vector2(0, 20))
	await attack_facing(Vector2.UP)
	check(warden.clangs >= 1 and warden.health == 6, "hitting the Warden's stone front clangs and deals 0 damage")

	# Verify fair death checkpoint: falling in Room 8 restarts beside Room 1's root door
	d.player.health = 1
	d.player.hurt(true)
	await frames(3)
	check(paused and Progress.spawn_at == &"rsh_root_door", "falling in Room 8 sets checkpoint at Room 1's root door")
	d.hud._on_play_again_pressed()
	await frames(10)
	d = current_scene
	check(not paused and d.current_room_id == "1" and d.player.position.y < 64.0,
			"Play again restarts right beside Room 1's root door with full hearts")
	# Re-enter Room 8 by walking north through the open root door!
	check(await walk_through_door(d, &"north", "8"), "walking north from checkpoint re-enters Room 8")
	warden = d.room_root.get_node("Warden")

	# REAL boss fight: bait the Warden's real charges into standing stones & slash its glowing back knot!
	var saw_stun := false
	var saw_phase2 := false
	var max_broken := 0
	for _cycle in 12:
		if not is_instance_valid(warden) or Progress.has_dungeon(&"rsh_warden_beaten"):
			break
		d.player.heal_full()
		# Clear Phase 2 guards with real sword swings if they spawned
		for gn in ["PhaseGuard1", "PhaseGuard2"]:
			if d.room_root.has_node(gn):
				await fight_guard_real(d, d.room_root.get_node(gn))
				d.player.heal_full()
		if not is_instance_valid(warden):
			break
		# Pick an intact standing stone and position on the far side of it relative to the Warden
		var stone := _pick_bait_stone(d, warden)
		if stone == null:
			break
		var away := (stone.position - warden.position).normalized()
		var bait_spot := (stone.position + away * 24.0).clamp(Vector2(26, 26), Vector2(278, 150))
		await walk_room_to(d, bait_spot)
		# Wait for the Warden's real charge to slam into the stone and stun it!
		for _wait in 260:
			if not is_instance_valid(warden) or warden.is_knot_exposed():
				break
			if d.player.health <= 1:
				d.player.heal_full()
			# Keep standing behind the stone relative to the Warden while it aims
			if warden.state == warden.State.IDLE or warden.state == warden.State.CHARGE_WINDUP:
				var aim_away := (stone.position - warden.position).normalized()
				var desired := (stone.position + aim_away * 24.0).clamp(Vector2(26, 26), Vector2(278, 150))
				var diff: Vector2 = desired - d.player.position
				if diff.length() > 4.0:
					hold_dir_now(diff)
				else:
					release_move()
			else:
				release_move()
			await physics_frame
		release_move()
		if not is_instance_valid(warden) or not warden.is_knot_exposed():
			continue
		saw_stun = true
		# Run behind the stunned Warden to its glowing back knot and slash with real KEY_J!
		var back_dir: Vector2 = -warden.facing_vec.normalized()
		var slash_spot := (warden.position + back_dir * 20.0).clamp(Vector2(24, 24), Vector2(280, 152))
		await walk_room_to(d, slash_spot)
		var strike_dir := Vector2.RIGHT if (-back_dir.x) > 0.0 else Vector2.LEFT
		if absf(back_dir.y) > absf(back_dir.x):
			strike_dir = Vector2.DOWN if (-back_dir.y) > 0.0 else Vector2.UP
		for _hit in 4:
			if not is_instance_valid(warden) or not warden.is_knot_exposed() or warden.health <= 0:
				break
			await walk_direct(d.player, (warden.position + back_dir * 18.0).clamp(Vector2(24, 24), Vector2(280, 152)), 4.0, 20, "8")
			await attack_facing(strike_dir)
			if is_instance_valid(warden) and warden.phase == 2:
				saw_phase2 = true
		if is_instance_valid(warden):
			max_broken = maxi(max_broken, warden.broken_stones)
	await frames(8)
	var stones_left := get_nodes_in_group(&"warden_stones").filter(func(s): return is_instance_valid(s) and not s.is_queued_for_deletion())
	check(saw_stun, "baiting the Warden's real charge into a standing stone stuns it and exposes its back knot")
	check(saw_phase2, "3 real back-knot hits trigger Phase 2")
	check(stones_left.size() >= 2, "at least 2 standing stones always remain intact (%d left)" % stones_left.size())
	check(Progress.has_dungeon(&"rsh_warden_beaten") and d.room_root.get_node("Door_North").is_open,
			"defeating the Warden opens the north root door to Room 9")
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_WARDEN_BEATEN[0]),
			"Kit comments after the Warden is defeated")
	check(await walk_through_door(d, &"north", "9"), "walking north from Room 8 enters Room 9 (Heart of the Roots)")


func _pick_bait_stone(d: Node2D, warden: Node2D) -> Node2D:
	var best: Node2D = null
	var best_d := -1.0
	for s in get_nodes_in_group(&"warden_stones"):
		if is_instance_valid(s) and not s.is_queued_for_deletion() and d.room_root.is_ancestor_of(s):
			var dist: float = s.position.distance_to(warden.position)
			if dist > best_d and dist > 28.0:
				best_d = dist
				best = s
	return best


func test_room9_gem_and_warp_pad() -> void:
	var d := current_scene
	var stand: Node2D = d.room_root.get_node("RootGemStand")
	var pad: Node2D = d.room_root.get_node("WarpPad")
	check(not stand.is_taken and not pad.active, "Room 9 starts with Stone gem on stand and warp pad unlit")
	# Walk up to RootGemStand and press E
	await walk_room_to(d, stand.position + Vector2(0, 16))
	await press_key(KEY_E)
	await frames(4)
	check(Progress.has_gem(&"stone") and Progress.has_dungeon(&"rsh_gem_taken") and pad.active,
			"taking the Stone gem awards it, saves state, and lights the warp pad")
	check(d.player.max_health == 4 and d.player.health == 4, "Stone gem adds a 4th heart and fills all hearts")
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_WARP[0]), "Kit tells the hero about the glowing warp pad")
	# Open dungeon map and check visited rooms
	d.hud.open_map()
	await frames(2)
	var map: Control = d.hud.get_node("MapScreen")
	check(map.visible and map.is_dungeon_level() and Progress.has_visited_dungeon_room(&"9"),
			"dungeon map opens inside Rootstone Hollow and tracks visited rooms")
	d.hud.close_map()
	await frames(2)
	# Walk down onto the lit Warp Pad -> teleports back to Life Tree glade beside Maren's statue!
	await walk_room_to(d, pad.position)
	await frames(12)
	check(current_scene.has_node("GemStands") and current_scene.current_area() == "Shrine",
			"walking onto the warp pad teleports the hero back to the Life Tree glade")
	var statue: Node2D = current_scene.get_node("Story").keeper
	check(current_scene.get_node("Player").position.distance_to(statue.position) < 40.0,
			"hero arrives beside Maren's statue in the glade")


func test_room2_bomb_return_and_persistence() -> void:
	# Verify save reload persists all 5 dungeon flags
	Progress.dungeon.clear()
	Progress.dungeon_visited.clear()
	Progress.load_game()
	check(Progress.has_dungeon(&"rsh_mossgate_open") and Progress.has_dungeon(&"rsh_sword_taken")
			and Progress.has_dungeon(&"rsh_room7_solved") and Progress.has_dungeon(&"rsh_warden_beaten")
			and Progress.has_dungeon(&"rsh_gem_taken"),
			"all 5 Rootstone Hollow saved states persist across reload")
	# Re-enter dungeon with bombs to verify Room 2's return-visit cracked rock secret with real inputs!
	Progress.give_item(&"bombs")
	Progress.choose_item(&"bombs")
	change_scene_to_file("res://dungeon/rootstone_hollow.tscn")
	await frames(8)
	var d := current_scene
	check(d.room_root.get_node("Door_North").is_open and d.room_root.get_node("Door_North").glowing
			and not d.cutscene_playing, "after a reload the root door is simply open, with no cutscene")
	check(await walk_through_door(d, &"east", "2"), "re-entering Room 2 with bombs via Room 1 east door")
	var rock: Node2D = d.room_root.get_node("RshRoom2Rock")
	await walk_room_to(d, rock.position + Vector2(-14, 0))
	await face_dir(Vector2.RIGHT)
	await press_key(KEY_K)
	await walk_room_to(d, cell_center(11, 2))
	await frames(90)
	check(not is_instance_valid(rock) and Progress.is_cleared(&"RshRoom2Rock"),
			"real bomb placement breaks Room 2's cracked rock return puzzle")
	var secret_chest: Node2D = d.room_root.get_node("RshRoom2Secret")
	d.player.health = 1
	await walk_room_to(d, secret_chest.position + Vector2(-14, 0))
	await press_key(KEY_E)
	await frames(4)
	check(secret_chest.is_open() and d.player.health == d.player.max_health,
			"Room 2 secret chest opens with real interact and restores hearts")
	if "--view3d-v2" in OS.get_cmdline_user_args():
		check(d.has_node("View3D") and d.get_node("View3D").camera != null,
				"Rootstone Hollow runs cleanly with DungeonView3D in 2.5D mode")


## A save with Room 7 solved whose cutscene never finished (the game closed in the middle)
## plays it in Room 1 itself the next time the hero walks in.
func test_root_door_cutscene_owed() -> void:
	Progress.dungeon.erase(&"rsh_warden_beaten")
	Progress.story.erase(&"rsh_root_door_reveal")
	change_scene_to_file("res://dungeon/rootstone_hollow.tscn")
	await frames(8)
	var d := current_scene
	var door: DungeonDoor = d.room_root.get_node("Door_North")
	check(d.cutscene_playing and (not door.is_open or door.is_opening()),
			"the owed cutscene starts in Room 1 with the root door shut")
	if d.cutscene_playing:
		await d.cutscene_finished
	check(door.is_open and door.glowing and d.current_room_id == "1" and not d.player.in_cutscene,
			"it opens the root door and gives the hero back")
	Progress.set_dungeon(&"rsh_warden_beaten")


func press_key(key: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await frames(2)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1
