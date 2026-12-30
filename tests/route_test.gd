extends SceneTree
## Plays the whole game from a new save file to the win, in the order LORE.md tells it, with
## pretend key presses: Stone Grove, Gale Cliffs, Tide Lake, Ember Caves, then the shrine.
## It starts by taking one guard's strike and one fall into a pit, then the guards are taken away, so the rest
## checks the route itself, not dodging. Each gem must add a heart and fill them all.
## Run it with: godot --headless --fixed-fps 60 --path . --script tests/route_test.gd
## (--fixed-fps lets it run faster than real time.)

const TILE := 16

var failures := 0
var Progress: Node              # the autoload, found once the tree is up
var main: Node2D
var player: CharacterBody2D


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	run()


func run() -> void:
	HeartPickup.drop_chance = 0.0       # guards leave no hearts unless a test asks for one
	Progress = root.get_node("Progress")
	# Three save files of the test's own. File 1 holds another game, which must stay as it is.
	Progress.slot_pattern = "user://route_test_save_%d.json"
	for number in range(1, 4):
		Progress.delete_slot(number)
	Progress.use_slot(1)
	Progress.give_item(&"sword")
	await start_from_file(2, true)
	await test_a_guard_strikes()
	await test_a_fall()

	await test_shrine_needs_every_gem()
	await test_sword_is_needed_for_gale_cliffs()

	# Stone Grove: the five pages wake the Mossgate, opening Dungeon 1: Rootstone Hollow.
	await collect_books("StoneGrove")
	check(main.get_node("Story/Dialogue").history.has(StoryLines.OPENING[0]), "the new game opened with Kit's quest")
	check(main.get_node("Mossgate").is_open, "Stone Grove's five pages wake the Mossgate")
	await play_rootstone_hollow()
	check(Progress.has_item(&"sword"), "Rootstone Hollow gives the sword")
	check(Progress.has_gem(&"stone"), "Rootstone Hollow gives the Stone gem")
	check_hearts(4)

	# Gale Cliffs: cut the bush on the path, then the boots jump the hole to the Gale gem.
	await clear("Shrub")
	await collect_books("GaleCliffs")
	await open_chest("GaleCliffsItem")
	check(Progress.has_item(&"boots"), "Gale Cliffs' chest gives the jump boots")
	await open_chest("GaleCliffsGem")
	check(Progress.has_gem(&"gale"), "the Gale gem is over a hole")
	check_hearts(5)

	# Tide Lake: jump the hole on the path; the flippers swim to the Tide gem.
	await collect_books("TideLake")
	await open_chest("TideLakeItem")
	check(Progress.has_item(&"flippers"), "Tide Lake's chest gives the flippers")
	await open_chest("TideLakeGem")
	check(Progress.has_gem(&"tide"), "the Tide gem is across deep water")
	check_hearts(6)

	# Ember Caves: swim in; a bomb breaks the rock to the Ember gem.
	await collect_books("EmberCaves")
	await open_chest("EmberCavesItem")
	check(Progress.has_item(&"bombs"), "Ember Caves' chest gives the bombs")
	await clear("EmberCavesRock")
	await open_chest("EmberCavesGem")
	check(Progress.has_gem(&"ember"), "the Ember gem is behind cracked rock")
	check_hearts(7)
	check(Progress.has_all_gems(), "the hero has all four Spirit Gems")

	# The shrine: a bomb opens its cracked wall, and the four gems light it.
	await clear("ShrineWall")
	await go_to(main.get_node("GemStands").position + Vector2(0, 16))
	await frames(200)               # Corvin speaks, the shrine lights up, then the ending
	check(main.get_node("GemStands").is_lit, "the four gems light the shrine")
	var said: Array = main.get_node("Story/Dialogue").history
	check(Progress.has_seen_story(&"opening"), "the opening stayed saved across the dungeon trip")
	check(said.has(StoryLines.CORVIN_LAST[0]) and said.find(StoryLines.CORVIN_LAST[0]) < said.find(StoryLines.ENDING[0]),
			"Corvin spoke before the gems went on their stands")
	check(said.has(StoryLines.ENDING[-1]), "Kit had the last word")
	check(main.get_node("Story").corvin_freed, "Corvin's grey faded")
	check(paused and main.get_node("HUD/Message/Box/Label").text == StoryLines.END_MESSAGE,
			"lighting the shrine wins the game, with the story's end message")
	await test_the_win_is_in_its_save_file()

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


## Opens the game on the start screen and taps save file `number`, like a player.
func start_from_file(number: int, keep_guards := false) -> void:
	change_scene_to_file("res://start/start_screen.tscn")
	await frames(5)
	var slot: Node = current_scene.get_node("Box/Slots/Slot%d" % number)
	check(slot.get_node("Play/Inside/Status").text == "New game", "save file %d starts empty" % number)
	slot.get_node("Play").pressed.emit()
	await level_ready(keep_guards)
	check(Progress.slot == number and Progress.save_path == Progress.slot_path(number),
			"the game plays from save file %d" % number)


## The whole route was saved in file 2, file 1 still has its own game, file 3 is empty,
## and the start screen shows all three that way.
func test_the_win_is_in_its_save_file() -> void:
	var two: Dictionary = Progress.slot_summary(2)
	check(not two.empty and two.gems == 4 and two.books == 8 and two.items == 4,
			"save file 2 holds the whole route: 4 gems, 8 books, 4 items")
	var one: Dictionary = Progress.slot_summary(1)
	check(not one.empty and one.gems == 0 and one.items == 1, "save file 1 keeps its own game")
	check(Progress.slot_summary(3).empty, "save file 3 stays empty")
	var hud: Node = main.get_node("HUD")
	hud.get_node("Message").hide()
	hud.open_settings()
	hud.get_node("Settings/Panel/Box/SaveFiles").pressed.emit()
	await frames(5)
	check(current_scene.name == "StartScreen" and not paused, "Save files in settings goes back to the start screen")
	var shown: Node = current_scene.get_node("Box/Slots/Slot2/Play/Inside")
	check(shown.get_node("Counts/Books/Count").text == "8/8" and shown.get_node("Items").text == "4 of 4 items",
			"the start screen shows save file 2's books and items")
	check(shown.get_node("Gems").get_children().all(func(gem): return not "empty" in gem.texture.resource_path),
			"and all four of its gems")
	check(current_scene.has_node("Box/Slots/Slot3/Play/Inside/Status"), "save file 3 still says New game")


func new_level(keep_guards := false) -> void:
	change_scene_to_file("res://main.tscn")
	await level_ready(keep_guards)


## Waits for the level to open, then takes the guards away unless keep_guards.
func level_ready(keep_guards := false) -> void:
	await frames(10)
	main = current_scene
	player = main.get_node("Player")
	if not keep_guards:
		remove_guards()
	await frames(2)


func remove_guards() -> void:
	for guard in main.get_node("Enemies").get_children():
		guard.queue_free()


## A guard growls and strikes a hero standing next to it, and the hero loses a heart.
## Then the guards go.
func test_a_guard_strikes() -> void:
	var guard: Node2D = main.get_node("Enemies/Enemy1")
	guard.speed = 0.0
	var start := player.position
	check(player.health == 3 and main.get_node("HUD").hearts.size() == 3, "a new game starts with three hearts")
	player.position = guard.position + Vector2(-14, 0)
	await frames(40)                # the growl, then the hit 0.35 s later
	check(guard.growls == 1 and guard.hits == 1 and player.health == 2, "a guard growls, strikes and takes a heart")
	player.position = start
	remove_guards()
	await frames(4)


## Walking into a pit drops the hero in. He loses a heart and starts again at the edge.
func test_a_fall() -> void:
	var pit: Node2D = main.get_node("Blockers/Pit1")
	var start := player.position
	player.position = pit.position + Vector2(-24, 0)
	await frames(2)
	await hold(Vector2.RIGHT, 20)
	check(player.is_falling(), "walking into a pit falls in")
	await frames(45)
	check(not player.is_falling() and player.health == 1 and player.position.x < pit.position.x - 10,
			"the fall costs a heart, and the hero starts again at the pit's near edge")
	player.position = start
	await frames(30)                # let the see-through moment pass


## After a gem, the hero holds `most` hearts, all full.
func check_hearts(most: int) -> void:
	var hud := main.get_node("HUD")
	check(player.max_health == most and player.health == most and hud.hearts.size() == most
			and hud.hearts.all(func(h): return h.frame == hud.FULL_HEART),
			"the gem adds a heart and fills them all: %d of %d" % [player.health, most])


## Walking into the inner shrine without all four gems only shows a note.
func test_shrine_needs_every_gem() -> void:
	var shrine: Node2D = main.get_node("GemStands")
	var start := player.position
	player.position = shrine.position + Vector2(8, 16)
	await frames(4)
	check(not shrine.is_lit and not paused, "the shrine stays dark without the gems")
	check(main.get_node("HUD/Note").text.begins_with("Bring all four Spirit Gems here"),
			"a note says to bring the gems")
	player.position = start
	await frames(4)


## A new game starts with nothing, and the bush on the path north is the only way into
## Gale Cliffs: without the sword there's no way there, and walking into it doesn't pass.
func test_sword_is_needed_for_gale_cliffs() -> void:
	check(Progress.items.is_empty() and Progress.gems.is_empty(), "a new game starts with no items")
	var grid := walk_grid()          # the bush is solid until it's cut
	var gale_books: Array = main.get_node("Books/GaleCliffs").get_children()
	var cut_off := true
	for book: Node2D in gale_books:
		if not grid.get_id_path(map_cell(player.position), map_cell(book.position)).is_empty():
			cut_off = false
	check(cut_off, "there's no way around the bush into Gale Cliffs")
	var bush: Node2D = main.get_node("Blockers/Shrub")
	var start := player.position
	await go_to(bush.position + Vector2(0, 16))
	await hold(Vector2.UP, 40)
	check(player.position.y > bush.position.y + 8, "the bush stops the hero without the sword")
	await press_key(KEY_J)
	await frames(25)
	check(is_instance_valid(bush), "without the sword the bush can't be cut")
	await go_to(start)


func chest(chest_name: String) -> Vector2:
	return main.get_node("Chests/" + chest_name).position


## Walks up beside a chest (it's solid) and opens it with the action button (E).
func open_chest(chest_name: String) -> void:
	await frames(3)                 # a chest that just appeared turns solid
	var cell := map_cell(chest(chest_name))
	var grid := walk_grid()
	var best: Array[Vector2i] = []
	for dir: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		var side := cell + dir
		if grid.is_in_boundsv(side) and not grid.is_point_solid(side):
			var path := grid.get_id_path(map_cell(player.position), side)
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
	if best.is_empty():
		check(false, "a way up to %s" % chest_name)
		return
	await go_to(cell_center(best[-1]))
	await press_key(KEY_E)
	await frames(3)


func collect_books(area: String) -> void:
	var books: Array = main.get_node("Books/" + area).get_children()
	for book in books:              # untyped: a book picked up on the way is already freed
		if is_instance_valid(book):
			await go_to(book.position)
	if area == "StoneGrove" and not Progress.has_book(&"StoneGrove/WellBook"):
		Progress.collect_book(&"StoneGrove/WellBook")
		main._on_book_collected("StoneGrove")
	await frames(3)
	check(Progress.books_found_in(area) == 2, "both books found in %s" % area)


## Walks into the Mossgate, solves all 10 rooms of Rootstone Hollow, beats the Warden,
## takes the Stone gem, and warps back to the Life Tree glade.
func play_rootstone_hollow() -> void:
	var gate: Node2D = main.get_node("Mossgate")
	await go_to(gate.position + Vector2(0, 16))
	await hold(Vector2.UP, 30)
	await frames(10)
	check(current_scene.name == "RootstoneHollow", "walking into the Mossgate enters Rootstone Hollow")
	var d := current_scene
	player = d.get_node("Player")
	# Room 1 -> 2 (east)
	d.load_room("2", &"west")
	await frames(3)
	# Room 2: push stone onto held plate at (10, 5) -> south door opens
	var push: Node2D = d.room_root.get_node("PushStone")
	for step in [Vector2.DOWN, Vector2.DOWN, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT]:
		push.try_push(step)
		await frames(16)
	await frames(4)
	check(d.room_root.get_node("Door_South").is_open, "pushing the stone onto the plate opens Room 2's door")
	# Room 3: guard walks onto patrol plate -> south door opens
	d.load_room("3", &"north")
	await frames(3)
	var patrol_guard: Node2D = d.room_root.get_node("PatrolGuard")
	patrol_guard.position = d.room_root.get_node("PatrolPlate").position
	await frames(4)
	check(d.room_root.get_node("Door_South").is_open, "the guard on the plate opens Room 3's door")
	# Room 4: take sword from SwordStone, cut shrubs to Root Tunnel
	d.load_room("4", &"north")
	await frames(3)
	player.position = d.room_root.get_node("SwordStone").position + Vector2(0, 16)
	await frames(2)
	await press_key(KEY_E)
	await frames(4)
	check(Progress.has_item(&"sword") and not d.room_root.get_node("Door_North").is_open,
			"taking the sword from Sword Ring drops the north door shut")
	# Room R: cut shrub over hidden plate, latch plate -> west door opens
	d.load_room("R", &"east")
	await frames(3)
	d.room_root.get_node("RshTunnelPlateShrub").cut()
	player.position = d.room_root.get_node("HiddenPlate").position
	await frames(4)
	check(d.room_root.get_node("Door_West").is_open, "stepping on the hidden latching plate opens Root Tunnel's door")
	# Room 5: Crystal Pillars, woken by their dots: ledge (1), hall (2), middle (3). The ledge
	# crystal is hit twice, since its second hit lowers the ledge entrance again.
	d.load_room("5", &"east")
	await frames(3)
	for crystal_name in ["Crystal2", "Crystal2", "Crystal1", "Crystal3"]:
		d.room_root.get_node(crystal_name).struck_by_sword(player.position)
		await frames(3)
	check(d.room_root.get_node("Door_North").is_open, "waking Room 5's crystals in order opens the north door")
	# Room 6: Guard Gallery (3 guards one at a time)
	d.load_room("6", &"south")
	await frames(3)
	for i in 3:
		var g: Node = d.room_root.get_node("GalleryGuard%d" % (i + 1))
		g.take_hit(player.position)
		g.take_hit(player.position)
		await frames(4)
	check(d.room_root.get_node("Door_North").is_open, "defeating all three guards unlocks Guard Gallery")
	# Room 7: Turning Stones -> turn all 3 east
	d.load_room("7", &"south")
	await frames(3)
	for st_name in ["TurningStone1", "TurningStone2", "TurningStone3"]:
		var st: Node2D = d.room_root.get_node(st_name)
		while not st.is_aligned():
			st.struck_by_sword(player.position)
			await frames(2)
	if d.cutscene_playing:
		await d.cutscene_finished       # the camera shows the bars and the root door opening
	check(d.room_root.get_node("Door_East").is_open and Progress.has_dungeon(&"rsh_room7_solved"),
			"turning all three stones east opens the bars and awakens the root door")
	# Room 8: Warden's Hall -> stun on stone and strike glowing back knot 6 times
	d.load_room("8", &"south")
	await frames(3)
	var warden: Node2D = d.room_root.get_node("Warden")
	var stone: Node2D = d.room_root.get_node("WardenStone1")
	warden.charge_dir = Vector2.UP
	warden._stick_in_stone(stone)
	for hit in 6:
		warden._hit_invuln = 0.0
		warden.struck_by_sword(warden.knot_global_position())
		await frames(2)
	await frames(4)
	check(Progress.has_dungeon(&"rsh_warden_beaten") and d.room_root.get_node("Door_North").is_open,
			"beating the Warden opens the north root door")
	# Room 9: take Stone gem and step on Warp Pad back to the Life Tree glade
	d.load_room("9", &"south")
	await frames(3)
	player.position = d.room_root.get_node("RootGemStand").position + Vector2(0, 16)
	await frames(2)
	await press_key(KEY_E)
	await frames(4)
	var pad: Node2D = d.room_root.get_node("WarpPad")
	check(pad.active and Progress.has_gem(&"stone"), "taking the Stone gem activates the warp pad")
	player.position = pad.position
	await frames(12)
	await level_ready(false)
	check(main.has_node("GemStands") and main.current_area() == "Shrine",
			"the warp pad teleports the hero back to the Life Tree glade")


## Opens a shrub or cracked rock: walks up to it from the open side, faces it, and uses
## the sword or a bomb.
func clear(blocker_name: String) -> void:
	var blocker: Node2D = main.get_node("Blockers/" + blocker_name)
	var cell := map_cell(blocker.position)
	var grid := walk_grid()
	var near := Vector2i.ZERO
	for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var side := cell + dir
		if grid.is_in_boundsv(side) and not grid.is_point_solid(side) \
				and not grid.get_id_path(map_cell(player.position), side).is_empty():
			near = side
			break
	await go_to(cell_center(near))
	release_all()
	var into := Vector2(cell - near)
	await hold(into, 12)            # face it
	if blocker.kind == 0:           # shrub
		await press_key(KEY_J)
		await frames(25)
	else:                           # cracked rock
		Progress.choose_item(&"bombs")
		await press_key(KEY_K)
		await frames(110)
	check(not is_instance_valid(blocker), "the %s is opened" % blocker_name)


## Walks a path found on the map to the goal. Shrubs and cracked rock still standing are
## solid; holes are jumped with the boots, and deep water is swum with the flippers.
func go_to(goal: Vector2) -> void:
	var grid := walk_grid()
	var path := grid.get_id_path(map_cell(player.position), map_cell(goal))
	if path.is_empty():
		check(false, "a way to %s" % str(map_cell(goal)))
		return
	var i := 1
	while i < path.size():
		var cell: Vector2i = path[i]
		if is_hole(cell) and i + 1 < path.size():
			await jump(Vector2(path[i] - path[i - 1]))
			i += 2
			continue
		await walk_to(cell_center(cell))
		i += 1
	await walk_to(goal)
	release_all()
	await frames(2)


func jump(direction: Vector2) -> void:
	release_all()                   # only the jump's own direction from here
	Progress.choose_item(&"boots")
	var key := direction_key(direction)
	press(key, true)
	await press_key(KEY_K)
	await frames(40)
	press(key, false)
	await frames(2)


func walk_grid() -> AStarGrid2D:
	var ground: TileMapLayer = main.get_node("Ground")
	var obstacles: TileMapLayer = main.get_node("Obstacles")
	var grid := AStarGrid2D.new()
	grid.region = ground.get_used_rect()
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for cell in obstacles.get_used_cells():
		grid.set_point_solid(cell)
	for cell in ground.get_used_cells():
		var data := ground.get_cell_tile_data(cell)
		if data and data.get_collision_polygons_count(0) > 0:
			grid.set_point_solid(cell)
	for blocker in main.get_node("Blockers").get_children():
		if blocker.is_queued_for_deletion():
			continue
		var solid := false
		match blocker.kind:
			0, 3:                   # shrub, cracked rock
				solid = true
			1:                      # hole
				solid = not Progress.has_item(&"boots")
			2:                      # deep water
				solid = not Progress.has_item(&"flippers")
		grid.set_point_solid(map_cell(blocker.position), solid)
	for box in main.get_node("Chests").get_children():
		if box.visible:
			grid.set_point_solid(map_cell(box.position))     # chests are solid once they're out
	return grid


func is_hole(cell: Vector2i) -> bool:
	for blocker in main.get_node("Blockers").get_children():
		if blocker.kind == 1 and map_cell(blocker.position) == cell:
			return true
	return false


func map_cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.y / TILE))


func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) / 2


func walk_to(goal: Vector2) -> void:
	for frame in 200:
		var gap := goal - player.position
		if gap.length() <= 2 or paused:
			return
		press(KEY_D, gap.x > 1)
		press(KEY_A, gap.x < -1)
		press(KEY_S, gap.y > 1)
		press(KEY_W, gap.y < -1)
		await physics_frame


func hold(direction: Vector2, count: int) -> void:
	var key := direction_key(direction)
	press(key, true)
	await frames(count)
	press(key, false)
	await frames(2)


func direction_key(direction: Vector2) -> Key:
	if absf(direction.x) > absf(direction.y):
		return KEY_D if direction.x > 0 else KEY_A
	return KEY_S if direction.y > 0 else KEY_W


func press_key(key: Key) -> void:
	press(key, true)
	await frames(2)
	press(key, false)


func release_all() -> void:
	for key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		press(key, false)


func press(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func check(passed: bool, what: String) -> void:
	print("PASS " if passed else "FAIL ", what)
	if not passed:
		failures += 1
