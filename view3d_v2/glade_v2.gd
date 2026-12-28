extends Node3D
## The Life Tree glade at the heart of the map (story: "The Keeper of Lanternvale").
## View3DV2 adds one of these as its child "Glade". It draws:
## - the Life Tree behind the inner shrine, its gnarled roots wrapped organically around
##   the shrine in place of the old ring of boulders (still solid in the 2D level), and a
##   wide tiered canopy whose leaves shift from silvery-grey to lush emerald with each gem
##   found, glowing softly with drifting golden-green motes once the shrine is lit;
## - forest dressing for the glade: ferns, woodland mushrooms, mossy fallen branches, a
##   great ring-patterned stump, a mossy hollow log, fireflies, northern forest backdrop,
##   and soft canopy light shafts (extras hide in Lighter graphics).
## The tree is built even without a screen, so tests can check its leaves.

const LEAF_SHADER := "res://view3d_v2/shaders/life_leaves_v2.gdshader"
## How fast the leaves move toward their new colour (per second).
const LEAF_SPEED := 0.8
## The path north to Gale Cliffs leaves the glade here, to the east of the Life Tree, so the
## hero can see it. A wall of trees fills the forest right behind the tree.
const NORTH_PATH_X := 37

var view: Node3D                    # the View3DV2 that owns this
var tree_root: Node3D               # "LifeTree"
var leaf_mat: ShaderMaterial
var canopy_light: OmniLight3D       # soft emerald-gold canopy glow when lit
var bloom_motes: CPUParticles3D     # rising/drifting motes when the tree comes back to life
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
		build_north_backdrop(a)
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
	if canopy_light:
		canopy_light.light_energy = lerpf(0.0, 1.45, bloom)
	if bloom_motes:
		var lighter := false
		var gfx := get_node_or_null(^"/root/Graphics")
		if gfx and "lighter" in gfx:
			lighter = gfx.lighter
		var want := bloom > 0.25 and not lighter
		bloom_motes.emitting = want
		bloom_motes.visible = want


# --- The Life Tree ------------------------------------------------------------------------

func bark_mat(tint := Color(0.76, 0.66, 0.56)) -> StandardMaterial3D:
	var m: StandardMaterial3D = view.tex_mat("bark_tex.png", Vector3(2.0, 3.0, 2.0), 0.94, 0.0, tint)
	return m


func _moss_mat() -> StandardMaterial3D:
	var moss := StandardMaterial3D.new()
	moss.albedo_texture = view.tex("dark_grass_tile.png")
	moss.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	moss.albedo_color = Color(0.52, 0.72, 0.42)
	moss.roughness = 0.95
	return moss


func build_tree(_a: Vector2i) -> void:
	tree_root = Node3D.new()
	tree_root.name = "LifeTree"
	add_child(tree_root)
	var bark := bark_mat()
	var dark_bark := bark_mat(Color(0.58, 0.50, 0.42))
	var moss := _moss_mat()

	# Broad gnarled ancient trunk with layered fluted buttresses at its base.
	var trunk := CylinderMesh.new()
	trunk.bottom_radius = 1.02
	trunk.top_radius = 0.58
	trunk.height = 2.65
	trunk.radial_segments = 10
	var t := MeshInstance3D.new()
	t.name = "Trunk"
	t.mesh = view.faceted(trunk)
	t.material_override = bark
	t.position = trunk_at + Vector3(0.0, 1.32, 0.0)
	t.rotation.z = 0.03
	tree_root.add_child(t)

	# Upper trunk crown split widening smoothly into the boughs
	var upper := CylinderMesh.new()
	upper.bottom_radius = 0.60
	upper.top_radius = 0.72
	upper.height = 0.65
	upper.radial_segments = 9
	var u_mesh := MeshInstance3D.new()
	u_mesh.mesh = view.faceted(upper)
	u_mesh.material_override = bark
	u_mesh.position = trunk_at + Vector3(-0.04, 2.55, -0.05)
	tree_root.add_child(u_mesh)

	# Flared twisting buttress roots gripping the earth around the trunk
	for i in 7:
		var ang := i * TAU / 7.0 + 0.25
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var flare := MeshInstance3D.new()
		var fc := CylinderMesh.new()
		fc.top_radius = 0.20
		fc.bottom_radius = 0.36
		fc.height = 1.35
		fc.radial_segments = 7
		flare.mesh = view.faceted(fc)
		flare.material_override = dark_bark if i % 2 == 0 else bark
		flare.position = trunk_at + dir * 0.82 + Vector3(0.0, 0.45, 0.0)
		flare.basis = Basis(Vector3.UP, atan2(dir.x, dir.z)) * Basis(Vector3.RIGHT, 0.62)
		tree_root.add_child(flare)

	# Soft moss cushion nestled at the south base of the trunk
	var base_moss := MeshInstance3D.new()
	var bm_cap := SphereMesh.new()
	bm_cap.radius = 0.55
	bm_cap.height = 0.28
	bm_cap.radial_segments = 8
	bm_cap.rings = 3
	base_moss.mesh = bm_cap
	base_moss.material_override = moss
	base_moss.position = trunk_at + Vector3(-0.45, 0.22, 0.68)
	tree_root.add_child(base_moss)

	# Sweeping gnarled limbs reaching wide to cradle the lower & upper canopy tiers.
	var limb := CylinderMesh.new()
	limb.bottom_radius = 0.30
	limb.top_radius = 0.12
	limb.height = 2.85
	limb.radial_segments = 7
	var limb_mesh: ArrayMesh = view.faceted(limb)
	var limb_specs := [
		[-1.0, 0.12, 1.05], [1.0, 0.12, 1.05],
		[-0.85, -0.45, 0.85], [0.85, -0.45, 0.85],
		[-0.35, -0.9, 0.65], [0.40, -0.88, 0.68],
		[0.0, 0.55, 0.82],
	]
	for spec in limb_specs:
		var l := MeshInstance3D.new()
		l.mesh = limb_mesh
		l.material_override = bark
		var out := Vector3(spec[0], 0.0, spec[1]).normalized()
		var tilt: float = spec[2]
		l.basis = Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, tilt)
		l.position = trunk_at + Vector3(0.0, 2.35, 0.0) + out * 0.95
		tree_root.add_child(l)

	# The canopy: lush tiered dome + lower spreading side boughs framed cleanly in camera view.
	leaf_mat = ShaderMaterial.new()
	leaf_mat.shader = load(LEAF_SHADER)
	leaf_mat.set_shader_parameter("leaf_tex", view.tex("leaf_cluster.png"))
	var crown: ArrayMesh = view.build_tree_cluster_mesh(2.15, 1.82)
	var spots := []
	var tints := []

	# Main broad dome crown (slightly lower & closer so the full arched silhouette shows in frame)
	var centre := trunk_at + Vector3(0.0, 3.15, -0.65)
	for i in 54:
		var u := _rng.randf() * TAU
		var r := sqrt(_rng.randf())
		var arch := (1.0 - r * r * 0.68)
		var p := centre + Vector3(
			cos(u) * r * 4.8,
			arch * 1.05 - 0.35 + _rng.randf_range(-0.22, 0.25),
			sin(u) * r * 1.95
		)
		var s := _rng.randf_range(0.84, 1.18)
		var yaw := _rng.randf_range(-0.48, 0.48)
		spots.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), p))
		tints.append(view.jitter(Color(0.95, 1.0, 0.90), 0.09))

	# Lower overhanging side boughs framing the trunk left and right, bringing leaves down into sight
	var side_boughs := [
		Vector3(-4.2, 2.55, 0.35), Vector3(-3.3, 2.72, 0.72), Vector3(-2.3, 2.85, 0.55),
		Vector3(4.2, 2.55, 0.35), Vector3(3.3, 2.72, 0.72), Vector3(2.3, 2.85, 0.55),
		Vector3(-4.8, 2.25, -0.25), Vector3(4.8, 2.25, -0.25),
		Vector3(-1.3, 3.05, 0.85), Vector3(1.3, 3.05, 0.85), Vector3(0.0, 3.25, 0.92),
	]
	for bp in side_boughs:
		var s := _rng.randf_range(0.82, 1.08)
		var yaw := _rng.randf_range(-0.42, 0.42)
		spots.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), trunk_at + bp))
		tints.append(view.jitter(Color(0.92, 1.0, 0.88), 0.08))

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

	if DisplayServer.get_name() != "headless":
		# Soft warm-emerald crown light that awakens once the shrine is lit
		canopy_light = OmniLight3D.new()
		canopy_light.name = "CanopyLight"
		canopy_light.light_color = Color(0.86, 1.0, 0.66)
		canopy_light.light_energy = 0.0
		canopy_light.omni_range = 8.5
		canopy_light.position = trunk_at + Vector3(0.0, 3.6, 0.5)
		tree_root.add_child(canopy_light)

		# Drifting golden-emerald light motes cascading through the canopy when lit
		bloom_motes = view.sparkle_particles(Color(0.92, 1.0, 0.62), 38)
		bloom_motes.name = "CanopyMotes"
		bloom_motes.lifetime = 4.2
		bloom_motes.position = trunk_at + Vector3(0.0, 3.3, 0.4)
		bloom_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bloom_motes.emission_box_extents = Vector3(4.6, 0.8, 2.2)
		bloom_motes.direction = Vector3(0.15, -0.45, 0.1)
		bloom_motes.spread = 110.0
		bloom_motes.initial_velocity_min = 0.08
		bloom_motes.initial_velocity_max = 0.28
		bloom_motes.gravity = Vector3(0.0, -0.04, 0.0)
		bloom_motes.emitting = false
		bloom_motes.visible = false
		tree_root.add_child(bloom_motes)


## The ring of boulders around the inner shrine, drawn as organic gnarled roots curving
## smoothly around the corners with branching rootlets, moss pads, and woodland fungi.
func build_roots(a: Vector2i) -> void:
	var ring := ring_rect(a)
	var door := Vector2(a.x + 0.5, ring.end.y - 0.5)
	var top := float(ring.position.y) + 0.5
	var left := float(ring.position.x) + 0.5
	var right := float(ring.end.x) - 0.5
	var bottom := float(ring.end.y) - 0.5

	# Curved waypoints beveling each corner so the roots feel ancient & organic, not boxy pipes
	var west := [
		Vector2(trunk_at.x - 0.65, top - 0.08),
		Vector2(trunk_at.x - 1.75, top + 0.05),
		Vector2(left + 0.55, top - 0.04),
		Vector2(left + 0.05, top + 0.48),
		Vector2(left - 0.08, (top + bottom) * 0.5),
		Vector2(left + 0.06, bottom - 0.48),
		Vector2(left + 0.58, bottom + 0.06),
		Vector2(door.x - 1.05, bottom - 0.02),
	]
	var east := [
		Vector2(trunk_at.x + 0.65, top - 0.08),
		Vector2(trunk_at.x + 1.75, top + 0.06),
		Vector2(right - 0.55, top - 0.04),
		Vector2(right - 0.05, top + 0.48),
		Vector2(right + 0.08, (top + bottom) * 0.5),
		Vector2(right - 0.06, bottom - 0.48),
		Vector2(right - 0.58, bottom + 0.06),
		Vector2(door.x + 1.05, bottom - 0.02),
	]
	var mat := bark_mat(Color(0.72, 0.64, 0.54))
	var mat_dark := bark_mat(Color(0.60, 0.54, 0.44))
	var moss := _moss_mat()

	for path in [west, east]:
		var total := 0.0
		for i in range(1, path.size()):
			total += (path[i] - path[i - 1]).length()
		var gone := 0.0
		for i in range(1, path.size()):
			var from: Vector2 = path[i - 1]
			var to: Vector2 = path[i]
			var seg := (to - from).length()
			var seg_dir := (to - from).normalized()
			var perp := Vector2(-seg_dir.y, seg_dir.x)
			var steps := maxi(2, ceili(seg / 0.44))
			for s in steps:
				var f0 := (float(s) + 0.5) / steps
				var along := (gone + seg * f0) / total
				var wave := sin(along * PI * 7.0) * 0.11
				var p := from.lerp(to, f0) + perp * wave
				var radius := lerpf(0.48, 0.21, along) * _rng.randf_range(0.88, 1.14)
				var arch_y := sin(along * PI * 5.5) * radius * 0.34
				_root_piece(
					Vector3(p.x, arch_y, p.y),
					seg_dir.rotated(_rng.randf_range(-0.14, 0.14)),
					radius,
					seg / steps * 1.15,
					mat
				)
				# Secondary twisted companion rootlet hugging the main root
				if _rng.randf() < 0.38:
					var side := 1.0 if _rng.randf() < 0.5 else -1.0
					var off_p := p + perp * side * radius * 0.78
					_root_piece(
						Vector3(off_p.x, -0.04, off_p.y),
						seg_dir.rotated(side * _rng.randf_range(0.18, 0.52)),
						radius * 0.54,
						0.58,
						mat_dark
					)
				# Outward-branching root spur gripping into the glade grass
				if _rng.randf() < 0.24 and along > 0.1 and along < 0.9:
					var out_dir := (p - Vector2(a.x + 0.5, a.y + 0.5)).normalized().rotated(_rng.randf_range(-0.35, 0.35))
					for k in 2:
						var sp := p + out_dir * (0.35 + k * 0.42)
						_root_piece(Vector3(sp.x, -0.08 - k * 0.05, sp.y), out_dir, radius * (0.55 - k * 0.18), 0.48, mat_dark)
				# Lush moss pillows resting on top of gnarled root arches
				if _rng.randf() < 0.36:
					var tuft := MeshInstance3D.new()
					var cap := SphereMesh.new()
					cap.radius = radius * _rng.randf_range(0.45, 0.65)
					cap.height = radius * 0.26
					cap.radial_segments = 8
					cap.rings = 3
					tuft.mesh = cap
					tuft.material_override = moss
					tuft.position = Vector3(
						p.x + _rng.randf_range(-0.12, 0.12),
						radius * 0.98 + maxf(0.0, arch_y),
						p.y + _rng.randf_range(-0.12, 0.12)
					)
					tuft.scale = Vector3(1.3, 0.8, 0.95)
					tuft.rotation.y = _rng.randf() * TAU
					add_child(tuft)
			gone += seg

	# Low roots radiating north and sideways from the Life Tree trunk into the mossy forest
	for i in 7:
		var ang := PI + 0.22 + i * 0.44
		var dir := Vector2(cos(ang), sin(ang))
		for s in 4:
			var p := Vector2(trunk_at.x, trunk_at.z) + dir * (0.95 + s * 0.48)
			_root_piece(Vector3(p.x, -0.10 - s * 0.02, p.y), dir, lerpf(0.28, 0.10, s / 3.0), 0.55, mat)

	# Small woodland mushroom clusters tucked by the outer corners of the root ring
	_mushroom_ring(Vector3(left - 0.55, 0.0, bottom + 0.35), 0.26, 3)
	_mushroom_ring(Vector3(right + 0.55, 0.0, bottom + 0.25), 0.28, 3)
	_mushroom_ring(Vector3(right + 0.45, 0.0, top + 0.6), 0.24, 2)


func _root_piece(at: Vector3, dir: Vector2, radius: float, length: float, mat: Material) -> void:
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = maxf(length + radius * 1.8, radius * 2.15)
	cap.radial_segments = 7
	cap.rings = 2
	var m := MeshInstance3D.new()
	m.mesh = cap
	m.material_override = mat
	m.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis(Vector3.RIGHT, PI * 0.5)
	m.position = at + Vector3(0.0, radius * 0.50 + sin(at.x * 2.1 + at.z * 1.6) * radius * 0.22, 0.0)
	m.scale = Vector3(1.06, 1.0, 0.78)
	add_child(m)


# --- Forest backdrop & dressing -----------------------------------------------------------

## Dense forest backdrop behind the north border of the glade so distant canyon cliffs
## stay tucked behind the woodland canopy when the glade camera frames the Life Tree.
## It runs unbroken behind the tree, with one gap for the north path on the east side.
func build_north_backdrop(a: Vector2i) -> void:
	var oak_mesh: ArrayMesh = view.build_tree_cluster_mesh(2.4, 2.15)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = view.tex("leaf_cluster.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	var spots := []
	var tints := []
	for row in 2:
		for dx in range(-12, 14, 2):
			var bx := float(a.x) + dx + (1.0 if row == 1 else 0.0) + _rng.randf_range(-0.35, 0.35)
			if absf(bx - (NORTH_PATH_X + 1.0)) < 2.2:
				continue   # keep the north path, to the east of the tree, clear
			var bz := float(a.y) - (5.4 + float(row) * 1.4) + _rng.randf_range(-0.4, 0.4)
			var s := _rng.randf_range(1.25, 1.65)
			var yaw := _rng.randf_range(-0.35, 0.35)
			spots.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(bx, 1.45 * s + float(row) * 0.35, bz)))
			tints.append(view.jitter(Color(0.58, 0.78, 0.56) if row == 1 else Color(0.68, 0.86, 0.64), 0.08))
	view.multimesh(oak_mesh, spots, tints, mat, false)


## Ferns, mushrooms and mossy accents around the edge of the glade, where the hub's open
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
			for i in _rng.randi_range(1, 3):
				var p := Vector3(x + _rng.randf_range(0.15, 0.85), 0.0, y + _rng.randf_range(0.15, 0.85))
				var s := _rng.randf_range(0.75, 1.25) * (1.28 if edge else 0.85)
				ferns.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
				fern_tints.append(view.jitter(Color(0.76, 0.98, 0.68), 0.09))
			if _rng.randf() < 0.34:
				var mp := Vector3(x + _rng.randf_range(0.2, 0.8), 0.0, y + _rng.randf_range(0.2, 0.8))
				for k in _rng.randi_range(1, 3):
					var off := Vector3(_rng.randf_range(-0.15, 0.15), 0.0, _rng.randf_range(-0.15, 0.15))
					var ms := _rng.randf_range(0.75, 1.25)
					stems.append(Transform3D(Basis().scaled(Vector3(ms, ms, ms)), mp + off + Vector3(0.0, 0.07 * ms, 0.0)))
					caps.append(Transform3D(Basis().scaled(Vector3(ms, ms * 0.62, ms)), mp + off + Vector3(0.0, 0.15 * ms, 0.0)))
					cap_tints.append([Color(0.86, 0.38, 0.24), Color(0.94, 0.82, 0.58), Color(0.78, 0.48, 0.30)][_rng.randi() % 3])
	view.multimesh(fern, ferns, fern_tints, fern_mat, false)
	var stem := CylinderMesh.new()
	stem.top_radius = 0.025
	stem.bottom_radius = 0.035
	stem.height = 0.14
	stem.radial_segments = 5
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.94, 0.90, 0.80)
	view.multimesh(stem, stems, stems.map(func(_s): return Color.WHITE), stem_mat, false)
	var cap := SphereMesh.new()
	cap.radius = 0.075
	cap.height = 0.075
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
		var hw := 0.32
		var hh := 0.38
		var v := [b * Vector3(-hw, 0.0, 0.0), b * Vector3(hw, 0.0, 0.0), b * Vector3(hw, hh, 0.0), b * Vector3(-hw, hh, 0.0)]
		st.set_uv(Vector2(0, 1)); st.add_vertex(v[0])
		st.set_uv(Vector2(1, 1)); st.add_vertex(v[1])
		st.set_uv(Vector2(1, 0)); st.add_vertex(v[2])
		st.set_uv(Vector2(0, 1)); st.add_vertex(v[0])
		st.set_uv(Vector2(1, 0)); st.add_vertex(v[2])
		st.set_uv(Vector2(0, 0)); st.add_vertex(v[3])
	st.generate_normals()
	return st.commit()


## A great mossy stump with wood rings and mushrooms, where the windmill used to stand.
func add_stump(spot: Vector3) -> void:
	var bark := bark_mat(Color(0.72, 0.62, 0.52))
	var moss := _moss_mat()
	var body := CylinderMesh.new()
	body.top_radius = 1.05
	body.bottom_radius = 1.38
	body.height = 1.0
	body.radial_segments = 10
	var m := MeshInstance3D.new()
	m.name = "GreatStump"
	m.mesh = view.faceted(body)
	m.material_override = bark
	m.position = spot + Vector3(0.0, 0.5, 0.0)
	add_child(m)
	# Concentric heartwood & sapwood rings on the cut top
	for ring_spec in [[0.98, 0.06, Color(0.76, 0.60, 0.42)], [0.68, 0.075, Color(0.66, 0.50, 0.34)], [0.34, 0.085, Color(0.56, 0.40, 0.28)]]:
		var top := CylinderMesh.new()
		top.top_radius = ring_spec[0]
		top.bottom_radius = ring_spec[0] + 0.02
		top.height = ring_spec[1]
		top.radial_segments = 10
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = ring_spec[2]
		rmat.roughness = 0.92
		var tm := MeshInstance3D.new()
		tm.mesh = view.faceted(top)
		tm.material_override = rmat
		tm.position = spot + Vector3(0.0, 1.01, 0.0)
		add_child(tm)
	# Mossy patch draping over one shoulder of the stump
	var mp := MeshInstance3D.new()
	var mc := SphereMesh.new()
	mc.radius = 0.46
	mc.height = 0.24
	mp.mesh = mc
	mp.material_override = moss
	mp.position = spot + Vector3(0.55, 0.96, 0.35)
	add_child(mp)
	for i in 6:
		var ang := i * TAU / 6.0 + 0.3
		_root_piece(spot + Vector3(cos(ang), -0.1, sin(ang)) * 1.25, Vector2(cos(ang), sin(ang)), 0.22, 0.6, bark)
	_mushroom_ring(spot + Vector3(-0.15, 1.04, -0.08), 0.48, 5)


## A fallen mossy hollow log, where the cottage used to stand on the east edge of the glade.
func add_hollow_log(spot: Vector3) -> void:
	var bark := bark_mat(Color(0.68, 0.60, 0.50))
	var moss := _moss_mat()
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.56
	log_mesh.bottom_radius = 0.62
	log_mesh.height = 2.9
	log_mesh.radial_segments = 9
	var m := MeshInstance3D.new()
	m.name = "HollowLog"
	m.mesh = view.faceted(log_mesh)
	m.material_override = bark
	m.basis = Basis(Vector3.UP, 0.35) * Basis(Vector3.FORWARD, PI * 0.5)
	m.position = spot + Vector3(0.0, 0.5, 0.0)
	add_child(m)
	var hole := CylinderMesh.new()
	hole.top_radius = 0.39
	hole.bottom_radius = 0.39
	hole.height = 0.04
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.10, 0.08, 0.06)
	for side in [-1.0, 1.0]:
		var end := MeshInstance3D.new()
		end.mesh = hole
		end.material_override = dark
		end.basis = m.basis
		end.position = spot + Vector3(0.0, 0.5, 0.0) + m.basis.y * (1.46 * side)
		add_child(end)
	# Moss blanket hugging the top of the fallen log
	for ox in [-0.45, 0.25]:
		var mp := MeshInstance3D.new()
		var mc := SphereMesh.new()
		mc.radius = 0.42
		mc.height = 0.20
		mp.mesh = mc
		mp.material_override = moss
		mp.position = spot + Vector3(ox, 0.98, 0.12)
		mp.scale = Vector3(1.3, 0.7, 0.9)
		add_child(mp)
	_mushroom_ring(spot + Vector3(-0.35, 1.02, 0.1), 0.32, 4)


func _mushroom_ring(at: Vector3, radius: float, count: int) -> void:
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.88, 0.42, 0.26)
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.95, 0.91, 0.82)
	for i in count:
		var ang := i * TAU / count + _rng.randf() * 0.4
		var p := at + Vector3(cos(ang), 0.0, sin(ang)) * radius
		var s := _rng.randf_range(0.8, 1.35)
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
		cm.radius = 0.095 * s
		cm.height = 0.095 * s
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
	grad.add_point(0.38, Color(1.0, 0.96, 0.80, 0.52))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 32
	gt.height = 4
	for i in 4:
		var q := QuadMesh.new()
		q.size = Vector2(0.85, 4.4)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_texture = gt
		mat.albedo_color = Color(1.0, 0.93, 0.72, 0.14)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_receive_shadows = true
		var shaft := MeshInstance3D.new()
		shaft.name = "LightShaft%d" % i
		shaft.mesh = q
		shaft.material_override = mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.set_meta("lighter_hide", true)
		var x: float = [-3.6, -1.6, 1.9, 3.8][i]
		shaft.position = trunk_at + Vector3(x, 2.2, 1.2 + (i % 2) * 0.8)
		shaft.rotation.z = 0.22
		add_child(shaft)


## Fireflies drifting under the Life Tree. Lighter graphics stops them, like other sparkles.
func build_fireflies() -> void:
	var flies: CPUParticles3D = view.sparkle_particles(Color(0.84, 1.0, 0.56), 34)
	flies.name = "Fireflies"
	flies.lifetime = 6.0
	flies.position = trunk_at + Vector3(0.0, 1.35, 3.0)
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(7.2, 1.0, 5.2)
	flies.direction = Vector3(0.3, 0.4, 0.1)
	flies.spread = 170.0
	flies.initial_velocity_min = 0.05
	flies.initial_velocity_max = 0.18
	flies.gravity = Vector3.ZERO
	add_child(flies)
