extends Node3D
## Mirrors every Sprite2D from the 2D level as a crisp upright Sprite3D in view3d_v2,
## plus upgrades presentation:
## - Soft feathered ground contact shadows under hero, guards, books, and floating rewards.
## - Books gently bob and rock toward the camera (max ±11°, never turning edge-on!)
##   with a subtle warm golden ground glow aura so they pop cleanly off every biome.
## - Swimming heroes get an animated white water ripple ring on the water surface.

const FALL_TIME := 0.6
const FEET := 5.0
const LEAN := -20.0
const SKIP_NAMES := ["Shadow"]
const SKIP_UNDER := ["GemStands", "Story", "CaravanMerchant"]   # story & caravan are 3D models

var level: Node2D
var view: Node3D
var twins := {}       # Sprite2D -> Sprite3D
var shadows := {}     # Sprite2D -> MeshInstance3D (soft contact shadow)
var book_auras := {}  # Sprite2D -> MeshInstance3D (warm glow disc on ground)
var ripples := {}     # Sprite2D -> MeshInstance3D (water ripple ring)

var _shadow_mat: StandardMaterial3D
var _aura_mat: StandardMaterial3D
var _ripple_mat: StandardMaterial3D
var _disc_mesh: PlaneMesh


func _ready() -> void:
	_disc_mesh = PlaneMesh.new()
	_disc_mesh.size = Vector2(0.88, 0.88)

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = load("res://view3d_v2/textures/blob_shadow.png")
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mat.albedo_color = Color(0.10, 0.14, 0.18, 0.62)

	_aura_mat = StandardMaterial3D.new()
	_aura_mat.albedo_texture = load("res://view3d_v2/textures/glow_halo.png")
	_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_aura_mat.albedo_color = Color(1.0, 0.66, 0.34, 0.48)

	_ripple_mat = StandardMaterial3D.new()
	_ripple_mat.albedo_texture = load("res://view3d_v2/textures/water_ripple.png")
	_ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ripple_mat.albedo_color = Color(0.92, 0.99, 1.0, 0.72)

	for node in level.find_children("*", "Sprite2D", true, false):
		add_twin(node)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Sprite2D and level.is_ancestor_of(node):
		add_twin.call_deferred(node)


func wanted(s: Node) -> bool:
	if not is_instance_valid(s) or not s is Sprite2D or not s.is_inside_tree() or twins.has(s):
		return false
	if s.name in SKIP_NAMES:
		return false
	if ground_node(s).is_in_group("holes"):
		return false
	if s.name == "Sprite" and s.get_parent().is_in_group("chests"):
		return false
	var owner_node := s.get_parent()
	if s.name == "Sprite" and owner_node.has_method("cut") and owner_node.get("kind") in [0, 3]:
		return false
	if s.name == "Sprite" and owner_node.scene_file_path == "res://items/bomb.tscn":
		return false
	if s.name == "Sprite" and owner_node.is_in_group("guards"):
		return false # guards are 3D polygonal models in things_3d_v2.gd / dungeon_view_3d.gd
	if s.get_canvas_layer_node() != null:
		return false
	var p := s.get_parent()
	while p and p != level:
		if p.name in SKIP_UNDER:
			return false
		p = p.get_parent()
	return true


func add_twin(s: Variant) -> void:
	if not is_instance_valid(s) or not s is Sprite2D or not wanted(s):
		return
	var t := Sprite3D.new()
	t.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	t.shaded = false
	t.double_sided = true
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	t.set_meta("flat", is_flat(s))
	add_child(t)
	twins[s] = t

	var body := ground_node(s)
	if not t.get_meta("flat") and DisplayServer.get_name() != "headless":
		if (body.is_in_group("heroes") or body.is_in_group("heart_pickups")) and s.name != "Slash":
			var sh := MeshInstance3D.new()
			sh.mesh = _disc_mesh
			sh.material_override = _shadow_mat
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(sh)
			shadows[s] = sh
		if body.is_in_group("heart_pickups"):
			var au := MeshInstance3D.new()
			au.mesh = _disc_mesh
			au.material_override = _aura_mat
			au.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(au)
			book_auras[s] = au
		if body.is_in_group("heroes") and s.name != "Slash":
			var rp := MeshInstance3D.new()
			rp.mesh = _disc_mesh
			rp.material_override = _ripple_mat
			rp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rp.visible = false
			add_child(rp)
			ripples[s] = rp

	s.tree_exiting.connect(_on_sprite_gone.bind(s), CONNECT_ONE_SHOT)
	copy(s, t)


func _on_sprite_gone(s: Sprite2D) -> void:
	var t: Sprite3D = twins.get(s)
	if t:
		t.queue_free()
	twins.erase(s)
	for dict in [shadows, book_auras, ripples]:
		var n: Node = dict.get(s)
		if n:
			n.queue_free()
		dict.erase(s)


func is_flat(s: Sprite2D) -> bool:
	var body := ground_node(s)
	if body.is_in_group("holes"):
		return true
	var path := s.texture.resource_path if s.texture else ""
	return "hole" in path or "water" in path


func ground_node(s: Sprite2D) -> Node2D:
	var p := s.get_parent()
	while p and p != level:
		if p is CollisionObject2D:
			return p
		p = p.get_parent()
	return s.get_parent() if s.get_parent() is Node2D and s.get_parent() != level else s


func _process(_delta: float) -> void:
	for s in twins:
		if is_instance_valid(s):
			copy(s, twins[s])


func copy(s: Sprite2D, t: Sprite3D) -> void:
	# Chest rewards and books stay registered in `twins` for test compatibility, while
	# things_3d_v2 draws real rotating 3D models in their place.
	var is_chest_reward: bool = s.name == "Reward" and s.get_parent() != null and s.get_parent().is_in_group("chests")
	var is_3d_book: bool = s.get_parent() != null and is_book(s.get_parent())
	var shown := s.is_visible_in_tree() and s.texture != null and not is_chest_reward and not is_3d_book
	t.visible = shown
	var sh: MeshInstance3D = shadows.get(s)
	var au: MeshInstance3D = book_auras.get(s)
	var rp: MeshInstance3D = ripples.get(s)
	if not shown:
		if sh: sh.visible = false
		if au: au.visible = false
		if rp: rp.visible = false
		return

	if t.texture != s.texture:
		t.texture = s.texture
	t.hframes = s.hframes
	t.vframes = s.vframes
	t.frame = s.frame
	t.region_enabled = s.region_enabled
	if s.region_enabled:
		t.region_rect = s.region_rect
	t.flip_h = s.flip_h
	t.flip_v = s.flip_v
	t.centered = true

	var sc := s.global_scale
	t.pixel_size = absf(sc.y) / 16.0
	t.scale = Vector3(absf(sc.x / sc.y) if sc.y != 0.0 else 1.0, 1.0, 1.0)

	var colour := s.self_modulate
	var p: Node = s
	while p and p is CanvasItem:
		colour *= p.modulate
		if p == level:
			break
		p = p.get_parent()
	t.modulate = colour
	t.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD if colour.a >= 0.99 else SpriteBase3D.ALPHA_CUT_DISABLED
	t.transparent = true

	var rect := s.get_rect()
	var middle: Vector2 = s.global_transform * rect.get_center()
	var base: Vector2 = ground_node(s).global_position

	if t.get_meta("flat"):
		t.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		t.position = Vector3(middle.x / 16.0, 0.03, middle.y / 16.0)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return

	var up := (base.y + FEET - middle.y) / 16.0
	# Root-cause fix: hero_slash.png is 128x128 per frame (double the 64x64 walk sheet)
	# with huge transparent margins. Clamping `up` by rect.size.y teleported the hero
	# ~1 tile into the sky on every sword swing! Keep Slash anchored identically to Sprite.
	if s.name != "Slash":
		var half := rect.size.y * absf(sc.y) / 32.0
		up = maxf(up, half - 0.16)
	var body := ground_node(s)
	var falling: bool = body.has_method("is_falling") and body.is_falling()
	if falling:
		up -= clampf(body.fall_time / FALL_TIME, 0.0, 1.0) * 1.15

	var swimming: bool = body.is_in_group("heroes") and view != null and view.floor_of(floori(base.x / 16.0), floori(base.y / 16.0)) == "water"
	if swimming:
		up -= 0.36

	var t_now := Time.get_ticks_msec() / 1000.0
	var tilt_z := -s.global_rotation
	var turn_y := 0.0
	if is_book(body) or body.is_in_group("heart_pickups"):
		var phase := t_now + base.x * 0.19 + base.y * 0.11
		if is_book(body):
			# Books always face the camera cleanly — lively bob & gentle rock, never edge-on!
			up += 0.24 + sin(phase * 2.4) * 0.08
			turn_y = sin(phase * 1.4) * 0.18
			tilt_z += sin(phase * 1.8) * 0.10
			var pulse := 1.18 + sin(phase * 3.0) * 0.12
			t.modulate = colour * Color(pulse, pulse * 0.96, pulse * 0.90)
		if au:
			au.visible = true
			au.position = Vector3(base.x / 16.0, 0.045, base.y / 16.0)
			var base_sz := 1.05 if is_book(body) else 0.72
			var asize := base_sz + sin(phase * 2.6) * 0.12
			au.scale = Vector3(asize, 1.0, asize)

	if sh:
		sh.visible = not falling and not swimming
		sh.position = Vector3(base.x / 16.0, 0.04 if view != null and view.floor_of(floori(base.x / 16.0), floori(base.y / 16.0)) == "stone" else 0.025, base.y / 16.0)
		var sh_scale := 0.62 if is_book(body) else (0.52 if body.is_in_group("heart_pickups") else (0.78 if body.is_in_group("enemies") else 0.96))
		sh.scale = Vector3(sh_scale, 1.0, sh_scale * 0.78)

	if rp:
		rp.visible = swimming and not falling
		if rp.visible:
			var pulse_r := 1.25 + fmod(t_now * 0.85, 1.0) * 0.65
			rp.position = Vector3(base.x / 16.0, -0.075, base.y / 16.0)
			rp.scale = Vector3(pulse_r, 1.0, pulse_r)

	var shield_nudge := (0.28 * signf(s.z_index)) if s.name == "Shield" else 0.0
	var z_nudge := 0.02 * s.z_index + (0.06 if s.name == "Slash" else 0.0) + shield_nudge
	t.position = Vector3(middle.x / 16.0, up, base.y / 16.0 + z_nudge)
	t.rotation = Vector3(deg_to_rad(LEAN), turn_y, tilt_z)
	t.render_priority = clampi(s.z_index, -10, 10)


func is_book(body: Node) -> bool:
	return body.scene_file_path == "res://book/book.tscn"
