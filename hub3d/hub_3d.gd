extends Node3D
## A test of the shrine hub in 2.5D: the world is built in 3D from the same map text as
## the 2D game (world/map_layout.txt), seen from a tilted camera, with a sun that casts
## shadows, glow on bright things, tall grass that sways and parts for the hero, and a
## few props and particles. The hero is still the 2D sprite, standing up.
## One tile of the 2D map is one unit here: x is the column, z is the row.

const LAYOUT := "res://world/map_layout.txt"
## The part of the map that is built: the shrine hub with its paths (columns and rows).
const LEFT := 17
const TOP := 9
const RIGHT := 42
const BOTTOM := 30
const RING := 5                 # extra rows of forest drawn around it, so the edges look full
const BLADES_PER_TILE := 36

const GRASS := Color(0.40, 0.66, 0.27)
const DARK_GRASS := Color(0.24, 0.46, 0.20)
const DIRT := Color(0.70, 0.55, 0.36)
const STONE := Color(0.80, 0.73, 0.60)
const GROUT := Color(0.52, 0.48, 0.42)
const ROCK := Color(0.52, 0.51, 0.54)
const WOOD := Color(0.50, 0.33, 0.20)
const BARK := Color(0.40, 0.27, 0.17)
const LEAVES := [Color(0.25, 0.52, 0.22), Color(0.31, 0.58, 0.24), Color(0.20, 0.45, 0.25), Color(0.38, 0.60, 0.22)]
const GEM_COLORS := [Color(1.0, 0.62, 0.25), Color(0.55, 1.0, 0.62), Color(0.35, 0.70, 1.0), Color(1.0, 0.32, 0.25)]

var rows: PackedStringArray
var rng := RandomNumberGenerator.new()
var hero: CharacterBody3D
var camera: Camera3D
var grass_material: ShaderMaterial
var foliage_material: ShaderMaterial
var windmill_blades: Node3D
var crystals: Array[Node3D] = []
var walls: StaticBody3D
var hud: CanvasLayer


func _ready() -> void:
	rng.seed = 2525             # the same trees and grass every time
	rows = FileAccess.get_file_as_string(LAYOUT).strip_edges().split("\n")
	if rows.size() < BOTTOM + 1:
		# The map text has to be packed with the app (include_filter in export_presets.cfg).
		push_error("Couldn't read %s" % LAYOUT)
	foliage_material = ShaderMaterial.new()
	foliage_material.shader = load("res://hub3d/foliage.gdshader")
	walls = StaticBody3D.new()
	walls.name = "Walls"
	walls.collision_layer = 1
	add_child(walls)
	build_light()
	build_ground()
	build_trees()
	build_rocks_and_fences()
	build_grass()
	build_water()
	build_shrine()
	build_props()
	build_blockers()
	build_particles()
	add_edge_walls()

	for id in [Items.SWORD, &"boots"]:
		if not Progress.has_item(id):
			Progress.give_item(id)
	hero = preload("res://hub3d/hero_3d.gd").new()
	hero.name = "Hero"
	add_child(hero)
	hero.position = cell_center(find_cell("P"))

	camera = Camera3D.new()
	camera.fov = 42.0
	add_child(camera)
	update_camera(1.0)
	camera.make_current()

	hud = preload("res://hud/hud.tscn").instantiate()
	add_child(hud)
	hud.player = hero
	hud.show_health(hero.health, hero.max_health)
	hud.show_books(-1, -1)
	hero.items_changed.connect(hud.show_items)
	hud.show_items()
	hud.get_node("MapButton").hide()        # the map screen draws the 2D map
	hud.get_node("Settings/Panel/Box/PlayTogether").hide()
	hud.show_note("2.5D test of the shrine hub")
	var music := AudioStreamPlayer.new()
	music.stream = load("res://art/theme_plain.ogg")
	music.volume_db = -10.0
	music.autoplay = true
	add_child(music)


func _process(delta: float) -> void:
	update_camera(delta)
	grass_material.set_shader_parameter("hero_pos", hero.global_position)
	foliage_material.set_shader_parameter("hero_pos", hero.global_position)
	if windmill_blades:
		windmill_blades.rotate_object_local(Vector3.FORWARD, delta * 0.9)
	var t := Time.get_ticks_msec() / 1000.0
	for i in crystals.size():
		crystals[i].position.y = 1.05 + sin(t * 1.6 + i * 1.3) * 0.08
		crystals[i].rotation.y = t * 0.8 + i


## The camera floats behind and above the hero and catches up smoothly.
func update_camera(delta: float) -> void:
	var target := hero.global_position + Vector3(0, 0.6, 0)
	var wanted := target + Vector3(0, 7.4, 6.8)
	camera.position = camera.position.lerp(wanted, clampf(delta * 5.0, 0.0, 1.0))
	camera.look_at(camera.position - Vector3(0, 7.4, 6.8), Vector3.UP)


# --- The map --------------------------------------------------------------------

func char_at(x: int, y: int) -> String:
	if x < LEFT or x > RIGHT or y < TOP or y > BOTTOM:
		return "#"
	if y >= rows.size() or x >= rows[y].length():
		return "."
	return rows[y][x]


func find_cell(ch: String) -> Vector2i:
	for y in range(TOP, mini(BOTTOM + 1, rows.size())):
		var x := rows[y].find(ch, LEFT)
		if x >= 0 and x <= RIGHT:
			return Vector2i(x, y)
	return Vector2i((LEFT + RIGHT) / 2, (TOP + BOTTOM) / 2)


func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0, cell.y + 0.5)


## What the ground under a tile is made of: grass, dark, dirt, stone or water.
func floor_of(x: int, y: int) -> String:
	var ch := char_at(x, y)
	match ch:
		".", "x", "F": return "grass"
		":", "#": return "dark"
		"=", "1", "2": return "dirt"
		"w", "3": return "water"
		"f", "P", "A", "4": return "stone"
		"o":
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if char_at(x + d.x, y + d.y) in ["f", "P", "A", "4"]:
					return "stone"
			return "grass"
	return "grass"


func is_solid(ch: String) -> bool:
	return ch in ["#", "o", "w", "3", "F", "4", "1"]


# --- Building ---------------------------------------------------------------------

func build_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_opacity = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 26.0
	# Afternoon sun from the left, so shadows fall to the right where you see them,
	# and the sides facing the camera still get some light.
	sun.rotation_degrees = Vector3(-50.0, -70.0, 0.0)
	add_child(sun)

	var env := Environment.new()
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


## One MultiMesh per kind of thing, so the phone draws hundreds of tiles in a few calls.
func multimesh(mesh: Mesh, transforms: Array, colors: Array, material: Material, shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func colored(roughness := 0.9, emission := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true      # the colors above are picked as on screen
	mat.roughness = roughness
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = emission
	return mat


func ground(kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://hub3d/ground.gdshader")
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
	var tiles := {"grass": [], "dark": [], "dirt": [], "stone": [], "grout": [], "bed": []}
	var tints := {"grass": [], "dark": [], "dirt": [], "stone": [], "grout": [], "bed": []}
	for y in range(TOP - RING, BOTTOM + RING + 1):
		for x in range(LEFT - RING, RIGHT + RING + 1):
			var kind := floor_of(x, y)
			var c := Vector3(x + 0.5, 0, y + 0.5)
			match kind:
				"grass":
					tiles.grass.append(Transform3D(Basis(), c + Vector3(0, -0.15, 0)))
					tints.grass.append(jitter(GRASS, 0.025))
				"dark":
					tiles.dark.append(Transform3D(Basis(), c + Vector3(0, -0.15, 0)))
					tints.dark.append(jitter(DARK_GRASS, 0.025))
				"dirt":
					tiles.dirt.append(Transform3D(Basis(), c + Vector3(0, -0.19, 0)))
					tints.dirt.append(jitter(DIRT, 0.03))
				"stone":
					# A dark bed with a slightly smaller paving stone on top, so the gaps show.
					tiles.grout.append(Transform3D(Basis(), c + Vector3(0, -0.15, 0)))
					tints.grout.append(GROUT)
					tiles.stone.append(Transform3D(Basis(), c + Vector3(0, 0.03, 0)))
					tints.stone.append(jitter(STONE, 0.015))
				"water":
					tiles.bed.append(Transform3D(Basis(), c + Vector3(0, -0.5, 0)))
					tints.bed.append(Color(0.30, 0.36, 0.30))
	var slab := box(Vector3(1, 0.3, 1))
	multimesh(slab, tiles.grass, tints.grass, ground(0), false)
	multimesh(slab, tiles.dark, tints.dark, ground(0), false)
	multimesh(slab, tiles.dirt, tints.dirt, ground(1), false)
	multimesh(slab, tiles.grout, tints.grout, colored(), false)
	multimesh(slab, tiles.bed, tints.bed, colored(), false)
	multimesh(box(Vector3(1.0, 0.07, 1.0)), tiles.stone, tints.stone, ground(2), false)
	# Little pebbles along the dirt paths.
	var pebbles := []
	var pebble_tints := []
	for t: Transform3D in tiles.dirt:
		for i in 3:
			var p := t.origin + Vector3(rng.randf_range(-0.45, 0.45), 0.17, rng.randf_range(-0.45, 0.45))
			pebbles.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.5, 1.2)), p))
			pebble_tints.append(jitter(Color(0.62, 0.56, 0.48), 0.06))
	var pebble := SphereMesh.new()
	pebble.radius = 0.05
	pebble.height = 0.06
	pebble.radial_segments = 5
	pebble.rings = 2
	multimesh(faceted(pebble), pebbles, pebble_tints, colored(), false)


func build_trees() -> void:
	var trunks := []
	var trunk_tints := []
	var crowns := []
	var crown_tints := []
	var cones := []
	var cone_tints := []
	for y in range(TOP - RING, BOTTOM + RING + 1):
		for x in range(LEFT - RING, RIGHT + RING + 1):
			if char_at(x, y) != "#":
				continue
			# Trees near the paths stand on their own tile; deeper in, they thin out a little.
			if rng.randf() < 0.18:
				continue
			var base := Vector3(x + 0.5 + rng.randf_range(-0.25, 0.25), 0, y + 0.5 + rng.randf_range(-0.25, 0.25))
			var size := rng.randf_range(0.85, 1.35)
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			trunks.append(Transform3D(turn.scaled(Vector3(size, size, size)), base + Vector3(0, 0.35 * size, 0)))
			trunk_tints.append(jitter(BARK, 0.04))
			var leaves: Color = LEAVES[rng.randi() % LEAVES.size()]
			if rng.randf() < 0.45:
				# A pine: two cones, one above the other.
				for k in 2:
					var s := size * (1.0 - k * 0.3)
					cones.append(Transform3D(turn.scaled(Vector3(s, s, s)), base + Vector3(0, size * (0.95 + k * 0.55), 0)))
					cone_tints.append(jitter(leaves.darkened(0.1), 0.03))
			else:
				# A round tree: a big lumpy crown and a smaller one beside it.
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
	for y in range(TOP, BOTTOM + 1):
		for x in range(LEFT, RIGHT + 1):
			var ch := char_at(x, y)
			var c := Vector3(x + 0.5, 0, y + 0.5)
			if ch == "o":
				# Shrine walls are rows of boulders; each one a lumpy rock.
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
	# One box per run of solid tiles in a row, for the walls the hero bumps into.
	for y in range(TOP, BOTTOM + 1):
		var x := LEFT
		while x <= RIGHT:
			if is_solid(char_at(x, y)):
				var start := x
				while x <= RIGHT and is_solid(char_at(x, y)):
					x += 1
				add_wall(Vector3(start, 0, y), Vector3(x - start, 1.5, 1))
			else:
				x += 1


func add_wall(corner: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = corner + size / 2
	walls.add_child(shape)


func add_edge_walls() -> void:
	add_wall(Vector3(LEFT - 1, 0, TOP - 1), Vector3(RIGHT - LEFT + 3, 1.5, 1))
	add_wall(Vector3(LEFT - 1, 0, BOTTOM + 1), Vector3(RIGHT - LEFT + 3, 1.5, 1))
	add_wall(Vector3(LEFT - 1, 0, TOP), Vector3(1, 1.5, BOTTOM - TOP + 1))
	add_wall(Vector3(RIGHT + 1, 0, TOP), Vector3(1, 1.5, BOTTOM - TOP + 1))


## Tall grass on the open grass tiles: thousands of blades in one MultiMesh, with the
## sway and the parting done on the graphics chip (grass.gdshader).
func build_grass() -> void:
	var blade := blade_mesh()
	var blades := []
	var tints := []
	for y in range(TOP - 1, BOTTOM + 2):
		for x in range(LEFT - 1, RIGHT + 2):
			var kind := floor_of(x, y)
			if kind != "grass" and kind != "dark":
				continue
			var ch := char_at(x, y)
			var count := BLADES_PER_TILE if ch == "." or ch == "x" else BLADES_PER_TILE / 3
			for i in count:
				var p := Vector3(x + rng.randf(), 0, y + rng.randf())
				var h := rng.randf_range(0.55, 1.15)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, h, 1))
				blades.append(Transform3D(b, p))
				tints.append(Color.WHITE * rng.randf_range(0.85, 1.1) if kind == "grass" else Color(0.7, 0.8, 0.75))
	grass_material = ShaderMaterial.new()
	grass_material.shader = load("res://hub3d/grass.gdshader")
	var node := multimesh(blade, blades, tints, grass_material, false)
	node.name = "Grass"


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


func build_water() -> void:
	var cells := []
	for y in range(TOP, BOTTOM + 1):
		for x in range(LEFT, RIGHT + 1):
			if floor_of(x, y) == "water":
				cells.append(Vector2i(x, y))
	if cells.is_empty():
		return
	var lo := Vector2i(999, 999)
	var hi := Vector2i(-999, -999)
	for c: Vector2i in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var plane := PlaneMesh.new()
	plane.size = Vector2(hi.x - lo.x + 1, hi.y - lo.y + 1)
	plane.subdivide_width = (hi.x - lo.x + 1) * 2
	plane.subdivide_depth = (hi.y - lo.y + 1) * 2
	var water := MeshInstance3D.new()
	water.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = load("res://hub3d/water.gdshader")
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3((lo.x + hi.x + 1) / 2.0, -0.12, (lo.y + hi.y + 1) / 2.0)
	add_child(water)
	# Lily pads.
	var pads := []
	var pad_tints := []
	for i in 9:
		var c: Vector2i = cells[rng.randi() % cells.size()]
		pads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(c.x + rng.randf(), -0.08, c.y + rng.randf())))
		pad_tints.append(jitter(Color(0.30, 0.62, 0.28), 0.04))
	var pad := CylinderMesh.new()
	pad.top_radius = 0.16
	pad.bottom_radius = 0.16
	pad.height = 0.02
	pad.radial_segments = 8
	multimesh(pad, pads, pad_tints, colored(), false)


## The inner shrine: a round stepped platform with four empty gem stands around a floating crystal.
func build_shrine() -> void:
	var center := cell_center(find_cell("A"))
	var stone := StandardMaterial3D.new()
	stone.albedo_color = STONE.darkened(0.05)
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
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.2
	cyl.height = 1.5
	shape.shape = cyl
	shape.position = center + Vector3(0, 0.75, 0)
	walls.add_child(shape)

	# Four stands, one per Spirit Gem, dim until the gems come home.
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
		gm.emission_energy_multiplier = 0.25      # empty stands only glow faintly
		gem.material_override = gm
		gem.position = spot + Vector3(0, 0.84, 0)
		add_child(gem)

	var crystal := MeshInstance3D.new()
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
	crystal.position.y = 1.05
	crystals.append(crystal)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.8, 0.45)
	glow.light_energy = 1.2
	glow.omni_range = 4.5
	glow.position = center + Vector3(0, 1.2, 0)
	add_child(glow)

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


## Lamps by the shrine, a windmill, a cottage and a few barrels and crates.
func build_props() -> void:
	var p := find_cell("P")
	for spot in [Vector3(p.x - 2.6, 0, p.y - 1.5), Vector3(p.x + 3.6, 0, p.y - 1.5),
			Vector3(p.x - 0.4, 0, p.y + 3.4), Vector3(p.x + 2.4, 0, p.y + 3.4)]:
		add_lamp(spot)
	add_windmill(Vector3(21.0, 0, 24.5))
	add_cottage(Vector3(38.5, 0, 24.0))
	for spot in [Vector3(24.6, 0, 22.4), Vector3(24.9, 0, 23.1), Vector3(35.4, 0, 24.6)]:
		add_barrel(spot)
	for spot in [Vector3(35.2, 0, 23.6), Vector3(21.7, 0, 14.2)]:
		add_crate(spot)


func add_lamp(spot: Vector3) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.18, 0.16, 0.15)
	dark.metallic = 0.5
	dark.roughness = 0.5
	var pole := MeshInstance3D.new()
	pole.mesh = box(Vector3(0.07, 1.5, 0.07))
	pole.material_override = dark
	pole.position = spot + Vector3(0, 0.75, 0)
	add_child(pole)
	var arm := MeshInstance3D.new()
	arm.mesh = box(Vector3(0.35, 0.05, 0.05))
	arm.material_override = dark
	arm.position = spot + Vector3(0.15, 1.48, 0)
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
	bulb.position = spot + Vector3(0.3, 1.36, 0)
	add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.45)
	light.light_energy = 1.1
	light.omni_range = 2.6
	light.position = bulb.position
	add_child(light)
	add_post(spot, 0.15)


func add_post(spot: Vector3, radius: float) -> void:
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.5
	shape.shape = cyl
	shape.position = spot + Vector3(0, 0.75, 0)
	walls.add_child(shape)


func add_windmill(spot: Vector3) -> void:
	var walls_mat := StandardMaterial3D.new()
	walls_mat.albedo_color = Color(0.93, 0.88, 0.78)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.72, 0.32, 0.22)
	var tower := CylinderMesh.new()
	tower.top_radius = 0.45
	tower.bottom_radius = 0.7
	tower.height = 2.2
	tower.radial_segments = 8
	var t := MeshInstance3D.new()
	t.mesh = faceted(tower)
	t.material_override = walls_mat
	t.position = spot + Vector3(0, 1.1, 0)
	add_child(t)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 0.6
	cap.height = 0.7
	cap.radial_segments = 8
	var c := MeshInstance3D.new()
	c.mesh = faceted(cap)
	c.material_override = roof_mat
	c.position = spot + Vector3(0, 2.55, 0)
	add_child(c)
	windmill_blades = Node3D.new()
	windmill_blades.position = spot + Vector3(0, 1.9, 0.62)
	add_child(windmill_blades)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = WOOD
	var sail := StandardMaterial3D.new()
	sail.albedo_color = Color(0.96, 0.93, 0.86)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI / 2
		windmill_blades.add_child(arm)
		var beam := MeshInstance3D.new()
		beam.mesh = box(Vector3(0.06, 1.3, 0.05))
		beam.material_override = wood
		beam.position.y = 0.65
		arm.add_child(beam)
		var cloth := MeshInstance3D.new()
		cloth.mesh = box(Vector3(0.26, 0.9, 0.02))
		cloth.material_override = sail
		cloth.position = Vector3(0.16, 0.8, -0.02)
		arm.add_child(cloth)
	add_post(spot, 0.75)


func add_cottage(spot: Vector3) -> void:
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.92, 0.84, 0.70)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.56, 0.30, 0.24)
	var body := MeshInstance3D.new()
	body.mesh = box(Vector3(2.2, 1.1, 1.8))
	body.material_override = wall
	body.position = spot + Vector3(0, 0.55, 0)
	add_child(body)
	var prism := PrismMesh.new()
	prism.size = Vector3(2.5, 0.9, 2.1)
	var top := MeshInstance3D.new()
	top.mesh = prism
	top.material_override = roof
	top.position = spot + Vector3(0, 1.55, 0)
	top.rotation_degrees.y = 90
	add_child(top)
	var door := MeshInstance3D.new()
	door.mesh = box(Vector3(0.4, 0.7, 0.04))
	door.material_override = colored_flat(WOOD)
	door.position = spot + Vector3(-1.11, 0.35, 0.1)
	door.rotation_degrees.y = 90
	add_child(door)
	var window := MeshInstance3D.new()
	window.mesh = box(Vector3(0.35, 0.3, 0.04))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.85, 0.5)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.75, 0.4)
	glass.emission_energy_multiplier = 1.6
	window.material_override = glass
	window.position = spot + Vector3(0, 0.6, 0.91)
	add_child(window)
	add_wall(spot - Vector3(1.1, 0, 0.9), Vector3(2.2, 1.5, 1.8))


func colored_flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func add_barrel(spot: Vector3) -> void:
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.2
	barrel.bottom_radius = 0.2
	barrel.height = 0.5
	barrel.radial_segments = 8
	var m := MeshInstance3D.new()
	m.mesh = faceted(barrel)
	m.material_override = colored_flat(WOOD.lightened(0.1))
	m.position = spot + Vector3(0, 0.25, 0)
	add_child(m)
	add_post(spot, 0.2)


func add_crate(spot: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = box(Vector3(0.5, 0.5, 0.5))
	m.material_override = colored_flat(Color(0.66, 0.48, 0.30))
	m.position = spot + Vector3(0, 0.25, 0)
	m.rotation.y = 0.3
	add_child(m)
	add_post(spot, 0.3)


## The hub's blockers: the shrub on the north path (the sword cuts it), the hole on the
## east path (the boots jump it) and the cracked rock in the shrine wall.
func build_blockers() -> void:
	var shrub_cell := find_cell("1")
	var shrub := preload("res://hub3d/shrub_3d.gd").new()
	shrub.position = cell_center(shrub_cell)
	add_child(shrub)

	var hole_cell := find_cell("2")
	var hole := StaticBody3D.new()
	hole.collision_layer = 4
	hole.add_to_group("holes")
	hole.position = cell_center(hole_cell)
	var hs := CollisionShape3D.new()
	var hb := BoxShape3D.new()
	hb.size = Vector3(1, 1.5, 1)
	hs.shape = hb
	hs.position.y = 0.75
	hole.add_child(hs)
	var pit := MeshInstance3D.new()
	pit.mesh = box(Vector3(0.9, 0.3, 0.9))
	pit.material_override = colored_flat(Color(0.08, 0.06, 0.05))
	pit.position.y = -0.13
	hole.add_child(pit)
	add_child(hole)

	var rock_cell := find_cell("4")
	var cracked := MeshInstance3D.new()
	var r := SphereMesh.new()
	r.radius = 0.5
	r.height = 0.8
	r.radial_segments = 6
	r.rings = 3
	cracked.mesh = faceted(r)
	cracked.material_override = colored_flat(Color(0.48, 0.42, 0.40))
	cracked.position = cell_center(rock_cell) + Vector3(0, 0.3, 0)
	add_child(cracked)


## Fireflies drifting over the grass.
func build_particles() -> void:
	var flies := sparkle_particles(Color(0.85, 1.0, 0.5), 40)
	flies.lifetime = 5.0
	flies.position = Vector3((LEFT + RIGHT) / 2.0, 0.7, (TOP + BOTTOM) / 2.0 + 2)
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(11, 0.5, 9)
	flies.direction = Vector3(1, 0.3, 0)
	flies.spread = 180.0
	flies.initial_velocity_min = 0.05
	flies.initial_velocity_max = 0.25
	flies.gravity = Vector3.ZERO
	add_child(flies)
