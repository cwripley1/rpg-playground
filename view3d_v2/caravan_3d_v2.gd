extends Node3D
## 3D model for the Goblin Merchant's Caravan Cart (world/caravan_merchant.gd) in view3d_v2.
## Features a timber wagon with spoked iron-rimmed wheels, striped arched canvas canopy,
## glowing hanging lantern, heart display & gold coin stack on the counter, and an
## animated goblin merchant who hops happily when you buy a heart.

const HEART_TEX := preload("res://art/heart.png")
const SWORD_TEX := preload("res://art/ui/icon_sword.png")

var level: Node2D
var view: Node3D
var merchant_node: Node
var goblin_root: Node3D
var lantern_light: OmniLight3D
var heart_sprite: Sprite3D
var _goblin_base_y := 0.0
var _hop_t := -1.0


func _ready() -> void:
	name = "Caravan3D"
	merchant_node = level.get_node_or_null("CaravanMerchant")
	if merchant_node == null:
		return
	var root := Node3D.new()
	root.name = "CaravanModel"
	root.position = view.to_3d(merchant_node.global_position)
	# Slight welcoming angle toward the hero on the center path.
	root.rotation.y = -0.18
	add_child(root)
	_build_cart(root)
	goblin_root = _build_goblin()
	goblin_root.position = Vector3(-0.08, 0.0, 0.92)
	_goblin_base_y = goblin_root.position.y
	root.add_child(goblin_root)
	if merchant_node.has_signal("purchased"):
		merchant_node.purchased.connect(_on_purchased)


func _on_purchased() -> void:
	_hop_t = 0.0


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if lantern_light:
		lantern_light.light_energy = 1.15 + sin(t * 4.3) * 0.14 + cos(t * 6.7) * 0.06
	if heart_sprite:
		heart_sprite.position.y = 0.96 + sin(t * 3.2) * 0.05
	if goblin_root:
		var hop := 0.0
		if _hop_t >= 0.0:
			_hop_t += delta
			const DUR := 0.36
			if _hop_t >= DUR:
				_hop_t = -1.0
			else:
				hop = sin((_hop_t / DUR) * PI) * 0.28
		goblin_root.position.y = _goblin_base_y + hop + absf(sin(t * 2.2)) * 0.025
		goblin_root.rotation.z = sin(t * 1.9) * 0.04


# --- Material & mesh helpers ------------------------------------------------

func _mat(col: Color, rough := 0.85, metal := 0.0, emit := Color.BLACK, emit_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO, segs := 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


# --- Caravan Cart -----------------------------------------------------------

func _build_cart(parent: Node3D) -> void:
	var wood_dark := _mat(Color(0.29, 0.17, 0.08), 0.9)
	var wood_mid := _mat(Color(0.47, 0.29, 0.14), 0.85)
	var wood_light := _mat(Color(0.62, 0.42, 0.22), 0.82)
	var iron := _mat(Color(0.22, 0.23, 0.26), 0.52, 0.72)
	var brass := _mat(Color(0.86, 0.66, 0.22), 0.35, 0.85)
	var gold := _mat(Color(0.98, 0.80, 0.24), 0.28, 0.9)
	var cream := _mat(Color(0.93, 0.88, 0.75), 0.92)
	var burgundy := _mat(Color(0.64, 0.20, 0.18), 0.88)

	# Grounded soft shadow disc underneath the wagon.
	var sh := MeshInstance3D.new()
	var sm := PlaneMesh.new()
	sm.size = Vector2(2.7, 1.85)
	sh.mesh = sm
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.04, 0.05, 0.03, 0.38)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = sh_mat
	sh.position = Vector3(0, 0.02, 0.08)
	parent.add_child(sh)

	# Wooden wagon bed & side planks.
	_box(parent, Vector3(2.15, 0.18, 1.25), Vector3(0, 0.42, -0.08), wood_mid)
	for i in 5:
		_box(parent, Vector3(2.12, 0.04, 0.20), Vector3(0, 0.52, -0.58 + i * 0.25), wood_light if i % 2 == 0 else wood_mid)
	# Side rails & corner posts.
	_box(parent, Vector3(2.18, 0.36, 0.10), Vector3(0, 0.68, -0.66), wood_dark)
	_box(parent, Vector3(0.10, 0.36, 1.26), Vector3(-1.04, 0.68, -0.08), wood_dark)
	_box(parent, Vector3(0.10, 0.36, 1.26), Vector3(1.04, 0.68, -0.08), wood_dark)
	# Front low lip + merchant counter shelf facing the player (+Z).
	_box(parent, Vector3(2.16, 0.22, 0.10), Vector3(0, 0.60, 0.50), wood_dark)
	_box(parent, Vector3(1.42, 0.08, 0.40), Vector3(-0.22, 0.72, 0.66), wood_light)
	# Four vertical canopy posts.
	for sx in [-0.98, 0.98]:
		for sz in [-0.62, 0.46]:
			_box(parent, Vector3(0.09, 0.92, 0.09), Vector3(sx, 0.94, sz), wood_dark)

	# Arched striped canvas canopy (9 curved rib slats).
	const SLICES := 9
	for i in SLICES:
		var a := -1.08 + (2.16 * i) / (SLICES - 1)
		var cz := -0.08 + sin(a) * 0.68
		var cy := 1.22 + cos(a) * 0.44
		var mat := burgundy if i % 2 == 0 else cream
		_box(parent, Vector3(2.26, 0.10, 0.24), Vector3(0, cy, cz), mat, Vector3(a, 0, 0))
	# Decorative front & back wooden canopy arches.
	for sx in [-1.06, 1.06]:
		for i in 5:
			var a := -0.9 + (1.8 * i) / 4.0
			_box(parent, Vector3(0.08, 0.08, 0.28), Vector3(sx, 1.22 + cos(a) * 0.44, -0.08 + sin(a) * 0.68), wood_dark, Vector3(a, 0, 0))

	# Hitch poles extending toward the left (-X).
	for sz in [-0.36, 0.22]:
		_box(parent, Vector3(0.85, 0.07, 0.07), Vector3(-1.42, 0.34, sz), wood_dark, Vector3(0, 0, 0.22))

	# Four spoked wooden wheels with iron rims.
	for wx in [-0.72, 0.72]:
		for wz in [-0.72, 0.56]:
			_build_wheel(parent, Vector3(wx, 0.34, wz), wood_mid, iron, brass)

	# Hanging warm lantern on the front-right corner post.
	var arm := _box(parent, Vector3(0.06, 0.06, 0.30), Vector3(0.98, 1.38, 0.62), iron)
	arm.name = "LanternArm"
	var glass := _mat(Color(1.0, 0.88, 0.52), 0.2, 0.0, Color(1.0, 0.78, 0.32), 2.4)
	_cyl(parent, 0.09, 0.09, 0.18, Vector3(0.98, 1.18, 0.74), glass, Vector3.ZERO, 8)
	_cyl(parent, 0.12, 0.11, 0.05, Vector3(0.98, 1.29, 0.74), iron, Vector3.ZERO, 8)
	_cyl(parent, 0.11, 0.12, 0.04, Vector3(0.98, 1.08, 0.74), iron, Vector3.ZERO, 8)
	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.80, 0.42)
	lantern_light.light_energy = 1.15
	lantern_light.omni_range = 3.8
	lantern_light.position = Vector3(0.98, 1.16, 0.84)
	parent.add_child(lantern_light)

	# Counter wares: a gleaming floating Heart sprite and a small stack of 3D gold coins!
	heart_sprite = Sprite3D.new()
	heart_sprite.texture = HEART_TEX
	heart_sprite.hframes = 5
	heart_sprite.frame = 4
	heart_sprite.pixel_size = 0.022
	heart_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	heart_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	heart_sprite.position = Vector3(-0.56, 0.96, 0.68)
	parent.add_child(heart_sprite)
	for ci in 3:
		_cyl(parent, 0.08, 0.08, 0.032, Vector3(-0.28 + (ci % 2) * 0.13, 0.77 + (ci / 2) * 0.032, 0.69), gold, Vector3.ZERO, 10)
	var sword_sprite := Sprite3D.new()
	sword_sprite.texture = SWORD_TEX
	sword_sprite.pixel_size = 0.022
	sword_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sword_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sword_sprite.position = Vector3(0.06, 0.94, 0.68)
	parent.add_child(sword_sprite)
	_box(parent, Vector3(0.32, 0.24, 0.24), Vector3(0.32, 0.86, 0.65), wood_dark)


func _build_wheel(parent: Node3D, at: Vector3, wood: Material, iron: Material, brass: Material) -> void:
	var w := Node3D.new()
	w.position = at
	parent.add_child(w)
	# Outer rim approximated by 8 tilted segments around Z axis (wheel rolls along X).
	for i in 8:
		var a := TAU * i / 8.0
		var rx := cos(a) * 0.30
		var ry := sin(a) * 0.30
		_box(w, Vector3(0.08, 0.24, 0.09), Vector3(rx, ry, 0), iron, Vector3(0, 0, a))
	for i in 4:
		_box(w, Vector3(0.56, 0.055, 0.055), Vector3.ZERO, wood, Vector3(0, 0, PI * i / 4.0))
	_cyl(w, 0.09, 0.09, 0.11, Vector3.ZERO, brass, Vector3(PI * 0.5, 0, 0), 10)


# --- Goblin Merchant --------------------------------------------------------

func _build_goblin() -> Node3D:
	var g := Node3D.new()
	g.name = "GoblinMerchant"
	var skin := _mat(Color(0.38, 0.59, 0.22), 0.78)
	var skin_dark := _mat(Color(0.28, 0.46, 0.16), 0.82)
	var vest := _mat(Color(0.45, 0.27, 0.14), 0.88)
	var pants := _mat(Color(0.25, 0.22, 0.18), 0.9)
	var bandana := _mat(Color(0.72, 0.20, 0.18), 0.82)
	var eye := _mat(Color(0.98, 0.88, 0.28), 0.2, 0.0, Color(0.98, 0.82, 0.22), 1.4)
	var pupil := _mat(Color(0.10, 0.08, 0.06), 0.5)
	var buckle := _mat(Color(0.92, 0.74, 0.24), 0.3, 0.85)

	# Boots & legs
	_cyl(g, 0.08, 0.09, 0.18, Vector3(-0.10, 0.09, 0), pants, Vector3.ZERO, 8)
	_cyl(g, 0.08, 0.09, 0.18, Vector3(0.10, 0.09, 0), pants, Vector3.ZERO, 8)
	# Stocky vest torso + gold belt buckle
	_cyl(g, 0.18, 0.21, 0.34, Vector3(0, 0.34, 0), vest, Vector3.ZERO, 10)
	_box(g, Vector3(0.10, 0.07, 0.06), Vector3(0, 0.24, 0.19), buckle)
	# Arms
	_cyl(g, 0.06, 0.055, 0.24, Vector3(-0.23, 0.36, 0.04), skin, Vector3(-0.4, 0, 0.28), 8)
	_cyl(g, 0.06, 0.055, 0.24, Vector3(0.23, 0.36, 0.06), skin, Vector3(-0.55, 0, -0.28), 8)
	# Round goblin head
	_sphere(g, 0.21, Vector3(0, 0.66, 0.02), skin, Vector3(1.06, 0.96, 0.98))
	# Pointy goblin ears
	_cyl(g, 0.015, 0.075, 0.26, Vector3(-0.26, 0.67, -0.02), skin_dark, Vector3(0, 0, 1.18), 8)
	_cyl(g, 0.015, 0.075, 0.26, Vector3(0.26, 0.67, -0.02), skin_dark, Vector3(0, 0, -1.18), 8)
	# Prominent nose
	_sphere(g, 0.065, Vector3(0, 0.63, 0.22), skin_dark, Vector3(0.85, 0.85, 1.35))
	# Bright expressive eyes
	for ex in [-0.085, 0.085]:
		_sphere(g, 0.048, Vector3(ex, 0.69, 0.18), eye)
		_sphere(g, 0.022, Vector3(ex, 0.69, 0.22), pupil)
	# Merchant red bandana / cap
	_sphere(g, 0.22, Vector3(0, 0.72, -0.01), bandana, Vector3(1.08, 0.62, 1.05))
	_box(g, Vector3(0.10, 0.08, 0.18), Vector3(0.18, 0.70, -0.16), bandana, Vector3(-0.3, 0.4, 0.2))
	return g
