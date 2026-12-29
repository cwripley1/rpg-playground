class_name View3DV2
extends Node3D
## Upgraded HD-2D renderer (v2) — a drop-in replacement for view3d/view_3d.gd.
##
## Improvements over v1:
## - Continuous organic terrain blended from a tiny baked world weight/AO map
##   (no rectangular tile seams, soft contact AO around walls/trees/cliffs/steps).
## - Crisp pixel-art textures matching the 2D hero & guards (view3d_v2/textures/).
## - Shoreline-aware water with shallow turquoise -> deep sapphire depth gradient,
##   animated lapping shoreline foam, dual-scrolling Voronoi caustics, and bank walls.
## - Illustrated multi-layered alpha-cutout trees (oaks, autumn accents, evergreens).
## - Terraced stratified sandstone cliffs & glowing basalt cavern walls (no blobs!).
## - Elevated carved Shrine plaza with sanctuary mosaic inlay, curb blocks, steps,
##   wrought-iron lanterns, octagonal dais, and empty-until-collected gem cradles.
## - Soft upward-lit meadow grass tufts, wildflowers, cattails, and lily pads.
## - Readable, mood-tuned lighting and subtle atmospheric fog per area.
## - Camera-safe bobbing books with warm glow auras, soft feathered entity shadows,
##   barrel-lid treasure chests, thorny berry shrubs, and glowing cracked rock gates.
##
## Activate side-by-side with `-- --view3d-v2` (or feature tag `view3d_v2`).
## To cut over permanently, follow view3d_v2/README.md.

const LAYOUT := "res://world/map_layout.txt"
const TEX_DIR := "res://view3d_v2/textures/"
const SHADER_DIR := "res://view3d_v2/shaders/"
const HIDDEN_CANVAS_LAYER := 2
const RING := 8
const CHUNK := 12
const CAMERA_OFFSET := Vector3(0.0, 6.7, 6.1)

const ON_FLOOR := "PASGTEQRUVkxy12345678pM"
const HOLES := "26p"
const GEM_IDS := [&"stone", &"gale", &"tide", &"ember"]
const GEM_COLORS := [
	Color(1.0, 0.72, 0.28),   # Stone (warm amber-gold)
	Color(0.45, 0.98, 0.65),  # Gale (wind emerald)
	Color(0.28, 0.72, 1.0),   # Tide (ocean sapphire)
	Color(1.0, 0.34, 0.22),   # Ember (fire crimson)
]

## Each area rectangle [left, top, right, bottom], matching tools/build_map.gd.
const AREAS := {
	"Shrine": [20, 13, 39, 28],
	"StoneGrove": [3, 10, 16, 30],
	"GaleCliffs": [18, 2, 41, 8],
	"TideLake": [44, 10, 57, 30],
	"EmberCaves": [18, 31, 41, 37],
}

## Bright, joyful sunlit moods per area (crisp foreground, gentle distant depth haze).
const MOODS := {
	"Shrine": {
		"sun_col": Color(1.0, 0.92, 0.74), "sun_e": 1.32,
		"amb_col": Color(0.62, 0.76, 0.96), "amb_e": 0.40,
		"fog_col": Color(0.80, 0.86, 0.82), "fog_begin": 19.0, "fog_end": 46.0,
	},
	"StoneGrove": {
		"sun_col": Color(1.0, 0.93, 0.72), "sun_e": 1.26,
		"amb_col": Color(0.54, 0.74, 0.68), "amb_e": 0.38,
		"fog_col": Color(0.58, 0.74, 0.62), "fog_begin": 18.0, "fog_end": 44.0,
	},
	"GaleCliffs": {
		"sun_col": Color(1.0, 0.92, 0.76), "sun_e": 1.30,
		"amb_col": Color(0.66, 0.78, 0.96), "amb_e": 0.40,
		"fog_col": Color(0.90, 0.80, 0.64), "fog_begin": 20.0, "fog_end": 48.0,
	},
	"TideLake": {
		"sun_col": Color(0.96, 0.98, 1.0), "sun_e": 1.28,
		"amb_col": Color(0.56, 0.80, 0.95), "amb_e": 0.40,
		"fog_col": Color(0.64, 0.84, 0.92), "fog_begin": 19.0, "fog_end": 46.0,
	},
	"EmberCaves": {
		"sun_col": Color(0.74, 0.60, 0.70), "sun_e": 0.42,
		"amb_col": Color(0.46, 0.38, 0.48), "amb_e": 0.40,
		"fog_col": Color(0.20, 0.14, 0.16), "fog_begin": 15.0, "fog_end": 36.0,
	},
}

const WINDMILL_AT := Vector2(18.5, 16.0)
const COTTAGE_AT := Vector2(42.0, 16.5)
## In the Life Tree glade (the Shrine area) the camera pulls back and tilts slightly up
## so both the sweeping Life Tree canopy and the inner shrine frame cleanly in view.
const GLADE_CAMERA_OFFSET := Vector3(0.0, 5.8, 11.6)
const GLADE_LOOK_AHEAD := Vector3(0.0, 1.3, -3.1)
const GLADE := preload("res://view3d_v2/glade_v2.gd")

var rows: PackedStringArray
var width := 0
var height := 0
var rng := RandomNumberGenerator.new()
var level: Node2D
var camera: Camera3D
var mirror: Node
var sun: DirectionalLight3D
var fill_light: DirectionalLight3D
var env: Environment

var world_data_tex: ImageTexture
var world_weights_tex: ImageTexture
var world_bounds: Vector4

var grass_mat: ShaderMaterial
var foliage_mat: ShaderMaterial
var autumn_mat: ShaderMaterial
var pine_mat: ShaderMaterial
var cliff_mat: ShaderMaterial
var cave_wall_mat: ShaderMaterial
var water_mat: ShaderMaterial
var tex_cache := {}

var crystal: Node3D
var rune_ring_a: Node3D
var rune_ring_b: Node3D
var shrine_light: OmniLight3D
var shrine_center := Vector3.ZERO
var gem_nodes: Array[MeshInstance3D] = []
var gem_mats: Array[StandardMaterial3D] = []
var lantern_lights: Array[OmniLight3D] = []
var windmill_blades: Node3D
var glade: Node3D                  # the Life Tree glade (glade_v2.gd)
var glade_camera := 0.0            # 0 the usual camera, 1 the glade's
var _shrine_cell := Vector2i(-2, -2)
var was_lit := false
var _cull_mask_before := 0


## True when the v2 2.5D view should draw the level.
static func enabled() -> bool:
	return OS.has_feature("view3d_v2") or "--view3d-v2" in OS.get_cmdline_user_args()


func _ready() -> void:
	name = "View3D" # keeps compatibility with existing tests & scripts
	process_mode = Node.PROCESS_MODE_ALWAYS
	level = get_parent()
	rng.seed = 4242
	rows = FileAccess.get_file_as_string(LAYOUT).strip_edges().split("\n")
	if rows.size() < 2:
		push_error("Couldn't read %s" % LAYOUT)
	height = rows.size()
	for row in rows:
		width = maxi(width, row.length())
	world_bounds = Vector4(-RING, -RING, width + RING * 2, height + RING * 2)

	hide_2d_level()
	build_light()
	if DisplayServer.get_name() != "headless":
		bake_world_textures()
		init_materials()
		build_ground()
		build_shrine_plaza()
		build_water()
		build_pits()
		build_docks()
		build_trees()
		build_rock_walls()
		build_boulders_and_fences()
		build_grass_and_flowers()
		build_reeds()
		build_standing_stones()
		build_shrine()
	glade = GLADE.new()
	glade.view = self
	add_child(glade)               # the Life Tree is built even without a screen, for tests
	if DisplayServer.get_name() != "headless":
		build_props()
		build_village_dressing()
		build_cave_features()
		build_particles()

	mirror = preload("res://view3d_v2/sprite_mirror_v2.gd").new()
	mirror.level = level
	mirror.view = self
	add_child(mirror)
	var things: Node3D = preload("res://view3d_v2/things_3d_v2.gd").new()
	things.name = "Things"
	things.level = level
	things.view = self
	add_child(things)
	var story_3d: Node3D = preload("res://view3d_v2/story_3d_v2.gd").new()
	story_3d.level = level
	story_3d.view = self
	add_child(story_3d)             # Maren's statue, Kit and Corvin (story/story.gd)
	var caravan_3d: Node3D = preload("res://view3d_v2/caravan_3d_v2.gd").new()
	caravan_3d.level = level
	caravan_3d.view = self
	add_child(caravan_3d)           # goblin merchant caravan cart (world/caravan_merchant.gd)

	camera = Camera3D.new()
	camera.fov = 39.0
	camera.near = 0.2
	camera.far = 90.0
	add_child(camera)
	update_camera(1.0)
	camera.make_current()


func _exit_tree() -> void:
	get_viewport().canvas_cull_mask = _cull_mask_before


func hide_2d_level() -> void:
	var viewport := get_viewport()
	_cull_mask_before = viewport.canvas_cull_mask
	level.visibility_layer = 1 << (HIDDEN_CANVAS_LAYER - 1)
	viewport.set_canvas_cull_mask_bit(HIDDEN_CANVAS_LAYER - 1, false)


func hero() -> Node2D:
	return level.get_node_or_null("Player")


func to_3d(p: Vector2) -> Vector3:
	return Vector3(p.x / 16.0, 0.0, p.y / 16.0)


func tex(file_name: String) -> Texture2D:
	if not tex_cache.has(file_name):
		tex_cache[file_name] = load(TEX_DIR + file_name)
	return tex_cache[file_name]


func _process(delta: float) -> void:
	update_camera(delta)
	var t := Time.get_ticks_msec() / 1000.0
	var h := hero()
	if h:
		var at := to_3d(h.global_position)
		if grass_mat:
			grass_mat.set_shader_parameter("hero_pos", at)
		if foliage_mat:
			foliage_mat.set_shader_parameter("hero_pos", at)
		if autumn_mat:
			autumn_mat.set_shader_parameter("hero_pos", at)
		if pine_mat:
			pine_mat.set_shader_parameter("hero_pos", at)
		if cliff_mat:
			cliff_mat.set_shader_parameter("hero_pos", at)
		if cave_wall_mat:
			cave_wall_mat.set_shader_parameter("hero_pos", at)
		update_mood(h.global_position, delta)

	if crystal:
		crystal.position.y = 1.24 + sin(t * 1.55) * 0.08
		crystal.rotation.y = t * 0.7
	if rune_ring_a:
		rune_ring_a.rotation.y = t * 0.35
		rune_ring_a.rotation.z = sin(t * 0.8) * 0.14
	if rune_ring_b:
		rune_ring_b.rotation.y = -t * 0.48
		rune_ring_b.rotation.x = 0.35 + cos(t * 0.65) * 0.12
	for i in lantern_lights.size():
		lantern_lights[i].light_energy = 1.25 + sin(t * 4.3 + i * 2.1) * 0.14 + cos(t * 7.1 + i) * 0.07

	var stands := level.get_node_or_null("GemStands")
	var lit: bool = stands != null and stands.get("is_lit") == true
	for i in gem_nodes.size():
		var has_it: bool = lit or Progress.has_gem(GEM_IDS[i])
		gem_nodes[i].visible = has_it
		if has_it:
			gem_nodes[i].position.y = 0.94 + sin(t * 2.0 + i * 1.57) * 0.05
			gem_nodes[i].rotation.y = t * 1.2 + i
			var target_e := 3.2 if lit else 1.4
			gem_mats[i].emission_energy_multiplier = lerpf(gem_mats[i].emission_energy_multiplier, target_e, clampf(delta * 3.0, 0.0, 1.0))
	if lit and not was_lit:
		light_up_shrine()
	was_lit = lit


func update_mood(hero_pos: Vector2, delta: float) -> void:
	if sun == null or env == null:
		return
	var area := area_of(floori(hero_pos.x / 16.0), floori(hero_pos.y / 16.0))
	if area == "":
		area = "Shrine"
	var m: Dictionary = MOODS.get(area, MOODS["Shrine"])
	var k := clampf(delta * 2.2, 0.0, 1.0)
	sun.light_color = sun.light_color.lerp(m.sun_col, k)
	sun.light_energy = lerpf(sun.light_energy, m.sun_e, k)
	env.ambient_light_color = env.ambient_light_color.lerp(m.amb_col, k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, m.amb_e, k)
	env.fog_light_color = env.fog_light_color.lerp(m.fog_col, k)
	env.fog_depth_begin = lerpf(env.fog_depth_begin, m.fog_begin, k)
	env.fog_depth_end = lerpf(env.fog_depth_end, m.fog_end, k)


func update_camera(delta: float) -> void:
	var h := hero()
	if h == null:
		return
	var target := to_3d(h.global_position) + Vector3(0.0, 0.55, 0.0)
	var in_glade := area_of(floori(h.global_position.x / 16.0), floori(h.global_position.y / 16.0)) == "Shrine"
	glade_camera = move_toward(glade_camera, 1.0 if in_glade else 0.0, delta * 1.2)
	var k := smoothstep(0.0, 1.0, glade_camera)
	var offset := CAMERA_OFFSET.lerp(GLADE_CAMERA_OFFSET, k)
	var ahead := GLADE_LOOK_AHEAD * k
	camera.position = camera.position.lerp(target + ahead + offset, clampf(delta * 5.2, 0.0, 1.0))
	camera.look_at(camera.position - offset, Vector3.UP)


# --- Map helpers -------------------------------------------------------------------------

func char_at(x: int, y: int) -> String:
	if y < 0 or y >= rows.size() or x < 0 or x >= rows[y].length():
		return "#"
	return rows[y][x]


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
		"f": return "stone" if is_shrine_stone(x, y) else "grass"
	if ch in HOLES:
		return "pit"
	if ch == "o" or ch in ON_FLOOR:
		if ch in "37":
			return "water"
		var counts := {}
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := char_at(x + d.x, y + d.y)
			if n == "o" or n in ON_FLOOR or n == "#":
				continue
			var kind := floor_of(x + d.x, y + d.y)
			counts[kind] = counts.get(kind, 0) + 1
		var best := "grass"
		var most := 0
		for kind in counts:
			if counts[kind] > most:
				best = kind
				most = counts[kind]
		return best
	return "grass"


## The glade keeps carved stone only inside the ring of roots around the gem stands, and
## on a two-tile path from the shrine door down to the dirt road. The rest of the hub's
## shrine floor is drawn as the glade's grass.
func is_shrine_stone(x: int, y: int) -> bool:
	var a := shrine_cell()
	if a.x < 0:
		return true
	var ring := GLADE.ring_rect(a)
	if x > ring.position.x and x < ring.end.x - 1 and y > ring.position.y and y < ring.end.y - 1:
		return true
	return (x == a.x or x == a.x + 1) and y >= ring.end.y and y <= a.y + 8


## The gem stands' tile (A), looked up once.
func shrine_cell() -> Vector2i:
	if _shrine_cell.x == -2:
		_shrine_cell = find_cell("A")
	return _shrine_cell


## True where the glade draws the Life Tree's roots instead of a boulder.
func is_root_cell(x: int, y: int) -> bool:
	var a := shrine_cell()
	return a.x >= 0 and char_at(x, y) == "o" and GLADE.ring_rect(a).has_point(Vector2i(x, y))


func area_of(x: int, y: int, margin := 0) -> String:
	for area in AREAS:
		var r: Array = AREAS[area]
		if x >= r[0] - margin and x <= r[2] + margin and y >= r[1] - margin and y <= r[3] + margin:
			return area
	return ""


func rock_wall_kind(x: int, y: int) -> String:
	if char_at(x, y) != "#":
		return ""
	var near := area_of(x, y, 2)
	if near == "GaleCliffs" or near == "EmberCaves":
		return near
	return ""


func find_cell(ch: String) -> Vector2i:
	for y in height:
		var x := rows[y].find(ch)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


func near_open(x: int, y: int) -> bool:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if char_at(x + d.x, y + d.y) != "#":
			return true
	return false


func is_prop_spot(x: int, y: int) -> bool:
	for at in [WINDMILL_AT, COTTAGE_AT]:
		if absf(x + 0.5 - at.x) < 1.8 and absf(y + 0.5 - at.y) < 1.8:
			return true
	return false


func lamp_spots() -> Array[Vector2i]:
	var a := find_cell("A")
	var spots: Array[Vector2i] = []
	if a.x < 0:
		return spots
	for spot in [Vector2i(a.x - 6, a.y - 2), Vector2i(a.x + 7, a.y - 2), Vector2i(a.x - 6, a.y + 9), Vector2i(a.x + 7, a.y + 9)]:
		if char_at(spot.x, spot.y) == "o":
			spots.append(spot)
	return spots


func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))


# --- World data texture baking -----------------------------------------------------------

## Bakes two tiny maps from map_layout.txt for organic ground blending, soft baked AO,
## and exact water shoreline foam/depth — super cheap on Android GL Compatibility.
func bake_world_textures() -> void:
	var mw := width + RING * 2
	var mh := height + RING * 2
	var w_img := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	var d_img := Image.create(mw, mh, false, Image.FORMAT_RGBA8)

	# Precompute water distance field (exact Chebyshev/Euclidean in tiles)
	var water_cells: Array[Vector2] = []
	var land_cells: Array[Vector2] = []
	for y in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			if floor_of(x, y) == "water":
				water_cells.append(Vector2(x, y))
			else:
				if x >= 0 and x < width and y >= 0 and y < height:
					for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						if floor_of(x + d.x, y + d.y) == "water":
							land_cells.append(Vector2(x, y))
							break

	for iy in mh:
		var y := iy - RING
		for ix in mw:
			var x := ix - RING
			var kind := floor_of(x, y)
			# Terrain weights (R=grass/dark/forest, G=dirt, B=sand, A=cave)
			var rw := 0.0
			var gw := 0.0
			var bw := 0.0
			var aw := 0.0
			if kind == "dirt":
				gw = 1.0
			elif kind == "sand":
				bw = 1.0
			elif kind == "cave":
				aw = 1.0
			elif kind == "stone":
				# Under the raised stone slab, blend gently with dirt/grass
				gw = 0.25
				rw = 0.75
			elif kind == "forest":
				var near_area := area_of(x, y, 2)
				if near_area == "GaleCliffs":
					bw = 1.0
				elif near_area == "EmberCaves":
					aw = 1.0
				else:
					rw = 1.0
			else:
				rw = 1.0
			w_img.set_pixel(ix, iy, Color(rw, gw, bw, aw))

			# Water shoreline distance factor (0.0 on dry land, 0.12 at shoreline edge, -> 1.0 deep)
			var shore := 0.0
			if kind == "water":
				var min_d := 4.0
				for lc in land_cells:
					var dist := lc.distance_to(Vector2(x, y))
					if dist < min_d:
						min_d = dist
				shore = clampf(0.14 + (min_d - 1.0) * 0.22 + 0.10, 0.12, 1.0)
			else:
				var min_w := 3.0
				for wc in water_cells:
					var dist := wc.distance_to(Vector2(x, y))
					if dist < min_w:
						min_w = dist
				if min_w < 1.5:
					shore = 0.08 * (1.5 - min_w)

			# Baked ambient occlusion around walls, boulders, trees, and shrine stones
			var occ := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nc := char_at(x + dx, y + dy)
					var w_dist := 1.0 if (dx == 0 or dy == 0) else 0.65
					if nc == "#":
						occ += 0.20 * w_dist
					elif nc == "o":
						occ += 0.16 * w_dist
			var ao := clampf(1.0 - occ * 0.85, 0.35, 1.0)

			# Dark grass biome mask (dark grass tiles & forest edge)
			var dark_mask := 1.0 if (kind == "dark" or kind == "forest") else 0.0
			if kind == "grass" and area_of(x, y) == "TideLake":
				dark_mask = 0.55

			d_img.set_pixel(ix, iy, Color(shore, ao, dark_mask, 1.0))

	world_weights_tex = ImageTexture.create_from_image(w_img)
	world_data_tex = ImageTexture.create_from_image(d_img)


# --- Lighting & Materials ----------------------------------------------------------------

func build_light() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.92, 0.74)
	sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.shadow_blur = 1.35
	sun.shadow_opacity = 0.78
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 30.0
	sun.rotation_degrees = Vector3(-40.0, -58.0, 0.0)
	add_child(sun)

	# Gentle cool sky bounce fill light from opposite angle (no shadow cost)
	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFill"
	fill_light.light_color = Color(0.60, 0.76, 1.0)
	fill_light.light_energy = 0.18
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-30.0, 130.0, 0.0)
	add_child(fill_light)

	env = Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.54, 0.88)
	sky_mat.sky_horizon_color = Color(0.94, 0.84, 0.68)
	sky_mat.ground_bottom_color = Color(0.22, 0.32, 0.18)
	sky_mat.ground_horizon_color = Color(0.72, 0.70, 0.56)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.76, 0.96)
	env.ambient_light_energy = 0.40
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.00

	# Crisp distant-only depth fog: hero & foreground stay vivid and saturated!
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.80, 0.86, 0.82)
	env.fog_depth_begin = 19.0
	env.fog_depth_end = 46.0
	env.fog_sky_affect = 0.0

	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_strength = 0.98
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.02
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.24
	env.adjustment_contrast = 1.09

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func init_materials() -> void:
	foliage_mat = ShaderMaterial.new()
	foliage_mat.shader = load(SHADER_DIR + "foliage_v2.gdshader")
	foliage_mat.set_shader_parameter("leaf_tex", tex("leaf_cluster.png"))

	autumn_mat = ShaderMaterial.new()
	autumn_mat.shader = load(SHADER_DIR + "foliage_v2.gdshader")
	autumn_mat.set_shader_parameter("leaf_tex", tex("leaf_autumn.png"))

	pine_mat = ShaderMaterial.new()
	pine_mat.shader = load(SHADER_DIR + "foliage_v2.gdshader")
	pine_mat.set_shader_parameter("leaf_tex", tex("pine_bough.png"))

	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load(SHADER_DIR + "grass_v2.gdshader")
	grass_mat.set_shader_parameter("tuft_tex", tex("grass_tuft.png"))

	cliff_mat = ShaderMaterial.new()
	cliff_mat.shader = load(SHADER_DIR + "cliff_v2.gdshader")
	cliff_mat.set_shader_parameter("side_tex", tex("cliff_side.png"))
	cliff_mat.set_shader_parameter("top_tex", tex("sand_tile.png"))
	cliff_mat.set_shader_parameter("top_tint", Color(0.96, 0.90, 0.78))
	cliff_mat.set_shader_parameter("side_tint", Color(1.0, 0.94, 0.86))
	cliff_mat.set_shader_parameter("ember_glow", 0.0)

	cave_wall_mat = ShaderMaterial.new()
	cave_wall_mat.shader = load(SHADER_DIR + "cliff_v2.gdshader")
	cave_wall_mat.set_shader_parameter("side_tex", tex("cave_side.png"))
	cave_wall_mat.set_shader_parameter("top_tex", tex("cave_tile.png"))
	cave_wall_mat.set_shader_parameter("top_tint", Color(0.75, 0.68, 0.70))
	cave_wall_mat.set_shader_parameter("side_tint", Color(1.05, 0.95, 0.95))
	cave_wall_mat.set_shader_parameter("ember_glow", 1.0)


func tex_mat(file_name: String, uv_scale := Vector3.ONE, roughness := 0.88, metallic := 0.0, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(file_name)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = uv_scale
	m.roughness = roughness
	m.metallic = metallic
	return m


func vcol_tex_mat(file_name: String, roughness := 0.88, uv_scale := Vector3.ONE) -> StandardMaterial3D:
	var m := tex_mat(file_name, uv_scale, roughness)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func faceted(mesh: PrimitiveMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.deindex()
	st.generate_normals()
	return st.commit()


func jitter(base: Color, amount: float) -> Color:
	var v := rng.randf_range(-amount, amount)
	return Color(clampf(base.r + v, 0.0, 1.0), clampf(base.g + v * 1.1, 0.0, 1.0), clampf(base.b + v * 0.7, 0.0, 1.0))


func multimesh(mesh: Mesh, transforms: Array, colors: Array, material: Material, shadows := true) -> void:
	if transforms.is_empty():
		return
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


# --- Continuous Organic Ground -----------------------------------------------------------

func build_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			var kind := floor_of(x, y)
			if kind == "pit" or kind == "water":
				continue
			var y_h := 0.0
			var p0 := Vector3(x, y_h, y)
			var p1 := Vector3(x + 1, y_h, y)
			var p2 := Vector3(x + 1, y_h, y + 1)
			var p3 := Vector3(x, y_h, y + 1)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(x, y)); st.add_vertex(p0)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(x + 1, y)); st.add_vertex(p1)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(x + 1, y + 1)); st.add_vertex(p2)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(x, y)); st.add_vertex(p0)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(x + 1, y + 1)); st.add_vertex(p2)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(x, y + 1)); st.add_vertex(p3)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_DIR + "ground_v2.gdshader")
	mat.set_shader_parameter("grass_tex", tex("grass_tile.png"))
	mat.set_shader_parameter("dark_grass_tex", tex("dark_grass_tile.png"))
	mat.set_shader_parameter("dirt_tex", tex("dirt_tile.png"))
	mat.set_shader_parameter("sand_tex", tex("sand_tile.png"))
	mat.set_shader_parameter("cave_tex", tex("cave_tile.png"))
	mat.set_shader_parameter("world_weights", world_weights_tex)
	mat.set_shader_parameter("world_data", world_data_tex)
	mat.set_shader_parameter("world_bounds", world_bounds)
	var node := MeshInstance3D.new()
	node.name = "GroundMesh"
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Elevated Carved Shrine Plaza --------------------------------------------------------

func build_shrine_plaza() -> void:
	var a := find_cell("A")
	var center := Vector3(a.x + 0.5, 0.0, a.y + 0.5) if a.x >= 0 else Vector3(29.5, 0.0, 17.5)
	var slabs := []
	var slab_tints := []
	var curbs := []
	var curb_tints := []
	for y in height:
		for x in width:
			if floor_of(x, y) != "stone":
				continue
			slabs.append(Transform3D(Basis(), Vector3(x + 0.5, 0.025, y + 0.5)))
			slab_tints.append(Color.WHITE)
			# Add beveled stone curb blocks along edges bordering non-stone tiles
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var nk := floor_of(x + d.x, y + d.y)
				if nk != "stone" and nk != "dirt":
					var turn := Basis(Vector3.UP, PI * 0.5) if d.x != 0 else Basis()
					curbs.append(Transform3D(turn, Vector3(x + 0.5 + d.x * 0.48, 0.075, y + 0.5 + d.y * 0.48)))
					curb_tints.append(jitter(Color(0.84, 0.77, 0.65), 0.04))
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_DIR + "stone_plaza_v2.gdshader")
	mat.set_shader_parameter("stone_tex", tex("stone_tile.png"))
	mat.set_shader_parameter("world_data", world_data_tex)
	mat.set_shader_parameter("world_bounds", world_bounds)
	mat.set_shader_parameter("shrine_center", center)
	multimesh(box(Vector3(1.0, 0.07, 1.0)), slabs, slab_tints, mat, false)
	multimesh(box(Vector3(1.04, 0.14, 0.14)), curbs, curb_tints, vcol_tex_mat("rock_tex.png", 0.85, Vector3(0.5, 0.5, 0.5)), true)


# --- Shoreline-Aware Water & Sunken Basin ------------------------------------------------

func build_water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load(SHADER_DIR + "water_v2.gdshader")
	water_mat.set_shader_parameter("caustics_tex", tex("water_caustics.png"))
	water_mat.set_shader_parameter("world_data", world_data_tex)
	water_mat.set_shader_parameter("world_bounds", world_bounds)

	var seen := {}
	var beds := []
	var bed_tints := []
	var banks := []
	var bank_tints := []
	var pads := []
	var pad_tints := []
	var lotuses := []
	var lotus_tints := []

	for y in height:
		for x in width:
			if floor_of(x, y) != "water":
				continue
			beds.append(Transform3D(Basis(), Vector3(x + 0.5, -0.58, y + 0.5)))
			bed_tints.append(Color(0.20, 0.36, 0.38))
			# Recessed wet earth/stone bank wall along land edges
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if floor_of(x + d.x, y + d.y) != "water":
					var turn := Basis(Vector3.UP, PI * 0.5) if d.x != 0 else Basis()
					banks.append(Transform3D(turn, Vector3(x + 0.5 + d.x * 0.50, -0.32, y + 0.5 + d.y * 0.50)))
					bank_tints.append(Color(0.32, 0.30, 0.28) if d.y < 0 else Color(0.22, 0.21, 0.20))

			# Lily pads & occasional soft pink lotus flowers
			if rng.randf() < 0.14 and char_at(x, y) == "w":
				var pos := Vector3(x + 0.25 + rng.randf() * 0.5, -0.095, y + 0.25 + rng.randf() * 0.5)
				var s := rng.randf_range(0.85, 1.35)
				pads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, 1.0, s)), pos))
				pad_tints.append(Color.WHITE)
				if rng.randf() < 0.32:
					lotuses.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.15)), pos + Vector3(0.0, 0.055, 0.0)))
					lotus_tints.append(Color(1.0, 0.68, 0.80) if rng.randf() > 0.35 else Color(1.0, 0.96, 0.88))

			if seen.has(Vector2i(x, y)):
				continue
			# Build one subdivided water plane per connected body of water
			var lo := Vector2i(x, y)
			var hi := Vector2i(x, y)
			var todo := [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			while not todo.is_empty():
				var c: Vector2i = todo.pop_back()
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n: Vector2i = c + d
					if not seen.has(n) and floor_of(n.x, n.y) == "water":
						seen[n] = true
						todo.append(n)
			var plane := PlaneMesh.new()
			plane.size = Vector2(hi.x - lo.x + 1, hi.y - lo.y + 1)
			plane.subdivide_width = (hi.x - lo.x + 1) * 3
			plane.subdivide_depth = (hi.y - lo.y + 1) * 3
			var water := MeshInstance3D.new()
			water.mesh = plane
			water.material_override = water_mat
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			water.position = Vector3((lo.x + hi.x + 1) / 2.0, -0.11, (lo.y + hi.y + 1) / 2.0)
			add_child(water)

	multimesh(box(Vector3(1.0, 0.12, 1.0)), beds, bed_tints, vcol_tex_mat("rock_tex.png", 0.95), false)
	multimesh(box(Vector3(1.02, 0.62, 0.06)), banks, bank_tints, vcol_tex_mat("pit_wall.png", 0.95), false)

	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_texture = tex("lily_pad.png")
	pad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	pad_mat.alpha_scissor_threshold = 0.45
	pad_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pad_plane := PlaneMesh.new()
	pad_plane.size = Vector2(0.38, 0.38)
	multimesh(pad_plane, pads, pad_tints, pad_mat, false)

	var lotus_mat := StandardMaterial3D.new()
	lotus_mat.vertex_color_use_as_albedo = true
	lotus_mat.roughness = 0.6
	var lotus_mesh := SphereMesh.new()
	lotus_mesh.radius = 0.065
	lotus_mesh.height = 0.07
	lotus_mesh.radial_segments = 6
	lotus_mesh.rings = 2
	multimesh(faceted(lotus_mesh), lotuses, lotus_tints, lotus_mat, false)


# --- Beveled Pits & Sunken Shafts --------------------------------------------------------

func build_pits() -> void:
	var floors := []
	var floor_tints := []
	var walls := []
	var wall_tints := []
	var rims := []
	var rim_tints := []
	for y in height:
		for x in width:
			if floor_of(x, y) != "pit":
				continue
			var c := Vector3(x + 0.5, 0.0, y + 0.5)
			floors.append(Transform3D(Basis(), c + Vector3(0.0, -1.25, 0.0)))
			floor_tints.append(Color(0.04, 0.035, 0.04))
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var turn := Basis(Vector3.UP, PI * 0.5) if d.x != 0 else Basis()
				walls.append(Transform3D(turn, c + Vector3(d.x * 0.48, -0.58, d.y * 0.48)))
				wall_tints.append(Color(1.0, 0.96, 0.92) if d.y < 0 else Color(0.68, 0.64, 0.62))
				# Beveled earthen/stone rim collar around pit opening
				rims.append(Transform3D(turn, c + Vector3(d.x * 0.51, 0.035, d.y * 0.51)))
				rim_tints.append(jitter(Color(0.46, 0.39, 0.32), 0.05))
	var wall_mat := vcol_tex_mat("pit_wall.png", 0.96)
	var rim_mat := vcol_tex_mat("rock_tex.png", 0.92, Vector3(1.0, 0.5, 0.5))
	var floor_mat := StandardMaterial3D.new()
	floor_mat.vertex_color_use_as_albedo = true
	floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	multimesh(box(Vector3(1.0, 0.16, 1.0)), floors, floor_tints, floor_mat, false)
	multimesh(box(Vector3(1.02, 1.24, 0.06)), walls, wall_tints, wall_mat, false)
	multimesh(box(Vector3(1.12, 0.08, 0.12)), rims, rim_tints, rim_mat, true)


# --- Small Wooden Landing Docks by the Water Crossing ------------------------------------

func build_docks() -> void:
	var planks := []
	var plank_tints := []
	var posts := []
	var post_tints := []
	# Add subtle wooden pier planks on the dirt tiles right beside water blocker "3"
	for y in height:
		for x in width:
			if char_at(x, y) != "=":
				continue
			var touches_water := false
			for d in [Vector2i.UP, Vector2i.DOWN]:
				if floor_of(x, y + d.y) == "water":
					touches_water = true
			if not touches_water:
				continue
			var c := Vector3(x + 0.5, 0.03, y + 0.5)
			planks.append(Transform3D(Basis(), c))
			plank_tints.append(Color.WHITE)
			if char_at(x - 1, y) != "=":
				posts.append(Transform3D(Basis(), c + Vector3(-0.46, 0.24, 0.0)))
				post_tints.append(Color(0.82, 0.72, 0.60))
			if char_at(x + 1, y) != "=":
				posts.append(Transform3D(Basis(), c + Vector3(0.46, 0.24, 0.0)))
				post_tints.append(Color(0.82, 0.72, 0.60))
	multimesh(box(Vector3(1.02, 0.07, 0.96)), planks, plank_tints, vcol_tex_mat("wood_planks.png", 0.85), true)
	multimesh(box(Vector3(0.11, 0.52, 0.11)), posts, post_tints, vcol_tex_mat("bark_tex.png", 0.90), true)


# --- Illustrated Multi-Layered Pixel-Art Trees -------------------------------------------

func card_mesh(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	return q


func build_tree_cluster_mesh(scale_w: float, scale_h: float) -> ArrayMesh:
	# Crossed & tilted leaf cards forming a lush volumetric HD-2D canopy crown
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var configs := [
		[Vector3(0.0, 0.0, 0.0), Vector3(-0.32, 0.0, 0.0), 1.0],
		[Vector3(0.0, 0.18, -0.18), Vector3(-0.36, 0.52, 0.0), 0.92],
		[Vector3(0.12, -0.10, 0.16), Vector3(-0.28, -0.58, 0.0), 0.86],
		[Vector3(-0.18, 0.34, 0.04), Vector3(-0.42, 0.22, 0.0), 0.76],
		[Vector3(0.16, 0.42, -0.06), Vector3(-0.48, -0.25, 0.0), 0.68],
	]
	for cfg in configs:
		var pos: Vector3 = cfg[0]
		var rot: Vector3 = cfg[1]
		var sc: float = cfg[2]
		var b := Basis.from_euler(rot)
		var hw := scale_w * 0.5 * sc
		var hh := scale_h * 0.5 * sc
		var v0 := pos + b * Vector3(-hw, -hh, 0.0)
		var v1 := pos + b * Vector3(hw, -hh, 0.0)
		var v2 := pos + b * Vector3(hw, hh, 0.0)
		var v3 := pos + b * Vector3(-hw, hh, 0.0)
		st.set_uv(Vector2(0, 1)); st.add_vertex(v0)
		st.set_uv(Vector2(1, 1)); st.add_vertex(v1)
		st.set_uv(Vector2(1, 0)); st.add_vertex(v2)
		st.set_uv(Vector2(0, 1)); st.add_vertex(v0)
		st.set_uv(Vector2(1, 0)); st.add_vertex(v2)
		st.set_uv(Vector2(0, 0)); st.add_vertex(v3)
	st.generate_normals()
	return st.commit()


func build_trees() -> void:
	var trunks := []
	var trunk_tints := []
	var oaks := []
	var oak_tints := []
	var autumns := []
	var autumn_tints := []
	var pines := []
	var pine_tints := []

	for y in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			if char_at(x, y) != "#":
				continue
			if is_prop_spot(x, y) or rock_wall_kind(x, y) != "":
				continue
			if rng.randf() < 0.14:
				continue
			var base := Vector3(x + 0.5 + rng.randf_range(-0.22, 0.22), 0.0, y + 0.5 + rng.randf_range(-0.22, 0.22))
			var sz := rng.randf_range(0.92, 1.38)
			var yaw := rng.randf_range(-0.55, 0.55) # keep canopies mostly facing the camera
			var turn := Basis(Vector3.UP, yaw)
			trunks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sz, sz, sz)), base + Vector3(0.0, 0.36 * sz, 0.0)))
			trunk_tints.append(jitter(Color(0.92, 0.85, 0.78), 0.08))

			var roll := rng.randf()
			var near := area_of(x, y, 2)
			if roll < 0.36 or near == "TideLake" and roll < 0.52:
				pines.append(Transform3D(turn.scaled(Vector3(sz * 1.15, sz * 1.25, sz * 1.15)), base + Vector3(0.0, 1.12 * sz, 0.0)))
				pine_tints.append(jitter(Color(0.95, 1.0, 0.94), 0.08))
			elif roll < 0.45 and near != "TideLake":
				autumns.append(Transform3D(turn.scaled(Vector3(sz * 1.08, sz * 1.05, sz * 1.08)), base + Vector3(0.0, 1.15 * sz, 0.0)))
				autumn_tints.append(jitter(Color(1.0, 0.96, 0.88), 0.08))
			else:
				oaks.append(Transform3D(turn.scaled(Vector3(sz * 1.12, sz * 1.08, sz * 1.12)), base + Vector3(0.0, 1.15 * sz, 0.0)))
				oak_tints.append(jitter(Color(0.96, 1.0, 0.90), 0.10))

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.09
	trunk.bottom_radius = 0.17
	trunk.height = 0.76
	trunk.radial_segments = 6
	multimesh(faceted(trunk), trunks, trunk_tints, vcol_tex_mat("bark_tex.png", 0.95))

	var oak_mesh := build_tree_cluster_mesh(1.55, 1.38)
	multimesh(oak_mesh, oaks, oak_tints, foliage_mat, true)
	multimesh(oak_mesh, autumns, autumn_tints, autumn_mat, true)

	# Crossed upright scalloped pine cards
	var pine_st := SurfaceTool.new()
	pine_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for yaw_deg in [-24.0, 32.0, 90.0]:
		var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
		var hw := 0.82
		var hh := 0.96
		var v0 := b * Vector3(-hw, -hh, 0.0)
		var v1 := b * Vector3(hw, -hh, 0.0)
		var v2 := b * Vector3(hw, hh, 0.0)
		var v3 := b * Vector3(-hw, hh, 0.0)
		pine_st.set_uv(Vector2(0, 1)); pine_st.add_vertex(v0)
		pine_st.set_uv(Vector2(1, 1)); pine_st.add_vertex(v1)
		pine_st.set_uv(Vector2(1, 0)); pine_st.add_vertex(v2)
		pine_st.set_uv(Vector2(0, 1)); pine_st.add_vertex(v0)
		pine_st.set_uv(Vector2(1, 0)); pine_st.add_vertex(v2)
		pine_st.set_uv(Vector2(0, 0)); pine_st.add_vertex(v3)
	pine_st.generate_normals()
	multimesh(pine_st.commit(), pines, pine_tints, pine_mat, true)


# --- Terraced Stratified Cliffs & Basalt Cavern Walls ------------------------------------

func build_rock_walls() -> void:
	var gale_blocks := []
	var gale_tints := []
	var cave_blocks := []
	var cave_tints := []
	var ledge_caps := []
	var ledge_tints := []

	for y in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			var kind := rock_wall_kind(x, y)
			if kind == "":
				continue
			# Stepped terraced height — higher further back from open floor!
			var border := near_open(x, y)
			var h_base := rng.randf_range(1.15, 1.65) if border else rng.randf_range(1.9, 2.75)
			if kind == "EmberCaves":
				h_base += 0.35
			var c := Vector3(x + 0.5, h_base * 0.5, y + 0.5)
			var w_xz := Vector3(1.06, h_base, 1.06)
			var tf := Transform3D(Basis().scaled(w_xz), c)
			if kind == "GaleCliffs":
				gale_blocks.append(tf)
				gale_tints.append(jitter(Color(0.95, 0.85, 0.72), 0.06))
				if border:
					ledge_caps.append(Transform3D(Basis(), Vector3(x + 0.5, h_base + 0.03, y + 0.5)))
					ledge_tints.append(jitter(Color(0.90, 0.76, 0.58), 0.05))
			else:
				cave_blocks.append(tf)
				cave_tints.append(jitter(Color.WHITE, 0.05))

	multimesh(box(Vector3.ONE), gale_blocks, gale_tints, cliff_mat, true)
	multimesh(box(Vector3.ONE), cave_blocks, cave_tints, cave_wall_mat, true)
	multimesh(box(Vector3(1.08, 0.08, 1.08)), ledge_caps, ledge_tints, vcol_tex_mat("sand_tile.png", 0.96, Vector3(0.5, 0.5, 0.5)), true)


# --- Sculpted Textured Boulders & Wooden Fences ------------------------------------------

func sculpted_boulder_mesh(seed_val: int) -> ArrayMesh:
	var r_local := RandomNumberGenerator.new()
	r_local.seed = seed_val
	var st := SurfaceTool.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.48
	sphere.height = 0.72
	sphere.radial_segments = 8
	sphere.rings = 4
	st.create_from(sphere, 0)
	var mdt := MeshDataTool.new()
	mdt.create_from_surface(st.commit(), 0)
	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		# Flatten bottom & chisel slightly irregular planes so it reads as rock, not marshmallow
		if v.y < -0.15:
			v.y = -0.18
		var n := sin(v.x * 5.2 + seed_val) * cos(v.z * 4.8 - seed_val * 0.7) * 0.08
		v *= 1.0 + n
		v.y += sin(v.x * 3.0 + v.z * 2.5) * 0.04
		mdt.set_vertex(i, v)
	var out := ArrayMesh.new()
	mdt.commit_to_surface(out)
	var st2 := SurfaceTool.new()
	st2.create_from(out, 0)
	st2.deindex()
	st2.generate_normals()
	return st2.commit()


func build_boulders_and_fences() -> void:
	var lamps := lamp_spots()
	var rocks := []
	var rock_tints := []
	var posts := []
	var post_tints := []
	var rails := []
	var rail_tints := []
	var caps := []
	var cap_tints := []

	for y in height:
		for x in width:
			var ch := char_at(x, y)
			var c := Vector3(x + 0.5, 0.0, y + 0.5)
			if ch == "o" and not lamps.has(Vector2i(x, y)) and not is_root_cell(x, y):
				var s := rng.randf_range(0.86, 1.08)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.78, 1.02), s))
				rocks.append(Transform3D(b, c + Vector3(0.0, 0.20 * s, 0.0)))
				var area := area_of(x, y, 1)
				if area == "GaleCliffs":
					rock_tints.append(jitter(Color(0.95, 0.80, 0.62), 0.06))
				elif area == "EmberCaves":
					rock_tints.append(jitter(Color(0.42, 0.36, 0.39), 0.05))
				elif area == "Shrine":
					rock_tints.append(jitter(Color(0.90, 0.85, 0.76), 0.05))
				else:
					rock_tints.append(jitter(Color(0.76, 0.79, 0.72), 0.06))
			elif ch == "F":
				posts.append(Transform3D(Basis(), c + Vector3(-0.46, 0.36, 0.0)))
				post_tints.append(jitter(Color(0.92, 0.84, 0.76), 0.05))
				caps.append(Transform3D(Basis(), c + Vector3(-0.46, 0.73, 0.0)))
				cap_tints.append(Color(0.78, 0.66, 0.54))
				if char_at(x + 1, y) != "F":
					posts.append(Transform3D(Basis(), c + Vector3(0.46, 0.36, 0.0)))
					post_tints.append(jitter(Color(0.92, 0.84, 0.76), 0.05))
					caps.append(Transform3D(Basis(), c + Vector3(0.46, 0.73, 0.0)))
					cap_tints.append(Color(0.78, 0.66, 0.54))
				for h in [0.24, 0.50]:
					rails.append(Transform3D(Basis(), c + Vector3(0.0, h, 0.0)))
					rail_tints.append(jitter(Color(1.0, 0.94, 0.86), 0.04))

	multimesh(sculpted_boulder_mesh(77), rocks, rock_tints, vcol_tex_mat("rock_tex.png", 0.92, Vector3(1.5, 1.5, 1.5)), true)
	var wood_mat := vcol_tex_mat("wood_planks.png", 0.88)
	multimesh(box(Vector3(0.14, 0.72, 0.14)), posts, post_tints, wood_mat, true)
	multimesh(box(Vector3(0.18, 0.06, 0.18)), caps, cap_tints, wood_mat, true)
	multimesh(box(Vector3(1.02, 0.09, 0.06)), rails, rail_tints, wood_mat, true)


# --- Soft Illustrated Grass Tufts & Wildflowers ------------------------------------------

func build_grass() -> void:
	if grass_mat == null:
		grass_mat = ShaderMaterial.new()
		grass_mat.shader = load(SHADER_DIR + "grass_v2.gdshader")
		grass_mat.set_shader_parameter("tuft_tex", tex("grass_tuft.png"))
	build_grass_and_flowers()


func build_grass_and_flowers() -> void:
	# Crossed pair of soft rounded tuft cards
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for deg in [0.0, 72.0]:
		var b := Basis(Vector3.UP, deg_to_rad(deg))
		var hw := 0.22
		var hh := 0.28
		var v0 := b * Vector3(-hw, 0.0, 0.0)
		var v1 := b * Vector3(hw, 0.0, 0.0)
		var v2 := b * Vector3(hw, hh, 0.0)
		var v3 := b * Vector3(-hw, hh, 0.0)
		st.set_uv(Vector2(0, 1)); st.add_vertex(v0)
		st.set_uv(Vector2(1, 1)); st.add_vertex(v1)
		st.set_uv(Vector2(1, 0)); st.add_vertex(v2)
		st.set_uv(Vector2(0, 1)); st.add_vertex(v0)
		st.set_uv(Vector2(1, 0)); st.add_vertex(v2)
		st.set_uv(Vector2(0, 0)); st.add_vertex(v3)
	var tuft_mesh := st.commit()

	var tufts := []
	var tuft_tints := []
	var blooms := []
	var bloom_tints := []
	var flower_cols := [Color(1.0, 0.90, 0.42), Color(1.0, 0.62, 0.68), Color(0.82, 0.72, 1.0), Color(0.98, 0.98, 0.92)]

	for y in height:
		for x in width:
			var kind := floor_of(x, y)
			if kind != "grass" and kind != "dark":
				continue
			# Restraint = clean readability! 3-5 soft tufts per tile instead of 26 black needles
			var count := rng.randi_range(2, 5)
			for i in count:
				var p := Vector3(x + 0.12 + rng.randf() * 0.76, -0.02, y + 0.12 + rng.randf() * 0.76)
				var h_s := rng.randf_range(0.68, 1.18)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h_s, h_s, h_s))
				tufts.append(Transform3D(b, p))
				tuft_tints.append(jitter(Color.WHITE, 0.08) if kind == "grass" else jitter(Color(0.76, 0.86, 0.78), 0.06))
			if kind == "grass" and rng.randf() < 0.38:
				for i in rng.randi_range(1, 2):
					var fp := Vector3(x + 0.18 + rng.randf() * 0.64, 0.16 + rng.randf() * 0.08, y + 0.18 + rng.randf() * 0.64)
					blooms.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), fp))
					bloom_tints.append(flower_cols[rng.randi() % flower_cols.size()])

	multimesh(tuft_mesh, tufts, tuft_tints, grass_mat, false)

	var bloom := SphereMesh.new()
	bloom.radius = 0.048
	bloom.height = 0.06
	bloom.radial_segments = 5
	bloom.rings = 2
	var bmat := StandardMaterial3D.new()
	bmat.vertex_color_use_as_albedo = true
	bmat.roughness = 0.75
	multimesh(bloom, blooms, bloom_tints, bmat, false)


# --- Reeds Along Water Banks -------------------------------------------------------------

func build_reeds() -> void:
	var reed_mat := StandardMaterial3D.new()
	reed_mat.albedo_texture = tex("reed_tuft.png")
	reed_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	reed_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	reed_mat.alpha_scissor_threshold = 0.45
	reed_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for deg in [-15.0, 45.0]:
		var b := Basis(Vector3.UP, deg_to_rad(deg))
		var hw := 0.28
		var hh := 0.62
		st.set_uv(Vector2(0, 1)); st.add_vertex(b * Vector3(-hw, 0.0, 0.0))
		st.set_uv(Vector2(1, 1)); st.add_vertex(b * Vector3(hw, 0.0, 0.0))
		st.set_uv(Vector2(1, 0)); st.add_vertex(b * Vector3(hw, hh, 0.0))
		st.set_uv(Vector2(0, 1)); st.add_vertex(b * Vector3(-hw, 0.0, 0.0))
		st.set_uv(Vector2(1, 0)); st.add_vertex(b * Vector3(hw, hh, 0.0))
		st.set_uv(Vector2(0, 0)); st.add_vertex(b * Vector3(-hw, hh, 0.0))
	st.generate_normals()
	var reed_mesh := st.commit()

	var transforms := []
	var tints := []
	for y in height:
		for x in width:
			if floor_of(x, y) == "water" or char_at(x, y) == "#" or char_at(x, y) == "=":
				continue
			var by_water := false
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if floor_of(x + d.x, y + d.y) == "water":
					by_water = true
			if not by_water:
				continue
			for i in 2:
				var pos := Vector3(x + 0.15 + rng.randf() * 0.7, -0.02, y + 0.15 + rng.randf() * 0.7)
				var s := rng.randf_range(0.85, 1.25)
				transforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pos))
				tints.append(Color.WHITE)
	multimesh(reed_mesh, transforms, tints, reed_mat, false)


# --- Standing Stones (Stone Grove) -------------------------------------------------------

func build_standing_stones() -> void:
	var r: Array = AREAS["StoneGrove"]
	var stones := []
	var tints := []
	for y in range(r[1] - 1, r[3] + 2):
		for x in range(r[0] - 1, r[2] + 2):
			if char_at(x, y) != "#" or not near_open(x, y) or rng.randf() > 0.25:
				continue
			var h := rng.randf_range(1.1, 1.75)
			var b := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)).scaled(Vector3(0.46, h, 0.30))
			stones.append(Transform3D(b, Vector3(x + 0.5, h * 0.48, y + 0.5)))
			tints.append(jitter(Color(0.76, 0.80, 0.72), 0.06))
	multimesh(box(Vector3.ONE), stones, tints, vcol_tex_mat("rock_tex.png", 0.90), true)


# --- Inner Shrine Centerpiece ------------------------------------------------------------

func build_shrine() -> void:
	var cell := find_cell("A")
	if cell.x < 0:
		return
	var center := Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)
	shrine_center = center

	var stone := tex_mat("stone_tile.png", Vector3(2.0, 2.0, 2.0), 0.76)
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.82, 0.65, 0.34)
	trim.metallic = 0.65
	trim.roughness = 0.38

	# Stepped octagonal sandstone dais with inlaid bronze trim
	for step in 3:
		var r_top := 1.68 - step * 0.46
		var disc := CylinderMesh.new()
		disc.top_radius = r_top
		disc.bottom_radius = r_top + 0.07
		disc.height = 0.14
		disc.radial_segments = 8
		var m := MeshInstance3D.new()
		m.mesh = faceted(disc)
		m.material_override = stone
		m.position = center + Vector3(0.0, 0.09 + step * 0.13, 0.0)
		add_child(m)

		var ring := TorusMesh.new()
		ring.inner_radius = r_top - 0.03
		ring.outer_radius = r_top + 0.02
		ring.rings = 8
		ring.ring_segments = 4
		var rm := MeshInstance3D.new()
		rm.mesh = ring
		rm.material_override = trim
		rm.position = center + Vector3(0.0, 0.155 + step * 0.13, 0.0)
		rm.scale = Vector3(1.0, 0.4, 1.0)
		add_child(rm)

	# Four sculpted pedestal pillars with empty stone sockets until each gem is collected!
	gem_nodes.clear()
	gem_mats.clear()
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.14
	pillar.bottom_radius = 0.19
	pillar.height = 0.74
	pillar.radial_segments = 8
	var p_mesh := faceted(pillar)
	var cap_box := box(Vector3(0.32, 0.07, 0.32))
	var bowl_mesh := CylinderMesh.new()
	bowl_mesh.top_radius = 0.13
	bowl_mesh.bottom_radius = 0.09
	bowl_mesh.height = 0.06
	bowl_mesh.radial_segments = 6

	for i in 4:
		var angle := PI * 0.25 + i * PI * 0.5
		var spot := center + Vector3(cos(angle), 0.0, sin(angle)) * 1.28
		var p := MeshInstance3D.new()
		p.mesh = p_mesh
		p.material_override = stone
		p.position = spot + Vector3(0.0, 0.37, 0.0)
		add_child(p)
		var cap := MeshInstance3D.new()
		cap.mesh = cap_box
		cap.material_override = stone
		cap.position = spot + Vector3(0.0, 0.75, 0.0)
		add_child(cap)
		var bowl := MeshInstance3D.new()
		bowl.mesh = faceted(bowl_mesh)
		bowl.material_override = trim
		bowl.position = spot + Vector3(0.0, 0.80, 0.0)
		add_child(bowl)

		var g := SphereMesh.new()
		g.radius = 0.13
		g.height = 0.30
		g.radial_segments = 5
		g.rings = 2
		var gm := StandardMaterial3D.new()
		gm.albedo_color = GEM_COLORS[i]
		gm.emission_enabled = true
		gm.emission = GEM_COLORS[i]
		gm.emission_energy_multiplier = 1.4
		gm.roughness = 0.15
		var gem := MeshInstance3D.new()
		gem.mesh = faceted(g)
		gem.material_override = gm
		gem.position = spot + Vector3(0.0, 0.94, 0.0)
		gem.visible = Progress.has_gem(GEM_IDS[i])
		add_child(gem)
		gem_nodes.append(gem)
		gem_mats.append(gm)

	# Floating central ancient crystal + counter-rotating bronze rune rings
	var holder := Node3D.new()
	holder.position = center
	add_child(holder)
	crystal = MeshInstance3D.new()
	var shard := SphereMesh.new()
	shard.radius = 0.24
	shard.height = 0.78
	shard.radial_segments = 6
	shard.rings = 2
	crystal.mesh = faceted(shard)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(1.0, 0.90, 0.62)
	cm.emission_enabled = true
	cm.emission = Color(1.0, 0.80, 0.38)
	cm.emission_energy_multiplier = 1.7
	cm.roughness = 0.15
	crystal.material_override = cm
	holder.add_child(crystal)

	rune_ring_a = MeshInstance3D.new()
	var ta := TorusMesh.new()
	ta.inner_radius = 0.42
	ta.outer_radius = 0.46
	ta.rings = 24
	ta.ring_segments = 6
	rune_ring_a.mesh = ta
	rune_ring_a.material_override = trim
	rune_ring_a.position.y = 1.24
	holder.add_child(rune_ring_a)

	rune_ring_b = MeshInstance3D.new()
	var tb := TorusMesh.new()
	tb.inner_radius = 0.56
	tb.outer_radius = 0.59
	tb.rings = 24
	tb.ring_segments = 6
	rune_ring_b.mesh = tb
	rune_ring_b.material_override = trim
	rune_ring_b.position.y = 1.24
	holder.add_child(rune_ring_b)

	var halo := make_halo(center + Vector3(0.0, 1.24, 0.0), Color(1.0, 0.86, 0.48, 0.38), 2.3)
	add_child(halo)
	add_child(make_flare(center + Vector3(0.0, 1.24, 0.0), Color(1.0, 0.90, 0.56, 0.72), 1.9))

	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.84, 0.48)
	glow.light_energy = 1.4
	glow.omni_range = 5.2
	glow.position = center + Vector3(0.0, 1.35, 0.0)
	add_child(glow)
	shrine_light = glow

	var sparkles := sparkle_particles(Color(1.0, 0.88, 0.52), 26)
	sparkles.position = center + Vector3(0.0, 0.55, 0.0)
	sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkles.emission_sphere_radius = 1.1
	sparkles.direction = Vector3.UP
	sparkles.initial_velocity_min = 0.2
	sparkles.initial_velocity_max = 0.55
	sparkles.gravity = Vector3.ZERO
	add_child(sparkles)


func make_halo(at: Vector3, color: Color, size: float) -> Sprite3D:
	var h := Sprite3D.new()
	h.texture = tex("glow_halo.png")
	h.pixel_size = size / 64.0
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.shaded = false
	h.modulate = color
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.no_depth_test = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex("glow_halo.png")
	m.albedo_color = color
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	h.material_override = m
	h.position = at
	return h


func make_flare(at: Vector3, color: Color, size: float) -> Sprite3D:
	var f := Sprite3D.new()
	f.texture = tex("lantern_flare.png")
	f.pixel_size = size / 64.0
	f.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.shaded = false
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex("lantern_flare.png")
	m.albedo_color = color
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	f.material_override = m
	f.position = at
	return f


# --- Props: Wrought-Iron Lanterns, Windmill, Cottage ------------------------------------

func build_props() -> void:
	for spot in lamp_spots():
		add_lantern(Vector3(spot.x + 0.5, 0.0, spot.y + 0.5))
	# The forest around the Life Tree glade has a great stump and a hollow log where
	# the village's windmill and cottage used to be.
	if char_at(int(WINDMILL_AT.x), int(WINDMILL_AT.y)) == "#":
		glade.add_stump(Vector3(WINDMILL_AT.x, 0.0, WINDMILL_AT.y))
	if char_at(int(COTTAGE_AT.x), int(COTTAGE_AT.y)) == "#":
		glade.add_hollow_log(Vector3(COTTAGE_AT.x, 0.0, COTTAGE_AT.y))


func add_lantern(spot: Vector3) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.17, 0.19)
	iron.metallic = 0.65
	iron.roughness = 0.48
	var stone := tex_mat("rock_tex.png", Vector3.ONE, 0.88)

	# Carved stone plinth base
	var plinth := MeshInstance3D.new()
	plinth.mesh = box(Vector3(0.42, 0.24, 0.42))
	plinth.material_override = stone
	plinth.position = spot + Vector3(0.0, 0.12, 0.0)
	add_child(plinth)

	# Tapered iron post + bracket arm + hanging lantern cage
	var post := MeshInstance3D.new()
	post.mesh = box(Vector3(0.10, 1.55, 0.10))
	post.material_override = iron
	post.position = spot + Vector3(0.0, 0.98, 0.0)
	add_child(post)

	var collar := MeshInstance3D.new()
	collar.mesh = box(Vector3(0.20, 0.08, 0.20))
	collar.material_override = iron
	collar.position = spot + Vector3(0.0, 1.72, 0.0)
	add_child(collar)

	var arm := MeshInstance3D.new()
	arm.mesh = box(Vector3(0.44, 0.07, 0.07))
	arm.material_override = iron
	arm.position = spot + Vector3(0.20, 1.68, 0.0)
	add_child(arm)

	# Lantern cap
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.20
	cone.height = 0.14
	cone.radial_segments = 4
	roof.mesh = faceted(cone)
	roof.material_override = iron
	roof.position = spot + Vector3(0.36, 1.56, 0.0)
	roof.rotation.y = PI * 0.25
	add_child(roof)

	# Glowing amber glass lantern core + soft additive halo
	var glass := MeshInstance3D.new()
	glass.mesh = box(Vector3(0.20, 0.24, 0.20))
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.88, 0.56)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.72, 0.30)
	gm.emission_energy_multiplier = 2.8
	glass.material_override = gm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = spot + Vector3(0.36, 1.38, 0.0)
	add_child(glass)

	add_child(make_halo(glass.position, Color(1.0, 0.76, 0.36, 0.45), 1.6))
	add_child(make_flare(glass.position, Color(1.0, 0.88, 0.50, 0.88), 1.5))

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.76, 0.40)
	light.light_energy = 1.25
	light.omni_range = 3.6
	light.position = glass.position
	add_child(light)
	lantern_lights.append(light)


func add_windmill(spot: Vector3) -> void:
	var tower := CylinderMesh.new()
	tower.top_radius = 0.52
	tower.bottom_radius = 0.80
	tower.height = 2.4
	tower.radial_segments = 8
	var t := MeshInstance3D.new()
	t.mesh = faceted(tower)
	t.material_override = tex_mat("plaster_wall.png", Vector3(2.0, 2.0, 1.0), 0.90)
	t.position = spot + Vector3(0.0, 1.2, 0.0)
	add_child(t)

	var base := MeshInstance3D.new()
	var bd := CylinderMesh.new()
	bd.top_radius = 0.82
	bd.bottom_radius = 0.88
	bd.height = 0.52
	bd.radial_segments = 8
	base.mesh = faceted(bd)
	base.material_override = tex_mat("rock_tex.png", Vector3(2.0, 1.0, 1.0), 0.92)
	base.position = spot + Vector3(0.0, 0.26, 0.0)
	add_child(base)

	var cap := CylinderMesh.new()
	cap.top_radius = 0.02
	cap.bottom_radius = 0.68
	cap.height = 0.78
	cap.radial_segments = 8
	var c := MeshInstance3D.new()
	c.mesh = faceted(cap)
	c.material_override = tex_mat("roof_shingles.png", Vector3(2.5, 1.5, 1.0), 0.84)
	c.position = spot + Vector3(0.0, 2.75, 0.0)
	add_child(c)

	windmill_blades = Node3D.new()
	windmill_blades.position = spot + Vector3(0.0, 2.05, 0.68)
	add_child(windmill_blades)
	var wood := tex_mat("wood_planks.png", Vector3(1.0, 2.0, 1.0), 0.85)
	var sail := StandardMaterial3D.new()
	sail.albedo_color = Color(0.96, 0.92, 0.82)
	sail.roughness = 0.92
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI * 0.5
		windmill_blades.add_child(arm)
		var beam := MeshInstance3D.new()
		beam.mesh = box(Vector3(0.07, 1.4, 0.06))
		beam.material_override = wood
		beam.position.y = 0.7
		arm.add_child(beam)
		var cloth := MeshInstance3D.new()
		cloth.mesh = box(Vector3(0.28, 0.96, 0.02))
		cloth.material_override = sail
		cloth.position = Vector3(0.17, 0.84, -0.02)
		arm.add_child(cloth)
	var spin := create_tween().set_loops()
	spin.tween_property(windmill_blades, "rotation:z", -TAU, 7.5).from(0.0)


func add_cottage(spot: Vector3) -> void:
	var stone := tex_mat("rock_tex.png", Vector3(2.0, 0.6, 1.0), 0.92)
	var wood := tex_mat("wood_planks.png", Vector3(1.0, 1.0, 1.0), 0.88)

	var found := MeshInstance3D.new()
	found.mesh = box(Vector3(2.38, 0.24, 1.98))
	found.material_override = stone
	found.position = spot + Vector3(0.0, 0.12, 0.0)
	add_child(found)

	var body := MeshInstance3D.new()
	body.mesh = box(Vector3(2.26, 1.15, 1.86))
	body.material_override = tex_mat("plaster_wall.png", Vector3(2.0, 1.0, 1.0), 0.90)
	body.position = spot + Vector3(0.0, 0.76, 0.0)
	add_child(body)

	# Timber corner beams
	for sx in [-1.12, 1.12]:
		var beam := MeshInstance3D.new()
		beam.mesh = box(Vector3(0.12, 1.18, 1.90))
		beam.material_override = wood
		beam.position = spot + Vector3(sx, 0.76, 0.0)
		add_child(beam)

	var prism := PrismMesh.new()
	prism.size = Vector3(2.58, 0.98, 2.34)
	var top := MeshInstance3D.new()
	top.mesh = prism
	top.material_override = tex_mat("roof_shingles.png", Vector3(2.4, 1.6, 1.0), 0.82)
	top.position = spot + Vector3(0.0, 1.78, 0.0)
	top.rotation_degrees.y = 90.0
	add_child(top)

	var chimney := MeshInstance3D.new()
	chimney.mesh = box(Vector3(0.32, 0.82, 0.32))
	chimney.material_override = stone
	chimney.position = spot + Vector3(-0.65, 2.08, -0.35)
	add_child(chimney)

	var door := MeshInstance3D.new()
	door.mesh = box(Vector3(0.46, 0.74, 0.06))
	door.material_override = wood
	door.position = spot + Vector3(-0.48, 0.56, 0.94)
	add_child(door)

	var window := MeshInstance3D.new()
	window.mesh = box(Vector3(0.42, 0.36, 0.05))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.88, 0.58)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.76, 0.38)
	glass.emission_energy_multiplier = 1.9
	window.material_override = glass
	window.position = spot + Vector3(0.46, 0.78, 0.94)
	add_child(window)
	add_child(make_halo(window.position + Vector3(0.0, 0.0, 0.1), Color(1.0, 0.78, 0.40, 0.36), 1.3))
	add_child(make_flare(window.position + Vector3(0.0, 0.0, 0.12), Color(1.0, 0.90, 0.56, 0.72), 1.25))


# --- Cozy Village & Shrine Entrance Dressing (visual only, zero collision change) --------

func _add_barrel(pos: Vector3) -> void:
	var wood := tex_mat("wood_planks.png", Vector3(1.5, 1.0, 1.0), 0.84)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.20, 0.21, 0.23)
	iron.metallic = 0.65
	iron.roughness = 0.45
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.20
	cyl.bottom_radius = 0.18
	cyl.height = 0.46
	cyl.radial_segments = 10
	body.mesh = cyl
	body.material_override = wood
	body.position = pos + Vector3(0.0, 0.23, 0.0)
	add_child(body)
	for hy in [0.11, 0.36]:
		var hoop := MeshInstance3D.new()
		var hcyl := CylinderMesh.new()
		hcyl.top_radius = 0.212
		hcyl.bottom_radius = 0.212
		hcyl.height = 0.045
		hcyl.radial_segments = 10
		hoop.mesh = hcyl
		hoop.material_override = iron
		hoop.position = pos + Vector3(0.0, hy, 0.0)
		add_child(hoop)


func _add_crate(pos: Vector3, sz := 0.38, yaw := 0.0) -> void:
	var wood := tex_mat("wood_planks.png", Vector3.ONE, 0.86, 0.0, Color(0.92, 0.82, 0.68))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.22, 0.20, 0.18)
	iron.metallic = 0.5
	iron.roughness = 0.5
	var c := MeshInstance3D.new()
	c.mesh = box(Vector3(sz, sz, sz))
	c.material_override = wood
	c.position = pos + Vector3(0.0, sz * 0.5, 0.0)
	c.rotation.y = yaw
	add_child(c)
	var trim := MeshInstance3D.new()
	trim.mesh = box(Vector3(sz + 0.025, 0.05, sz + 0.025))
	trim.material_override = iron
	trim.position = pos + Vector3(0.0, sz * 0.86, 0.0)
	trim.rotation.y = yaw
	add_child(trim)


func _add_flower_planter(pos: Vector3) -> void:
	var wood := tex_mat("wood_planks.png", Vector3(1.2, 0.6, 1.0), 0.88, 0.0, Color(0.84, 0.68, 0.52))
	var box_m := MeshInstance3D.new()
	box_m.mesh = box(Vector3(0.76, 0.22, 0.34))
	box_m.material_override = wood
	box_m.position = pos + Vector3(0.0, 0.11, 0.0)
	add_child(box_m)
	var bush_mat := StandardMaterial3D.new()
	bush_mat.albedo_texture = tex("bush_cluster.png")
	bush_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bush_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	bush_mat.alpha_scissor_threshold = 0.45
	bush_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(0.56, 0.46)
	for ox in [-0.18, 0.18]:
		var leaf := MeshInstance3D.new()
		leaf.mesh = q
		leaf.material_override = bush_mat
		leaf.position = pos + Vector3(ox, 0.32, 0.0)
		leaf.rotation.x = -0.25
		leaf.rotation.y = ox * 1.4
		add_child(leaf)


func build_village_dressing() -> void:
	var a := find_cell("A")
	if a.x < 0:
		return
	var stone := tex_mat("rock_tex.png", Vector3.ONE, 0.86, 0.0, Color(0.86, 0.82, 0.75))
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.86, 0.66, 0.30)
	bronze.metallic = 0.72
	bronze.roughness = 0.34

	# Carved bronze-capped stone bollards flanking the south Shrine entrance gap
	for bx in [a.x - 1.15, a.x + 2.15]:
		var p := Vector3(bx, 0.0, a.y + 9.25)
		var post := MeshInstance3D.new()
		post.mesh = box(Vector3(0.32, 0.62, 0.32))
		post.material_override = stone
		post.position = p + Vector3(0.0, 0.31, 0.0)
		add_child(post)
		var cap := MeshInstance3D.new()
		cap.mesh = box(Vector3(0.38, 0.10, 0.38))
		cap.material_override = bronze
		cap.position = p + Vector3(0.0, 0.65, 0.0)
		add_child(cap)

	# (The glade is a forest now: the village's barrels and crates are gone.)

	# Cozy berry-flower planters lining the front fences south of the Shrine plaza
	for fx in [a.x - 4.5, a.x - 3.0, a.x + 4.0, a.x + 5.5]:
		_add_flower_planter(Vector3(fx, 0.0, a.y + 10.65))

	# Flat warm stepping-stone pavers on the dry dirt Shrine entrance (never over water!)
	var paver_mat := tex_mat("stone_tile.png", Vector3(0.5, 0.5, 0.5), 0.80, 0.0, Color(0.92, 0.85, 0.72))
	for i in 2:
		var z := a.y + 9.2 + i * 0.55
		var off_x := 0.55 if (i % 2 == 0) else 1.35
		var px := int(floor(a.x + off_x))
		var py := int(floor(z))
		if floor_of(px, py) == "water":
			continue
		var paver := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.28 + (i % 2) * 0.04
		cyl.bottom_radius = cyl.top_radius + 0.03
		cyl.height = 0.05
		cyl.radial_segments = 7
		paver.mesh = faceted(cyl)
		paver.material_override = paver_mat
		paver.position = Vector3(a.x + off_x, 0.025, z)
		paver.scale = Vector3(1.25, 1.0, 0.85)
		paver.rotation.y = i * 0.6
		add_child(paver)


# --- Ember Caves Crystals, Warm Lights & Floor Fissures ---------------------------------

func build_cave_features() -> void:
	var r: Array = AREAS["EmberCaves"]
	var spots: Array[Vector2i] = []
	for y in range(r[1] - 1, r[3] + 2):
		for x in range(r[0] - 1, r[2] + 2):
			if rock_wall_kind(x, y) == "EmberCaves" and near_open(x, y):
				spots.append(Vector2i(x, y))
	spots.shuffle()

	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.52, 0.18)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.42, 0.12)
	glow.emission_energy_multiplier = 3.2
	glow.roughness = 0.2

	var shard := SphereMesh.new()
	shard.radius = 0.16
	shard.height = 0.65
	shard.radial_segments = 5
	shard.rings = 2
	var mesh := faceted(shard)

	for i in mini(spots.size(), 16):
		var c: Vector2i = spots[i]
		var out_dir := Vector3.ZERO
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if char_at(c.x + d.x, c.y + d.y) != "#":
				out_dir = Vector3(d.x, 0.0, d.y)
				break
		var cluster := Node3D.new()
		cluster.position = Vector3(c.x + 0.5, 0.28, c.y + 0.5) + out_dir * 0.62
		add_child(cluster)
		for k in 2:
			var m := MeshInstance3D.new()
			m.mesh = mesh
			m.material_override = glow
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position = Vector3((k - 0.5) * 0.18, k * 0.08, 0.0)
			m.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
			m.scale = Vector3.ONE * rng.randf_range(0.75, 1.25)
			cluster.add_child(m)
		if i < 6:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.56, 0.22)
			light.light_energy = 2.8
			light.omni_range = 6.8
			light.position = cluster.position + out_dir * 0.35 + Vector3(0.0, 0.65, 0.0)
			add_child(light)
			add_child(make_halo(cluster.position + Vector3(0.0, 0.32, 0.0), Color(1.0, 0.46, 0.14, 0.48), 1.8))

	# Gentle rising ember motes
	var embers := sparkle_particles(Color(1.0, 0.54, 0.20), 36)
	embers.lifetime = 4.2
	embers.position = Vector3((r[0] + r[2]) / 2.0 + 0.5, 0.3, (r[1] + r[3]) / 2.0 + 0.5)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3((r[2] - r[0]) / 2.0, 0.2, (r[3] - r[1]) / 2.0)
	embers.direction = Vector3.UP
	embers.spread = 28.0
	embers.initial_velocity_min = 0.22
	embers.initial_velocity_max = 0.55
	embers.gravity = Vector3.ZERO
	add_child(embers)


# --- Atmospheric Particles ---------------------------------------------------------------

func build_particles() -> void:
	var presets := [
		[Vector3(29.5, 0.9, 20.5), Vector3(8, 0.7, 7), Color(1.0, 0.92, 0.56), 24],  # Shrine golden pollen
		[Vector3(10.0, 0.8, 20.0), Vector3(7, 0.7, 9), Color(0.84, 1.0, 0.52), 26],  # Stone Grove fireflies
		[Vector3(50.5, 0.7, 20.0), Vector3(7, 0.6, 9), Color(0.70, 0.96, 1.0), 22],  # Tide Lake mist motes
		[Vector3(29.5, 0.8, 5.0), Vector3(11, 0.5, 3), Color(1.0, 0.86, 0.62), 20],  # Gale Cliffs sunlit dust
	]
	for p in presets:
		var flies := sparkle_particles(p[2], p[3])
		flies.lifetime = 5.5
		flies.position = p[0]
		flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		flies.emission_box_extents = p[1]
		flies.direction = Vector3(1.0, 0.25, 0.15)
		flies.spread = 160.0
		flies.initial_velocity_min = 0.06
		flies.initial_velocity_max = 0.22
		flies.gravity = Vector3.ZERO
		add_child(flies)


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


# --- Victory Light Beam ------------------------------------------------------------------

func light_up_shrine() -> void:
	if crystal == null:
		return
	var m: StandardMaterial3D = crystal.material_override
	var t := create_tween().set_parallel()
	t.tween_property(m, "emission_energy_multiplier", 4.2, 1.0)
	t.tween_property(shrine_light, "light_energy", 2.8, 1.0)
	t.tween_property(shrine_light, "omni_range", 9.5, 1.0)
	var beam := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.34
	c.bottom_radius = 0.72
	c.height = 13.0
	beam.mesh = c
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(1.0, 0.80, 0.34, 0.0)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = shrine_center + Vector3(0.0, 6.5, 0.0)
	add_child(beam)
	t.tween_property(bm, "albedo_color:a", 0.24, 1.2)

	var shower := sparkle_particles(Color(1.0, 0.90, 0.54), 84)
	shower.position = shrine_center + Vector3(0.0, 1.1, 0.0)
	shower.lifetime = 2.4
	shower.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	shower.emission_sphere_radius = 1.25
	shower.direction = Vector3.UP
	shower.spread = 55.0
	shower.initial_velocity_min = 1.4
	shower.initial_velocity_max = 3.2
	shower.gravity = Vector3(0.0, -0.8, 0.0)
	add_child(shower)
