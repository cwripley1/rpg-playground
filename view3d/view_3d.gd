class_name View3D
extends Node3D
## The 2.5D view of the level. The game itself stays 2D (main.tscn: physics, saves,
## co-op and the tests are unchanged); this node draws it in 3D instead.
##
## - The world (ground, trees, rocks, fences, water) is built once from the same map
##   text as the 2D level (world/map_layout.txt). One 16-pixel tile is one 3D unit:
##   x stays x, and the 2D y becomes z.
## - Everything that moves (the hero, guards, chests, books, blockers, bombs, bursts) is a
##   Sprite2D in the 2D level; each gets an upright Sprite3D that copies it every frame
##   (view3d/sprite_mirror.gd).
## - The 2D level is still in the tree but isn't drawn: it sits on canvas layer 2, which
##   the screen leaves out. The HUD and menus are on their own canvas layers and still show.
##
## It is on only in the 2.5D test app (export feature tag "view3d") or when the game is
## started with `-- --view3d`, so the 2D app is unchanged until the switch.

const LAYOUT := "res://world/map_layout.txt"
const HIDDEN_CANVAS_LAYER := 2          # the bit the 2D level is moved to, and the screen leaves out
const RING := 7                         # rows of forest drawn past the map's edges, so the camera never sees past it
const CHUNK := 10                       # tiles per side of a chunk, so the phone only draws what the camera sees
const BLADES_PER_TILE := 26
const CAMERA_OFFSET := Vector3(0, 7.4, 6.8)

const GRASS := Color(0.40, 0.66, 0.27)
const DARK_GRASS := Color(0.27, 0.50, 0.22)
const FOREST := Color(0.22, 0.42, 0.19)
const SAND := Color(0.86, 0.76, 0.55)
const CAVE := Color(0.42, 0.37, 0.34)
const DIRT := Color(0.70, 0.55, 0.36)
const STONE := Color(0.80, 0.73, 0.60)
const GROUT := Color(0.52, 0.48, 0.42)
const ROCK := Color(0.52, 0.51, 0.54)
const WOOD := Color(0.50, 0.33, 0.20)
const BARK := Color(0.40, 0.27, 0.17)
const LEAVES := [Color(0.25, 0.52, 0.22), Color(0.31, 0.58, 0.24), Color(0.20, 0.45, 0.25), Color(0.38, 0.60, 0.22)]
const GEM_COLORS := [Color(1.0, 0.62, 0.25), Color(0.55, 1.0, 0.62), Color(0.35, 0.70, 1.0), Color(1.0, 0.32, 0.25)]
## Each area as a rectangle of tiles [left, top, right, bottom], as in tools/build_map.gd.
const AREAS := {
	"Shrine": [20, 13, 39, 28], "StoneGrove": [3, 10, 16, 30], "GaleCliffs": [18, 2, 41, 8],
	"TideLake": [44, 10, 57, 30], "EmberCaves": [18, 31, 41, 37],
}
const CLIFF := Color(0.66, 0.53, 0.40)
const CAVE_WALL := Color(0.30, 0.27, 0.29)
## Map letters that stand on a floor taken from their neighbours (chests, books, guards, blockers...).
const ON_FLOOR := "PASGTEQRUVkxy12345678pM"
## Map letters that are holes in the ground: the blockers the boots jump, and the pits.
const HOLES := "26p"

var rows: PackedStringArray
var width := 0
var height := 0
var rng := RandomNumberGenerator.new()
var level: Node2D                       # the 2D level (main.tscn) this view draws
var camera: Camera3D
var grass_material: ShaderMaterial
var foliage_material: ShaderMaterial
var mirror: Node
var crystal: Node3D
var sun: DirectionalLight3D
var env: Environment
var shrine_light: OmniLight3D
var shrine_center := Vector3.ZERO
var was_lit := false
var gem_lights: Array[StandardMaterial3D] = []
var _cull_mask_before := 0


## True when the 2.5D view should draw the level.
static func enabled() -> bool:
	return OS.has_feature("view3d") or "--view3d" in OS.get_cmdline_user_args()


func _ready() -> void:
	name = "View3D"
	# Keeps drawing while the game is paused (the wheel, the map, the win), so the shrine
	# can still light up behind the end message.
	process_mode = Node.PROCESS_MODE_ALWAYS
	level = get_parent()
	rng.seed = 2525                     # the same trees and grass every time
	rows = FileAccess.get_file_as_string(LAYOUT).strip_edges().split("\n")
	if rows.size() < 2:
		# The map text has to be packed with the app (include_filter in export_presets.cfg).
		push_error("Couldn't read %s" % LAYOUT)
	height = rows.size()
	for row in rows:
		width = maxi(width, row.length())
	foliage_material = ShaderMaterial.new()
	foliage_material.shader = load("res://view3d/foliage.gdshader")
	grass_material = ShaderMaterial.new()
	grass_material.shader = load("res://view3d/grass.gdshader")

	hide_2d_level()
	build_light()
	if DisplayServer.get_name() != "headless":
		# Without a screen (the tests) nothing is drawn, so skip the world's thousands
		# of pieces and keep the level starting as fast as in 2D.
		build_ground()
		build_trees()
		build_rocks_and_fences()
		build_grass()
		build_water()
		build_shrine()
		build_props()
		build_area_looks()
		build_particles()

	mirror = preload("res://view3d/sprite_mirror.gd").new()
	mirror.level = level
	mirror.view = self
	add_child(mirror)
	var things: Node3D = preload("res://view3d/things_3d.gd").new()
	things.name = "Things"
	things.level = level
	things.view = self
	add_child(things)

	camera = Camera3D.new()
	camera.fov = 42.0
	add_child(camera)
	update_camera(1.0)
	camera.make_current()


func _exit_tree() -> void:
	get_viewport().canvas_cull_mask = _cull_mask_before


## The 2D level keeps running but isn't drawn. Its children inherit the hidden layer;
## the HUD and menus are on canvas layers of their own, so they still show.
func hide_2d_level() -> void:
	var viewport := get_viewport()
	_cull_mask_before = viewport.canvas_cull_mask
	level.visibility_layer = 1 << (HIDDEN_CANVAS_LAYER - 1)
	viewport.set_canvas_cull_mask_bit(HIDDEN_CANVAS_LAYER - 1, false)


func hero() -> Node2D:
	return level.get_node_or_null("Player")


func to_3d(p: Vector2) -> Vector3:
	return Vector3(p.x / 16.0, 0.0, p.y / 16.0)


func _process(delta: float) -> void:
	update_camera(delta)
	var h := hero()
	if h:
		var at := to_3d(h.global_position)
		grass_material.set_shader_parameter("hero_pos", at)
		foliage_material.set_shader_parameter("hero_pos", at)
	var t := Time.get_ticks_msec() / 1000.0
	if crystal:
		crystal.position.y = 1.05 + sin(t * 1.6) * 0.08
		crystal.rotation.y = t * 0.8
	var stands := level.get_node_or_null("GemStands")
	var lit: bool = stands != null and stands.get("is_lit") == true
	for m in gem_lights:
		m.emission_energy_multiplier = lerpf(m.emission_energy_multiplier, 2.5 if lit else 0.25, clampf(delta * 3.0, 0.0, 1.0))
	if lit and not was_lit:
		light_up_shrine()
	was_lit = lit
	# Inside Ember Caves the sun fades, so the cave's own warm lights carry the scene.
	if h:
		var in_cave := area_of(floori(h.global_position.x / 16.0), floori(h.global_position.y / 16.0)) == "EmberCaves"
		var k := clampf(delta * 2.0, 0.0, 1.0)
		sun.light_energy = lerpf(sun.light_energy, 0.35 if in_cave else 1.3, k)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.16 if in_cave else 0.38, k)


## The camera floats behind and above the hero and catches up smoothly.
func update_camera(delta: float) -> void:
	var h := hero()
	if h == null:
		return
	var target := to_3d(h.global_position) + Vector3(0, 0.6, 0)
	camera.position = camera.position.lerp(target + CAMERA_OFFSET, clampf(delta * 5.0, 0.0, 1.0))
	camera.look_at(camera.position - CAMERA_OFFSET, Vector3.UP)


# --- The map ----------------------------------------------------------------------

func char_at(x: int, y: int) -> String:
	if y < 0 or y >= rows.size() or x < 0 or x >= rows[y].length():
		return "#"
	return rows[y][x]


## What the ground under a tile is made of.
func floor_of(x: int, y: int) -> String:
	var ch := char_at(x, y)
	match ch:
		".", "F": return "grass"
		":": return "dark"
		"#": return "forest"
		"s": return "sand"
		"c": return "cave"
		"=": return "dirt"
		"w": return "water"
		"f": return "stone"
	if ch in HOLES:
		return "pit"
	if ch == "o" or ch in ON_FLOOR:
		# Boulders, chests, books, guards and blockers stand on whatever is around them.
		var counts := {}
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := char_at(x + d.x, y + d.y)
			if n == "o" or n in ON_FLOOR or n == "#":
				continue
			var kind := floor_of(x + d.x, y + d.y)
			counts[kind] = counts.get(kind, 0) + 1
		if ch in "37":
			return "water"
		var best := "grass"
		var most := 0
		for kind in counts:
			if counts[kind] > most:
				best = kind
				most = counts[kind]
		return best
	return "grass"


## The area a tile is in, or near (within `margin` tiles of its edge), or "".
func area_of(x: int, y: int, margin := 0) -> String:
	for area in AREAS:
		var r: Array = AREAS[area]
		if x >= r[0] - margin and x <= r[2] + margin and y >= r[1] - margin and y <= r[3] + margin:
			return area
	return ""


## The trees around Gale Cliffs and Ember Caves are rock instead: cliffs and cave walls.
func rock_wall_kind(x: int, y: int) -> String:
	if char_at(x, y) != "#":
		return ""
	var near := area_of(x, y, 2)
	if near == "GaleCliffs" or near == "EmberCaves":
		return near
	return ""


func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))


# --- Building -------------------------------------------------------------------------

func build_light() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_opacity = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 24.0
	# Afternoon sun from the left, so shadows fall to the right where you see them,
	# and the sides facing the camera still get some light.
	sun.rotation_degrees = Vector3(-50.0, -70.0, 0.0)
	add_child(sun)

	env = Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.58, 0.86)
	sky_mat.sky_horizon_color = Color(0.92, 0.82, 0.66)
	sky_mat.ground_bottom_color = Color(0.25, 0.32, 0.20)
	sky_mat.ground_horizon_color = Color(0.70, 0.66, 0.52)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1          # only lamps, crystals and sparkles glow
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


## One MultiMesh per kind of thing and per chunk of the map, so the phone draws
## thousands of pieces in a few calls and skips the chunks the camera can't see.
func multimesh(mesh: Mesh, transforms: Array, colors: Array, material: Material, shadows := true) -> void:
	var chunks := {}
	for i in transforms.size():
		var key := chunk_of(transforms[i].origin)
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(i)
	for key in chunks:
		var list: Array = chunks[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for j in list.size():
			mm.set_instance_transform(j, transforms[list[j]])
			mm.set_instance_color(j, colors[list[j]])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func colored(roughness := 0.9) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true      # the colors above are picked as on screen
	mat.roughness = roughness
	return mat


func flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func ground(kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view3d/ground.gdshader")
	mat.set_shader_parameter("kind", kind)
	return mat


func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## A mesh with hard edges, for the low-poly look.
func faceted(mesh: PrimitiveMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.deindex()
	st.generate_normals()
	return st.commit()


func jitter(base: Color, amount: float) -> Color:
	var v := rng.randf_range(-amount, amount)
	return Color(base.r + v, base.g + v * 1.2, base.b + v * 0.6)


func build_ground() -> void:
	# kind name -> [base colour, shader kind, height]
	var kinds := {"grass": [GRASS, 0, -0.15], "dark": [DARK_GRASS, 0, -0.15], "forest": [FOREST, 0, -0.15],
		"sand": [SAND, 1, -0.16], "cave": [CAVE, 1, -0.16], "dirt": [DIRT, 1, -0.19]}
	var tiles := {}
	var tints := {}
	for k in kinds:
		tiles[k] = []
		tints[k] = []
	var grout := []
	var grout_tints := []
	var stones := []
	var stone_tints := []
	var bed := []
	var bed_tints := []
	var pit_floor := []
	var pit_tints := []
	var pit_walls := []
	var wall_tints := []
	for y in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			var kind := floor_of(x, y)
			var c := Vector3(x + 0.5, 0, y + 0.5)
			if kind == "pit":
				# A dark shaft: a deep floor and a wall on each side, so it reads as a hole.
				pit_floor.append(Transform3D(Basis(), c + Vector3(0, -1.3, 0)))
				pit_tints.append(Color(0.05, 0.04, 0.035))
				for side in [Vector3(0.47, 0, 0), Vector3(-0.47, 0, 0), Vector3(0, 0, 0.47), Vector3(0, 0, -0.47)]:
					var turn := Basis(Vector3.UP, PI / 2) if side.x != 0.0 else Basis()
					pit_walls.append(Transform3D(turn, c + side + Vector3(0, -0.6, 0)))
					wall_tints.append(Color(0.30, 0.22, 0.15) if side.z < 0.0 else Color(0.16, 0.12, 0.09))
			elif kinds.has(kind):
				tiles[kind].append(Transform3D(Basis(), c + Vector3(0, kinds[kind][2], 0)))
				tints[kind].append(jitter(kinds[kind][0], 0.025))
			elif kind == "stone":
				grout.append(Transform3D(Basis(), c + Vector3(0, -0.15, 0)))
				grout_tints.append(GROUT)
				stones.append(Transform3D(Basis(), c + Vector3(0, 0.03, 0)))
				stone_tints.append(jitter(STONE, 0.015))
			elif kind == "water":
				bed.append(Transform3D(Basis(), c + Vector3(0, -0.5, 0)))
				bed_tints.append(Color(0.30, 0.36, 0.30))
	var slab := box(Vector3(1, 0.3, 1))
	for k in kinds:
		multimesh(slab, tiles[k], tints[k], ground(kinds[k][1]), false)
	multimesh(slab, grout, grout_tints, colored(), false)
	multimesh(slab, bed, bed_tints, colored(), false)
	multimesh(box(Vector3(1.0, 0.07, 1.0)), stones, stone_tints, ground(2), false)
	multimesh(box(Vector3(1, 0.2, 1)), pit_floor, pit_tints, colored(), false)
	multimesh(box(Vector3(1.0, 1.2, 0.06)), pit_walls, wall_tints, colored(), false)


func build_trees() -> void:
	var trunks := []
	var trunk_tints := []
	var crowns := []
	var crown_tints := []
	var cones := []
	var cone_tints := []
	for y in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			if char_at(x, y) != "#":
				continue
			if is_prop_spot(x, y) or rock_wall_kind(x, y) != "" or rng.randf() < 0.18:
				continue
			var base := Vector3(x + 0.5 + rng.randf_range(-0.25, 0.25), 0, y + 0.5 + rng.randf_range(-0.25, 0.25))
			var size := rng.randf_range(0.85, 1.35)
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			trunks.append(Transform3D(turn.scaled(Vector3(size, size, size)), base + Vector3(0, 0.35 * size, 0)))
			trunk_tints.append(jitter(BARK, 0.04))
			var leaves: Color = LEAVES[rng.randi() % LEAVES.size()]
			if rng.randf() < 0.45:
				for k in 2:
					var s := size * (1.0 - k * 0.3)
					cones.append(Transform3D(turn.scaled(Vector3(s, s, s)), base + Vector3(0, size * (0.95 + k * 0.55), 0)))
					cone_tints.append(jitter(leaves.darkened(0.1), 0.03))
			else:
				crowns.append(Transform3D(turn.scaled(Vector3(size, size * 0.9, size)), base + Vector3(0, size * 1.15, 0)))
				crown_tints.append(jitter(leaves, 0.03))
				var side := turn * Vector3(0.3, 0, 0.15) * size
				crowns.append(Transform3D(turn.scaled(Vector3.ONE * size * 0.62), base + side + Vector3(0, size * 1.55, 0)))
				crown_tints.append(jitter(leaves.lightened(0.08), 0.03))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.07
	trunk.bottom_radius = 0.12
	trunk.height = 0.7
	trunk.radial_segments = 6
	trunk.rings = 1
	multimesh(faceted(trunk), trunks, trunk_tints, foliage_material)
	var crown := SphereMesh.new()
	crown.radius = 0.62
	crown.height = 1.1
	crown.radial_segments = 7
	crown.rings = 4
	multimesh(faceted(crown), crowns, crown_tints, foliage_material)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.6
	cone.height = 0.95
	cone.radial_segments = 7
	cone.rings = 1
	multimesh(faceted(cone), cones, cone_tints, foliage_material)


func build_rocks_and_fences() -> void:
	var rocks := []
	var rock_tints := []
	var posts := []
	var rails := []
	var wood_tints := []
	var rail_tints := []
	for y in height:
		for x in width:
			var ch := char_at(x, y)
			var c := Vector3(x + 0.5, 0, y + 0.5)
			if ch == "o" and not lamp_spots().has(Vector2i(x, y)):
				var s := rng.randf_range(0.85, 1.05)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.0), s))
				rocks.append(Transform3D(b, c + Vector3(0, 0.3 * s, 0)))
				rock_tints.append(jitter(ROCK, 0.05))
			elif ch == "F":
				posts.append(Transform3D(Basis(), c + Vector3(-0.45, 0.35, 0)))
				wood_tints.append(jitter(WOOD, 0.03))
				if char_at(x + 1, y) != "F":
					posts.append(Transform3D(Basis(), c + Vector3(0.45, 0.35, 0)))
					wood_tints.append(jitter(WOOD, 0.03))
				for h in [0.25, 0.5]:
					rails.append(Transform3D(Basis(), c + Vector3(0, h, 0)))
					rail_tints.append(jitter(WOOD.lightened(0.1), 0.03))
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 0.75
	rock.radial_segments = 6
	rock.rings = 3
	multimesh(faceted(rock), rocks, rock_tints, colored(0.95))
	multimesh(box(Vector3(0.12, 0.7, 0.12)), posts, wood_tints, colored())
	multimesh(box(Vector3(1.0, 0.07, 0.05)), rails, rail_tints, colored())


## Tall grass on the open grass tiles, swaying and parting for the hero (grass.gdshader).
func build_grass() -> void:
	var blade := blade_mesh()
	var blades := []
	var tints := []
	for y in height:
		for x in width:
			var kind := floor_of(x, y)
			if kind != "grass" and kind != "dark" and kind != "forest":
				continue
			var count := BLADES_PER_TILE
			if kind == "forest":
				count = 4 if near_open(x, y) else 0
			for i in count:
				var p := Vector3(x + rng.randf(), 0, y + rng.randf())
				var h := rng.randf_range(0.55, 1.15)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, h, 1))
				blades.append(Transform3D(b, p))
				tints.append(Color.WHITE * rng.randf_range(0.85, 1.1) if kind == "grass" else Color(0.72, 0.82, 0.74))
	multimesh(blade, blades, tints, grass_material, false)


func near_open(x: int, y: int) -> bool:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if char_at(x + d.x, y + d.y) != "#":
			return true
	return false


func blade_mesh() -> ArrayMesh:
	# A thin blade that narrows to a point: two quads and a tip. UV.y is the height.
	var w := 0.035
	var h := 0.34
	var points := [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(-w * 0.7, h * 0.45, 0.01),
		Vector3(w * 0.7, h * 0.45, 0.01), Vector3(-w * 0.35, h * 0.8, 0.03), Vector3(w * 0.35, h * 0.8, 0.03),
		Vector3(0.0, h, 0.06)]
	var heights := [0.0, 0.0, 0.45, 0.45, 0.8, 0.8, 1.0]
	var order := [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4, 4, 5, 6]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in order:
		st.set_uv(Vector2(0.5, heights[i]))
		st.set_normal(Vector3.UP)
		st.add_vertex(points[i])
	return st.commit()


## One sheet of water per lake or pond, with lily pads.
func build_water() -> void:
	var seen := {}
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view3d/water.gdshader")
	var pads := []
	var pad_tints := []
	for y in height:
		for x in width:
			if seen.has(Vector2i(x, y)) or floor_of(x, y) != "water":
				continue
			# Flood out to the whole body of water, and cover its bounding box.
			var lo := Vector2i(x, y)
			var hi := Vector2i(x, y)
			var todo := [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			while not todo.is_empty():
				var c: Vector2i = todo.pop_back()
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
				if rng.randf() < 0.12:
					pads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(c.x + rng.randf(), -0.08, c.y + rng.randf())))
					pad_tints.append(jitter(Color(0.30, 0.62, 0.28), 0.04))
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n: Vector2i = c + d
					if not seen.has(n) and floor_of(n.x, n.y) == "water":
						seen[n] = true
						todo.append(n)
			var plane := PlaneMesh.new()
			plane.size = Vector2(hi.x - lo.x + 1, hi.y - lo.y + 1)
			plane.subdivide_width = (hi.x - lo.x + 1) * 2
			plane.subdivide_depth = (hi.y - lo.y + 1) * 2
			var water := MeshInstance3D.new()
			water.mesh = plane
			water.material_override = mat
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			water.position = Vector3((lo.x + hi.x + 1) / 2.0, -0.12, (lo.y + hi.y + 1) / 2.0)
			add_child(water)
	var pad := CylinderMesh.new()
	pad.top_radius = 0.16
	pad.bottom_radius = 0.16
	pad.height = 0.02
	pad.radial_segments = 8
	multimesh(pad, pads, pad_tints, colored(), false)


func find_cell(ch: String) -> Vector2i:
	for y in height:
		var x := rows[y].find(ch)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


## The inner shrine: a round stepped platform with four gem stands around a floating
## crystal. The gems glow once the shrine is lit with all four.
func build_shrine() -> void:
	var cell := find_cell("A")
	if cell.x < 0:
		return
	var center := Vector3(cell.x + 0.5, 0, cell.y + 0.5)
	var stone := flat(STONE.darkened(0.05))
	stone.roughness = 0.8
	for step in 3:
		var disc := CylinderMesh.new()
		disc.top_radius = 1.6 - step * 0.45
		disc.bottom_radius = disc.top_radius + 0.05
		disc.height = 0.14
		disc.radial_segments = 12
		var m := MeshInstance3D.new()
		m.mesh = faceted(disc)
		m.material_override = stone
		m.position = center + Vector3(0, 0.1 + step * 0.14, 0)
		add_child(m)
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.13
	pillar.bottom_radius = 0.17
	pillar.height = 0.7
	pillar.radial_segments = 6
	var pillar_mesh := faceted(pillar)
	for i in 4:
		var angle := PI / 4 + i * PI / 2
		var spot := center + Vector3(cos(angle), 0, sin(angle)) * 1.25
		var p := MeshInstance3D.new()
		p.mesh = pillar_mesh
		p.material_override = stone
		p.position = spot + Vector3(0, 0.35, 0)
		add_child(p)
		var gem := MeshInstance3D.new()
		var g := SphereMesh.new()
		g.radius = 0.11
		g.height = 0.26
		g.radial_segments = 4
		g.rings = 2
		gem.mesh = faceted(g)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = GEM_COLORS[i].darkened(0.55)
		gm.emission_enabled = true
		gm.emission = GEM_COLORS[i]
		gm.emission_energy_multiplier = 0.25
		gem.material_override = gm
		gem_lights.append(gm)
		gem.position = spot + Vector3(0, 0.84, 0)
		add_child(gem)
	crystal = MeshInstance3D.new()
	var shard := SphereMesh.new()
	shard.radius = 0.22
	shard.height = 0.75
	shard.radial_segments = 5
	shard.rings = 2
	crystal.mesh = faceted(shard)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(1.0, 0.86, 0.5)
	cm.emission_enabled = true
	cm.emission = Color(1.0, 0.78, 0.36)
	cm.emission_energy_multiplier = 1.6
	crystal.material_override = cm
	var holder := Node3D.new()
	holder.position = center
	add_child(holder)
	holder.add_child(crystal)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.8, 0.45)
	glow.light_energy = 1.2
	glow.omni_range = 4.5
	glow.position = center + Vector3(0, 1.2, 0)
	add_child(glow)
	shrine_light = glow
	shrine_center = center
	var sparkles := sparkle_particles(Color(1.0, 0.85, 0.45), 28)
	sparkles.position = center + Vector3(0, 0.5, 0)
	sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkles.emission_sphere_radius = 1.0
	sparkles.direction = Vector3.UP
	sparkles.initial_velocity_min = 0.2
	sparkles.initial_velocity_max = 0.6
	sparkles.gravity = Vector3.ZERO
	add_child(sparkles)


func sparkle_particles(color: Color, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.5
	var dot := SphereMesh.new()
	dot.radius = 0.025
	dot.height = 0.05
	dot.radial_segments = 4
	dot.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color * 2.5            # brighter than white, so the glow picks it up
	dot.material = mat
	p.mesh = dot
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.2, 1))
	fade.add_point(Vector2(1, 0))
	p.scale_amount_curve = fade
	return p


# --- Props: only on tiles the hero can't walk on, so the 2D walls still match -----------

## The boulders at the corners of the shrine yard become lamp posts.
func lamp_spots() -> Array[Vector2i]:
	var a := find_cell("A")
	var spots: Array[Vector2i] = []
	if a.x < 0:
		return spots
	for spot in [Vector2i(a.x - 6, a.y - 2), Vector2i(a.x + 7, a.y - 2), Vector2i(a.x - 6, a.y + 9), Vector2i(a.x + 7, a.y + 9)]:
		if char_at(spot.x, spot.y) == "o":
			spots.append(spot)
	return spots


## A windmill and a cottage stand in the strips of forest beside the shrine.
const WINDMILL_AT := Vector2(18.5, 16.0)
const COTTAGE_AT := Vector2(42.0, 16.5)


func is_prop_spot(x: int, y: int) -> bool:
	for at in [WINDMILL_AT, COTTAGE_AT]:
		if absf(x + 0.5 - at.x) < 1.6 and absf(y + 0.5 - at.y) < 1.6:
			return true
	return false


func build_props() -> void:
	for spot in lamp_spots():
		add_lamp(Vector3(spot.x + 0.5, 0, spot.y + 0.5))
	if char_at(int(WINDMILL_AT.x), int(WINDMILL_AT.y)) == "#":
		add_windmill(Vector3(WINDMILL_AT.x, 0, WINDMILL_AT.y))
	if char_at(int(COTTAGE_AT.x), int(COTTAGE_AT.y)) == "#":
		add_cottage(Vector3(COTTAGE_AT.x, 0, COTTAGE_AT.y))


func add_lamp(spot: Vector3) -> void:
	var dark := flat(Color(0.18, 0.16, 0.15))
	dark.metallic = 0.5
	dark.roughness = 0.5
	var pole := MeshInstance3D.new()
	pole.mesh = box(Vector3(0.08, 1.6, 0.08))
	pole.material_override = dark
	pole.position = spot + Vector3(0, 0.8, 0)
	add_child(pole)
	var arm := MeshInstance3D.new()
	arm.mesh = box(Vector3(0.35, 0.05, 0.05))
	arm.material_override = dark
	arm.position = spot + Vector3(0.15, 1.58, 0)
	add_child(arm)
	var bulb := MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = 0.09
	b.height = 0.18
	bulb.mesh = b
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(1.0, 0.9, 0.6)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.8, 0.45)
	lit.emission_energy_multiplier = 3.0
	bulb.material_override = lit
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.position = spot + Vector3(0.3, 1.46, 0)
	add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.45)
	light.light_energy = 1.1
	light.omni_range = 2.6
	light.position = bulb.position
	add_child(light)
	var base := MeshInstance3D.new()
	var foot := CylinderMesh.new()
	foot.top_radius = 0.16
	foot.bottom_radius = 0.22
	foot.height = 0.2
	foot.radial_segments = 6
	base.mesh = faceted(foot)
	base.material_override = flat(ROCK)
	base.position = spot + Vector3(0, 0.1, 0)
	add_child(base)


var windmill_blades: Node3D


func add_windmill(spot: Vector3) -> void:
	var tower := CylinderMesh.new()
	tower.top_radius = 0.45
	tower.bottom_radius = 0.7
	tower.height = 2.2
	tower.radial_segments = 8
	var t := MeshInstance3D.new()
	t.mesh = faceted(tower)
	t.material_override = flat(Color(0.93, 0.88, 0.78))
	t.position = spot + Vector3(0, 1.1, 0)
	add_child(t)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 0.6
	cap.height = 0.7
	cap.radial_segments = 8
	var c := MeshInstance3D.new()
	c.mesh = faceted(cap)
	c.material_override = flat(Color(0.72, 0.32, 0.22))
	c.position = spot + Vector3(0, 2.55, 0)
	add_child(c)
	windmill_blades = Node3D.new()
	windmill_blades.position = spot + Vector3(0, 1.9, 0.62)
	add_child(windmill_blades)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI / 2
		windmill_blades.add_child(arm)
		var beam := MeshInstance3D.new()
		beam.mesh = box(Vector3(0.06, 1.3, 0.05))
		beam.material_override = flat(WOOD)
		beam.position.y = 0.65
		arm.add_child(beam)
		var cloth := MeshInstance3D.new()
		cloth.mesh = box(Vector3(0.26, 0.9, 0.02))
		cloth.material_override = flat(Color(0.96, 0.93, 0.86))
		cloth.position = Vector3(0.16, 0.8, -0.02)
		arm.add_child(cloth)
	var spin := create_tween().set_loops()
	spin.tween_property(windmill_blades, "rotation:z", -TAU, 7.0).from(0.0)


func add_cottage(spot: Vector3) -> void:
	var body := MeshInstance3D.new()
	body.mesh = box(Vector3(2.2, 1.1, 1.8))
	body.material_override = flat(Color(0.92, 0.84, 0.70))
	body.position = spot + Vector3(0, 0.55, 0)
	add_child(body)
	var prism := PrismMesh.new()
	prism.size = Vector3(2.5, 0.9, 2.1)
	var top := MeshInstance3D.new()
	top.mesh = prism
	top.material_override = flat(Color(0.56, 0.30, 0.24))
	top.position = spot + Vector3(0, 1.55, 0)
	top.rotation_degrees.y = 90
	add_child(top)
	var door := MeshInstance3D.new()
	door.mesh = box(Vector3(0.4, 0.7, 0.04))
	door.material_override = flat(WOOD)
	door.position = spot + Vector3(-0.5, 0.35, 0.91)
	add_child(door)
	var window := MeshInstance3D.new()
	window.mesh = box(Vector3(0.35, 0.3, 0.04))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.85, 0.5)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.75, 0.4)
	glass.emission_energy_multiplier = 1.6
	window.material_override = glass
	window.position = spot + Vector3(0.4, 0.6, 0.91)
	add_child(window)


## Fireflies drifting over the meadows.
func build_particles() -> void:
	for area in [Vector3(30, 0.7, 20), Vector3(10, 0.7, 20), Vector3(51, 0.7, 20)]:
		var flies := sparkle_particles(Color(0.85, 1.0, 0.5), 24)
		flies.lifetime = 5.0
		flies.position = area
		flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		flies.emission_box_extents = Vector3(8, 0.5, 8)
		flies.direction = Vector3(1, 0.3, 0)
		flies.spread = 180.0
		flies.initial_velocity_min = 0.05
		flies.initial_velocity_max = 0.25
		flies.gravity = Vector3.ZERO
		add_child(flies)


# --- Each area's own look ----------------------------------------------------------------

func build_area_looks() -> void:
	build_rock_walls()
	build_flowers()
	build_reeds()
	build_standing_stones()
	build_cave_lights()


## Tall lumps of rock in place of the trees around Gale Cliffs (sandy cliffs) and Ember
## Caves (dark cave walls). They fade in front of the hero like the trees.
func build_rock_walls() -> void:
	var rocks := []
	var tints := []
	for y in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			var kind := rock_wall_kind(x, y)
			if kind == "":
				continue
			var tall := rng.randf_range(1.2, 2.3) if kind == "GaleCliffs" else rng.randf_range(1.5, 2.6)
			var wide := rng.randf_range(0.95, 1.25)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(wide, tall, wide))
			rocks.append(Transform3D(b, Vector3(x + 0.5 + rng.randf_range(-0.15, 0.15), tall * 0.38, y + 0.5 + rng.randf_range(-0.15, 0.15))))
			tints.append(jitter(CLIFF if kind == "GaleCliffs" else CAVE_WALL, 0.05))
	var lump := SphereMesh.new()
	lump.radius = 0.62
	lump.height = 1.0
	lump.radial_segments = 6
	lump.rings = 3
	multimesh(faceted(lump), rocks, tints, foliage_material)


## Little flowers in the meadow of Stone Grove and the grass around the shrine. They are
## low, so walking through them is fine.
func build_flowers() -> void:
	var heads := []
	var tints := []
	var colors := [Color(1.0, 0.92, 0.45), Color(1.0, 0.55, 0.62), Color(0.75, 0.6, 1.0), Color(1.0, 1.0, 0.95)]
	for y in height:
		for x in width:
			if char_at(x, y) != "." or rng.randf() > 0.35:
				continue
			for i in rng.randi_range(1, 3):
				heads.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), Vector3(x + rng.randf(), rng.randf_range(0.12, 0.22), y + rng.randf())))
				tints.append(colors[rng.randi() % colors.size()])
	var head := SphereMesh.new()
	head.radius = 0.045
	head.height = 0.07
	head.radial_segments = 5
	head.rings = 2
	multimesh(head, heads, tints, colored(0.7), false)


## Reeds along the water of Tide Lake.
func build_reeds() -> void:
	var reeds := []
	var tints := []
	for y in height:
		for x in width:
			if floor_of(x, y) == "water" or char_at(x, y) == "#":
				continue
			var by_water := false
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if floor_of(x + d.x, y + d.y) == "water":
					by_water = true
			if not by_water:
				continue
			for i in 3:
				var h := rng.randf_range(0.5, 0.9)
				var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15)) * Basis(Vector3.FORWARD, rng.randf_range(-0.15, 0.15))
				reeds.append(Transform3D(tilt.scaled(Vector3(1, h, 1)), Vector3(x + rng.randf(), h * 0.3, y + rng.randf())))
				tints.append(jitter(Color(0.42, 0.55, 0.25), 0.05))
	var reed := CylinderMesh.new()
	reed.top_radius = 0.008
	reed.bottom_radius = 0.025
	reed.height = 0.6
	reed.radial_segments = 4
	reed.rings = 1
	multimesh(reed, reeds, tints, colored(), false)


## A ring of old standing stones in the forest beside Stone Grove's meadow.
func build_standing_stones() -> void:
	var stones := []
	var tints := []
	var r: Array = AREAS["StoneGrove"]
	for y in range(r[1] - 2, r[3] + 3):
		for x in range(r[0] - 2, r[2] + 3):
			if char_at(x, y) != "#" or not near_open(x, y) or rng.randf() > 0.22:
				continue
			var h := rng.randf_range(0.9, 1.5)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.38, h, 0.28))
			stones.append(Transform3D(b, Vector3(x + 0.5, h * 0.5, y + 0.5)))
			tints.append(jitter(Color(0.58, 0.58, 0.55), 0.04))
	multimesh(faceted(box(Vector3(1, 1, 1))), stones, tints, foliage_material)


## Ember Caves glows: warm crystals in the walls, a few lights, and embers in the air.
func build_cave_lights() -> void:
	var r: Array = AREAS["EmberCaves"]
	var spots := []
	for y in range(r[1] - 1, r[3] + 2):
		for x in range(r[0] - 1, r[2] + 2):
			if rock_wall_kind(x, y) == "EmberCaves" and near_open(x, y):
				spots.append(Vector2i(x, y))
	spots.shuffle()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.45, 0.15)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.42, 0.12)
	glow.emission_energy_multiplier = 3.0
	var shard := SphereMesh.new()
	shard.radius = 0.2
	shard.height = 0.6
	shard.radial_segments = 4
	shard.rings = 2
	var mesh := faceted(shard)
	for i in mini(spots.size(), 14):
		var c: Vector2i = spots[i]
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = glow
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(c.x + 0.5, rng.randf_range(0.5, 1.1), c.y + 0.5)
		m.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		add_child(m)
		if i < 5:                       # only a few real lights, so phones stay smooth
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.5, 0.2)
			light.light_energy = 1.6
			light.omni_range = 4.0
			light.position = m.position + Vector3(0, 0.3, 0)
			add_child(light)
	var embers := sparkle_particles(Color(1.0, 0.5, 0.2), 30)
	embers.lifetime = 4.0
	embers.position = Vector3((r[0] + r[2]) / 2.0 + 0.5, 0.3, (r[1] + r[3]) / 2.0 + 0.5)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3((r[2] - r[0]) / 2.0, 0.2, (r[3] - r[1]) / 2.0)
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.initial_velocity_min = 0.2
	embers.initial_velocity_max = 0.5
	embers.gravity = Vector3.ZERO
	add_child(embers)


## All four gems are home: the shrine lights up with a column of light and a shower of sparks.
func light_up_shrine() -> void:
	if crystal == null:
		return
	var m: StandardMaterial3D = crystal.material_override
	var t := create_tween().set_parallel()
	t.tween_property(m, "emission_energy_multiplier", 5.0, 1.0)
	t.tween_property(shrine_light, "light_energy", 4.0, 1.0)
	t.tween_property(shrine_light, "omni_range", 9.0, 1.0)
	var beam := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.9
	c.height = 12.0
	beam.mesh = c
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.85, 0.5, 0.0)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = shrine_center + Vector3(0, 6.0, 0)
	add_child(beam)
	t.tween_property(bm, "albedo_color:a", 0.35, 1.2)
	var shower := sparkle_particles(Color(1.0, 0.85, 0.45), 90)
	shower.position = shrine_center + Vector3(0, 1.0, 0)
	shower.lifetime = 2.0
	shower.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	shower.emission_sphere_radius = 1.2
	shower.direction = Vector3.UP
	shower.spread = 50.0
	shower.initial_velocity_min = 1.5
	shower.initial_velocity_max = 3.5
	shower.gravity = Vector3(0, -1.0, 0)
	add_child(shower)

