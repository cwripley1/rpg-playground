extends SceneTree
## Deep automated test for Dungeon 1: Rootstone Hollow (all 10 rooms, Mossgate entrance,
## push stone + held plate + reset + bombable secret, guard loop plate, Sword Ring + heal
## + locked door + Kit line, Root Tunnel hidden latching plate, Crystal Pillars two-state
## puzzle, Guard Gallery wave fight, Turning Stones + shortcut + root door, Warden boss
## clang/stun/back-knot/Phase 2 stone cap/death checkpoint/defeat, Heart of the Roots gem
## stand + warp pad back to glade beside Maren's statue, dungeon map, and save persistence).
## Run with: godot --headless --fixed-fps 60 --path . --script tests/dungeon_test.gd

var failures := 0
var Progress: Node


func _initialize() -> void:
	Dialogue.instant = true
	run()


func run() -> void:
	Progress = root.get_node("Progress")
	Progress.save_path = "user://dungeon_test_save.json"
	Progress.reset()
	change_scene_to_file("res://main.tscn")
	await frames(10)

	await test_mossgate_sealed_and_unlock()
	await test_room1_entry_and_exit()
	await test_room2_push_stone_reset_and_secret()
	await test_room3_guard_loop_plate()
	await test_room4_sword_ring()
	await test_room_r_root_tunnel()
	await test_room5_crystal_pillars()
	await test_room6_guard_gallery()
	await test_room7_turning_stones_and_shortcut()
	await test_room8_warden_boss_and_checkpoint()
	await test_room9_gem_and_warp_pad()
	await test_dungeon_map_and_persistence()

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func test_mossgate_sealed_and_unlock() -> void:
	var main := current_scene
	var gate: Node2D = main.get_node("Mossgate")
	var player: Node2D = main.get_node("Player")
	check(gate != null and not gate.is_open, "Mossgate starts sealed by roots in Stone Grove")
	# Trying to interact while sealed shows the pages note
	player.position = gate.position + Vector2(0, 18)
	await frames(2)
	await press_key(KEY_E)
	await frames(2)
	check("Sealed by roots" in main.get_node("HUD/Note").text, "interacting with sealed Mossgate explains the 5 pages")
	# Collecting Stone Grove's 5 books opens the Mossgate
	var books := main.get_node("Books/StoneGrove").get_children()
	for i in books.size():
		books[i].collect()
		await frames(1)
	await frames(2)
	check(gate.is_open and Progress.has_dungeon(&"rsh_mossgate_open"), "all 5 Stone Grove pages open the Mossgate")
	# Walking into open Mossgate enters Rootstone Hollow
	gate._entry_grace = 0.0
	player.position = gate.position
	await frames(10)
	check(current_scene.name == "RootstoneHollow", "entering the open Mossgate loads Rootstone Hollow")


func test_room1_entry_and_exit() -> void:
	var d := current_scene
	check(d.current_room_id == "1", "dungeon starts in Room 1 (Mossgate)")
	check(not d.room_root.get_node("Door_North").is_open, "Room 1 north root door starts locked")
	check(not d.room_root.get_node("Door_West").is_open, "Room 1 west bars start closed")
	check(d.room_root.get_node("Door_East").is_open, "Room 1 east door to Room 2 is open")
	var said: Array = d.get_node("Story/Dialogue").history
	check(said.has(StoryLines.RSH_ENTER[0]), "Kit greets the hero on entering Room 1")
	# Walking south out of Room 1 returns to Stone Grove beside the Mossgate
	var exit_door: Node2D = d.room_root.get_node("Door_South")
	exit_door._grace = 0.0
	d.player.position = exit_door.position
	await frames(10)
	check(current_scene.has_node("Mossgate"), "leaving Room 1 south returns to Stone Grove")
	check(current_scene.get_node("Player").position.distance_to(current_scene.get_node("Mossgate").position) < 34.0,
			"returning from Room 1 spawns in front of the Mossgate")
	# Re-enter Rootstone Hollow for the rest of the test
	var gate: Node2D = current_scene.get_node("Mossgate")
	gate._entry_grace = 0.0
	current_scene.get_node("Player").position = gate.position
	await frames(10)
	check(current_scene.name == "RootstoneHollow", "re-entering Mossgate loads Rootstone Hollow again")


func test_room2_push_stone_reset_and_secret() -> void:
	var d := current_scene
	d.load_room("2", &"west")
	await frames(4)
	var push: Node2D = d.room_root.get_node("PushStone")
	var plate: Node2D = d.room_root.get_node("HeldPlate")
	var south: Node2D = d.room_root.get_node("Door_South")
	var start_pos := push.position
	check(not south.is_open and not plate.pressed, "Room 2 south door starts closed")
	# Push stone down 2 tiles and right 5 tiles onto plate at (10, 5)
	for step in [Vector2.DOWN, Vector2.DOWN, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT]:
		check(push.try_push(step), "push stone slides one tile")
		await frames(15)
	await frames(3)
	check(plate.pressed and south.is_open, "push stone on held plate sinks it and opens Room 2 south door")
	# Leaving and re-entering Room 2 resets the push stone to its start spot
	d.load_room("1", &"east")
	await frames(2)
	d.load_room("2", &"west")
	await frames(3)
	push = d.room_root.get_node("PushStone")
	check(push.position.distance_to(start_pos) < 1.0, "push stone resets when leaving and re-entering Room 2")
	# Return puzzle: cracked rock in NE breaks with a bomb to reveal secret tonic chest
	var rock: Node2D = d.room_root.get_node("RshRoom2Rock")
	Progress.give_item(&"bombs")
	Progress.choose_item(&"bombs")
	d.player.position = rock.position + Vector2(-14, 0)
	d.player.facing = 3
	d.player.use_item()
	await frames(90)
	check(not is_instance_valid(rock) and Progress.is_cleared(&"RshRoom2Rock"), "bombs break Room 2's cracked rock return puzzle")
	var secret_chest: Node2D = d.room_root.get_node("RshRoom2Secret")
	d.player.health = 1
	d.player.position = secret_chest.position + Vector2(-14, 0)
	await frames(2)
	await press_key(KEY_E)
	await frames(3)
	check(secret_chest.is_open() and d.player.health == d.player.max_health, "Room 2 secret chest opens and restores hearts")
	# Remove bombs again so rest of dungeon tests authentic item progression
	Progress.items.erase(&"bombs")
	Progress.active_item = &""


func test_room3_guard_loop_plate() -> void:
	var d := current_scene
	d.load_room("3", &"north")
	await frames(4)
	var guard: CharacterBody2D = d.room_root.get_node("PatrolGuard")
	var plate: Node2D = d.room_root.get_node("PatrolPlate")
	var south: Node2D = d.room_root.get_node("Door_South")
	check(not guard.patrol_loop.is_empty(), "Room 3 guard uses a fixed patrol loop")
	check(not south.is_open, "Room 3 south door starts closed")
	# Let the guard walk his real loop until he reaches the plate!
	var saw_open := false
	for step in 650:
		if plate.pressed and south.is_open:
			saw_open = true
			break
		await physics_frame
	check(saw_open, "Room 3 guard's fixed loop crosses the held plate and opens the south door")


func test_room4_sword_ring() -> void:
	var d := current_scene
	d.load_room("4", &"north")
	await frames(4)
	var north: Node2D = d.room_root.get_node("Door_North")
	var sword_stone: Node2D = d.room_root.get_node("SwordStone")
	var carving: Node2D = d.room_root.get_node("SwordCarving")
	check(north.is_open and not sword_stone.is_taken, "Room 4 starts with north door open and sword in stone")
	# Read Maren's carving
	d.player.position = carving.position + Vector2(0, 14)
	await frames(2)
	await press_key(KEY_E)
	await frames(2)
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_SWORD_CARVING[0]), "Maren's carving is readable in Room 4")
	# Take damage first to verify pulling the sword fills all hearts
	d.player.health = 1
	d.player.position = sword_stone.position + Vector2(0, 16)
	await frames(2)
	check(d.player.interactable_in_reach() == sword_stone, "green A interactable highlights for Sword Stone")
	await press_key(KEY_E)
	await frames(4)
	check(Progress.has_item(&"sword") and Progress.has_dungeon(&"rsh_sword_taken"), "Sword Stone grants the sword and saves state")
	check(d.player.health == d.player.max_health, "taking the sword fills all hearts")
	check(not north.is_open, "north door drops shut when the sword is pulled")
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_SWORD[0]), "Kit tells the hero to cut the shrubs")
	# Cut one of the south-west shrubs with the new sword
	var shrub: Node2D = d.room_root.get_node("RshRoom4Shrub_2_8")
	d.player.position = shrub.position + Vector2(12, 0)
	d.player.facing = 1
	await frames(2)
	await press_key(KEY_J)
	await frames(4)
	check(not is_instance_valid(shrub), "the new sword cuts Room 4's exit shrubs")
	await frames(24)


func test_room_r_root_tunnel() -> void:
	var d := current_scene
	d.load_room("R", &"east")
	await frames(4)
	var plate: Node2D = d.room_root.get_node("HiddenPlate")
	var west: Node2D = d.room_root.get_node("Door_West")
	var cover: Node2D = d.room_root.get_node("RshTunnelPlateShrub")
	check(not west.is_open and not plate.pressed, "Root Tunnel west door starts closed")
	# Stepping near while still covered by shrub doesn't latch it
	d.player.position = plate.position + Vector2(16, 0)
	await frames(3)
	check(not plate.pressed, "hidden plate stays unpressed while covered by shrub")
	# Cut the shrub over the plate, then step on it
	d.player.position = cover.position + Vector2(12, 0)
	d.player.facing = 1
	await press_key(KEY_J)
	await frames(4)
	check(not is_instance_valid(cover), "sword cuts the shrub covering the hidden plate")
	await frames(22)
	d.player.position = plate.position
	await frames(4)
	check(plate.pressed and west.is_open, "stepping on the latching plate opens Root Tunnel's west door")
	# Defeat the tunnel guard in 2 sword hits
	var guard: Node2D = d.room_root.get_node("TunnelGuard")
	guard.speed = 0.0
	for hit in 2:
		d.player.position = guard.position + Vector2(-13, 0)
		d.player.facing = 3
		await frames(2)
		await press_key(KEY_J)
		await frames(24)
	check(not is_instance_valid(guard), "tunnel guard falls in 2 sword hits")


func test_room5_crystal_pillars() -> void:
	var d := current_scene
	d.load_room("5", &"east")
	await frames(4)
	var c1: Node2D = d.room_root.get_node("Crystal1")
	var c2: Node2D = d.room_root.get_node("Crystal2")
	var row1: Node2D = d.room_root.get_node("Pillar_6_6")
	var row2: Node2D = d.room_root.get_node("Pillar_6_3")
	var ledge_entry: Node2D = d.room_root.get_node("Pillar_15_6")
	var top_gate: Node2D = d.room_root.get_node("Pillar_13_2")
	# State 0 (Moss UP): Row 1 raised, Ledge entry lowered, Row 2 lowered, Top gate raised
	check(d.crystal_state == 0 and row1.raised and not ledge_entry.raised and not row2.raised and top_gate.raised,
			"Room 5 starts in state 0 (moss up, root down)")
	# Teach: hit C1 with sword -> State 1 (Moss DOWN, Root UP)
	d.player.position = c1.position + Vector2(0, 14)
	d.player.facing = 0
	await press_key(KEY_J)
	await frames(24)
	check(d.crystal_state == 1 and not row1.raised and row2.raised and ledge_entry.raised,
			"hitting C1 swaps pillars to state 1 (Row 1 drops, Row 2 rises)")
	# Twist: hit C1 back to State 0 so East Ledge opens, climb ledge and hit C2 -> State 1 drops top_gate!
	await press_key(KEY_J)
	await frames(24)
	check(d.crystal_state == 0 and not ledge_entry.raised, "hitting C1 again opens the East Ledge")
	d.player.position = c2.position + Vector2(0, 14)
	d.player.facing = 0
	await press_key(KEY_J)
	await frames(24)
	check(d.crystal_state == 1 and not top_gate.raised, "hitting C2 on the East Ledge drops the top gate to the north door")


func test_room6_guard_gallery() -> void:
	var d := current_scene
	d.load_room("6", &"south")
	await frames(4)
	var north: Node2D = d.room_root.get_node("Door_North")
	var south: Node2D = d.room_root.get_node("Door_South")
	check(not north.is_open and not south.is_open, "Room 6 locks doors while guards are active")
	check(d.room_root.has_node("GalleryGuard1") and not d.room_root.has_node("GalleryGuard2"),
			"guards enter one at a time (Guard 1 first)")
	for i in 3:
		var g: Node2D = d.room_root.get_node("GalleryGuard%d" % (i + 1))
		g.take_hit(d.player.position)
		g.take_hit(d.player.position)
		await frames(4)
		if i < 2:
			check(d.room_root.has_node("GalleryGuard%d" % (i + 2)), "Guard %d steps out after Guard %d falls" % [i + 2, i + 1])
	check(north.is_open and south.is_open and Progress.has_dungeon(&"rsh_room6_cleared"),
			"defeating all 3 guards unlocks Room 6 doors")


func test_room7_turning_stones_and_shortcut() -> void:
	var d := current_scene
	d.load_room("7", &"south")
	await frames(4)
	var carving: Node2D = d.room_root.get_node("TurningCarving")
	var bars: Node2D = d.room_root.get_node("Door_East")
	check(not bars.is_open, "Room 7 east bars start closed")
	d.player.position = carving.position + Vector2(0, 14)
	await frames(2)
	await press_key(KEY_E)
	await frames(2)
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_TURNING_CARVING[0]),
			"Maren's carving clue is readable in Room 7")
	for st_name in ["TurningStone1", "TurningStone2", "TurningStone3"]:
		var st: Node2D = d.room_root.get_node(st_name)
		d.player.position = st.position + Vector2(0, 14)
		d.player.facing = 0
		var guard_loop := 0
		while not st.is_aligned() and guard_loop < 5:
			await press_key(KEY_J)
			await frames(24)
			guard_loop += 1
		check(st.is_aligned(), "%s turned to face east" % st_name)
	check(bars.is_open and Progress.has_dungeon(&"rsh_room7_solved"),
			"aligning all 3 stones east sinks the bars and saves Room 7 solved")
	# Walk back to Room 1 via shortcut bars -> both bars and root door are now open & glowing!
	d.load_room("1", &"west")
	await frames(3)
	check(d.room_root.get_node("Door_West").is_open and d.room_root.get_node("Door_North").is_open
			and d.room_root.get_node("Door_North").glowing,
			"Room 1 west bars and glowing north root door are now open")


func test_room8_warden_boss_and_checkpoint() -> void:
	var d := current_scene
	d.load_room("8", &"south")
	await frames(4)
	var warden: Node2D = d.room_root.get_node("Warden")
	var north: Node2D = d.room_root.get_node("Door_North")
	check(not north.is_open and warden.health == 6, "Room 8 starts with Warden at 6 HP and north root door sealed")
	# Front sword hit bounces off with a clang and 0 damage
	warden.facing_vec = Vector2.DOWN
	d.player.position = warden.position + Vector2(0, 18)
	d.player.facing = 0
	await press_key(KEY_J)
	await frames(24)
	check(warden.clangs >= 1 and warden.health == 6, "hitting the Warden's stone front clangs and deals 0 damage")
	# Lure charge into a standing stone -> Warden gets stuck & root knot glows
	var stone1: Node2D = d.room_root.get_node("WardenStone1")
	warden.position = stone1.position + Vector2(0, 32)
	warden.charge_dir = Vector2.UP
	warden.facing_vec = Vector2.UP
	warden._enter_state(warden.State.CHARGING)
	var stuck := false
	for i in 40:
		if warden.state == warden.State.STUNNED:
			stuck = true
			break
		await physics_frame
	check(stuck and warden.is_knot_exposed(), "charging into a standing stone stuns the Warden and exposes its glowing back knot")
	# Phase 1: 3 hits on back knot -> triggers Phase 2 + spawns 2 guards
	for hit in 3:
		warden._hit_invuln = 0.0
		warden.struck_by_sword(warden.knot_global_position())
		await frames(2)
	check(warden.phase == 2 and warden.health == 3, "3 back hits trigger Phase 2")
	check(d.room_root.has_node("PhaseGuard1") and d.room_root.has_node("PhaseGuard2"),
			"Phase 2 drops two small guards into the hall")
	# Verify Phase 2 breaks at most 2 stones, always leaving at least 2
	for s_name in ["WardenStone1", "WardenStone2", "WardenStone3"]:
		if d.room_root.has_node(s_name):
			warden._stick_in_stone(d.room_root.get_node(s_name))
			warden._finish_stun()
			await frames(2)
	var stones_left := get_nodes_in_group(&"warden_stones").filter(func(s): return is_instance_valid(s) and not s.is_queued_for_deletion())
	check(warden.broken_stones == 2 and stones_left.size() == 2,
			"Phase 2 breaks at most 2 stones, leaving at least 2 standing (%d left)" % stones_left.size())
	# Verify fair death checkpoint: falling in Room 8 sets respawn at Room 1's root door
	d.player.health = 1
	d.player.hurt(true)
	await frames(3)
	check(paused and Progress.spawn_at == &"rsh_root_door", "falling in Room 8 sets checkpoint at Room 1's root door")
	d.hud._on_play_again_pressed()
	await frames(10)
	d = current_scene
	check(not paused and d.current_room_id == "1" and d.player.position.y < 64.0,
			"Play again restarts right beside Room 1's root door with full hearts")
	# Re-enter Room 8 and defeat the Warden cleanly
	d.load_room("8", &"south")
	await frames(4)
	warden = d.room_root.get_node("Warden")
	warden._stick_in_stone(d.room_root.get_node("WardenStone1"))
	for hit in 6:
		warden._hit_invuln = 0.0
		warden.struck_by_sword(warden.knot_global_position())
		await frames(2)
	await frames(4)
	check(Progress.has_dungeon(&"rsh_warden_beaten") and d.room_root.get_node("Door_North").is_open,
			"6th back hit defeats the Warden and pulls roots from the north door")
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_WARDEN_BEATEN[0]),
			"Kit comments after the Warden is defeated")


func test_room9_gem_and_warp_pad() -> void:
	var d := current_scene
	d.load_room("9", &"south")
	await frames(4)
	var stand: Node2D = d.room_root.get_node("RootGemStand")
	var pad: Node2D = d.room_root.get_node("WarpPad")
	check(not stand.is_taken and not pad.active, "Room 9 starts with Stone gem on stand and warp pad unlit")
	d.player.position = stand.position + Vector2(0, 16)
	await frames(2)
	await press_key(KEY_E)
	await frames(4)
	check(Progress.has_gem(&"stone") and Progress.has_dungeon(&"rsh_gem_taken") and pad.active,
			"taking the Stone gem awards it, saves state, and lights the warp pad")
	check(d.player.max_health == 4 and d.player.health == 4, "Stone gem adds a 4th heart and fills all hearts")
	check(d.get_node("Story/Dialogue").history.has(StoryLines.RSH_WARP[0]), "Kit tells the hero about the glowing warp pad")
	# Check dungeon map screen before warping out!
	d.hud.open_map()
	await frames(2)
	var map: Control = d.hud.get_node("MapScreen")
	check(map.visible and map.is_dungeon_level() and Progress.has_visited_dungeon_room(&"9"),
			"dungeon map opens inside Rootstone Hollow and tracks visited rooms")
	d.hud.close_map()
	await frames(2)
	# Step on Warp Pad -> teleports back to Life Tree glade beside Maren's statue
	d.player.position = pad.position
	await frames(12)
	check(current_scene.has_node("GemStands") and current_scene.current_area() == "Shrine",
			"stepping on the warp pad teleports the hero back to the Life Tree glade")
	var statue: Node2D = current_scene.get_node("Story").keeper
	check(current_scene.get_node("Player").position.distance_to(statue.position) < 40.0,
			"hero arrives beside Maren's statue in the glade")


func test_dungeon_map_and_persistence() -> void:
	# Reload save from disk and verify all dungeon flags persist
	Progress.dungeon.clear()
	Progress.dungeon_visited.clear()
	Progress.load_game()
	check(Progress.has_dungeon(&"rsh_mossgate_open") and Progress.has_dungeon(&"rsh_sword_taken")
			and Progress.has_dungeon(&"rsh_room7_solved") and Progress.has_dungeon(&"rsh_warden_beaten")
			and Progress.has_dungeon(&"rsh_gem_taken"),
			"all 5 Rootstone Hollow saved states persist across reload")
	change_scene_to_file("res://dungeon/rootstone_hollow.tscn")
	await frames(8)
	var d := current_scene
	d.load_room("4", &"north")
	await frames(2)
	check(d.room_root.get_node("SwordStone").is_taken, "Sword Stone stays empty after reload")
	d.load_room("9", &"south")
	await frames(2)
	check(d.room_root.get_node("RootGemStand").is_taken and d.room_root.get_node("WarpPad").active,
			"Room 9 gem stand stays empty and warp pad stays lit after reload")
	if "--view3d-v2" in OS.get_cmdline_user_args():
		check(d.has_node("View3D") and d.get_node("View3D").camera != null,
				"Rootstone Hollow runs cleanly with DungeonView3D in 2.5D mode")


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
