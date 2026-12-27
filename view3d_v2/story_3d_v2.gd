extends Node3D
## 3D models for the story (story/story.gd) in view3d_v2. View3DV2 adds one as "Story3D".
## - Maren, the old Keeper: a stone centaur caught mid-stride beside the shrine door, her
##   lantern raised with a faint light still in it, grey and patched with moss.
## - Kit: a wisp of pale green smoke with two bright, cross eyes and a soft green light,
##   floating beside each hero's shoulder.
## - Corvin: a grey-hooded figure in a swirl of grey mist inside the inner shrine. When the
##   gems go home his grey fades and only an old man is left.
## All of them are drawn from simple shapes here, so they need no art files beyond Kit's eyes.

const EYES := preload("res://art/story/kit_eyes.png")
const KIT_HEIGHT := 1.2         # above the ground, by the hero's shoulder

var level: Node2D
var view: Node3D
var story: Node
var keeper_model: Node3D
var corvin_model: Node3D
var corvin_robe: StandardMaterial3D
var corvin_mist: Array[MeshInstance3D] = []
var corvin_fade := 0.0          # 0 grey, 1 freed
var kit_models := {}            # Kit node -> {root, puffs, tail, eyes, light}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Story3D"
	_rng.seed = 2412
	story = level.get_node_or_null("Story")
	if story == null:
		return
	if story.keeper:
		keeper_model = build_keeper(view.to_3d(story.keeper.global_position + story.shape_offset_keeper))
	if story.corvin:
		corvin_model = build_corvin(view.to_3d(story.corvin.global_position))


func _process(delta: float) -> void:
	if story == null or not is_instance_valid(story):
		return
	var t := Time.get_ticks_msec() / 1000.0
	for kit in get_tree().get_nodes_in_group(&"wisps"):
		if not kit_models.has(kit) and level.is_ancestor_of(kit):
			kit_models[kit] = build_kit()
			kit.set_meta("model", kit_models[kit].root)
	for kit in kit_models.keys():
		var m: Dictionary = kit_models[kit]
		if not is_instance_valid(kit):
			m.root.queue_free()
			kit_models.erase(kit)
			continue
		_update_kit(kit, m, t)
	if corvin_model:
		corvin_model.visible = story.corvin.visible
		if story.corvin_freed:
			corvin_fade = move_toward(corvin_fade, 1.0, delta * 0.45)
		_update_corvin(t)


# --- Maren, the stone Keeper --------------------------------------------------------------

func _stone() -> StandardMaterial3D:
	var m: StandardMaterial3D = view.tex_mat("rock_tex.png", Vector3(1.5, 1.5, 1.5), 0.92, 0.0, Color(0.78, 0.78, 0.76))
	return m


func _part(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, basis := Basis()) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.basis = basis
	m.position = at
	parent.add_child(m)
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 3
	return c


func _cyl(top: float, bottom: float, h: float, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c


func build_keeper(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "KeeperStatue"
	root.position = at
	root.rotation.y = PI + 0.55      # facing out of the door, toward the path, mid-stride
	root.scale = Vector3.ONE * 1.3
	add_child(root)
	var stone := _stone()
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.42, 0.56, 0.32)
	moss.roughness = 1.0
	# A low cracked base of fallen stone she was caught on.
	_part(root, view.faceted(_cyl(0.55, 0.62, 0.12, 8)), stone, Vector3(0, 0.06, 0))
	# The horse body, long and level, a little high at the chest: mid-stride.
	var body := Node3D.new()
	body.position = Vector3(0, 0.72, 0)
	root.add_child(body)
	_part(body, _capsule(0.24, 0.98), stone, Vector3.ZERO, Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.06))
	# Legs: the near front one lifted and bent, the rest planted.
	var leg := _cyl(0.05, 0.07, 0.56)
	var hoof := _cyl(0.075, 0.08, 0.07)
	for spec in [[-0.13, 0.32, 0.0], [0.13, 0.3, 0.0], [-0.13, -0.3, 0.12], [0.13, -0.32, -0.12]]:
		var x: float = spec[0]
		var z: float = spec[1]
		var swing: float = spec[2]
		_part(root, leg, stone, Vector3(x, 0.4, z), Basis(Vector3.RIGHT, swing))
		_part(root, hoof, stone, Vector3(x, 0.14, z + swing * 0.3))
	var lifted := Node3D.new()
	lifted.position = Vector3(-0.13, 0.62, -0.42)
	lifted.rotation.x = -1.0
	root.add_child(lifted)
	_part(lifted, _cyl(0.05, 0.065, 0.3), stone, Vector3(0, -0.15, 0))
	var shin := Node3D.new()
	shin.position = Vector3(0, -0.3, 0)
	shin.rotation.x = 1.6
	lifted.add_child(shin)
	_part(shin, _cyl(0.045, 0.055, 0.28), stone, Vector3(0, -0.14, 0))
	_part(shin, hoof, stone, Vector3(0, -0.3, 0))
	# A long tail, swept back.
	_part(root, _cyl(0.02, 0.07, 0.55), stone, Vector3(0, 0.74, 0.7), Basis(Vector3.RIGHT, 0.9))
	# The human half rises from the chest: torso, head with a bun, and the raised arm.
	var torso := Node3D.new()
	torso.position = Vector3(0, 1.08, -0.42)
	torso.rotation.x = -0.12
	root.add_child(torso)
	_part(torso, _capsule(0.15, 0.56), stone, Vector3(0, 0.12, 0))
	_part(torso, view.faceted(_sphere(0.12)), stone, Vector3(0, 0.55, -0.02))
	_part(torso, view.faceted(_sphere(0.07)), stone, Vector3(0, 0.6, 0.1))
	# Her long hair falls down her back.
	_part(torso, _cyl(0.05, 0.11, 0.36), stone, Vector3(0, 0.36, 0.1), Basis(Vector3.RIGHT, 0.15))
	# The lower arm, held out for balance.
	_part(torso, _cyl(0.035, 0.045, 0.42), stone, Vector3(0.2, 0.18, -0.06), Basis(Vector3.FORWARD, 0.9))
	# The raised arm and the lantern above her head.
	var arm := Node3D.new()
	arm.position = Vector3(-0.15, 0.34, 0)
	arm.rotation = Vector3(-0.35, 0, 0.55)
	torso.add_child(arm)
	_part(arm, _cyl(0.035, 0.045, 0.5), stone, Vector3(0, 0.25, 0))
	var lantern := Node3D.new()
	lantern.name = "Lantern"
	lantern.position = Vector3(0, 0.56, 0)
	arm.add_child(lantern)
	_part(lantern, _cyl(0.0, 0.07, 0.06, 6), stone, Vector3(0, 0.12, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.86, 0.95, 0.72)
	glass.emission_enabled = true
	glass.emission = Color(0.7, 0.95, 0.6)
	glass.emission_energy_multiplier = 0.7
	_part(lantern, view.box(Vector3(0.11, 0.13, 0.11)), glass, Vector3(0, 0.02, 0))
	_part(lantern, view.box(Vector3(0.14, 0.03, 0.14)), stone, Vector3(0, -0.06, 0))
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.72, 1.0, 0.62)
	glow.light_energy = 0.45
	glow.omni_range = 1.6
	lantern.add_child(glow)
	# Patches of moss on her back and base.
	for spot in [Vector3(0.05, 0.96, 0.15), Vector3(-0.16, 0.9, -0.1), Vector3(0.3, 0.13, 0.25), Vector3(-0.35, 0.13, -0.1)]:
		var patch := _part(root, _sphere(0.11), moss, spot)
		patch.scale = Vector3(1.2, 0.35, 1.0)
	return root


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	return s


# --- Kit, the wisp ------------------------------------------------------------------------

func build_kit() -> Dictionary:
	var root := Node3D.new()
	root.name = "KitWisp"
	add_child(root)
	var puffs: Array[MeshInstance3D] = []
	var shades := [Color(0.88, 1.0, 0.84, 0.9), Color(0.72, 0.97, 0.68, 0.78), Color(0.56, 0.88, 0.58, 0.66)]
	for i in 7:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = shades[i % shades.size()]
		mat.emission_enabled = true
		var p := MeshInstance3D.new()
		p.mesh = _sphere(0.2 if i == 0 else 0.14 + (i % 3) * 0.025)
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)
		puffs.append(p)
	var tail: Array[MeshInstance3D] = []
	for i in 4:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.62, 0.9, 0.6, 0.5 - i * 0.1)
		var p := MeshInstance3D.new()
		p.mesh = _sphere(0.11 - i * 0.02)
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.top_level = true      # the tail lags behind as Kit moves
		root.add_child(p)
		tail.append(p)
	var eyes := Sprite3D.new()
	eyes.name = "Eyes"
	eyes.texture = EYES
	eyes.pixel_size = 0.03
	eyes.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	eyes.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	eyes.shaded = false
	eyes.no_depth_test = false
	eyes.render_priority = 2
	eyes.position = Vector3(0, 0.03, 0.2)
	root.add_child(eyes)
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 1.0, 0.62)
	light.light_energy = 0.9
	light.omni_range = 2.2
	root.add_child(light)
	return {"root": root, "puffs": puffs, "tail": tail, "eyes": eyes, "light": light, "phase": _rng.randf() * TAU}


func _update_kit(kit: Node2D, m: Dictionary, t: float) -> void:
	var root: Node3D = m.root
	var hero: Node2D = kit.hero
	var ground: Vector2 = kit.global_position - Vector2(0, Kit.SIDE.y)
	var phase: float = m.phase
	var at: Vector3 = view.to_3d(ground) + Vector3(0, KIT_HEIGHT + sin(t * 2.4 + phase) * 0.06, 0.05)
	root.position = at
	root.visible = kit.visible and (hero == null or hero.is_visible_in_tree())
	var puffs: Array = m.puffs
	for i in puffs.size():
		var p: MeshInstance3D = puffs[i]
		if i == 0:
			p.position = Vector3.ZERO
			continue
		var a := t * (0.9 + i * 0.13) + i * 1.7 + phase
		p.position = Vector3(cos(a) * 0.15, sin(a * 1.3) * 0.09 + 0.03, sin(a) * 0.1)
		var s := 0.85 + 0.2 * sin(t * 3.0 + i)
		p.scale = Vector3(s, s, s)
	var tail: Array = m.tail
	var lead := root.global_position + Vector3(0, -0.08, 0.02)
	for i in tail.size():
		var p: MeshInstance3D = tail[i]
		var goal := lead + Vector3(sin(t * 2.0 + i) * 0.03, -0.06, 0.0)
		p.global_position = p.global_position.lerp(goal, 0.25) if p.global_position.distance_to(goal) < 2.0 else goal
		lead = p.global_position
		p.visible = root.visible


# --- Corvin -------------------------------------------------------------------------------

func build_corvin(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Corvin"
	root.position = at
	root.rotation.y = PI - 0.6      # facing the door, beside the stands
	add_child(root)
	corvin_robe = StandardMaterial3D.new()
	corvin_robe.albedo_color = Color(0.42, 0.43, 0.48)
	corvin_robe.roughness = 0.95
	_part(root, view.faceted(_cyl(0.11, 0.34, 1.05, 8)), corvin_robe, Vector3(0, 0.52, 0))
	_part(root, view.faceted(_sphere(0.17)), corvin_robe, Vector3(0, 1.16, 0))
	var face := StandardMaterial3D.new()
	face.albedo_color = Color(0.78, 0.7, 0.64)
	_part(root, _sphere(0.1), face, Vector3(0, 1.13, -0.09))
	var beard := StandardMaterial3D.new()
	beard.albedo_color = Color(0.72, 0.72, 0.74)
	_part(root, _cyl(0.0, 0.07, 0.16, 6), beard, Vector3(0, 1.0, -0.12), Basis(Vector3.RIGHT, PI))
	# Arms folded in long sleeves.
	_part(root, _capsule(0.07, 0.42), corvin_robe, Vector3(0, 0.78, -0.12), Basis(Vector3.FORWARD, PI * 0.5))
	# The grey mist of the stillness he made, swirling round him.
	for i in 9:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.5, 0.5, 0.55, 0.32)
		var p := MeshInstance3D.new()
		p.mesh = _sphere(0.16 + (i % 3) * 0.05)
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)
		corvin_mist.append(p)
	return root


func _update_corvin(t: float) -> void:
	var grey := Color(0.42, 0.43, 0.48)
	var warm := Color(0.56, 0.46, 0.36)
	corvin_robe.albedo_color = grey.lerp(warm, corvin_fade)
	corvin_model.scale = Vector3.ONE * lerpf(1.0, 0.9, corvin_fade)   # stooped and old
	for i in corvin_mist.size():
		var p := corvin_mist[i]
		var a := t * 0.6 + i * TAU / corvin_mist.size()
		p.position = Vector3(cos(a) * 0.45, 0.2 + (i % 3) * 0.35 + sin(t + i) * 0.05, sin(a) * 0.45)
		var mat: StandardMaterial3D = p.material_override
		mat.albedo_color.a = 0.32 * (1.0 - corvin_fade)
		p.visible = corvin_fade < 0.99
