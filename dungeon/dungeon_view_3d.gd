class_name DungeonView3D
extends Node3D
## 2.5D HD-2D renderer for Dungeon 1: Rootstone Hollow.
## Draws each single-screen subterranean root-and-stone chamber with mossy masonry,
## warm wall torches, animated toggle pillars, glowing root crystals, turning stones,
## the Sword Ring pedestal, The Warden colossus, and the Heart of the Roots warp pad.

const HIDDEN_CANVAS_LAYER := 2
const TEX_DIR := "res://view3d_v2/textures/"
const CAMERA_OFFSET := Vector3(0.0, 7.6, 6.8)

var level: Node2D
var camera: Camera3D
var mirror: Node
var room_3d: Node3D
var sun: DirectionalLight3D
var env: Environment

var _cull_mask_before := 0
var _tex_cache := {}
var _dynamic_entries: Array = []        # synced every frame to 2D dungeon entities
var _torch_lights: Array[OmniLight3D] = []


func _ready() -> void:
	name = "View3D"
	process_mode = Node.PROCESS_MODE_ALWAYS
	level = get_parent()

	_hide_2d_level()
	_build_light()

	room_3d = Node3D.new()
	room_3d.name = "Room3D"
	add_child(room_3d)

	mirror = preload("res://view3d_v2/sprite_mirror_v2.gd").new()
	mirror.level = level
	mirror.view = self
	add_child(mirror)

	var story_3d: Node3D = preload("res://view3d_v2/story_3d_v2.gd").new()
	story_3d.level = level
	story_3d.view = self
	add_child(story_3d)

	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.2
	camera.far = 80.0
	add_child(camera)

	rebuild_room()
	_update_camera(1.0)
	camera.make_current()
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	get_viewport().canvas_cull_mask = _cull_mask_before


func _on_node_added(node: Node) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(room_3d):
		return
	if node is Node2D and level.is_ancestor_of(node):
		if node.scene_file_path == "res://enemy/enemy.tscn":
			_add_guard_3d.call_deferred(node)
		elif node.scene_file_path == "res://items/bomb.tscn":
			_add_bomb_3d.call_deferred(node)


func _hide_2d_level() -> void:
	var viewport := get_viewport()
	_cull_mask_before = viewport.canvas_cull_mask
	level.visibility_layer = 1 << (HIDDEN_CANVAS_LAYER - 1)
	viewport.set_canvas_cull_mask_bit(HIDDEN_CANVAS_LAYER - 1, false)


func hero() -> Node2D:
	return level.get_node_or_null("Player")


func to_3d(p: Vector2) -> Vector3:
	return Vector3(p.x / 16.0, 0.0, p.y / 16.0)


func floor_of(_x: int, _y: int) -> String:
	return "stone"


func tex(file_name: String) -> Texture2D:
	if not _tex_cache.has(file_name):
		_tex_cache[file_name] = load(TEX_DIR + file_name)
	return _tex_cache[file_name]


func tex_mat(file_name: String, uv_scale := Vector3.ONE, rough := 0.88, metal := 0.0, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(file_name)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = uv_scale
	m.roughness = rough
	m.metallic = metal
	return m


func _mat(color: Color, metal := 0.0, rough := 0.82, emission_e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if emission_e > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission_e
	return m


func box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func faceted(mesh: Mesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_normals()
	return st.commit()


func sparkle_particles(color: Color, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.5
	var dot := SphereMesh.new()
	dot.radius = 0.028
	dot.height = 0.056
	dot.radial_segments = 4
	dot.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color * 2.4
	dot.material = mat
	p.mesh = dot
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.4
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.22, 1))
	fade.add_point(Vector2(1, 0))
	p.scale_amount_curve = fade
	return p


func _build_light() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(0.84, 0.94, 0.78)
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	add_child(sun)

	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.09, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.50, 0.38)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.14
	we.environment = env
	add_child(we)


func rebuild_room() -> void:
	_dynamic_entries.clear()
	_torch_lights.clear()
	for child in room_3d.get_children():
		room_3d.remove_child(child)
		child.queue_free()
	if DisplayServer.get_name() == "headless":
		return
	var room: Node2D = level.get_node_or_null("Room")
	if room == null:
		return

	var rw: int = level.ROOM_W
	var rh: int = level.ROOM_H
	var stone_floor := tex_mat("stone_tile.png", Vector3(rw * 0.5, rh * 0.5, 1.0), 0.90, 0.0, Color(0.62, 0.68, 0.58))
	var wall_mat := tex_mat("cave_side.png", Vector3(1.0, 1.0, 1.0), 0.92, 0.0, Color(0.68, 0.74, 0.64))
	var moss_mat := tex_mat("dark_grass_tile.png", Vector3(1.0, 1.0, 1.0), 0.95, 0.0, Color(0.45, 0.72, 0.36))

	# Subterranean stone floor
	var fl := MeshInstance3D.new()
	var fp := PlaneMesh.new()
	fp.size = Vector2(rw, rh)
	fl.mesh = fp
	fl.material_override = stone_floor
	fl.position = Vector3(rw * 0.5, 0.0, rh * 0.5)
	room_3d.add_child(fl)

	# Perimeter and interior mossy dungeon walls (cutaway low along the south camera edge
	# so south doors and bottom-row puzzles like Room R's hidden plate are never occluded).
	var wall_box := box(Vector3(1.0, 1.45, 1.0))
	var south_wall_box := box(Vector3(1.0, 0.36, 1.0))
	var cap_box := box(Vector3(1.02, 0.12, 1.02))
	var south_cut_y: int = level.room_floor_rect.end.y
	for cell: Vector2i in level.room_walls:
		var is_south_cut := cell.y >= south_cut_y
		var wm := MeshInstance3D.new()
		wm.mesh = south_wall_box if is_south_cut else wall_box
		wm.material_override = wall_mat
		wm.position = Vector3(cell.x + 0.5, 0.18 if is_south_cut else 0.725, cell.y + 0.5)
		room_3d.add_child(wm)
		if not is_south_cut and (cell.x + cell.y * 3) % 3 == 0:
			var mc := MeshInstance3D.new()
			mc.mesh = cap_box
			mc.material_override = moss_mat
			mc.position = Vector3(cell.x + 0.5, 1.48, cell.y + 0.5)
			room_3d.add_child(mc)

	# Warm corner root-braziers for cozy subterranean atmosphere
	for pt in [Vector3(2.5, 1.1, 1.6), Vector3(rw - 2.5, 1.1, 1.6), Vector3(rw * 0.5, 1.6, rh * 0.5)]:
		var lt := OmniLight3D.new()
		lt.light_color = Color(0.95, 0.86, 0.55)
		lt.light_energy = 1.35
		lt.omni_range = 8.5
		lt.position = pt
		room_3d.add_child(lt)
		_torch_lights.append(lt)

	# Populate 3D models for every entity inside Room
	for child in room.get_children():
		_add_entity_3d(child)
	_add_room_decor_3d()


func _add_entity_3d(node: Node) -> void:
	if node is DungeonDoor:
		_add_door_3d(node)
	elif node is PushStone:
		_add_push_stone_3d(node)
	elif node is FloorPlate:
		_add_plate_3d(node)
	elif node is SwordStone:
		_add_sword_stone_3d(node)
	elif node is DungeonCarving:
		_add_carving_3d(node)
	elif node is RootCrystal:
		_add_crystal_3d(node)
	elif node is TogglePillar:
		_add_pillar_3d(node)
	elif node is TurningStone:
		_add_turning_stone_3d(node)
	elif node is RootGemStand:
		_add_gem_stand_3d(node)
	elif node is WarpPad:
		_add_warp_pad_3d(node)
	elif node is WardenBoss:
		_add_warden_3d(node)
	elif node.is_in_group(&"standing_stones"):
		_add_standing_stone_3d(node)
	elif node.is_in_group(&"cuttable") or node.is_in_group(&"blastable"):
		_add_blocker_3d(node)
	elif node.is_in_group(&"guards") or node.scene_file_path == "res://enemy/enemy.tscn":
		_add_guard_3d(node)
	elif node.is_in_group(&"chests"):
		_add_simple_chest_3d(node)


func _add_guard_3d(guard: Node2D) -> void:
	if not is_instance_valid(guard) or not is_instance_valid(room_3d):
		return
	for e in _dynamic_entries:
		if e.node == guard:
			return
	var r := Node3D.new()
	r.position = to_3d(guard.global_position)
	room_3d.add_child(r)
	var is_spear := guard.is_in_group(&"spear_guards")
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.24
	cyl.bottom_radius = 0.30
	cyl.height = 0.56
	cyl.radial_segments = 8
	body.mesh = faceted(cyl)
	var base_col := Color(0.72, 0.16, 0.18) if is_spear else Color(0.26, 0.52, 0.26)
	var bmat := _mat(base_col, 0.1, 0.72)
	bmat.emission_enabled = true
	bmat.emission = Color.WHITE
	bmat.emission_energy_multiplier = 0.0
	body.material_override = bmat
	body.position.y = 0.34
	r.add_child(body)
	var hat := MeshInstance3D.new()
	if is_spear:
		# Steel helmet dome + long gleaming spear so SpearGuards stand out immediately.
		var hm := SphereMesh.new()
		hm.radius = 0.26
		hm.height = 0.38
		hm.radial_segments = 10
		hm.rings = 6
		hat.mesh = hm
		hat.material_override = _mat(Color(0.74, 0.80, 0.88), 0.72, 0.35)
		hat.position.y = 0.76
		r.add_child(hat)
		var spear := Node3D.new()
		spear.position = Vector3(0.30, 0.42, 0.05)
		r.add_child(spear)
		var shaft := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.032
		sc.bottom_radius = 0.032
		sc.height = 1.05
		sc.radial_segments = 6
		shaft.mesh = sc
		shaft.material_override = _mat(Color(0.50, 0.32, 0.16), 0.05, 0.82)
		shaft.rotation.x = PI * 0.5
		spear.add_child(shaft)
		var tip := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.01
		tc.bottom_radius = 0.08
		tc.height = 0.24
		tc.radial_segments = 6
		tip.mesh = tc
		tip.material_override = _mat(Color(0.86, 0.92, 0.98), 0.85, 0.25)
		tip.rotation.x = PI * 0.5
		tip.position.z = 0.60
		spear.add_child(tip)
	else:
		var hc := CylinderMesh.new()
		hc.top_radius = 0.04
		hc.bottom_radius = 0.40
		hc.height = 0.28
		hc.radial_segments = 10
		hat.mesh = faceted(hc)
		hat.material_override = _mat(Color(0.84, 0.72, 0.44), 0.0, 0.85)
		hat.position.y = 0.82
		r.add_child(hat)
	_dynamic_entries.append({kind = &"guard", node = guard, root = r, mat = bmat})


func _add_bomb_3d(bomb: Node2D) -> void:
	if not is_instance_valid(bomb) or not is_instance_valid(room_3d):
		return
	var r := Node3D.new()
	r.position = to_3d(bomb.global_position)
	room_3d.add_child(r)
	var sp := SphereMesh.new()
	sp.radius = 0.24
	sp.height = 0.48
	var m := MeshInstance3D.new()
	m.mesh = sp
	m.material_override = _mat(Color(0.14, 0.16, 0.22), 0.65, 0.32)
	m.position.y = 0.24
	r.add_child(m)
	_dynamic_entries.append({kind = &"follow", node = bomb, root = r})


func _add_door_3d(door: DungeonDoor) -> void:
	var r := Node3D.new()
	r.position = to_3d(door.position)
	room_3d.add_child(r)
	var horiz := door.side in [&"north", &"south"]
	var is_south := door.side == &"south"

	# Floor threshold mat so every open doorway reads unmistakably as an exit/passage
	var thresh := MeshInstance3D.new()
	thresh.mesh = box(Vector3(1.12, 0.05, 0.96) if horiz else Vector3(0.96, 0.05, 1.12))
	var thresh_col := Color(0.36, 0.72, 0.34) if door.kind == DungeonDoor.Kind.EXIT \
		else (Color(0.95, 0.78, 0.30) if door.kind == DungeonDoor.Kind.ROOT_DOOR and door.glowing \
		else Color(0.22, 0.28, 0.22))
	var thresh_emit := 1.4 if door.kind == DungeonDoor.Kind.EXIT \
		else (1.5 if door.kind == DungeonDoor.Kind.ROOT_DOOR and door.glowing else 0.12)
	var thresh_mat := _mat(thresh_col, 0.05, 0.7, thresh_emit)
	thresh.material_override = thresh_mat
	thresh.position.y = 0.025
	r.add_child(thresh)

	# Flanking carved stone jamb pillars (low on south edge so they never occlude)
	var jamb_h := 0.56 if is_south else 1.50
	var jamb_mat := tex_mat("rock_tex.png", Vector3.ONE, 0.88, 0.0, Color(0.70, 0.75, 0.66))
	for s in [-1.0, 1.0]:
		var jamb := MeshInstance3D.new()
		jamb.mesh = box(Vector3(0.22, jamb_h, 0.48) if horiz else Vector3(0.48, jamb_h, 0.22))
		jamb.material_override = jamb_mat
		jamb.position = Vector3(s * 0.58, jamb_h * 0.5, 0.0) if horiz else Vector3(0.0, jamb_h * 0.5, s * 0.58)
		r.add_child(jamb)

	var door_light: OmniLight3D = null
	if door.kind == DungeonDoor.Kind.EXIT or door.kind == DungeonDoor.Kind.ROOT_DOOR:
		door_light = OmniLight3D.new()
		door_light.light_color = Color(0.55, 0.95, 0.45) if door.kind == DungeonDoor.Kind.EXIT else Color(1.0, 0.80, 0.34)
		door_light.light_energy = 1.6 if (door.kind == DungeonDoor.Kind.EXIT or door.glowing) else 0.0
		door_light.omni_range = 3.8
		door_light.position.y = 0.8
		r.add_child(door_light)
	elif door.kind == DungeonDoor.Kind.BARS:
		# Dark until the bars open slowly, then a warm flash shows where they sink away.
		door_light = OmniLight3D.new()
		door_light.light_color = Color(0.70, 1.0, 0.55)
		door_light.light_energy = 0.0
		door_light.omni_range = 4.5
		door_light.position.y = 0.9
		r.add_child(door_light)

	# Blocking barrier (hidden when door is open)
	var barrier := Node3D.new()
	r.add_child(barrier)
	var bh := 0.52 if is_south else 1.35
	if door.kind == DungeonDoor.Kind.BARS:
		var bar_mat := _mat(Color(0.68, 0.72, 0.76), 0.75, 0.32)
		for i in 4:
			var offset := -0.36 + i * 0.24
			var bar := MeshInstance3D.new()
			bar.mesh = box(Vector3(0.09, bh, 0.09))
			bar.material_override = bar_mat
			bar.position = Vector3(offset, bh * 0.5, 0.0) if horiz else Vector3(0.0, bh * 0.5, offset)
			barrier.add_child(bar)
	else:
		var slab := MeshInstance3D.new()
		slab.mesh = box(Vector3(1.08, bh, 0.36) if horiz else Vector3(0.36, bh, 1.08))
		var smat := _mat(Color(0.36, 0.25, 0.14), 0.0, 0.9) if door.kind == DungeonDoor.Kind.ROOT_DOOR \
			else tex_mat("rock_tex.png", Vector3.ONE, 0.9, 0.0, Color(0.62, 0.68, 0.58))
		slab.material_override = smat
		slab.position.y = bh * 0.5
		barrier.add_child(slab)
		if door.kind == DungeonDoor.Kind.ROOT_DOOR:
			var crest := MeshInstance3D.new()
			crest.mesh = box(Vector3(0.28, 0.28, 0.10))
			crest.material_override = _mat(Color(0.96, 0.78, 0.30), 0.2, 0.3, 0.5)
			crest.position = Vector3(0.0, bh * 0.56, 0.22)
			crest.rotation.z = PI * 0.25
			barrier.add_child(crest)

	barrier.visible = door.open_t < 1.0
	_dynamic_entries.append({
		kind = &"door", node = door, root = r, slab = barrier, height = bh,
		thresh_mat = thresh_mat, light = door_light,
	})


func _add_push_stone_3d(stone: PushStone) -> void:
	var r := Node3D.new()
	r.position = to_3d(stone.position)
	room_3d.add_child(r)
	var m := MeshInstance3D.new()
	m.mesh = box(Vector3(0.84, 0.88, 0.84))
	m.material_override = tex_mat("rock_tex.png", Vector3.ONE, 0.88, 0.0, Color(0.76, 0.82, 0.72))
	m.position.y = 0.44
	r.add_child(m)
	var cap := MeshInstance3D.new()
	cap.mesh = box(Vector3(0.86, 0.12, 0.86))
	cap.material_override = tex_mat("dark_grass_tile.png", Vector3.ONE, 0.95, 0.0, Color(0.42, 0.72, 0.36))
	cap.position.y = 0.90
	r.add_child(cap)
	_dynamic_entries.append({kind = &"follow", node = stone, root = r})


func _add_plate_3d(plate: FloorPlate) -> void:
	var r := Node3D.new()
	r.position = to_3d(plate.position)
	room_3d.add_child(r)
	# Distinctive wide stone border (K4 fair clue: peeks cleanly out beneath covering shrubs)
	var frame := MeshInstance3D.new()
	frame.mesh = box(Vector3(1.06, 0.08, 1.06))
	frame.material_override = _mat(Color(0.68, 0.70, 0.58), 0.05, 0.8, 0.12)
	frame.position.y = 0.04
	r.add_child(frame)
	var pad := MeshInstance3D.new()
	pad.mesh = box(Vector3(0.72, 0.09, 0.72))
	var pmat := _mat(Color(0.56, 0.62, 0.52), 0.1, 0.75)
	pmat.emission_enabled = true
	pmat.emission = Color(0.95, 0.76, 0.28)
	pmat.emission_energy_multiplier = 0.0
	pad.material_override = pmat
	pad.position.y = 0.08
	r.add_child(pad)
	_dynamic_entries.append({kind = &"plate", node = plate, root = r, pad = pad, mat = pmat})


func _add_sword_stone_3d(stone: SwordStone) -> void:
	var r := Node3D.new()
	r.position = to_3d(stone.position)
	room_3d.add_child(r)
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.52
	cyl.height = 0.46
	cyl.radial_segments = 8
	base.mesh = faceted(cyl)
	base.material_override = tex_mat("rock_tex.png", Vector3.ONE, 0.88, 0.0, Color(0.75, 0.80, 0.72))
	base.position.y = 0.23
	r.add_child(base)

	var sword := Node3D.new()
	sword.position.y = 0.45
	r.add_child(sword)
	var blade := MeshInstance3D.new()
	blade.mesh = box(Vector3(0.09, 0.68, 0.03))
	blade.material_override = _mat(Color(0.88, 0.94, 1.0), 0.85, 0.2, 0.35)
	blade.position.y = 0.26
	sword.add_child(blade)
	var guard := MeshInstance3D.new()
	guard.mesh = box(Vector3(0.36, 0.07, 0.08))
	guard.material_override = _mat(Color(0.96, 0.76, 0.28), 0.8, 0.28, 0.4)
	guard.position.y = 0.60
	sword.add_child(guard)
	var grip := MeshInstance3D.new()
	grip.mesh = box(Vector3(0.07, 0.22, 0.07))
	grip.material_override = _mat(Color(0.45, 0.28, 0.14))
	grip.position.y = 0.74
	sword.add_child(grip)

	var light := OmniLight3D.new()
	light.light_color = Color(0.88, 0.98, 0.78)
	light.light_energy = 1.6
	light.omni_range = 4.2
	light.position.y = 1.2
	r.add_child(light)
	_dynamic_entries.append({kind = &"sword_stone", node = stone, root = r, sword = sword, light = light})


func _add_carving_3d(carv: DungeonCarving) -> void:
	var r := Node3D.new()
	r.position = to_3d(carv.position)
	room_3d.add_child(r)
	var slab := MeshInstance3D.new()
	slab.mesh = box(Vector3(0.82, 0.78, 0.18))
	slab.material_override = tex_mat("rock_tex.png", Vector3.ONE, 0.85, 0.0, Color(0.70, 0.76, 0.66))
	slab.position = Vector3(0.0, 0.46, -0.25)
	r.add_child(slab)
	var rune := MeshInstance3D.new()
	rune.mesh = box(Vector3(0.54, 0.36, 0.05))
	rune.material_override = _mat(Color(0.75, 0.98, 0.68), 0.0, 0.4, 1.0)
	rune.position = Vector3(0.0, 0.48, -0.14)
	r.add_child(rune)


func _add_crystal_3d(cryst: RootCrystal) -> void:
	var r := Node3D.new()
	r.position = to_3d(cryst.position)
	room_3d.add_child(r)
	var shard := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.28
	sp.height = 0.86
	sp.radial_segments = 6
	sp.rings = 2
	shard.mesh = faceted(sp)
	var cmat := _mat(Color(0.34, 0.92, 0.52), 0.15, 0.18, 1.6)
	shard.material_override = cmat
	shard.position.y = 0.68
	r.add_child(shard)
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.34, 0.92, 0.52)
	lt.light_energy = 1.4
	lt.omni_range = 3.5
	lt.position.y = 0.85
	r.add_child(lt)
	# Low stone socket with the crystal's order dots on its camera-facing side (Room 5's
	# sequence clue), and a sky-blue ring that circles it once the crystal is woken in turn.
	var socket := MeshInstance3D.new()
	var sock := CylinderMesh.new()
	sock.top_radius = 0.34
	sock.bottom_radius = 0.40
	sock.height = 0.18
	sock.radial_segments = 8
	socket.mesh = faceted(sock)
	socket.material_override = _mat(Color(0.40, 0.43, 0.39))
	socket.position.y = 0.09
	r.add_child(socket)
	var dot_mat := _mat(Color(0.90, 0.92, 0.82), 0.0, 0.5, 0.6)
	for i in cryst.order_mark:
		var dot := MeshInstance3D.new()
		var ds := SphereMesh.new()
		ds.radius = 0.095
		ds.height = 0.19
		dot.mesh = ds
		dot.material_override = dot_mat
		dot.position = Vector3((float(i) - (cryst.order_mark - 1) * 0.5) * 0.27, 0.15, 0.44)
		r.add_child(dot)
	var halo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.58
	halo.mesh = tm
	halo.material_override = _mat(Color(0.55, 0.95, 1.0), 0.0, 0.3, 1.8)
	halo.position.y = 0.68
	halo.visible = cryst.lit
	r.add_child(halo)
	_dynamic_entries.append({kind = &"crystal", node = cryst, root = r, shard = shard, mat = cmat, light = lt,
		halo = halo, dot_mat = dot_mat})


func _add_pillar_3d(pillar: TogglePillar) -> void:
	var r := Node3D.new()
	r.position = to_3d(pillar.position)
	room_3d.add_child(r)
	var body := MeshInstance3D.new()
	body.mesh = box(Vector3(0.86, 1.0, 0.86))
	var col := Color(0.38, 0.72, 0.36) if pillar.group_state == 0 else Color(0.78, 0.48, 0.24)
	body.material_override = tex_mat("rock_tex.png", Vector3.ONE, 0.85, 0.0, col)
	body.position.y = 0.5 if pillar.raised else -0.45
	r.add_child(body)
	_dynamic_entries.append({kind = &"pillar", node = pillar, root = r, body = body})


func _add_turning_stone_3d(stone: TurningStone) -> void:
	var r := Node3D.new()
	r.position = to_3d(stone.position)
	room_3d.add_child(r)
	var pivot := Node3D.new()
	r.add_child(pivot)
	var body := MeshInstance3D.new()
	body.mesh = box(Vector3(0.76, 1.15, 0.76))
	body.material_override = tex_mat("rock_tex.png", Vector3.ONE, 0.88, 0.0, Color(0.72, 0.78, 0.70))
	body.position.y = 0.575
	pivot.add_child(body)
	# Carved Stone-gem face on the -Z side (so rotation.y = -visual_angle points North/East/South/West)
	var gem := MeshInstance3D.new()
	gem.mesh = box(Vector3(0.28, 0.28, 0.10))
	var gmat := _mat(Color(0.96, 0.78, 0.28), 0.2, 0.3, 0.35)
	gem.material_override = gmat
	gem.position = Vector3(0.0, 0.65, -0.39)
	gem.rotation.z = PI * 0.25
	pivot.add_child(gem)
	# Top-mounted directional pointer so the facing direction is readable from overhead even when pointing North
	var shaft := MeshInstance3D.new()
	shaft.mesh = box(Vector3(0.16, 0.10, 0.48))
	shaft.material_override = gmat
	shaft.position = Vector3(0.0, 1.20, -0.06)
	pivot.add_child(shaft)
	var tip := MeshInstance3D.new()
	tip.mesh = box(Vector3(0.28, 0.10, 0.28))
	tip.material_override = gmat
	tip.position = Vector3(0.0, 1.20, -0.26)
	tip.rotation.y = PI * 0.25
	pivot.add_child(tip)
	_dynamic_entries.append({kind = &"turning", node = stone, root = r, pivot = pivot, mat = gmat})


func _add_gem_stand_3d(stand: RootGemStand) -> void:
	var r := Node3D.new()
	r.position = to_3d(stand.position)
	room_3d.add_child(r)
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.52
	cyl.height = 0.65
	cyl.radial_segments = 8
	ped.mesh = faceted(cyl)
	ped.material_override = tex_mat("bark_tex.png", Vector3.ONE, 0.9, 0.0, Color(0.62, 0.48, 0.30))
	ped.position.y = 0.325
	r.add_child(ped)
	var gem := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.52
	sp.radial_segments = 5
	sp.rings = 2
	gem.mesh = faceted(sp)
	gem.material_override = _mat(Color(1.0, 0.74, 0.28), 0.15, 0.15, 2.2)
	gem.position.y = 1.05
	r.add_child(gem)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.78, 0.32)
	lt.light_energy = 2.0
	lt.omni_range = 5.0
	lt.position.y = 1.15
	r.add_child(lt)
	_dynamic_entries.append({kind = &"gem_stand", node = stand, root = r, gem = gem, light = lt})


func _add_warp_pad_3d(pad: WarpPad) -> void:
	var r := Node3D.new()
	r.position = to_3d(pad.position)
	room_3d.add_child(r)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.45
	tm.outer_radius = 0.62
	tm.rings = 20
	tm.ring_segments = 6
	ring.mesh = tm
	var rmat := _mat(Color(0.55, 1.0, 0.60), 0.1, 0.3, 1.8)
	ring.material_override = rmat
	ring.position.y = 0.08
	r.add_child(ring)
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.55, 1.0, 0.65)
	lt.light_energy = 0.0
	lt.omni_range = 4.2
	lt.position.y = 0.55
	r.add_child(lt)
	_dynamic_entries.append({kind = &"warp", node = pad, root = r, ring = ring, mat = rmat, light = lt})


func _add_warden_3d(warden: WardenBoss) -> void:
	var r := Node3D.new()
	r.position = to_3d(warden.position)
	room_3d.add_child(r)
	var body_pivot := Node3D.new()
	r.add_child(body_pivot)
	var stone_mat := tex_mat("rock_tex.png", Vector3.ONE, 0.88, 0.0, Color(0.62, 0.66, 0.58))
	stone_mat.emission_enabled = true
	stone_mat.emission = Color.WHITE
	stone_mat.emission_energy_multiplier = 0.0
	var torso := MeshInstance3D.new()
	torso.mesh = box(Vector3(1.18, 1.38, 1.04))
	torso.material_override = stone_mat
	torso.position.y = 0.74
	body_pivot.add_child(torso)
	var moss_cap := MeshInstance3D.new()
	moss_cap.mesh = box(Vector3(1.28, 0.24, 1.12))
	moss_cap.material_override = tex_mat("dark_grass_tile.png", Vector3.ONE, 0.95, 0.0, Color(0.38, 0.68, 0.34))
	moss_cap.position.y = 1.48
	body_pivot.add_child(moss_cap)
	# Glowing eyes on +Z front
	for ex in [-0.24, 0.24]:
		var eye := MeshInstance3D.new()
		eye.mesh = box(Vector3(0.16, 0.10, 0.08))
		eye.material_override = _mat(Color(1.0, 0.78, 0.28), 0.0, 0.2, 2.2)
		eye.position = Vector3(ex, 1.05, 0.54)
		body_pivot.add_child(eye)
	# Vulnerable root knot on -Z back
	var knot := MeshInstance3D.new()
	var ksp := SphereMesh.new()
	ksp.radius = 0.26
	ksp.height = 0.52
	knot.mesh = faceted(ksp)
	var kmat := _mat(Color(0.55, 1.0, 0.42), 0.0, 0.3, 0.2)
	knot.material_override = kmat
	knot.position = Vector3(0.0, 0.80, -0.56)
	body_pivot.add_child(knot)
	# Floor stomp telegraph ring
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.95
	tm.outer_radius = 2.15
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _mat(Color(1.0, 0.58, 0.24), 0.0, 0.3, 1.8)
	ring.position.y = 0.06
	ring.visible = false
	r.add_child(ring)
	# Floor charge telegraph arrow pointing along +Z of body_pivot
	var charge_arrow := Node3D.new()
	charge_arrow.visible = false
	var arrow_mat := _mat(Color(1.0, 0.42, 0.20), 0.0, 0.3, 2.2)
	var line := MeshInstance3D.new()
	line.mesh = box(Vector3(0.20, 0.05, 1.9))
	line.material_override = arrow_mat
	line.position = Vector3(0.0, 0.06, 1.45)
	charge_arrow.add_child(line)
	var head := MeshInstance3D.new()
	head.mesh = box(Vector3(0.46, 0.06, 0.46))
	head.material_override = arrow_mat
	head.position = Vector3(0.0, 0.06, 2.40)
	head.rotation.y = PI * 0.25
	charge_arrow.add_child(head)
	body_pivot.add_child(charge_arrow)
	_dynamic_entries.append({
		kind = &"warden", node = warden, root = r, pivot = body_pivot,
		stone_mat = stone_mat, knot_mat = kmat, ring = ring, charge_arrow = charge_arrow,
	})


func _add_standing_stone_3d(stone: Node2D) -> void:
	var r := Node3D.new()
	r.position = to_3d(stone.position)
	room_3d.add_child(r)
	var m := MeshInstance3D.new()
	m.mesh = box(Vector3(0.76, 1.32, 0.66))
	m.material_override = tex_mat("rock_tex.png", Vector3.ONE, 0.90, 0.0, Color(0.72, 0.76, 0.68))
	m.position.y = 0.66
	r.add_child(m)
	var cap := MeshInstance3D.new()
	cap.mesh = box(Vector3(0.80, 0.14, 0.70))
	cap.material_override = tex_mat("dark_grass_tile.png", Vector3.ONE, 0.95, 0.0, Color(0.40, 0.68, 0.34))
	cap.position.y = 1.35
	r.add_child(cap)
	_dynamic_entries.append({kind = &"follow", node = stone, root = r})


func _add_blocker_3d(blocker: Node2D) -> void:
	var r := Node3D.new()
	r.position = to_3d(blocker.position)
	room_3d.add_child(r)
	if blocker.get("kind") == 0:
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.42
		sp.height = 0.76
		sp.radial_segments = 7
		sp.rings = 4
		m.mesh = faceted(sp)
		m.material_override = tex_mat("dark_grass_tile.png", Vector3.ONE, 0.92, 0.0, Color(0.32, 0.66, 0.30))
		m.position.y = 0.34
		r.add_child(m)
	else:
		# Split chiseled stone monolith with glowing ember-orange zigzag cracks & rubble pebbles
		# so bombable cracked rocks stand out unmistakably from plain dungeon walls.
		var stone := tex_mat("rock_tex.png", Vector3.ONE, 0.90, 0.0, Color(0.76, 0.70, 0.62))
		var crack_mat := StandardMaterial3D.new()
		crack_mat.albedo_color = Color(0.16, 0.09, 0.05)
		crack_mat.emission_enabled = true
		crack_mat.emission = Color(1.0, 0.50, 0.16)
		crack_mat.emission_energy_multiplier = 1.9
		for side in [-1, 1]:
			var slab := MeshInstance3D.new()
			slab.mesh = box(Vector3(0.42, 0.96, 0.80))
			slab.material_override = stone
			slab.position = Vector3(side * 0.24, 0.48, 0.0)
			slab.rotation = Vector3(0.0, side * 0.06, side * 0.04)
			r.add_child(slab)
		# Jagged glowing crack seam visible on front, back, and top faces
		for k in 3:
			var f := MeshInstance3D.new()
			f.mesh = box(Vector3(0.16, 0.34, 0.86))
			f.material_override = crack_mat
			f.position = Vector3((k - 1) * 0.04, 0.26 + k * 0.28, 0.0)
			f.rotation.z = 0.28 if k % 2 == 0 else -0.28
			r.add_child(f)
		# Prominent top/west cross-fissure so the rock reads clearly above foreground alcove walls
		var cross := MeshInstance3D.new()
		cross.mesh = box(Vector3(0.96, 0.14, 0.16))
		cross.material_override = crack_mat
		cross.position = Vector3(0.0, 0.68, 0.0)
		cross.rotation.x = 0.24
		r.add_child(cross)
		var top_crack := MeshInstance3D.new()
		top_crack.mesh = box(Vector3(0.16, 0.08, 0.84))
		top_crack.material_override = crack_mat
		top_crack.position = Vector3(0.0, 0.98, 0.0)
		top_crack.rotation.y = 0.18
		r.add_child(top_crack)
		# Grounded rubble pebbles around the base
		for rpos in [Vector3(-0.34, 0.07, 0.40), Vector3(0.30, 0.06, 0.42), Vector3(-0.42, 0.06, -0.22)]:
			var peb := MeshInstance3D.new()
			peb.mesh = box(Vector3(0.16, 0.12, 0.14))
			peb.material_override = stone
			peb.position = rpos
			peb.rotation.y = rpos.x * 4.0
			r.add_child(peb)
		# Warm subtle glow so the fissure reads even in shadowed dungeon corners
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.58, 0.24)
		glow.light_energy = 1.25
		glow.omni_range = 3.0
		glow.position = Vector3(-0.2, 0.95, 0.25)
		r.add_child(glow)
	_dynamic_entries.append({kind = &"follow", node = blocker, root = r})


func _add_simple_chest_3d(chest: Node2D) -> void:
	var r := Node3D.new()
	r.position = to_3d(chest.position)
	room_3d.add_child(r)
	var wood := tex_mat("wood_planks.png", Vector3.ONE, 0.78, 0.0, Color(0.86, 0.62, 0.36))
	var brass := _mat(Color(0.92, 0.76, 0.30), 0.7, 0.32, 0.15)
	var body := MeshInstance3D.new()
	body.mesh = box(Vector3(0.76, 0.44, 0.56))
	body.material_override = wood
	body.position.y = 0.22
	r.add_child(body)
	var lid := MeshInstance3D.new()
	lid.mesh = box(Vector3(0.80, 0.22, 0.60))
	lid.material_override = wood
	lid.position.y = 0.53
	r.add_child(lid)
	for sx in [-0.26, 0.26]:
		var strap := MeshInstance3D.new()
		strap.mesh = box(Vector3(0.08, 0.68, 0.62))
		strap.material_override = brass
		strap.position = Vector3(sx, 0.34, 0.0)
		r.add_child(strap)
	var latch := MeshInstance3D.new()
	latch.mesh = box(Vector3(0.16, 0.18, 0.08))
	latch.material_override = brass
	latch.position = Vector3(0.0, 0.40, 0.31)
	r.add_child(latch)
	_dynamic_entries.append({kind = &"follow", node = chest, root = r})


func _add_room_decor_3d() -> void:
	if level.current_room_id == "1":
		# Stone-gem floor inlay in front of Room 1's north root door
		var inlay := MeshInstance3D.new()
		inlay.mesh = box(Vector3(0.62, 0.04, 0.62))
		var inlay_mat := _mat(Color(0.46, 0.46, 0.38), 0.2, 0.4, 0.1)
		inlay.material_override = inlay_mat
		inlay.position = to_3d(level.cell_center(9, 2)) + Vector3(0.0, 0.025, 0.0)
		inlay.rotation.y = PI * 0.25
		room_3d.add_child(inlay)
		# It lights up with the root door, also in the middle of the door's cutscene.
		_dynamic_entries.append({kind = &"inlay", node = level, root = inlay, mat = inlay_mat})
	elif level.current_room_id == "7":
		# 3D moss/energy floor conduits linking each TurningStone to the east bars
		var bars_pt := to_3d(level.cell_center(17, 5))
		var room: Node2D = level.get_node_or_null("Room")
		if room == null:
			return
		var idx := 0
		for child in room.get_children():
			if child is TurningStone:
				var st_pt := to_3d(child.position)
				var elbow_z := bars_pt.z + (idx - 1) * 0.28
				var cmat := _mat(Color(0.28, 0.44, 0.28), 0.05, 0.7, 0.25)
				var seg_v := MeshInstance3D.new()
				var len_v := absf(elbow_z - st_pt.z)
				seg_v.mesh = box(Vector3(0.14, 0.04, maxf(0.14, len_v)))
				seg_v.material_override = cmat
				seg_v.position = Vector3(st_pt.x, 0.025, (st_pt.z + elbow_z) * 0.5)
				room_3d.add_child(seg_v)
				var seg_h := MeshInstance3D.new()
				var len_h := absf(bars_pt.x - st_pt.x)
				seg_h.mesh = box(Vector3(maxf(0.14, len_h), 0.04, 0.14))
				seg_h.material_override = cmat
				seg_h.position = Vector3((st_pt.x + bars_pt.x) * 0.5, 0.025, elbow_z)
				room_3d.add_child(seg_h)
				_dynamic_entries.append({kind = &"conduit", node = child, root = seg_v, mat = cmat})
				idx += 1


func _process(delta: float) -> void:
	_update_camera(delta)
	var t := Time.get_ticks_msec() / 1000.0
	for i in _torch_lights.size():
		if is_instance_valid(_torch_lights[i]):
			_torch_lights[i].light_energy = 1.3 + sin(t * 4.2 + i * 2.1) * 0.14
	for entry in _dynamic_entries.duplicate():
		# Untyped: a defeated guard is already freed, and a typed variable can't hold it.
		var n = entry.node
		var r = entry.root
		if not is_instance_valid(n) or not is_instance_valid(r):
			if is_instance_valid(r):
				r.queue_free()
			_dynamic_entries.erase(entry)
			continue
		match entry.kind:
			&"follow":
				r.position = to_3d(n.global_position)
			&"guard":
				r.position = to_3d(n.global_position)
				var spr: Sprite2D = n.get_node_or_null("Sprite")
				var fl := clampf((spr.modulate.r - 1.0) / 3.0, 0.0, 1.0) if spr else 0.0
				entry.mat.emission_energy_multiplier = fl * 2.4
			&"door":
				# While a door opens slowly its bars or roots sink into the floor.
				entry.slab.visible = n.open_t < 1.0
				entry.slab.position.y = -n.open_t * (entry.height + 0.04)
				if n.kind == DungeonDoor.Kind.BARS and is_instance_valid(entry.light):
					var flash := sin(n.open_t * PI) if n.open_t < 1.0 else 0.0
					entry.light.light_energy = flash * 4.0
					entry.thresh_mat.emission = Color(0.55, 0.98, 0.45)
					entry.thresh_mat.emission_energy_multiplier = 0.12 + flash * 2.5
				if n.kind == DungeonDoor.Kind.ROOT_DOOR:
					entry.thresh_mat.albedo_color = Color(0.95, 0.78, 0.30) if n.glowing else Color(0.22, 0.28, 0.22)
					entry.thresh_mat.emission = entry.thresh_mat.albedo_color
					entry.thresh_mat.emission_energy_multiplier = 1.6 if n.glowing else 0.1
					if is_instance_valid(entry.light):
						entry.light.light_energy = 1.6 if n.glowing else 0.0
			&"inlay":
				var lit: bool = n.root_symbol_lit()
				var icol := Color(0.98, 0.78, 0.30) if lit else Color(0.46, 0.46, 0.38)
				entry.mat.albedo_color = icol
				entry.mat.emission = icol
				entry.mat.emission_energy_multiplier = 1.8 if lit else 0.1
			&"plate":
				entry.pad.position.y = 0.04 if n.pressed else 0.09
				entry.mat.emission_energy_multiplier = 1.2 if n.pressed else 0.0
			&"sword_stone":
				entry.sword.visible = not n.is_taken
				entry.light.light_energy = 0.2 if n.is_taken else 1.6 + sin(t * 2.4) * 0.25
			&"crystal":
				var col := Color(0.34, 0.92, 0.52) if n.state == 0 else Color(0.98, 0.62, 0.26)
				entry.mat.albedo_color = col
				entry.mat.emission = col
				entry.mat.emission_energy_multiplier = 1.6 + n.flash * 2.4
				entry.light.light_color = col
				entry.shard.rotation.y = t * 1.4
				entry.shard.position.y = 0.68 + sin(t * 2.5) * 0.06
				entry.halo.visible = n.lit
				entry.halo.rotation = Vector3(0.35, -t * 0.9, 0.0)
				entry.halo.position.y = entry.shard.position.y
				var dot_col := Color(0.55, 0.95, 1.0) if n.lit else Color(0.90, 0.92, 0.82)
				entry.dot_mat.albedo_color = dot_col
				entry.dot_mat.emission = dot_col
				entry.dot_mat.emission_energy_multiplier = 1.8 if n.lit else 0.5
			&"pillar":
				entry.body.position.y = lerpf(-0.46, 0.50, n.height_t)
			&"turning":
				entry.pivot.rotation.y = -n.visual_angle
				entry.mat.emission_energy_multiplier = 2.0 if n.is_aligned() else 0.35
			&"conduit":
				var lit: bool = n.is_aligned()
				var col := Color(0.55, 0.98, 0.45) if lit else Color(0.28, 0.42, 0.28)
				entry.mat.albedo_color = col
				entry.mat.emission = col
				entry.mat.emission_energy_multiplier = 1.8 if lit else 0.2
			&"gem_stand":
				entry.gem.visible = not n.is_taken
				entry.light.light_energy = 0.2 if n.is_taken else 2.0 + sin(t * 2.4) * 0.3
				if not n.is_taken:
					entry.gem.rotation.y = t * 1.4
					entry.gem.position.y = 1.05 + sin(t * 2.8) * 0.07
			&"warp":
				entry.ring.visible = true
				entry.ring.rotation.y = t * 1.6
				entry.mat.emission_energy_multiplier = (1.8 + sin(t * 4.0) * 0.4) if n.active else 0.05
				entry.light.light_energy = 1.6 if n.active else 0.0
			&"warden":
				r.position = to_3d(n.position)
				var ang := atan2(n.facing_vec.x, n.facing_vec.y)
				entry.pivot.rotation.y = ang
				entry.stone_mat.emission_energy_multiplier = n.flash * 2.5
				entry.knot_mat.emission_energy_multiplier = (2.8 + sin(t * 9.0) * 0.8) if n.is_knot_exposed() else 0.15
				entry.ring.visible = n.state == WardenBoss.State.STOMP_WINDUP or n.state == WardenBoss.State.STOMP_SLAM
				entry.charge_arrow.visible = n.state == WardenBoss.State.CHARGE_WINDUP


## The camera stays locked on the whole room, like an old top-down adventure, so the hero
## can always see every door and puzzle piece, even from the far side of the room. It sits
## back along CAMERA_OFFSET's angle as far as it needs to fit the room on screen, below the
## HUD's top bar. The fit is worked out again when the room or the screen size changes.
const FIT_MARGIN_TOP := 0.13            # share of the screen the HUD's hearts bar covers
const FIT_MARGIN_BOTTOM := 0.03
const FIT_MARGIN_SIDE := 0.02
var _fit_key := ""
var _fit_target := Vector3.ZERO
var _fit_distance := 0.0
## A cutscene can move the camera off the room fit: focus_amount 0 shows the whole room,
## 1 sits close in on focus_point (a 2D level position), and values between glide.
const FOCUS_DISTANCE := 10.5
var focus_point := Vector2.ZERO
var focus_amount := 0.0


func room_fit_points() -> Array[Vector3]:
	var rw := float(level.ROOM_W)
	var rh := float(level.ROOM_H)
	return [Vector3(0, 0, 0), Vector3(rw, 0, 0), Vector3(0, 0, rh), Vector3(rw, 0, rh),
		Vector3(0, 1.45, 0), Vector3(rw, 1.45, 0)]


## Where the camera looks and how far back it sits to show the whole room.
func fit_room_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	var key := "%s %dx%d" % [level.current_room_id, int(size.x), int(size.y)]
	if key == _fit_key:
		return
	_fit_key = key
	var dir := CAMERA_OFFSET.normalized()
	var center := Vector3(level.ROOM_W * 0.5, 0.0, level.ROOM_H * 0.5)
	var saved := camera.global_transform
	var pts := room_fit_points()
	var shift := 0.0
	var lo := 4.0
	var hi := 60.0
	for _i in 22:
		var d := (lo + hi) * 0.5
		var fits := false
		for _j in 4:
			var target := center + Vector3(0, 0, shift)
			camera.global_transform = Transform3D(Basis(), target + dir * d).looking_at(target, Vector3.UP)
			var min_x := INF
			var max_x := -INF
			var min_y := INF
			var max_y := -INF
			for p in pts:
				var sp := camera.unproject_position(p)
				min_x = minf(min_x, sp.x / size.x)
				max_x = maxf(max_x, sp.x / size.x)
				min_y = minf(min_y, sp.y / size.y)
				max_y = maxf(max_y, sp.y / size.y)
			fits = min_x >= FIT_MARGIN_SIDE and max_x <= 1.0 - FIT_MARGIN_SIDE \
				and min_y >= FIT_MARGIN_TOP and max_y <= 1.0 - FIT_MARGIN_BOTTOM
			# Slide the look point so the room sits in the middle of the free band.
			var gap := (min_y - FIT_MARGIN_TOP) - (1.0 - FIT_MARGIN_BOTTOM - max_y)
			shift += gap * level.ROOM_H * 0.5
		if fits:
			hi = d
		else:
			lo = d
	camera.global_transform = saved
	_fit_distance = hi
	_fit_target = center + Vector3(0, 0, shift)


func _update_camera(delta: float) -> void:
	if camera == null:
		return
	fit_room_camera()
	var want := _camera_want()
	camera.position = camera.position.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
	camera.look_at(camera.position - CAMERA_OFFSET, Vector3.UP)


func _camera_want() -> Vector3:
	var dir := CAMERA_OFFSET.normalized()
	var room_want := _fit_target + dir * _fit_distance
	if focus_amount <= 0.0:
		return room_want
	var close_want := to_3d(focus_point) + dir * FOCUS_DISTANCE
	return room_want.lerp(close_want, clampf(focus_amount, 0.0, 1.0))


## Jumps the camera to where it wants to be, for a cut (behind a fade) instead of a glide.
func snap_camera() -> void:
	if camera == null:
		return
	fit_room_camera()
	camera.position = _camera_want()
	camera.look_at(camera.position - CAMERA_OFFSET, Vector3.UP)
