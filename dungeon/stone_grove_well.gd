extends Node2D
## The underground cavern beneath Stone Grove's old well.
## Holds one patrolling guard enemy and Stone Grove's second Merlin book (StoneGrove/WellBook).
## Climbing the ladder on the north wall returns the hero to Stone Grove beside the well.

const TILE := 16
const ROOM_W := 11
const ROOM_H := 9
const BOOKS_TO_UNLOCK := 2
const OVERWORLD_SCENE := "res://main.tscn"
const BOOK_SCENE := preload("res://book/book.tscn")
const ENEMY_SCENE := preload("res://enemy/enemy.tscn")
const BEEP := preload("res://art/sfx/book_beep.wav")

var beep: AudioStreamPlayer
var ladder: Node2D
var _exiting := false

@onready var player: CharacterBody2D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var music: AudioStreamPlayer = $Music


func _ready() -> void:
	if music.stream is AudioStreamWAV:
		var wav := music.stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	beep = AudioStreamPlayer.new()
	beep.name = "BookBeep"
	beep.stream = BEEP
	add_child(beep)

	_build_walls_and_art()
	_build_ladder()
	_build_book_and_enemy()

	hud.player = player
	hud.show_health(player.health, player.max_health)
	hud.show_books(Progress.books_found_in("StoneGrove"), BOOKS_TO_UNLOCK)
	player.items_changed.connect(hud.show_items)
	hud.show_items()
	player.health_changed.connect(_on_player_health_changed)

	var camera: Camera2D = $Player/Camera
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = ROOM_W * TILE
	camera.limit_bottom = ROOM_H * TILE

	player.position = cell_center(5, 2)
	player.facing = 2
	player.safe_place = player.position

	if View3DV2.enabled() or View3D.enabled():
		_build_view_3d()

	hud.show_note("Stone Grove Well — watch for the guard!")


func current_area() -> String:
	return "StoneGrove"


func cell_center(cx: int, cy: int) -> Vector2:
	return Vector2(cx * TILE + TILE * 0.5, cy * TILE + TILE * 0.5)


func _build_walls_and_art() -> void:
	var wall_body := StaticBody2D.new()
	wall_body.name = "Walls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	for y in ROOM_H:
		for x in ROOM_W:
			if x == 0 or x == ROOM_W - 1 or y == 0 or y == ROOM_H - 1:
				var cs := CollisionShape2D.new()
				var rect := RectangleShape2D.new()
				rect.size = Vector2(TILE, TILE)
				cs.shape = rect
				cs.position = cell_center(x, y)
				wall_body.add_child(cs)
	add_child(wall_body)
	move_child(wall_body, 0)

	var art := Node2D.new()
	art.name = "WellArt"
	art.z_index = -5
	art.draw.connect(_draw_well_room.bind(art))
	add_child(art)
	move_child(art, 0)
	art.queue_redraw()


func _draw_well_room(canvas: Node2D) -> void:
	canvas.draw_rect(Rect2(0, 0, ROOM_W * TILE, ROOM_H * TILE), Color(0.08, 0.11, 0.12))
	for y in ROOM_H:
		for x in ROOM_W:
			var r := Rect2(x * TILE, y * TILE, TILE, TILE)
			var is_wall := (x == 0 or x == ROOM_W - 1 or y == 0 or y == ROOM_H - 1)
			if is_wall:
				canvas.draw_rect(r, Color(0.24, 0.27, 0.28))
				canvas.draw_rect(r.grow(-1.0), Color(0.32, 0.36, 0.37))
				if (x + y * 3) % 3 == 0:
					canvas.draw_rect(Rect2(r.position.x + 2, r.position.y + 2, 6, 4), Color(0.24, 0.46, 0.28))
			else:
				var alt := (x + y) % 2 == 0
				canvas.draw_rect(r, Color(0.20, 0.26, 0.26) if alt else Color(0.18, 0.24, 0.24))
				canvas.draw_rect(r.grow(-1.0), Color(0.23, 0.29, 0.30) if alt else Color(0.21, 0.27, 0.28))
	# Shallow spring water pool in center
	canvas.draw_circle(cell_center(5, 5), 24.0, Color(0.16, 0.36, 0.46, 0.65))
	canvas.draw_circle(cell_center(5, 5), 16.0, Color(0.24, 0.50, 0.62, 0.45))


func _build_ladder() -> void:
	ladder = preload("res://world/well_ladder.gd").new()
	ladder.name = "WellLadder"
	ladder.position = cell_center(5, 1)
	ladder.climbed.connect(_exit_well)
	add_child(ladder)


func _build_book_and_enemy() -> void:
	# Group named "StoneGrove" so book.id() == &"StoneGrove/WellBook"
	var group := Node2D.new()
	group.name = "StoneGrove"
	add_child(group)
	var book: Node2D = BOOK_SCENE.instantiate()
	book.name = "WellBook"
	book.position = cell_center(5, 7)
	book.collected.connect(_on_well_book_collected)
	group.add_child(book)

	var guard: CharacterBody2D = ENEMY_SCENE.instantiate()
	guard.name = "WellGuard"
	guard.position = cell_center(3, 4)
	guard.patrol = Vector2(64, 0)
	add_child(guard)


func _on_well_book_collected() -> void:
	beep.play()
	var found := Progress.books_found_in("StoneGrove")
	hud.show_books(found, BOOKS_TO_UNLOCK)
	if found >= BOOKS_TO_UNLOCK:
		Progress.set_dungeon(&"rsh_mossgate_open")
		hud.show_note("You found the well page! The Mossgate opened!")
	else:
		hud.show_note("You found Maren's page down the well! (%d of %d)" % [found, BOOKS_TO_UNLOCK])


func _exit_well() -> void:
	if _exiting:
		return
	_exiting = true
	Progress.spawn_at = &"grove_well"
	get_tree().change_scene_to_file(OVERWORLD_SCENE)


func _on_player_health_changed(health: int) -> void:
	hud.show_health(health, player.max_health)
	if health <= 0:
		get_tree().paused = true
		hud.show_message("The guard in the well caught you!")


var _cull_mask_before := -1


func _exit_tree() -> void:
	if _cull_mask_before != -1:
		get_viewport().canvas_cull_mask = _cull_mask_before


func _build_view_3d() -> void:
	var viewport := get_viewport()
	_cull_mask_before = viewport.canvas_cull_mask
	viewport.set_canvas_cull_mask_bit(19, false)
	for child in get_children():
		if child is Node2D:
			child.visibility_layer = 1 << 19
	var v3d := Node3D.new()
	v3d.name = "View3D"
	add_child(v3d)

	var cam := Camera3D.new()
	cam.position = Vector3(ROOM_W * 0.5, 9.2, ROOM_H * 0.5 + 7.2)
	cam.fov = 38.0
	v3d.add_child(cam)
	cam.look_at(Vector3(ROOM_W * 0.5, 0.2, ROOM_H * 0.5 - 0.1), Vector3.UP)
	cam.make_current()

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.56, 0.62)
	env.ambient_light_energy = 0.72
	var we := WorldEnvironment.new()
	we.environment = env
	v3d.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -20, 0)
	sun.light_energy = 0.85
	sun.light_color = Color(0.86, 0.94, 1.0)
	v3d.add_child(sun)

	# Warm lantern above ladder / well opening
	var shaft_light := OmniLight3D.new()
	shaft_light.light_color = Color(0.76, 0.92, 1.0)
	shaft_light.light_energy = 1.6
	shaft_light.omni_range = 8.0
	shaft_light.position = Vector3(5.5, 4.2, 2.0)
	v3d.add_child(shaft_light)

	# Floor
	var floor_m := MeshInstance3D.new()
	var fp := BoxMesh.new()
	fp.size = Vector3(ROOM_W, 0.2, ROOM_H)
	floor_m.mesh = fp
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.24, 0.30, 0.32)
	fmat.roughness = 0.92
	floor_m.material_override = fmat
	floor_m.position = Vector3(ROOM_W * 0.5, -0.1, ROOM_H * 0.5)
	v3d.add_child(floor_m)

	# Shallow spring water puddle in middle
	var pool := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 1.25
	pm.bottom_radius = 1.25
	pm.height = 0.04
	pool.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.18, 0.52, 0.68, 0.72)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.roughness = 0.65
	pool.material_override = pmat
	pool.position = Vector3(5.5, 0.015, 5.0)
	v3d.add_child(pool)

	# Walls
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.32, 0.36, 0.36)
	wmat.roughness = 0.94
	var wbox := BoxMesh.new()
	wbox.size = Vector3(1.0, 1.35, 1.0)
	for y in ROOM_H:
		for x in ROOM_W:
			if x == 0 or x == ROOM_W - 1 or y == 0 or y == ROOM_H - 1:
				var wm := MeshInstance3D.new()
				wm.mesh = wbox
				wm.material_override = wmat
				wm.position = Vector3(x + 0.5, 0.675, y + 0.5)
				v3d.add_child(wm)

	# Wooden ladder on north wall
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.58, 0.38, 0.20)
	for rx in [5.22, 5.78]:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.08, 1.65, 0.08)
		rail.mesh = rb
		rail.material_override = lmat
		rail.position = Vector3(rx, 0.82, 1.08)
		v3d.add_child(rail)
	for i in 5:
		var rung := MeshInstance3D.new()
		var rgb := BoxMesh.new()
		rgb.size = Vector3(0.56, 0.06, 0.06)
		rung.mesh = rgb
		rung.material_override = lmat
		rung.position = Vector3(5.5, 0.22 + i * 0.32, 1.08)
		v3d.add_child(rung)

	# Mirror hero & book sprites via sprite_mirror_v2.gd
	var mirror: Node = preload("res://view3d_v2/sprite_mirror_v2.gd").new()
	mirror.level = self
	mirror.view = null
	v3d.add_child(mirror)
	# Also mirror guard as a simple 3D capsule/knight so it reads cleanly in 2.5D
	var guard: Node2D = get_node_or_null("WellGuard")
	if guard:
		var gm := Node3D.new()
		var gbody := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.30
		cyl.height = 0.58
		gbody.mesh = cyl
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.26, 0.56, 0.28)
		gbody.material_override = gmat
		gbody.position.y = 0.29
		gm.add_child(gbody)
		var ghat := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.05
		cone.bottom_radius = 0.36
		cone.height = 0.22
		ghat.mesh = cone
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.76, 0.68, 0.42)
		ghat.material_override = hmat
		ghat.position.y = 0.72
		gm.add_child(ghat)
		v3d.add_child(gm)
		set_meta(&"guard_3d", gm)


func _process(_delta: float) -> void:
	var guard: Node2D = get_node_or_null("WellGuard")
	var gm: Node3D = get_meta(&"guard_3d", null)
	if gm != null:
		if is_instance_valid(guard):
			gm.visible = true
			gm.position = Vector3(guard.global_position.x / 16.0, 0.0, guard.global_position.y / 16.0)
		else:
			gm.visible = false
