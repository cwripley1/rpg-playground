extends Node3D
## 3D models for the story (story/story.gd) in view3d_v2. View3DV2 adds one as "Story3D".
## - Maren, the old Keeper: a carved stone centaur caught mid-stride beside the shrine door,
##   cloaked and moss-patched, raising her wrought-iron Keeper's lantern with a faint warm
##   mint-gold flame still inside.
## - Kit: a glowing wisp of pale green smoke with an ethereal aura, drifting smoke tail,
##   sparkle motes, two bright half-lidded eyes, and a soft green light beside each hero.
## - Corvin: a weathered grey-hooded elder leaning on an ash-wood staff in a swirl of
##   pale stillness mist inside the inner shrine. When the gems go home his grey fades,
##   his mist dissolves, and only a stooped old man is left.

const EYES := preload("res://art/story/kit_eyes.png")
const KIT_HEIGHT := 1.2         # above the ground, by the hero's shoulder

var level: Node2D
var view: Node3D
var story: Node
var keeper_model: Node3D
var keeper_lantern_light: OmniLight3D
var corvin_model: Node3D
var corvin_robe: StandardMaterial3D
var corvin_trim: StandardMaterial3D
var corvin_mist: Array[Sprite3D] = []
var corvin_fade := 0.0          # 0 grey, 1 freed
var kit_models := {}            # Kit node -> {root, puffs, tail, eyes, light, halo, phase}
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
	if keeper_lantern_light:
		keeper_lantern_light.light_energy = 0.55 + sin(t * 3.7) * 0.08 + cos(t * 6.1) * 0.04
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


# --- Geometry & material helpers ----------------------------------------------------------

func _stone(tint := Color(0.76, 0.77, 0.75)) -> StandardMaterial3D:
	var m: StandardMaterial3D = view.tex_mat("rock_tex.png", Vector3(1.8, 1.8, 1.8), 0.92, 0.0, tint)
	return m


func _part(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, basis := Basis(), sc := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.basis = basis
	m.position = at
	m.scale = sc
	parent.add_child(m)
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 9
	c.rings = 3
	return c


func _cyl(top: float, bottom: float, h: float, seg := 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 9
	s.rings = 5
	return s


# --- Maren, the stone centaur Keeper ------------------------------------------------------

func build_keeper(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "KeeperStatue"
	root.position = at
	root.rotation.y = PI + 0.58      # facing out of the shrine door toward the path, mid-stride
	root.scale = Vector3.ONE * 1.28
	add_child(root)

	var stone := _stone(Color(0.76, 0.77, 0.74))
	var stone_dark := _stone(Color(0.58, 0.60, 0.58))
	var stone_light := _stone(Color(0.84, 0.85, 0.82))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.24, 0.27, 0.28)
	iron.metallic = 0.55
	iron.roughness = 0.52
	var moss := StandardMaterial3D.new()
	moss.albedo_texture = view.tex("dark_grass_tile.png")
	moss.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	moss.albedo_color = Color(0.46, 0.66, 0.36)
	moss.roughness = 0.98

	# Stepped octagonal weathered stone plinth
	_part(root, view.faceted(_cyl(0.62, 0.68, 0.11, 8)), stone_dark, Vector3(0, 0.055, 0.02))
	_part(root, view.faceted(_cyl(0.52, 0.57, 0.08, 8)), stone, Vector3(0, 0.14, 0.02))

	# Muscular equine body: sculpted chest, barreled flank, rounded hindquarters, Keeper saddle-cloth
	var body := Node3D.new()
	body.position = Vector3(0, 0.76, 0.02)
	root.add_child(body)
	_part(body, view.faceted(_capsule(0.22, 0.86)), stone, Vector3(0, 0.0, 0.0), Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.04), Vector3(0.92, 1.0, 1.04))
	_part(body, view.faceted(_sphere(0.24)), stone_light, Vector3(0, 0.04, -0.28), Basis(), Vector3(0.95, 0.96, 1.05))
	_part(body, view.faceted(_sphere(0.25)), stone, Vector3(0, 0.01, 0.30), Basis(), Vector3(0.94, 0.94, 1.06))
	# Carved Keeper's saddle-cloth / sash draped across the equine back
	_part(body, view.faceted(_cyl(0.23, 0.25, 0.34, 8)), stone_dark, Vector3(0, 0.04, 0.06), Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.02, 1.0, 0.92))

	# Three planted jointed equine legs with carved hooves resting on the plinth
	var hoof_mesh: ArrayMesh = view.faceted(_cyl(0.055, 0.072, 0.075, 7))
	var planted := [
		# [x, hip_z, upper_tilt, lower_tilt]
		[0.14, -0.28, -0.14, 0.08],    # front-right braced forward
		[-0.14, 0.34, 0.22, -0.16],    # hind-left striding back
		[0.14, 0.30, -0.06, 0.12],     # hind-right planted
	]
	for spec in planted:
		var hip := Node3D.new()
		hip.position = Vector3(spec[0], 0.66, spec[1])
		hip.rotation.x = spec[2]
		root.add_child(hip)
		_part(hip, view.faceted(_cyl(0.078, 0.056, 0.29, 7)), stone, Vector3(0, -0.14, 0))
		_part(hip, _sphere(0.058), stone_light, Vector3(0, -0.28, 0))
		var lower := Node3D.new()
		lower.position = Vector3(0, -0.28, 0)
		lower.rotation.x = spec[3]
		hip.add_child(lower)
		_part(lower, view.faceted(_cyl(0.050, 0.044, 0.25, 7)), stone, Vector3(0, -0.12, 0))
		_part(lower, hoof_mesh, stone_dark, Vector3(0, -0.24, -0.01))

	# Front-left leg heroically lifted & bent mid-stride
	var lifted := Node3D.new()
	lifted.position = Vector3(-0.14, 0.68, -0.30)
	lifted.rotation.x = -0.95
	root.add_child(lifted)
	_part(lifted, view.faceted(_cyl(0.076, 0.054, 0.28, 7)), stone, Vector3(0, -0.14, 0))
	_part(lifted, _sphere(0.056), stone_light, Vector3(0, -0.28, 0))
	var shin := Node3D.new()
	shin.position = Vector3(0, -0.28, 0)
	shin.rotation.x = 1.65
	lifted.add_child(shin)
	_part(shin, view.faceted(_cyl(0.048, 0.042, 0.24, 7)), stone, Vector3(0, -0.12, 0))
	_part(shin, hoof_mesh, stone_dark, Vector3(0, -0.24, 0))

	# Flowing sculpted horse tail swept back in motion
	var tail := Node3D.new()
	tail.position = Vector3(0, 0.82, 0.52)
	tail.rotation.x = 0.65
	root.add_child(tail)
	_part(tail, view.faceted(_cyl(0.07, 0.05, 0.28, 7)), stone_dark, Vector3(0, -0.12, 0.06), Basis(Vector3.RIGHT, 0.35))
	_part(tail, view.faceted(_cyl(0.05, 0.02, 0.30, 7)), stone_dark, Vector3(0, -0.34, 0.16), Basis(Vector3.RIGHT, 0.2))

	# Noble human upper half rising gracefully from the chest
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.96, -0.32)
	torso.rotation.x = -0.08
	root.add_child(torso)
	# Tapered waist & sculpted chest
	_part(torso, view.faceted(_cyl(0.15, 0.13, 0.22, 8)), stone, Vector3(0, 0.10, 0), Basis(), Vector3(1.05, 1.0, 0.85))
	_part(torso, view.faceted(_cyl(0.18, 0.14, 0.26, 8)), stone_light, Vector3(0, 0.31, -0.01), Basis(), Vector3(1.12, 1.0, 0.82))
	# Draped stone Keeper's mantle/cloak over her shoulders and flowing behind her
	_part(torso, view.faceted(_cyl(0.19, 0.24, 0.16, 8)), stone_dark, Vector3(0, 0.37, 0.02), Basis(Vector3.RIGHT, 0.12), Vector3(1.16, 1.0, 0.92))
	_part(torso, view.faceted(_cyl(0.14, 0.24, 0.44, 7)), stone_dark, Vector3(0, 0.16, 0.14), Basis(Vector3.RIGHT, 0.32), Vector3(1.05, 1.0, 0.45))

	# Sculpted neck, head, braided hair crown & flowing hair down her back
	_part(torso, _cyl(0.06, 0.07, 0.11, 7), stone, Vector3(0, 0.47, -0.01))
	_part(torso, view.faceted(_sphere(0.125)), stone_light, Vector3(0, 0.59, -0.02), Basis(), Vector3(0.92, 1.05, 0.96))
	# Hair crown, bun, and sculpted braid
	_part(torso, view.faceted(_sphere(0.115)), stone_dark, Vector3(0, 0.62, 0.03))
	_part(torso, view.faceted(_sphere(0.068)), stone_dark, Vector3(0, 0.62, 0.12))
	_part(torso, view.faceted(_cyl(0.055, 0.085, 0.28, 7)), stone_dark, Vector3(0, 0.43, 0.12), Basis(Vector3.RIGHT, 0.22))

	# Right arm braced outward for balance against her cloak
	var r_arm := Node3D.new()
	r_arm.position = Vector3(0.20, 0.38, -0.02)
	r_arm.rotation = Vector3(0.15, 0.0, -0.58)
	torso.add_child(r_arm)
	_part(r_arm, view.faceted(_cyl(0.048, 0.040, 0.24, 7)), stone, Vector3(0, -0.11, 0))
	var r_fore := Node3D.new()
	r_fore.position = Vector3(0, -0.22, 0)
	r_fore.rotation = Vector3(-0.55, 0.0, 0.25)
	r_arm.add_child(r_fore)
	_part(r_fore, view.faceted(_cyl(0.038, 0.032, 0.22, 7)), stone, Vector3(0, -0.10, 0))

	# Left arm raised proudly holding the Keeper's lantern aloft
	var l_arm := Node3D.new()
	l_arm.position = Vector3(-0.20, 0.40, -0.03)
	l_arm.rotation = Vector3(-0.48, 0.18, 0.42)
	torso.add_child(l_arm)
	_part(l_arm, view.faceted(_cyl(0.048, 0.042, 0.24, 7)), stone, Vector3(0, 0.12, 0))
	var l_fore := Node3D.new()
	l_fore.position = Vector3(0, 0.24, 0)
	l_fore.rotation = Vector3(0.22, 0.0, -0.32)
	l_arm.add_child(l_fore)
	_part(l_fore, view.faceted(_cyl(0.040, 0.034, 0.25, 7)), stone, Vector3(0, 0.12, 0))
	_part(l_fore, _sphere(0.042), stone_light, Vector3(0, 0.25, 0))

	# Detailed Keeper's Lantern (Kit's home!) hanging upright from her raised hand
	var lantern := Node3D.new()
	lantern.name = "Lantern"
	lantern.position = Vector3(0, 0.29, -0.02)
	# Counter-rotate slightly so the lantern hangs nearly vertical
	lantern.rotation = Vector3(0.26, 0.0, -0.10)
	l_fore.add_child(lantern)
	# Wrought-iron bail ring, tiered cap, base plate, and four corner frame bars
	_part(lantern, _cyl(0.015, 0.015, 0.08, 6), iron, Vector3(0, 0.17, 0))
	_part(lantern, view.faceted(_cyl(0.015, 0.095, 0.075, 6)), iron, Vector3(0, 0.115, 0))
	_part(lantern, view.faceted(_cyl(0.095, 0.082, 0.03, 6)), iron, Vector3(0, -0.065, 0))
	for corner in [Vector3(-0.058, 0.02, -0.058), Vector3(0.058, 0.02, -0.058), Vector3(-0.058, 0.02, 0.058), Vector3(0.058, 0.02, 0.058)]:
		_part(lantern, view.box(Vector3(0.016, 0.15, 0.016)), iron, corner)
	# Faint pale-emerald/warm-gold glowing lantern glass core
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.86, 0.98, 0.76)
	glass.emission_enabled = true
	glass.emission = Color(0.72, 0.98, 0.64)
	glass.emission_energy_multiplier = 1.35
	_part(lantern, view.box(Vector3(0.095, 0.13, 0.095)), glass, Vector3(0, 0.02, 0))
	# Soft additive lantern flare billboard halo
	var flare := Sprite3D.new()
	flare.texture = view.tex("lantern_flare.png")
	flare.modulate = Color(0.76, 1.0, 0.70, 0.62)
	flare.pixel_size = 0.012
	flare.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	flare.shaded = false
	flare.no_depth_test = false
	flare.render_priority = 2
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.albedo_texture = view.tex("lantern_flare.png")
	fmat.albedo_color = Color(0.76, 1.0, 0.70, 0.65)
	flare.material_override = fmat
	flare.position = Vector3(0, 0.02, 0)
	lantern.add_child(flare)

	keeper_lantern_light = OmniLight3D.new()
	keeper_lantern_light.light_color = Color(0.74, 1.0, 0.66)
	keeper_lantern_light.light_energy = 0.55
	keeper_lantern_light.omni_range = 2.1
	keeper_lantern_light.position = Vector3(0, 0.02, 0)
	lantern.add_child(keeper_lantern_light)

	# Creeping moss cushions across her stone plinth, equine flank, and cloak shoulder
	var moss_spots := [
		[Vector3(0.06, 0.96, 0.16), Vector3(1.15, 0.28, 0.95)],
		[Vector3(-0.14, 0.92, -0.06), Vector3(0.90, 0.26, 0.85)],
		[Vector3(0.12, 1.34, 0.11), Vector3(0.65, 0.28, 0.65)],
		[Vector3(0.36, 0.17, 0.26), Vector3(1.35, 0.34, 1.10)],
		[Vector3(-0.38, 0.17, -0.14), Vector3(1.25, 0.32, 1.05)],
		[Vector3(0.05, 0.11, -0.52), Vector3(1.10, 0.28, 0.80)],
	]
	for ms in moss_spots:
		var patch := _part(root, _sphere(0.105), moss, ms[0])
		patch.scale = ms[1]

	return root


# --- Kit, the glowing lantern wisp --------------------------------------------------------

func build_kit() -> Dictionary:
	var root := Node3D.new()
	root.name = "KitWisp"
	add_child(root)

	# Soft ethereal pale-emerald glow halo behind Kit's smoke body
	var halo := Sprite3D.new()
	halo.name = "Aura"
	halo.texture = view.tex("glow_halo.png")
	halo.pixel_size = 0.015
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.shaded = false
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hmat.albedo_texture = view.tex("glow_halo.png")
	hmat.albedo_color = Color(0.56, 1.0, 0.64, 0.55)
	halo.material_override = hmat
	root.add_child(halo)

	# Layered undulating smoke puffs: bright cream-mint core wrapped in soft translucent plumes
	var puffs: Array[MeshInstance3D] = []
	var shades := [
		Color(0.92, 1.0, 0.88, 0.94),
		Color(0.74, 0.98, 0.72, 0.78),
		Color(0.54, 0.90, 0.60, 0.62),
	]
	for i in 7:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = shades[0 if i == 0 else (1 + (i % 2))]
		mat.emission_enabled = true
		mat.emission = Color(0.70, 1.0, 0.70)
		mat.emission_energy_multiplier = 0.45 if i == 0 else 0.25
		var p := MeshInstance3D.new()
		p.mesh = _sphere(0.18 if i == 0 else 0.115 + (i % 3) * 0.02)
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)
		puffs.append(p)

	# Graceful trailing wisp tail that curls behind Kit as it glides
	var tail: Array[MeshInstance3D] = []
	for i in 5:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.60, 0.94, 0.64, 0.56 - i * 0.10)
		var p := MeshInstance3D.new()
		p.mesh = _sphere(0.10 - i * 0.016)
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.top_level = true      # lags smoothly behind Kit's motion
		root.add_child(p)
		tail.append(p)

	# Crisp luminous eyes on the front of the glowing wisp core
	var eyes := Sprite3D.new()
	eyes.name = "Eyes"
	eyes.texture = EYES
	eyes.pixel_size = 0.022
	eyes.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	eyes.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	eyes.shaded = false
	eyes.no_depth_test = false
	eyes.render_priority = 3
	eyes.position = Vector3(0, 0.02, 0.20)
	root.add_child(eyes)

	# Soft emerald lantern light around Kit
	var light := OmniLight3D.new()
	light.light_color = Color(0.68, 1.0, 0.64)
	light.light_energy = 0.85
	light.omni_range = 2.4
	root.add_child(light)

	# Tiny gentle emerald wisp sparkles (stopped automatically in Lighter graphics)
	if DisplayServer.get_name() != "headless":
		var sparks: CPUParticles3D = view.sparkle_particles(Color(0.76, 1.0, 0.70), 8)
		sparks.name = "KitSparks"
		sparks.lifetime = 1.6
		sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sparks.emission_sphere_radius = 0.22
		sparks.direction = Vector3(0.0, 1.0, 0.0)
		sparks.spread = 80.0
		sparks.initial_velocity_min = 0.06
		sparks.initial_velocity_max = 0.16
		sparks.gravity = Vector3(0.0, 0.05, 0.0)
		root.add_child(sparks)

	return {"root": root, "puffs": puffs, "tail": tail, "eyes": eyes, "light": light, "halo": halo, "phase": _rng.randf() * TAU}


func _update_kit(kit: Node2D, m: Dictionary, t: float) -> void:
	var root: Node3D = m.root
	var hero: Node2D = kit.hero
	var ground: Vector2 = kit.global_position - Vector2(0, Kit.SIDE.y)
	var phase: float = m.phase
	var at: Vector3 = view.to_3d(ground) + Vector3(0, KIT_HEIGHT + sin(t * 2.6 + phase) * 0.07, 0.05)
	root.position = at
	root.visible = kit.visible and (hero == null or hero.is_visible_in_tree())
	var light: OmniLight3D = m.light
	light.light_energy = 0.82 + sin(t * 3.1 + phase) * 0.12
	var halo: Sprite3D = m.halo
	var hs := 0.94 + sin(t * 2.8 + phase) * 0.08
	halo.scale = Vector3(hs, hs, hs)
	var puffs: Array = m.puffs
	for i in puffs.size():
		var p: MeshInstance3D = puffs[i]
		if i == 0:
			p.position = Vector3.ZERO
			continue
		var a := t * (0.95 + i * 0.14) + i * 1.65 + phase
		p.position = Vector3(cos(a) * 0.12, sin(a * 1.25) * 0.08 + 0.04, sin(a) * 0.08)
		var s := 0.86 + 0.18 * sin(t * 3.2 + i)
		p.scale = Vector3(s, s, s)
	var tail: Array = m.tail
	var lead := root.global_position + Vector3(0, -0.07, 0.02)
	for i in tail.size():
		var p: MeshInstance3D = tail[i]
		var goal := lead + Vector3(sin(t * 2.4 + i * 0.9) * 0.035, -0.055, 0.01)
		p.global_position = p.global_position.lerp(goal, 0.24) if p.global_position.distance_to(goal) < 2.0 else goal
		lead = p.global_position
		p.visible = root.visible


# --- Corvin, Maren's first apprentice -----------------------------------------------------

func build_corvin(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Corvin"
	root.position = at
	root.rotation.y = PI - 0.55      # facing the hero & shrine door, beside the stands
	add_child(root)

	corvin_robe = StandardMaterial3D.new()
	corvin_robe.albedo_color = Color(0.36, 0.38, 0.44)
	corvin_robe.roughness = 0.95
	corvin_trim = StandardMaterial3D.new()
	corvin_trim.albedo_color = Color(0.24, 0.26, 0.32)
	corvin_trim.roughness = 0.96

	var clasp_mat := StandardMaterial3D.new()
	clasp_mat.albedo_color = Color(0.68, 0.58, 0.38)
	clasp_mat.metallic = 0.5
	clasp_mat.roughness = 0.45

	var staff_mat := StandardMaterial3D.new()
	staff_mat.albedo_color = Color(0.34, 0.30, 0.28)
	staff_mat.roughness = 0.92

	# Flared layered robe skirt + upper tunic + draped shoulder mantle
	_part(root, view.faceted(_cyl(0.16, 0.38, 0.72, 9)), corvin_robe, Vector3(0, 0.36, 0))
	_part(root, view.faceted(_cyl(0.20, 0.17, 0.38, 8)), corvin_robe, Vector3(0, 0.84, 0))
	# Mantle shawl draped across his hunched shoulders + dark cloak panels
	_part(root, view.faceted(_cyl(0.18, 0.30, 0.24, 8)), corvin_trim, Vector3(0, 0.94, 0.02), Basis(Vector3.RIGHT, 0.12), Vector3(1.12, 1.0, 0.96))
	_part(root, view.faceted(_cyl(0.14, 0.28, 0.70, 7)), corvin_trim, Vector3(0, 0.46, 0.16), Basis(Vector3.RIGHT, 0.14), Vector3(1.05, 1.0, 0.45))
	# Aged bronze Keeper's cloak clasp
	_part(root, _sphere(0.045), clasp_mat, Vector3(0, 0.95, -0.17), Basis(), Vector3(1.1, 0.8, 0.6))

	# Deep pointed cowl/hood framing his shadowed pale face
	_part(root, view.faceted(_sphere(0.20)), corvin_trim, Vector3(0, 1.18, 0.01), Basis(), Vector3(1.0, 1.08, 1.08))
	_part(root, view.faceted(_cyl(0.03, 0.14, 0.24, 7)), corvin_trim, Vector3(0, 1.28, 0.13), Basis(Vector3.RIGHT, -0.82))
	# Face in deep hood shadow
	var shadow_cavity := StandardMaterial3D.new()
	shadow_cavity.albedo_color = Color(0.12, 0.13, 0.18)
	_part(root, _sphere(0.135), shadow_cavity, Vector3(0, 1.16, -0.08))
	var face := StandardMaterial3D.new()
	face.albedo_color = Color(0.80, 0.72, 0.65)
	_part(root, _sphere(0.105), face, Vector3(0, 1.15, -0.10), Basis(), Vector3(0.92, 1.0, 0.88))
	# Flowing silver-grey elder beard
	var beard := StandardMaterial3D.new()
	beard.albedo_color = Color(0.76, 0.78, 0.82)
	_part(root, view.faceted(_cyl(0.015, 0.085, 0.24, 7)), beard, Vector3(0, 1.00, -0.14), Basis(Vector3.RIGHT, PI + 0.08))

	# Wide draped sleeves folded forward + gnarled ash-wood Keeper's staff
	_part(root, _capsule(0.082, 0.40), corvin_robe, Vector3(0, 0.78, -0.15), Basis(Vector3.FORWARD, PI * 0.5))
	var staff := Node3D.new()
	staff.position = Vector3(-0.28, 0.0, -0.12)
	staff.rotation = Vector3(-0.08, 0.0, 0.06)
	root.add_child(staff)
	_part(staff, view.faceted(_cyl(0.026, 0.034, 1.52, 6)), staff_mat, Vector3(0, 0.76, 0))
	# Curved lantern hook crooked atop the staff (empty now)
	_part(staff, view.faceted(_cyl(0.022, 0.026, 0.20, 6)), staff_mat, Vector3(0.04, 1.54, -0.05), Basis(Vector3.RIGHT, 0.65))

	# Soft swirling stillness mist sprites encircling his cloak (fade completely when freed)
	var mist_tex: Texture2D = view.tex("glow_halo.png")
	for i in 8:
		var sp := Sprite3D.new()
		sp.texture = mist_tex
		sp.pixel_size = 0.012 + (i % 3) * 0.003
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_texture = mist_tex
		mat.albedo_color = Color(0.62, 0.66, 0.76, 0.34)
		sp.material_override = mat
		root.add_child(sp)
		corvin_mist.append(sp)

	return root


func _update_corvin(t: float) -> void:
	var grey := Color(0.36, 0.38, 0.44)
	var warm := Color(0.56, 0.44, 0.34)
	var trim_grey := Color(0.24, 0.26, 0.32)
	var trim_warm := Color(0.38, 0.30, 0.22)
	corvin_robe.albedo_color = grey.lerp(warm, corvin_fade)
	corvin_trim.albedo_color = trim_grey.lerp(trim_warm, corvin_fade)
	corvin_model.scale = Vector3.ONE * lerpf(1.04, 0.92, corvin_fade)   # stooped and old once freed
	for i in corvin_mist.size():
		var p := corvin_mist[i]
		var a := t * 0.65 + i * TAU / corvin_mist.size()
		p.position = Vector3(cos(a) * 0.46, 0.24 + (i % 3) * 0.36 + sin(t * 1.2 + i) * 0.06, sin(a) * 0.46)
		var mat: StandardMaterial3D = p.material_override
		mat.albedo_color.a = 0.34 * (1.0 - corvin_fade)
		p.visible = corvin_fade < 0.99
