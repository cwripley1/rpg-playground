extends Node3D
## The Life Tree glade at the heart of the map (story: "The Keeper of Lanternvale").
## View3DV2 adds one of these as its child "Glade". It draws:
## - the Life Tree behind the inner shrine, its great roots wrapped around the shrine in
##   place of the old ring of boulders (they are still solid in the 2D level), and a wide
##   canopy whose leaves are grey while the gems are gone, greener with each gem found,
##   and glowing softly once the shrine is lit;
## - forest dressing for the glade: ferns, mushrooms, mossy logs, a great stump, fireflies
##   and soft light through the canopy (the light shafts hide in Lighter graphics).
## The tree is built even without a screen, so tests can check its leaves.

const LEAF_SHADER := "res://view3d_v2/shaders/life_leaves_v2.gdshader"
## How fast the leaves move toward their new colour (per second).
const LEAF_SPEED := 0.8

var view: Node3D                    # the View3DV2 that owns this
var tree_root: Node3D               # "LifeTree"
var leaf_mat: ShaderMaterial
var greenness := 0.0                # what the leaves show now, 0 grey to 1 green
var bloom := 0.0                    # the soft glow once the shrine is lit
var trunk_at := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


## How green the Life Tree should be for this many Spirit Gems found, and whether the
## shrine is lit: Vector2(greenness, bloom). Grey with none, a quarter greener with each,
## and fully green and glowing once all four are on their stands.
static func leaf_state(gems: int, lit: bool) -> Vector2:
	if lit:
		return Vector2(1.0, 1.0)
	return Vector2(clampf(gems / 4.0, 0.0, 1.0) * 0.9, 0.0)


## The inner shrine's ring of boulders, drawn as the Life Tree's roots instead. The ring
## is every boulder from x 26 to 33 and y 15 to 20 around the gem stands (A).
static func ring_rect(a: Vector2i) -> Rect2i:
	return Rect2i(a.x - 3, a.y - 2, 8, 6)


func _ready() -> void:
	name = "Glade"
	_rng.seed = 7717
	var a: Vector2i = view.find_cell("A")
	if a.x < 0:
		return
	trunk_at = Vector3(a.x + 0.5, 0.0, a.y - 1.75)
	build_tree(a)
	var state := leaf_state(Progress.gems.size(), _is_lit())
	greenness = state.x
	bloom = state.y
	_apply_leaves()
	if DisplayServer.get_name() != "headless":
		build_roots(a)
		build_glade_floor(a)
		build_light_shafts()
		build_fireflies()


func _is_lit() -> bool:
	var stands: Node = view.level.get_node_or_null("GemStands")
	return stands != null and stands.get("is_lit") == true


func _process(delta: float) -> void:
	var state := leaf_state(Progress.gems.size(), _is_lit())
	var k := clampf(delta * LEAF_SPEED * 2.0, 0.0, 1.0)
	greenness = move_toward(greenness, state.x, maxf(delta * LEAF_SPEED, absf(state.x - greenness) * k))
	bloom = move_toward(bloom, state.y, delta * LEAF_SPEED)
	_apply_leaves()
	var h: Node2D = view.hero()
	if h and leaf_mat:
		leaf_mat.set_shader_parameter("hero_pos", view.to_3d(h.global_position))


func _apply_leaves() -> void:
	if leaf_mat:
		leaf_mat.set_shader_parameter("greenness", greenness)
		leaf_mat.set_shader_parameter("bloom", bloom)


# --- The Life Tree ------------------------------------------------------------------------

func bark_mat(tint := Color(0.78, 0.70, 0.62)) -> StandardMaterial3D:
	var m: StandardMaterial3D = view.tex_mat("bark_tex.png", Vector3(2.0, 3.0, 2.0), 0.95, 0.0, tint)
	return m


func build_tree(a: Vector2i) -> void:
	tree_root = Node3D.new()
	tree_root.name = "LifeTree"
	add_child(tree_root)
	var bark := bark_mat()

	# A broad, slightly leaning trunk with flared buttresses at its foot.
	var trunk := CylinderMesh.new()
	trunk.bottom_radius = 0.95
	trunk.top_radius = 0.52
	trunk.height = 2.9
	trunk.radial_segments = 9
	var t := MeshInstance3D.new()
	t.name = "Trunk"
	t.mesh = view.faceted(trunk)
	t.material_override = bark
	t.position = trunk_at + Vector3(0.0, 1.45, 0.0)
	t.rotation.z = 0.04
	tree_root.add_child(t)
	for i in 5:
		var ang := PI * 0.5 + (i - 2) * 0.62
		var flare := MeshInstance3D.new()
		flare.mesh = view.box(Vector3(0.34, 1.0, 1.05))
		flare.material_override = bark
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		flare.position = trunk_at + dir * 0.78 + Vector3(0.0, 0.38, 0.0)
		flare.rotation.y = -ang
		flare.rotation.x = 0.0
		flare.rotation.z = 0.0
		flare.basis = Basis(Vector3.UP, -ang + PI * 0.5) * Basis(Vector3.RIGHT, -0.55)
		tree_root.add_child(flare)

	# Big limbs reaching out to hold the canopy.
	var limb := CylinderMesh.new()
	limb.bottom_radius = 0.32
	limb.top_radius = 0.14
	limb.height = 2.5
	limb.radial_segments = 6
	var limb_mesh: ArrayMesh = view.faceted(limb)
	for spec in [[-1.0, -0.35, 0.95], [1.0, -0.25, 0.9], [-0.4, -0.9, 0.7], [0.5, -0.85, 0.75], [0.0, 0.5, 0.65]]:
		var l := MeshInstance3D.new()
		l.mesh = limb_mesh
		l.material_override = bark
		var out := Vector3(spec[0], 0.0, spec[1]).normalized()
		var tilt: float = spec[2]
		l.basis = Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, tilt)
		l.position = trunk_at + Vector3(0.0, 2.45, 0.0) + out * 0.85
		tree_root.add_child(l)

	# The canopy: many leaf cards in a wide dome, drawn with the story's leaf shader.
	leaf_mat = ShaderMaterial.new()
	leaf_mat.shader = load(LEAF_SHADER)
	leaf_mat.set_shader_parameter("leaf_tex", view.tex("leaf_cluster.png"))
	var crown: ArrayMesh = view.build_tree_cluster_mesh(2.3, 2.0)
	var spots := []
	var tints := []
	var centre := trunk_at + Vector3(0.0, 3.35, -1.3)
	for i in 60:
		var u := _rng.randf() * TAU
		var r := sqrt(_rng.randf())
		var p := centre + Vector3(cos(u) * r * 5.0, _rng.randf_range(-0.45, 0.75) * (1.0 - r * 0.6), sin(u) * r * 1.9)
		var s := _rng.randf_range(0.85, 1.25)
		var yaw := _rng.randf_range(-0.5, 0.5)
		spots.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), p))
		tints.append(view.jitter(Color(0.95, 1.0, 0.9), 0.08))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = crown
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_color(i, tints[i])
	var canopy := MultiMeshInstance3D.new()
	canopy.name = "Canopy"
	canopy.multimesh = mm
	canopy.material_override = leaf_mat
	tree_root.add_child(canopy)


## The ring of boulders around the inner shrine, drawn as roots that run out from the
## trunk along the north side, down both sides and along the front to the door.
func build_roots(a: Vector2i) -> void:
	var ring := ring_rect(a)
	var door := Vector2(a.x + 0.5, ring.end.y - 0.5)
	var top := float(ring.position.y) + 0.5
	var left := float(ring.position.x) + 0.5
	var right := float(ring.end.x) - 0.5
	var bottom := float(ring.end.y) - 0.5
	var west := [Vector2(trunk_at.x - 0.6, top), Vector2(left, top), Vector2(left, bottom), Vector2(door.x - 0.95, bottom)]
	var east := [Vector2(trunk_at.x + 0.6, top), Vector2(right, top), Vector2(right, bottom), Vector2(door.x + 0.95, bottom)]
	var mat := bark_mat(Color(0.72, 0.66, 0.56))
	var moss := StandardMaterial3D.new()
	moss.albedo_texture = view.tex("dark_grass_tile.png")
	moss.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	moss.albedo_color = Color(0.5, 0.66, 0.4)
	moss.roughness = 0.95
	for path in [west, east]:
		var total := 0.0
		for i in range(1, path.size()):
			total += (path[i] - path[i - 1]).length()
		var gone := 0.0
		for i in range(1, path.size()):
			var from: Vector2 = path[i - 1]
			var to: Vector2 = path[i]
			var seg := (to - from).length()
			var steps := maxi(1, ceili(seg / 0.55))
			for s in steps:
				var f0 := float(s) / steps
				var p := from.lerp(to, f0 + 0.5 / steps)
				var along := (gone + seg * (f0 + 0.5 / steps)) / total
				var radius := lerpf(0.46, 0.2, along) * _rng.randf_range(0.9, 1.1)
				var wobble := Vector2(_rng.randf_range(-0.08, 0.08), _rng.randf_range(-0.08, 0.08))
				_root_piece(Vector3(p.x + wobble.x, 0.0, p.y + wobble.y), (to - from).normalized(), radius, 0.62 / steps * steps, mat)
				if _rng.randf() < 0.3:
					var tuft := MeshInstance3D.new()
					var cap := SphereMesh.new()
					cap.radius = radius * 0.45
					cap.height = radius * 0.22
					cap.radial_segments = 8
					cap.rings = 3
					tuft.mesh = cap
					tuft.material_override = moss
					tuft.position = Vector3(p.x + _rng.randf_range(-0.12, 0.12), radius * 1.2, p.y + _rng.randf_range(-0.12, 0.12))
					add_child(tuft)
			gone += seg
	# A few low roots spread north from the trunk into the grass.
	for i in 5:
		var ang := PI + 0.35 + i * 0.6
		var dir := Vector2(cos(ang), sin(ang))
		for s in 4:
			var p := Vector2(trunk_at.x, trunk_at.z) + dir * (0.9 + s * 0.45)
			_root_piece(Vector3(p.x, -0.12, p.y), dir, lerpf(0.26, 0.1, s / 3.0), 0.5, mat)


func _root_piece(at: Vector3, dir: Vector2, radius: float, length: float, mat: Material) -> void:
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = maxf(length + radius * 2.0, radius * 2.2)
	cap.radial_segments = 7
	cap.rings = 2
	var m := MeshInstance3D.new()
	m.mesh = cap
	m.material_override = mat
	m.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis(Vector3.RIGHT, PI * 0.5)
	m.position = at + Vector3(0.0, radius * 0.55 + sin(at.x * 2.3 + at.z * 1.7) * radius * 0.25, 0.0)
	m.scale = Vector3(1.0, 1.0, 0.82)
	add_child(m)


# --- Forest dressing ----------------------------------------------------------------------

## Ferns, mushrooms and mossy logs around the edge of the glade, where the hub's open
## floor meets the trees, kept off the paths.
func build_glade_floor(a: Vector2i) -> void:
	var rect: Array = view.AREAS["Shrine"]
	var fern := _fern_mesh()
	var fern_mat := StandardMaterial3D.new()
	fern_mat.albedo_texture = view.tex("pine_bough.png")
	fern_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fern_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fern_mat.alpha_scissor_threshold = 0.45
	fern_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fern_mat.vertex_color_use_as_albedo = true
	fern_mat.roughness = 0.9
	var ferns := []
	var fern_tints := []
	var stems := []
	var caps := []
	var cap_tints := []
	for y in range(rect[1] - 1, rect[3] + 2):
		for x in range(rect[0] - 1, rect[2] + 2):
			var ch: String = view.char_at(x, y)
			var edge: bool = ch == "#" and view.near_open(x, y)
			var open_edge: bool = ch == "." and _next_to(x, y, "#")
			if not edge and not open_edge:
				continue
			if absi(x - a.x) <= 1 or absi(x - a.x - 1) <= 1:
				continue                  # keep the north and south paths clear
			if view.char_at(x, y) == "." and (view.char_at(x, y - 1) == "=" or view.char_at(x, y + 1) == "="):
				continue
			for i in _rng.randi_range(1, 2):
				var p := Vector3(x + _rng.randf_range(0.15, 0.85), 0.0, y + _rng.randf_range(0.15, 0.85))
				var s := _rng.randf_range(0.7, 1.15) * (1.25 if edge else 0.8)
				ferns.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
				fern_tints.append(view.jitter(Color(0.78, 0.98, 0.7), 0.08))
			if _rng.randf() < 0.3:
				var mp := Vector3(x + _rng.randf_range(0.2, 0.8), 0.0, y + _rng.randf_range(0.2, 0.8))
				for k in _rng.randi_range(1, 3):
					var off := Vector3(_rng.randf_range(-0.14, 0.14), 0.0, _rng.randf_range(-0.14, 0.14))
					var ms := _rng.randf_range(0.7, 1.2)
					stems.append(Transform3D(Basis().scaled(Vector3(ms, ms, ms)), mp + off + Vector3(0.0, 0.07 * ms, 0.0)))
					caps.append(Transform3D(Basis().scaled(Vector3(ms, ms * 0.6, ms)), mp + off + Vector3(0.0, 0.15 * ms, 0.0)))
					cap_tints.append([Color(0.86, 0.52, 0.28), Color(0.94, 0.82, 0.6), Color(0.72, 0.46, 0.34)][_rng.randi() % 3])
	view.multimesh(fern, ferns, fern_tints, fern_mat, false)
	var stem := CylinderMesh.new()
	stem.top_radius = 0.025
	stem.bottom_radius = 0.035
	stem.height = 0.14
	stem.radial_segments = 5
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.92, 0.88, 0.78)
	view.multimesh(stem, stems, stems.map(func(_s): return Color.WHITE), stem_mat, false)
	var cap := SphereMesh.new()
	cap.radius = 0.07
	cap.height = 0.07
	cap.radial_segments = 7
	cap.rings = 3
	cap.is_hemisphere = true
	var cap_mat := StandardMaterial3D.new()
	cap_mat.vertex_color_use_as_albedo = true
	cap_mat.roughness = 0.7
	view.multimesh(cap, caps, cap_tints, cap_mat, false)


func _next_to(x: int, y: int, ch: String) -> bool:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if view.char_at(x + d.x, y + d.y) == ch:
			return true
	return false


func _fern_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for deg in [0.0, 60.0, 120.0]:
		var b := Basis(Vector3.UP, deg_to_rad(deg)) * Basis(Vector3.RIGHT, -0.35)
		var hw := 0.3
		var hh := 0.36
		var v := [b * Vector3(-hw, 0.0, 0.0), b * Vector3(hw, 0.0, 0.0), b * Vector3(hw, hh, 0.0), b * Vector3(-hw, hh, 0.0)]
		st.set_uv(Vector2(0, 1)); st.add_vertex(v[0])
		st.set_uv(Vector2(1, 1)); st.add_vertex(v[1])
		st.set_uv(Vector2(1, 0)); st.add_vertex(v[2])
		st.set_uv(Vector2(0, 1)); st.add_vertex(v[0])
		st.set_uv(Vector2(1, 0)); st.add_vertex(v[2])
		st.set_uv(Vector2(0, 0)); st.add_vertex(v[3])
	st.generate_normals()
	return st.commit()


## A great mossy stump, where the windmill used to stand beside the glade.
func add_stump(spot: Vector3) -> void:
	var bark := bark_mat(Color(0.74, 0.64, 0.54))
	var body := CylinderMesh.new()
	body.top_radius = 1.05
	body.bottom_radius = 1.35
	body.height = 1.0
	body.radial_segments = 10
	var m := MeshInstance3D.new()
	m.name = "GreatStump"
	m.mesh = view.faceted(body)
	m.material_override = bark
	m.position = spot + Vector3(0.0, 0.5, 0.0)
	add_child(m)
	var top := CylinderMesh.new()
	top.top_radius = 0.98
	top.bottom_radius = 1.0
	top.height = 0.06
	top.radial_segments = 10
	var rings := StandardMaterial3D.new()
	rings.albedo_color = Color(0.78, 0.62, 0.44)
	rings.roughness = 0.9
	var tm := MeshInstance3D.new()
	tm.mesh = view.faceted(top)
	tm.material_override = rings
	tm.position = spot + Vector3(0.0, 1.02, 0.0)
	add_child(tm)
	for i in 6:
		var ang := i * TAU / 6.0 + 0.3
		_root_piece(spot + Vector3(cos(ang), -0.1, sin(ang)) * 1.25, Vector2(cos(ang), sin(ang)), 0.22, 0.6, bark)
	_mushroom_ring(spot + Vector3(0.0, 1.02, 0.0), 0.55, 5)


## A fallen hollow log, where the cottage used to stand on the other side of the glade.
func add_hollow_log(spot: Vector3) -> void:
	var bark := bark_mat(Color(0.7, 0.62, 0.52))
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.55
	log_mesh.bottom_radius = 0.6
	log_mesh.height = 2.8
	log_mesh.radial_segments = 9
	var m := MeshInstance3D.new()
	m.name = "HollowLog"
	m.mesh = view.faceted(log_mesh)
	m.material_override = bark
	m.basis = Basis(Vector3.UP, 0.35) * Basis(Vector3.FORWARD, PI * 0.5)
	m.position = spot + Vector3(0.0, 0.5, 0.0)
	add_child(m)
	var hole := CylinderMesh.new()
	hole.top_radius = 0.38
	hole.bottom_radius = 0.38
	hole.height = 0.04
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.09, 0.07)
	var end := MeshInstance3D.new()
	end.mesh = hole
	end.material_override = dark
	end.basis = m.basis
	end.position = spot + Vector3(0.0, 0.5, 0.0) + m.basis.y * 1.41
	add_child(end)
	_mushroom_ring(spot + Vector3(-0.4, 1.0, 0.1), 0.35, 3)


func _mushroom_ring(at: Vector3, radius: float, count: int) -> void:
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.9, 0.58, 0.32)
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.94, 0.9, 0.8)
	for i in count:
		var ang := i * TAU / count + _rng.randf() * 0.4
		var p := at + Vector3(cos(ang), 0.0, sin(ang)) * radius
		var s := _rng.randf_range(0.8, 1.4)
		var stem := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.03 * s
		sm.bottom_radius = 0.04 * s
		sm.height = 0.16 * s
		stem.mesh = sm
		stem.material_override = stem_mat
		stem.position = p + Vector3(0.0, 0.08 * s, 0.0)
		add_child(stem)
		var cap := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.09 * s
		cm.height = 0.09 * s
		cm.is_hemisphere = true
		cap.mesh = cm
		cap.material_override = cap_mat
		cap.position = p + Vector3(0.0, 0.16 * s, 0.0)
		add_child(cap)


## Soft beams of light falling through the canopy. Lighter graphics hides them.
func build_light_shafts() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.75, 0.0))
	grad.set_color(1, Color(1.0, 0.95, 0.75, 0.0))
	grad.add_point(0.35, Color(1.0, 0.95, 0.78, 0.5))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 32
	gt.height = 4
	var fall := Gradient.new()
	fall.set_color(0, Color(1, 1, 1, 1))
	fall.set_color(1, Color(1, 1, 1, 0))
	for i in 4:
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 4.2)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_texture = gt
		mat.albedo_color = Color(1.0, 0.92, 0.7, 0.16)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_receive_shadows = true
		var shaft := MeshInstance3D.new()
		shaft.name = "LightShaft%d" % i
		shaft.mesh = q
		shaft.material_override = mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.set_meta("lighter_hide", true)
		var x: float = [-3.2, -1.4, 1.8, 3.4][i]
		shaft.position = trunk_at + Vector3(x, 2.2, 1.2 + (i % 2) * 0.8)
		shaft.rotation.z = 0.22
		add_child(shaft)


## Fireflies drifting under the Life Tree. Lighter graphics stops them, like other sparkles.
func build_fireflies() -> void:
	var flies: CPUParticles3D = view.sparkle_particles(Color(0.82, 1.0, 0.56), 30)
	flies.name = "Fireflies"
	flies.lifetime = 6.0
	flies.position = trunk_at + Vector3(0.0, 1.2, 3.0)
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(7.0, 0.9, 5.0)
	flies.direction = Vector3(0.3, 0.4, 0.1)
	flies.spread = 170.0
	flies.initial_velocity_min = 0.05
	flies.initial_velocity_max = 0.18
	flies.gravity = Vector3.ZERO
	add_child(flies)
