extends Node2D
## Dungeon 1: Rootstone Hollow (under Stone Grove).
## Ten interconnected rooms loaded one at a time, teaching:
##   1-3: without the sword (push stone + held plate, guard loop + held plate)
##   4:   Sword Ring (take the sword, cut shrubs to escape)
##   R-7: with the sword (hidden latching plate, crystal pillars woken in order, guard wave, turning stones)
##   8-9: Warden guardian boss fight, Stone gem on root stand, warp pad back to the Life Tree glade.

const TILE := 16
const ROOM_W := 19
const ROOM_H := 11
const ENEMY_SCENE := preload("res://enemy/enemy.tscn")
const SPEAR_GUARD_SCENE := preload("res://enemy/spear_guard.tscn")
const BLOCKER_SCENE := preload("res://blockers/blocker.tscn")
const CHEST_SCENE := preload("res://chests/chest.tscn")
## Room 5's crystals in the order they must be hit (their socket dots: 1, 2, 3).
const CRYSTAL_ORDER: Array[StringName] = [&"Crystal2", &"Crystal1", &"Crystal3"]

## Room graph metadata (for the dungeon map screen & room titles).
const ROOM_INFO := {
	"1": {"name": "Mossgate", "grid": Vector2i(1, 2), "links": ["2", "7", "8"]},
	"2": {"name": "Mossy Push", "grid": Vector2i(2, 2), "links": ["1", "3"]},
	"3": {"name": "Old Patrol", "grid": Vector2i(2, 3), "links": ["2", "4"]},
	"4": {"name": "Sword Ring", "grid": Vector2i(2, 4), "links": ["3", "R"]},
	"R": {"name": "Root Tunnel", "grid": Vector2i(1, 4), "links": ["4", "5"]},
	"5": {"name": "Crystal Pillars", "grid": Vector2i(0, 4), "links": ["R", "6"]},
	"6": {"name": "Guard Gallery", "grid": Vector2i(0, 3), "links": ["5", "7"]},
	"7": {"name": "Turning Stones", "grid": Vector2i(0, 2), "links": ["6", "1"]},
	"8": {"name": "Warden's Hall", "grid": Vector2i(1, 1), "links": ["1", "9"]},
	"9": {"name": "Heart of the Roots", "grid": Vector2i(1, 0), "links": ["8"]},
}

var current_room_id := "1"
var room_root: Node2D
var room_walls := {}            # Vector2i -> true (solid wall tiles in active room)
var room_floor_rect := Rect2i(1, 1, ROOM_W - 2, ROOM_H - 2)
var crystal_state := 0          # Room 5 state: 0 moss up, 1 root up
var _crystal_progress := 0      # Room 5: how many crystals are awake in the right order
var _crystal_hint_shown := false
var rewards_playing := 0
var _wave_index := 0            # Room 6 guard wave counter
var _turning_stones: Array = []
var _room7_moss_lines: Node2D = null
var _room_doors := {}           # side StringName -> DungeonDoor
var _transitioning := false

## Room 7's cutscene: when the Turning Stones open the bars, the camera pans to them, then
## on east into Room 1 to show its root door opening, then back to the hero.
signal cutscene_finished
const REVEAL_STORY := &"rsh_root_door_reveal"   # story flag: the root door's opening was shown
var cutscene_playing := false
var _peeking := false           # Room 1 is built only to be looked at, with the hero away
var _root_symbol_unlit := false # the root door's mark stays dark until the cutscene lights it
var _cam_point := Vector2.ZERO  # where the cutscene camera looks (2D level position)
var _cam_amount := 0.0          # 0 = the normal view, 1 = close in on _cam_point
var _cutscene_cam: Camera2D
var _fade: ColorRect

@onready var player: CharacterBody2D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var music: AudioStreamPlayer = $Music


func _ready() -> void:
	if music.stream is AudioStreamWAV:
		var wav := music.stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	hud.player = player
	hud.show_health(player.health, player.max_health)
	hud.show_books(-1, -1)
	player.items_changed.connect(hud.show_items)
	hud.show_items()
	player.health_changed.connect(_on_player_health_changed)

	var camera: Camera2D = $Player/Camera
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = ROOM_W * TILE
	camera.limit_bottom = ROOM_H * TILE

	room_root = Node2D.new()
	room_root.name = "Room"
	add_child(room_root)
	move_child(room_root, 0)

	var story := Story.new()
	story.setup(self)
	add_child(story)

	Coop.start_level(self)

	var start_room := "1"
	var entry_side := &"south"
	if Progress.spawn_at == &"rsh_root_door":
		Progress.spawn_at = &""
		start_room = "1"
		entry_side = &"north_checkpoint"
	load_room(start_room, entry_side)

	if View3DV2.enabled() or View3D.enabled():
		var v3d: Node3D = load("res://dungeon/dungeon_view_3d.gd").new()
		v3d.name = "View3D"
		add_child(v3d)


func current_dungeon_room() -> String:
	return current_room_id


func current_area() -> String:
	return "RootstoneHollow"


func cell_center(cx: int, cy: int) -> Vector2:
	return Vector2(cx * TILE + TILE * 0.5, cy * TILE + TILE * 0.5)


func load_room(room_id: String, from_side: StringName = &"south") -> void:
	_transitioning = false
	Progress.mark_dungeon_room(StringName(room_id))
	_build_room(room_id, from_side)
	_place_hero_at_entry(from_side)

	var info: Dictionary = ROOM_INFO.get(room_id, {})
	if info.has("name"):
		hud.show_note("Rootstone Hollow — %s" % info.name)
	if room_id == "1" and _root_door_reveal_owed():
		_play_root_door_reveal_here.call_deferred()


## Takes down the room on screen and builds room_id in its place. The hero stays put.
func _build_room(room_id: String, from_side: StringName = &"south") -> void:
	current_room_id = room_id
	# Clear previous room contents immediately so new room's node paths stay clean.
	for child in room_root.get_children():
		room_root.remove_child(child)
		child.free()
	room_walls.clear()
	_room_doors.clear()
	_turning_stones.clear()
	_room7_moss_lines = null
	room_floor_rect = Rect2i(1, 1, ROOM_W - 2, ROOM_H - 2)

	# Clear any leftover bombs from previous room
	for child in get_children():
		if child.scene_file_path == "res://items/bomb.tscn":
			child.queue_free()

	# Build room-specific doors, walls, and puzzles
	match room_id:
		"1": _build_room_1()
		"2": _build_room_2(from_side)
		"3": _build_room_3(from_side)
		"4": _build_room_4()
		"R": _build_room_r(from_side)
		"5": _build_room_5(from_side)
		"6": _build_room_6()
		"7": _build_room_7()
		"8": _build_room_8()
		"9": _build_room_9()

	_build_room_perimeter_and_floor()

	var view := get_node_or_null("View3D")
	if view and view.has_method("rebuild_room"):
		view.rebuild_room()


func _place_hero_at_entry(from_side: StringName) -> void:
	var spawn := cell_center(9, 8)
	var face := 0
	if from_side == &"north_checkpoint":
		spawn = cell_center(9, 2)
		face = 2
	elif _room_doors.has(from_side):
		var door: DungeonDoor = _room_doors[from_side]
		match from_side:
			&"south":
				spawn = door.position + Vector2(0, -20)
				face = 0
			&"north":
				spawn = door.position + Vector2(0, 20)
				face = 2
			&"west":
				spawn = door.position + Vector2(20, 0)
				face = 3
			&"east":
				spawn = door.position + Vector2(-20, 0)
				face = 1
	player.position = spawn
	player.facing = face
	player.safe_place = spawn


func _on_door_entered(door: DungeonDoor) -> void:
	if _transitioning:
		return
	_transitioning = true
	if door.kind == DungeonDoor.Kind.EXIT:
		Coop.change_scene_together(Coop.MAIN_LEVEL, &"mossgate")
		return
	load_room.call_deferred(door.target_room, door.target_side)


func _add_door(side: StringName, cell: Vector2i, kind: DungeonDoor.Kind, target_room: String,
		target_side: StringName, open := true, locked_note := "") -> DungeonDoor:
	var door := DungeonDoor.new()
	door.name = "Door_%s" % String(side).capitalize()
	door.position = cell_center(cell.x, cell.y)
	door.setup(side, kind, target_room, target_side, open, locked_note)
	door.entered.connect(_on_door_entered)
	door.bumped_locked.connect(hud.show_note)
	room_root.add_child(door)
	_room_doors[side] = door
	return door


func _add_wall_cell(cx: int, cy: int) -> void:
	room_walls[Vector2i(cx, cy)] = true


func _add_standing_stone(cx: int, cy: int, node_name: String, in_warden_group := false) -> StaticBody2D:
	var stone := StaticBody2D.new()
	stone.name = node_name
	stone.position = cell_center(cx, cy)
	stone.collision_layer = 1
	stone.collision_mask = 0
	stone.add_to_group(&"standing_stones")
	if in_warden_group:
		stone.add_to_group(&"warden_stones")
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 14)
	shape.shape = rect
	stone.add_child(shape)
	stone.draw.connect(func():
		stone.draw_rect(Rect2(-7, -5, 14, 13), Color(0, 0, 0, 0.32))
		stone.draw_rect(Rect2(-7, -8, 14, 15), Color(0.40, 0.44, 0.40))
		stone.draw_rect(Rect2(-6, -7, 12, 13), Color(0.54, 0.58, 0.52))
		stone.draw_rect(Rect2(-6, -8, 12, 4), Color(0.28, 0.56, 0.28))
	)
	room_root.add_child(stone)
	stone.queue_redraw()
	return stone


func _add_shrub(cx: int, cy: int, node_name: String) -> Node2D:
	var shrub: Node2D = BLOCKER_SCENE.instantiate()
	shrub.name = node_name
	shrub.kind = 0
	shrub.position = cell_center(cx, cy)
	room_root.add_child(shrub)
	return shrub


func _add_cracked_rock(cx: int, cy: int, node_name: String) -> Node2D:
	var rock: Node2D = BLOCKER_SCENE.instantiate()
	rock.name = node_name
	rock.kind = 3
	rock.position = cell_center(cx, cy)
	room_root.add_child(rock)
	return rock


func _build_room_perimeter_and_floor() -> void:
	# Mark perimeter walls except where doors sit.
	var door_cells := {}
	for side in _room_doors:
		var d: DungeonDoor = _room_doors[side]
		door_cells[Vector2i(floori(d.position.x / TILE), floori(d.position.y / TILE))] = true

	for y in ROOM_H:
		for x in ROOM_W:
			var cell := Vector2i(x, y)
			if door_cells.has(cell):
				continue
			if x < room_floor_rect.position.x or x >= room_floor_rect.end.x \
					or y < room_floor_rect.position.y or y >= room_floor_rect.end.y:
				room_walls[cell] = true

	# Add one StaticBody2D holding collision shapes for all wall cells.
	var wall_body := StaticBody2D.new()
	wall_body.name = "Walls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	for cell: Vector2i in room_walls:
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(TILE, TILE)
		cs.shape = rect
		cs.position = cell_center(cell.x, cell.y)
		wall_body.add_child(cs)
	room_root.add_child(wall_body)

	# Visual 2D backdrop for the room (floor tiles, mossy walls, subtle roots).
	var visual := Node2D.new()
	visual.name = "RoomArt"
	visual.z_index = -5
	visual.draw.connect(_draw_room_art.bind(visual))
	room_root.add_child(visual)
	room_root.move_child(visual, 0)
	visual.queue_redraw()


func _draw_room_art(canvas: Node2D) -> void:
	# Dark earth base
	canvas.draw_rect(Rect2(0, 0, ROOM_W * TILE, ROOM_H * TILE), Color(0.11, 0.13, 0.11))
	for y in ROOM_H:
		for x in ROOM_W:
			var r := Rect2(x * TILE, y * TILE, TILE, TILE)
			if room_walls.has(Vector2i(x, y)):
				canvas.draw_rect(r, Color(0.24, 0.27, 0.23))
				canvas.draw_rect(r.grow(-1.0), Color(0.30, 0.34, 0.29))
				if (x + y * 3) % 4 == 0:
					canvas.draw_rect(Rect2(r.position.x + 2, r.position.y + 2, 7, 4), Color(0.24, 0.46, 0.24))
			else:
				var checker := (x + y) % 2 == 0
				canvas.draw_rect(r, Color(0.26, 0.30, 0.25) if checker else Color(0.24, 0.28, 0.23))
				canvas.draw_rect(r.grow(-1.0), Color(0.29, 0.33, 0.27) if checker else Color(0.27, 0.31, 0.25))
	# Room 1 Stone-gem floor symbol inlay in front of the root door (K2)
	if current_room_id == "1":
		var sym_pos := cell_center(9, 2)
		var lit := root_symbol_lit()
		canvas.draw_circle(sym_pos, 10.0, Color(0.20, 0.24, 0.19))
		canvas.draw_colored_polygon(PackedVector2Array([
			sym_pos + Vector2(0, -6), sym_pos + Vector2(5, 0),
			sym_pos + Vector2(0, 6), sym_pos + Vector2(-5, 0),
		]), Color(0.95, 0.74, 0.28) if lit else Color(0.46, 0.45, 0.38))


# --- The 10 Rooms ------------------------------------------------------------------------

func _build_room_1() -> void:
	# 1. Mossgate (entry): south exit, east open, west bars, north root door.
	var solved7 := Progress.has_dungeon(&"rsh_room7_solved")
	_add_door(&"south", Vector2i(9, 10), DungeonDoor.Kind.EXIT, "", &"south", true)
	_add_door(&"east", Vector2i(18, 5), DungeonDoor.Kind.OPEN, "2", &"west", true)
	_add_door(&"west", Vector2i(0, 5), DungeonDoor.Kind.BARS, "7", &"east", solved7,
		"Iron bars seal the west passage. They open from the far side.")
	# The root door shows as shut until its cutscene has played, so the player sees it open.
	var shown_open := solved7 and not _root_door_reveal_owed()
	var root_door := _add_door(&"north", Vector2i(9, 0), DungeonDoor.Kind.ROOT_DOOR, "8", &"south", shown_open,
		"Sealed by roots. The Stone gem's mark sits dark above it.")
	root_door.set_glowing(shown_open)
	_root_symbol_unlit = solved7 and not shown_open
	# Flanking decorative mossy standing stones near the root door
	_add_standing_stone(5, 2, "EntryStoneL")
	_add_standing_stone(13, 2, "EntryStoneR")
	if not _peeking and not Progress.has_seen_story(&"rsh_enter"):
		Progress.mark_story(&"rsh_enter")
		_say_soon(StoryLines.RSH_ENTER, 0.25)


func _build_room_2(from_side: StringName) -> void:
	# 2. Mossy Push: push stone onto held plate to hold south door; cracked rock return puzzle in NE.
	_add_door(&"west", Vector2i(0, 5), DungeonDoor.Kind.OPEN, "1", &"east", true)
	var south_door := _add_door(&"south", Vector2i(9, 10), DungeonDoor.Kind.STONE, "3", &"north",
		from_side == &"south", "The stone door stays shut until something weighs down the floor plate.")

	var plate := FloorPlate.new()
	plate.name = "HeldPlate"
	plate.position = cell_center(10, 5)
	plate.setup(false, false)
	room_root.add_child(plate)

	var chime_played := [false]
	plate.state_changed.connect(func(pressed: bool):
		south_door.set_open(pressed or from_side == &"south", true)
		if pressed and not chime_played[0]:
			chime_played[0] = true
			DungeonSfx.play(self, &"puzzle_chime", 0.0, 0.0)
	)

	var push := PushStone.new()
	push.name = "PushStone"
	push.position = cell_center(5, 3)
	push.bounds = Rect2(16, 16, (ROOM_W - 2) * TILE, (ROOM_H - 2) * TILE)
	room_root.add_child(push)

	# Return puzzle (I1 + D1): NE alcove behind a cracked rock for bombs from Ember Caves.
	for cell in [Vector2i(14, 1), Vector2i(14, 3), Vector2i(15, 3), Vector2i(16, 3), Vector2i(17, 3)]:
		_add_wall_cell(cell.x, cell.y)
	_add_cracked_rock(14, 2, "RshRoom2Rock")
	# Secret tonic chest inside the alcove
	var secret := _add_secret_tonic_chest(16, 2)
	room_root.add_child(secret)


func _add_secret_tonic_chest(cx: int, cy: int) -> Node2D:
	var chest: Node2D = CHEST_SCENE.instantiate()
	chest.name = "RshRoom2Secret"
	chest.position = cell_center(cx, cy)
	chest.ready.connect(func():
		chest.appear()
		chest.opened_now.connect(func(_note):
			player.heal_full()
			hud.show_note("You found Maren's root tonic! Hearts restored!")
		)
	)
	return chest


func _build_room_3(from_side: StringName) -> void:
	# 3. Old Patrol: a guard walks a fixed loop over a held plate that opens the south door.
	_add_door(&"north", Vector2i(9, 0), DungeonDoor.Kind.OPEN, "2", &"south", true)
	var south_door := _add_door(&"south", Vector2i(9, 10), DungeonDoor.Kind.STONE, "4", &"north",
		from_side == &"south", "The door opens while something stands on the floor plate.")

	var plate := FloorPlate.new()
	plate.name = "PatrolPlate"
	plate.position = cell_center(5, 5)
	plate.setup(false, false)
	room_root.add_child(plate)
	plate.state_changed.connect(func(pressed: bool):
		south_door.set_open(pressed or from_side == &"south", true)
	)

	var guard: CharacterBody2D = ENEMY_SCENE.instantiate()
	guard.name = "PatrolGuard"
	guard.position = cell_center(5, 3)
	guard.speed = 42.0
	var loop_pts: Array[Vector2] = [
		cell_center(11, 3),
		cell_center(11, 7),
		cell_center(5, 7),
		cell_center(5, 5),
		cell_center(5, 3),
	]
	guard.patrol_loop = loop_pts
	guard.loop_pause_at = 3         # pauses briefly right on the held plate!
	guard.loop_pause_time = 1.4
	room_root.add_child(guard)

	var spear: CharacterBody2D = SPEAR_GUARD_SCENE.instantiate()
	spear.name = "Room3SpearGuard"
	spear.position = cell_center(14, 7)
	spear.patrol = Vector2(0, -32)
	room_root.add_child(spear)


func _build_room_4() -> void:
	# 4. Sword Ring: four standing stones, Sword Stone in center, shrubs sealing SW exit.
	var north_door := _add_door(&"north", Vector2i(9, 0), DungeonDoor.Kind.STONE, "3", &"south", true,
		"The north door dropped shut. Look for another way out.")
	_add_door(&"west", Vector2i(0, 8), DungeonDoor.Kind.OPEN, "R", &"east", true)

	_add_standing_stone(6, 3, "RingStoneNW")
	_add_standing_stone(12, 3, "RingStoneNE")
	_add_standing_stone(6, 7, "RingStoneSW")
	_add_standing_stone(12, 7, "RingStoneSE")

	var carving := DungeonCarving.new()
	carving.name = "SwordCarving"
	carving.position = cell_center(12, 1)
	carving.setup(StoryLines.RSH_SWORD_CARVING)
	carving.read.connect(_on_carving_read)
	room_root.add_child(carving)

	var sword_stone := SwordStone.new()
	sword_stone.name = "SwordStone"
	sword_stone.position = cell_center(9, 5)
	sword_stone.taken.connect(func(note: String):
		hud.show_note(note)
		_on_reward_fanfare(sword_stone.fanfare)
		north_door.set_open(false, true)
		if not Progress.has_seen_story(&"rsh_sword_taken"):
			Progress.mark_story(&"rsh_sword_taken")
			_say_soon(StoryLines.RSH_SWORD, 0.25 if Dialogue.instant else 3.8)
	)
	room_root.add_child(sword_stone)

	# Wall of shrubs sealing the south-west passage to Root Tunnel
	for cell in [Vector2i(1, 7), Vector2i(1, 8), Vector2i(2, 7), Vector2i(2, 8)]:
		_add_shrub(cell.x, cell.y, "RshRoom4Shrub_%d_%d" % [cell.x, cell.y])


func _build_room_r(from_side: StringName) -> void:
	# R. Root Tunnel: narrower tunnel under Room 1, thick shrubs, one guard, hidden latching plate.
	room_floor_rect = Rect2i(1, 3, ROOM_W - 2, 5)  # y = 3..7 walkable
	_add_door(&"east", Vector2i(18, 5), DungeonDoor.Kind.OPEN, "4", &"west", true)
	var already_latched := Progress.has_dungeon(&"rsh_tunnel_plate")
	var west_door := _add_door(&"west", Vector2i(0, 5), DungeonDoor.Kind.STONE, "5", &"east",
		already_latched or from_side == &"west", "The west door is sealed. Something may be hidden under the shrubs.")

	# Hidden latching plate in SW corner (3, 7) with stone-border K4 clue under its shrub
	var plate := FloorPlate.new()
	plate.name = "HiddenPlate"
	plate.position = cell_center(3, 7)
	plate.setup(true, already_latched)
	room_root.add_child(plate)
	plate.state_changed.connect(func(pressed: bool):
		if pressed:
			Progress.set_dungeon(&"rsh_tunnel_plate")
			west_door.set_open(true, true)
			hud.show_note("A hidden plate clicked! The west door opened.")
	)

	var plate_shrub := _add_shrub(3, 7, "RshTunnelPlateShrub")
	plate.covered_by = plate_shrub

	# Other shrub clumps across the tunnel
	for cell in [
		Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6),
		Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 6), Vector2i(8, 7),
		Vector2i(10, 5), Vector2i(10, 6),
		Vector2i(15, 4), Vector2i(15, 6),
	]:
		_add_shrub(cell.x, cell.y, "RshTunnelShrub_%d_%d" % [cell.x, cell.y])

	# First sword fight guard in the tunnel (patrols clear of the (10, 5) shrub)
	var guard: CharacterBody2D = ENEMY_SCENE.instantiate()
	guard.name = "TunnelGuard"
	guard.position = cell_center(13, 5)
	guard.patrol = Vector2(-32, 0)
	guard.speed = 36.0
	room_root.add_child(guard)

	var spear: CharacterBody2D = SPEAR_GUARD_SCENE.instantiate()
	spear.name = "TunnelSpearGuard"
	spear.position = cell_center(15, 7)
	spear.patrol = Vector2(0, -24)
	room_root.add_child(spear)


func _build_room_5(from_side: StringName) -> void:
	# 5. Crystal Pillars: A4 toggle crystals + A7 sequence (K1 clue). Three crystals must be
	# woken in the order their dots show (ledge 1, hall 2, middle 3). Every hit still swaps the
	# moss and root pillars, so reaching each crystal in its turn takes planning. A crystal hit
	# out of turn puts every woken crystal back to sleep. The north door opens on the third.
	var solved := Progress.has_dungeon(&"rsh_room5_solved")
	crystal_state = 1 if from_side == &"north" else 0
	_crystal_progress = CRYSTAL_ORDER.size() if solved else 0
	_crystal_hint_shown = false
	_add_door(&"east", Vector2i(18, 8), DungeonDoor.Kind.OPEN, "R", &"west", true)
	var north_door := _add_door(&"north", Vector2i(9, 0), DungeonDoor.Kind.STONE, "6", &"south",
		solved or from_side == &"north", "The north door is sealed. Read Maren's carving by the east door.")

	# Wall separating main hall (x=1..12) from the East Ledge (x=14..17), with gate at (13, 2)
	for wy in [1, 3, 4, 5, 6]:
		_add_wall_cell(13, wy)

	var pillars: Array[TogglePillar] = []
	var add_pillar := func(cx: int, cy: int, grp: int):
		var p := TogglePillar.new()
		p.name = "Pillar_%d_%d" % [cx, cy]
		p.position = cell_center(cx, cy)
		p.setup(grp, crystal_state)
		room_root.add_child(p)
		pillars.append(p)

	# Row 1 (y=6, x=1..12): Moss pillars (UP in state 0)
	for x in range(1, 13):
		add_pillar.call(x, 6, 0)
	# East Ledge entrance (y=6, x=14..17): Root pillars (DOWN in state 0, UP in state 1)
	for x in range(14, 18):
		add_pillar.call(x, 6, 1)
	# Row 2 (y=3, x=1..12): Root pillars (DOWN in state 0, UP in state 1)
	for x in range(1, 13):
		add_pillar.call(x, 3, 1)
	# Ledge-to-North gate (13, 2): Moss pillar (UP in state 0, DOWN in state 1)
	add_pillar.call(13, 2, 0)

	var carving := DungeonCarving.new()
	carving.name = "CrystalCarving"
	carving.position = cell_center(15, 9)
	carving.setup(StoryLines.RSH_CRYSTAL_CARVING)
	carving.read.connect(_on_carving_read)
	room_root.add_child(carving)

	# Crystal1: the hall, by the east door (2 dots). Crystal2: the East Ledge (1 dot).
	# Crystal3: the middle band between the pillar rows (3 dots).
	var crystals: Array[RootCrystal] = []
	for spec in [["Crystal1", Vector2i(7, 8)], ["Crystal2", Vector2i(15, 3)], ["Crystal3", Vector2i(3, 4)]]:
		var c := RootCrystal.new()
		c.name = spec[0]
		c.position = cell_center(spec[1].x, spec[1].y)
		c.order_mark = CRYSTAL_ORDER.find(StringName(spec[0])) + 1
		c.set_crystal_state(crystal_state)
		c.set_lit(solved)
		room_root.add_child(c)
		crystals.append(c)

	for c in crystals:
		c.toggled.connect(_on_room5_crystal_hit.bind(c, crystals, pillars, north_door))


## A sword hit on one of Room 5's crystals: swap the pillars, then check its turn.
func _on_room5_crystal_hit(hit: RootCrystal, crystals: Array[RootCrystal], pillars: Array[TogglePillar],
		north_door: DungeonDoor) -> void:
	crystal_state = 1 - crystal_state
	DungeonSfx.play(self, &"pillar_thud", 0.0, 0.04)
	for p in pillars:
		p.set_room_state(crystal_state)
	for c in crystals:
		c.set_crystal_state(crystal_state)
	if _crystal_progress >= CRYSTAL_ORDER.size() or hit.lit:
		return                  # solved, or waking one already awake: only the pillars move
	if CRYSTAL_ORDER[_crystal_progress] == StringName(hit.name):
		hit.set_lit(true)
		_crystal_progress += 1
		if _crystal_progress == CRYSTAL_ORDER.size():
			Progress.set_dungeon(&"rsh_room5_solved")
			DungeonSfx.play(self, &"puzzle_chime", 1.0, 0.0)
			north_door.set_open(true, true)
			hud.show_note("All three crystals are awake! The north door opened.")
		return
	# Out of turn: every woken crystal falls asleep again.
	var had_any := _crystal_progress > 0
	_crystal_progress = 0
	for c in crystals:
		c.set_lit(false)
	if had_any:
		DungeonSfx.play(self, &"clang", -4.0, 0.0)
		hud.show_note("Wrong crystal! Their light went out. Start again from one dot.")
	elif not _crystal_hint_shown:
		_crystal_hint_shown = true
		hud.show_note("The crystal stays dark. Count the dots on each crystal's base.")


func _build_room_6() -> void:
	# 6. Guard Gallery (E1 clear the room): 3 guards one at a time, central pillar for cover.
	var cleared := Progress.has_dungeon(&"rsh_room6_cleared")
	var south_door := _add_door(&"south", Vector2i(9, 10), DungeonDoor.Kind.STONE, "5", &"north", cleared,
		"The doors are locked until the guards are defeated.")
	var north_door := _add_door(&"north", Vector2i(9, 0), DungeonDoor.Kind.STONE, "7", &"south", cleared,
		"The doors are locked until the guards are defeated.")

	_add_standing_stone(9, 5, "GalleryPillar")
	if cleared:
		return

	_wave_index = 0
	_spawn_gallery_wave(south_door, north_door)


func _spawn_gallery_wave(south_door: DungeonDoor, north_door: DungeonDoor) -> void:
	var specs := [
		[Vector2i(4, 3), Vector2(80, 0)],
		[Vector2i(14, 3), Vector2(-80, 0)],
		[Vector2i(4, 7), Vector2(96, 0)],
	]
	if _wave_index >= specs.size():
		Progress.set_dungeon(&"rsh_room6_cleared")
		DungeonSfx.play(self, &"puzzle_chime", 1.0, 0.0)
		south_door.set_open(true, true)
		north_door.set_open(true, true)
		hud.show_note("The doors unlocked!")
		return
	var spec: Array = specs[_wave_index]
	var guard: CharacterBody2D = ENEMY_SCENE.instantiate()
	guard.name = "GalleryGuard%d" % (_wave_index + 1)
	guard.position = cell_center(spec[0].x, spec[0].y)
	guard.patrol = spec[1]
	guard.speed = 42.0
	room_root.add_child(guard)
	guard.defeated.connect(func():
		_wave_index += 1
		if current_room_id == "6":
			_spawn_gallery_wave(south_door, north_door)
	, CONNECT_ONE_SHOT)


func _build_room_7() -> void:
	# 7. Turning Stones (B6 + K1): turn all 3 stones east to open bars and awaken Room 1's root door.
	var solved := Progress.has_dungeon(&"rsh_room7_solved")
	_add_door(&"south", Vector2i(9, 10), DungeonDoor.Kind.OPEN, "6", &"north", true)
	var east_bars := _add_door(&"east", Vector2i(18, 5), DungeonDoor.Kind.BARS, "1", &"west", solved,
		"The iron bars are locked. Read Maren's carving on the north wall.")

	var carving := DungeonCarving.new()
	carving.name = "TurningCarving"
	carving.position = cell_center(9, 1)
	carving.setup(StoryLines.RSH_TURNING_CARVING)
	carving.read.connect(_on_carving_read)
	room_root.add_child(carving)

	# Moss floor lines running from the east bars to each stone (fair visual clue!)
	_room7_moss_lines = Node2D.new()
	_room7_moss_lines.name = "MossLines"
	_room7_moss_lines.z_index = -2
	_room7_moss_lines.draw.connect(_draw_room7_moss_lines)
	room_root.add_child(_room7_moss_lines)

	var starts := [1, 1, 1] if solved else [0, 2, 3]   # 0=N, 1=E, 2=S, 3=W
	var xs := [5, 9, 13]
	for i in 3:
		var stone := TurningStone.new()
		stone.name = "TurningStone%d" % (i + 1)
		stone.position = cell_center(xs[i], 4)
		stone.setup(starts[i], 1)
		stone.turned.connect(func(_dir):
			if is_instance_valid(_room7_moss_lines):
				_room7_moss_lines.queue_redraw()
			_check_room7_solved(east_bars)
		)
		room_root.add_child(stone)
		_turning_stones.append(stone)
	_room7_moss_lines.queue_redraw()


func _draw_room7_moss_lines() -> void:
	if not is_instance_valid(_room7_moss_lines):
		return
	var bars_pt := cell_center(17, 5)
	for i in _turning_stones.size():
		var st: TurningStone = _turning_stones[i]
		if not is_instance_valid(st):
			continue
		var lit := st.is_aligned()
		var col := Color(0.55, 0.98, 0.45, 0.9) if lit else Color(0.24, 0.36, 0.24, 0.55)
		var elbow := Vector2(st.position.x, bars_pt.y + (i - 1) * 4.0)
		_room7_moss_lines.draw_line(st.position, elbow, col, 2.5 if lit else 1.5)
		_room7_moss_lines.draw_line(elbow, Vector2(bars_pt.x, elbow.y), col, 2.5 if lit else 1.5)


func _check_room7_solved(east_bars: DungeonDoor) -> void:
	if Progress.has_dungeon(&"rsh_room7_solved"):
		return
	for st: TurningStone in _turning_stones:
		if not st.is_aligned():
			return
	Progress.set_dungeon(&"rsh_room7_solved")
	DungeonSfx.play(self, &"puzzle_chime", 1.5, 0.0)
	_play_root_door_reveal(east_bars)


func _build_room_8() -> void:
	# 8. Warden's Hall (guardian fight): four standing stones, Warden boss, north root door.
	var beaten := Progress.has_dungeon(&"rsh_warden_beaten")
	var south_door := _add_door(&"south", Vector2i(9, 10), DungeonDoor.Kind.STONE, "1", &"north", beaten,
		"The hall is sealed while the Warden stands.")
	var north_door := _add_door(&"north", Vector2i(9, 0), DungeonDoor.Kind.ROOT_DOOR, "9", &"south", beaten,
		"Tangled roots bar the north door while the Warden guards it.")
	north_door.set_glowing(beaten)

	var stone_cells := [Vector2i(4, 3), Vector2i(14, 3), Vector2i(4, 7), Vector2i(14, 7)]
	for i in stone_cells.size():
		_add_standing_stone(stone_cells[i].x, stone_cells[i].y, "WardenStone%d" % (i + 1), true)

	if beaten:
		return

	var warden := WardenBoss.new()
	warden.name = "Warden"
	warden.position = cell_center(9, 4)
	room_root.add_child(warden)

	warden.phase_two_started.connect(func():
		hud.show_note("The Warden roars! Guards drop into the hall!")
		for spec in [["PhaseGuard1", Vector2i(3, 5), Vector2(48, 0)], ["PhaseGuard2", Vector2i(15, 5), Vector2(-48, 0)]]:
			var g: CharacterBody2D = ENEMY_SCENE.instantiate()
			g.name = spec[0]
			g.position = cell_center(spec[1].x, spec[1].y)
			g.patrol = spec[2]
			g.speed = 38.0
			room_root.add_child(g)
	)

	warden.defeated.connect(func():
		Progress.set_dungeon(&"rsh_warden_beaten")
		# Dissolve any leftover Phase 2 guards cleanly.
		for g in get_tree().get_nodes_in_group(&"guards"):
			if is_instance_valid(g) and room_root.is_ancestor_of(g):
				g.queue_free()
		DungeonSfx.play(self, &"puzzle_chime", 1.5, 0.0)
		south_door.set_open(true, true)
		north_door.set_glowing(true)
		north_door.set_open(true, true)
		if not Progress.has_seen_story(&"rsh_warden_beaten"):
			Progress.mark_story(&"rsh_warden_beaten")
			_say_soon(StoryLines.RSH_WARDEN_BEATEN, 0.25 if Dialogue.instant else 0.9)
	)


func _build_room_9() -> void:
	# 9. Heart of the Roots: Stone gem on root stand + warp pad back to the Life Tree glade.
	_add_door(&"south", Vector2i(9, 10), DungeonDoor.Kind.OPEN, "8", &"north", true)

	var taken_before := Progress.has_dungeon(&"rsh_gem_taken") or Progress.has_gem(&"stone")
	var pad := WarpPad.new()
	pad.name = "WarpPad"
	pad.position = cell_center(9, 6)
	pad.set_active(taken_before)
	room_root.add_child(pad)

	var stand := RootGemStand.new()
	stand.name = "RootGemStand"
	stand.position = cell_center(9, 3)
	stand.gem_taken.connect(func(note: String):
		hud.show_note(note)
		_on_reward_fanfare(stand.fanfare)
		pad.set_active(true)
		if not Progress.has_seen_story(&"rsh_warp_pad"):
			Progress.mark_story(&"rsh_warp_pad")
			_say_soon(StoryLines.RSH_WARP, 0.15 if Dialogue.instant else 4.5)
	)
	room_root.add_child(stand)


# --- The root door's cutscene ------------------------------------------------------------
# Room 7's Turning Stones open Room 1's root door, which is in another room. So when they
# do, the game shows it: the camera pans to Room 7's bars as they sink, on east through
# them into the Mossgate, where the root door's mark lights up and the roots sink away
# with a cheerful tune, then back to the hero. The hero waits while it plays. In co-op each
# phone plays it, since the stones turn on both. If it never finished (the game closed in
# the middle, or an old save), it plays in Room 1 itself the next time the hero walks in.

## Is the Stone gem's mark over the root door lit? (Room 1's floor inlay, 2D and 2.5D.)
func root_symbol_lit() -> bool:
	return current_room_id == "1" and Progress.has_dungeon(&"rsh_room7_solved") and not _root_symbol_unlit


func _root_door_reveal_owed() -> bool:
	return Progress.has_dungeon(&"rsh_room7_solved") and not Progress.has_seen_story(REVEAL_STORY) \
		and not Progress.has_dungeon(&"rsh_warden_beaten")


func _play_root_door_reveal(east_bars: DungeonDoor) -> void:
	if cutscene_playing:
		return
	_begin_cutscene()
	await _wait(0.45)                   # the last stone finishes turning and the chime rings
	# 1. Pan over to the bars, which sink into the floor.
	await _cam_glide(east_bars.position + Vector2(-TILE * 2, 0), 1.0, 0.8)
	await _wait(0.3)
	east_bars.open_slowly(0.9)
	hud.show_note("The bars sank into the floor!")
	await _wait(1.1)
	# 2. Keep panning east through the bars, toward the Mossgate, and cut there.
	_cam_glide(east_bars.position + Vector2(TILE * 3, 0), 1.0, 0.5)
	await _fade_to(1.0, 0.5)
	var back_at := player.position
	var back_facing: int = player.facing
	_peeking = true
	_hide_heroes(true)
	_build_room("1")
	var root_door: DungeonDoor = _room_doors.get(&"north")
	var look_at := root_door.position + Vector2(0, TILE)
	_cam_set(look_at + Vector2(-TILE * 5, TILE), 1.0)     # come in from the west, like the pan
	_snap_view()
	_cam_glide(look_at, 1.0, 0.9)
	await _fade_to(0.0, 0.45)
	await _wait(0.5)
	await _open_root_door(root_door)
	await _wait(1.2)
	await _fade_to(1.0, 0.45)
	# 3. Back to the hero in Room 7, and out to the whole room.
	_build_room("7")
	_peeking = false
	_hide_heroes(false)
	player.position = back_at
	player.facing = back_facing
	player.safe_place = back_at
	_cam_set(back_at, 1.0)
	_snap_view()
	await _fade_to(0.0, 0.4)
	await _cam_glide(back_at, 0.0, 0.7)
	_end_cutscene()
	_say_soon(StoryLines.RSH_ROOT_DOOR_OPEN, 0.1)


## The same cutscene without leaving Room 1: pan to the root door, open it, pan back.
func _play_root_door_reveal_here() -> void:
	if cutscene_playing or current_room_id != "1" or not _root_door_reveal_owed():
		return
	var root_door: DungeonDoor = _room_doors.get(&"north")
	if root_door == null:
		return
	_begin_cutscene()
	await _wait(0.4)
	await _cam_glide(root_door.position + Vector2(0, TILE), 1.0, 0.9)
	await _wait(0.3)
	await _open_root_door(root_door)
	await _wait(1.0)
	await _cam_glide(player.position, 1.0, 0.6)
	await _cam_glide(player.position, 0.0, 0.5)
	_end_cutscene()


## The mark lights up, the tune plays and the roots sink away.
func _open_root_door(root_door: DungeonDoor) -> void:
	_root_symbol_unlit = false
	var art := room_root.get_node_or_null("RoomArt")
	if art:
		art.queue_redraw()
	_pause_music_for(DungeonSfx.STREAMS[&"door_reveal"].get_length())
	DungeonSfx.play(self, &"door_reveal", 0.0, 0.0)
	await _wait(0.35)
	root_door.set_glowing(true)
	root_door.open_slowly(1.1)
	hud.show_note("The root door in the Mossgate opened!")
	await _wait(1.1)


func _begin_cutscene() -> void:
	cutscene_playing = true
	player.in_cutscene = true
	_cam_point = player.position
	_cam_amount = 0.0
	if get_node_or_null("View3D") == null:
		var hero_cam: Camera2D = player.get_node("Camera")
		_cutscene_cam = Camera2D.new()
		_cutscene_cam.name = "CutsceneCamera"
		_cutscene_cam.limit_left = hero_cam.limit_left
		_cutscene_cam.limit_top = hero_cam.limit_top
		_cutscene_cam.limit_right = hero_cam.limit_right
		_cutscene_cam.limit_bottom = hero_cam.limit_bottom
		_cutscene_cam.zoom = hero_cam.zoom
		_cutscene_cam.position = hero_cam.get_screen_center_position()
		add_child(_cutscene_cam)
		_cutscene_cam.make_current()
	if _fade == null:
		var layer := CanvasLayer.new()
		layer.name = "CutsceneFade"
		layer.layer = 30
		add_child(layer)
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_fade)
	_apply_cam()


func _end_cutscene() -> void:
	_cam_amount = 0.0
	_apply_cam()
	if is_instance_valid(_cutscene_cam):
		var hero_cam: Camera2D = player.get_node("Camera")
		hero_cam.make_current()
		_cutscene_cam.queue_free()
	_cutscene_cam = null
	if _fade:
		_fade.color.a = 0.0
	player.in_cutscene = false
	cutscene_playing = false
	Progress.mark_story(REVEAL_STORY)
	cutscene_finished.emit()


func _process(_delta: float) -> void:
	if cutscene_playing:
		_apply_cam()


func _apply_cam() -> void:
	var view := get_node_or_null("View3D")
	if view and "focus_amount" in view:
		view.focus_point = _cam_point
		view.focus_amount = _cam_amount
	if is_instance_valid(_cutscene_cam):
		var hero_cam: Camera2D = player.get_node("Camera")
		_cutscene_cam.position = player.position.lerp(_cam_point, _cam_amount)
		_cutscene_cam.zoom = hero_cam.zoom * (1.0 + 0.6 * _cam_amount)


func _cam_set(point: Vector2, amount: float) -> void:
	_cam_point = point
	_cam_amount = amount
	_apply_cam()


func _cam_glide(point: Vector2, amount: float, secs: float) -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "_cam_point", point, secs)
	tw.tween_property(self, "_cam_amount", amount, secs)
	await tw.finished


func _snap_view() -> void:
	_apply_cam()
	var view := get_node_or_null("View3D")
	if view and view.has_method("snap_camera"):
		view.snap_camera()
	if is_instance_valid(_cutscene_cam):
		_cutscene_cam.reset_smoothing()


func _fade_to(alpha: float, secs: float) -> void:
	if _fade == null:
		return
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, secs)
	await tw.finished


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs, false).timeout


## Hides both heroes while the camera looks at another room, and keeps this phone's hero
## out of that room's walls and doors.
func _hide_heroes(hide: bool) -> void:
	for h in get_tree().get_nodes_in_group(&"heroes"):
		if is_ancestor_of(h):
			h.visible = not hide
	player.process_mode = Node.PROCESS_MODE_DISABLED if hide else Node.PROCESS_MODE_INHERIT


func _pause_music_for(secs: float) -> void:
	rewards_playing += 1
	music.stream_paused = true
	await get_tree().create_timer(secs).timeout
	rewards_playing -= 1
	if rewards_playing == 0 and is_instance_valid(music):
		music.stream_paused = false


# --- Helpers -----------------------------------------------------------------------------

func _on_carving_read(lines: Array) -> void:
	var story := get_node_or_null("Story")
	if story and story.dialogue:
		story.dialogue.say(lines)


func _say_soon(lines: Array, delay: float) -> void:
	if Dialogue.instant:
		var story := get_node_or_null("Story")
		if story and story.dialogue:
			story.dialogue.say(lines)
		return
	await get_tree().create_timer(delay, false).timeout
	if is_inside_tree():
		var story := get_node_or_null("Story")
		if story and story.dialogue:
			story.dialogue.say(lines)


func _on_reward_fanfare(fanfare: AudioStreamPlayer2D) -> void:
	rewards_playing += 1
	music.stream_paused = true
	await get_tree().create_timer(fanfare.stream.get_length()).timeout
	rewards_playing -= 1
	if rewards_playing == 0 and is_instance_valid(music):
		music.stream_paused = false


func _on_player_health_changed(health: int) -> void:
	hud.show_health(health, player.max_health)
	if health <= 0:
		# Fair checkpoint: if Room 7 shortcut is open (e.g. Warden fight), Play again starts at Room 1's root door.
		if Progress.has_dungeon(&"rsh_room7_solved"):
			Progress.spawn_at = &"rsh_root_door"
		end_game("You fell in Rootstone Hollow!", "Your friend fell in Rootstone Hollow!")


func end_game(text: String, friend_text := "") -> void:
	if not Coop.end_game(friend_text if friend_text != "" else text):
		return
	get_tree().paused = true
	hud.show_message(text)
