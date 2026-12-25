extends Node3D
## Gives every Sprite2D of the 2D level an upright Sprite3D twin that copies it each frame:
## its picture, frame, flip, colour and whether it shows. So the hero, guards, chests,
## books, blockers, bombs and bursts all show in the 2.5D view without their own code,
## and anything added later (a bomb, a reward rising out of a chest, a friend's hero) is
## picked up as it enters the tree.
##
## Height: a 2D top-down sprite is drawn a little above the point it stands on. Its feet
## are taken to be 5 pixels below that point (where the hero's shadow sits), so a sprite
## drawn higher up in 2D, like the hero in the middle of a jump, stands higher in 3D.

const FALL_TIME := 0.6         # seconds a fall takes, as in player/player.gd
const FEET := 5.0               # pixels below the body's point where the feet are
const LEAN := -18.0             # degrees the pictures lean back toward the camera
## Sprites the 3D world already draws in its own way, or that make no sense standing up.
const SKIP_NAMES := ["Shadow"]
const SKIP_UNDER := ["GemStands"]

var level: Node2D
var view: Node3D               # view_3d.gd, to know where the water is
var twins := {}                 # Sprite2D -> Sprite3D


func _ready() -> void:
	for node in level.find_children("*", "Sprite2D", true, false):
		add_twin(node)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Sprite2D and level.is_ancestor_of(node):
		add_twin.call_deferred(node)


func wanted(s: Sprite2D) -> bool:
	if not is_instance_valid(s) or not s.is_inside_tree() or twins.has(s):
		return false
	if s.name in SKIP_NAMES:
		return false
	if ground_node(s).is_in_group("holes"):
		return false            # the 3D world digs a real pit there (view_3d.gd build_pits)
	if s.name == "Sprite" and s.get_parent().is_in_group("chests"):
		return false            # chests are 3D models (things_3d.gd); their Reward still shows
	var owner_node := s.get_parent()
	if s.name == "Sprite" and owner_node.has_method("cut") and owner_node.get("kind") in [0, 3]:
		return false            # shrubs and cracked rocks are 3D models (things_3d.gd)
	if s.name == "Sprite" and owner_node.scene_file_path == "res://items/bomb.tscn":
		return false            # bombs are 3D bombs; their Flash still shows
	if s.get_canvas_layer_node() != null:
		return false            # on a canvas layer of its own, like the HUD: still drawn in 2D
	var p := s.get_parent()
	while p and p != level:
		if p.name in SKIP_UNDER:
			return false
		p = p.get_parent()
	return true


func add_twin(s: Sprite2D) -> void:
	if not wanted(s):
		return
	var t := Sprite3D.new()
	t.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	t.shaded = false            # the pixel art keeps its own colours, as in the 2D game
	t.double_sided = true
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	t.set_meta("flat", is_flat(s))
	add_child(t)
	twins[s] = t
	s.tree_exiting.connect(_on_sprite_gone.bind(s), CONNECT_ONE_SHOT)
	copy(s, t)


func _on_sprite_gone(s: Sprite2D) -> void:
	var t: Sprite3D = twins.get(s)
	if t:
		t.queue_free()
	twins.erase(s)


## Holes and water lie flat on the ground; everything else stands up.
func is_flat(s: Sprite2D) -> bool:
	var body := ground_node(s)
	if body.is_in_group("holes"):
		return true
	var path := s.texture.resource_path if s.texture else ""
	return "hole" in path or "water" in path


## The node whose position is the point the sprite stands on: its body, or else its parent.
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
	var shown := s.is_visible_in_tree() and s.texture != null
	t.visible = shown
	if not shown:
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
	var scale := s.global_scale
	t.pixel_size = absf(scale.y) / 16.0
	t.scale = Vector3(absf(scale.x / scale.y) if scale.y != 0.0 else 1.0, 1, 1)
	# The colour, and see-through, from the sprite and everything above it.
	var colour := s.self_modulate
	var p: Node = s
	while p and p is CanvasItem:
		colour *= p.modulate
		if p == level:
			break
		p = p.get_parent()
	t.modulate = colour
	t.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD if colour.a >= 0.99 else SpriteBase3D.ALPHA_CUT_DISABLED
	t.transparent = true             # needed for the cut-out edges as well as see-through
	# Where the picture's middle is in 2D (offset included), and where it stands.
	var rect := s.get_rect()
	var middle: Vector2 = s.global_transform * rect.get_center()
	var base: Vector2 = ground_node(s).global_position
	if t.get_meta("flat"):
		t.rotation = Vector3(-PI / 2, 0, 0)
		t.position = Vector3(middle.x / 16.0, 0.02, middle.y / 16.0)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var up := (base.y + FEET - middle.y) / 16.0            # height of the picture's middle
	var half := rect.size.y * absf(scale.y) / 32.0
	up = maxf(up, half - 0.2)                              # never sink more than a little into the ground
	var body := ground_node(s)
	if body.has_method("is_falling") and body.is_falling():
		# Falling into a pit: drop down into it as the 2D picture shrinks away.
		up -= clampf(body.fall_time / FALL_TIME, 0.0, 1.0) * 1.1
	if body.is_in_group("heroes") and view and view.floor_of(floori(base.x / 16.0), floori(base.y / 16.0)) == "water":
		up -= 0.38              # swimming: down in the water up to the waist
	var turn := 0.0
	if is_book(body):
		# Books float, turn slowly and glow a little, so they catch the eye.
		var t_now := Time.get_ticks_msec() / 1000.0 + base.x * 0.13
		up += 0.18 + sin(t_now * 2.2) * 0.07
		turn = sin(t_now * 1.3) * 0.9
		t.modulate = colour * Color(1.3, 1.3, 1.3)
	t.position = Vector3(middle.x / 16.0, up, base.y / 16.0 + 0.02 * s.z_index)
	t.rotation = Vector3(deg_to_rad(LEAN), turn, -s.global_rotation)
	t.render_priority = clampi(s.z_index, -10, 10)


func is_book(body: Node) -> bool:
	return body.scene_file_path == "res://book/book.tscn"
