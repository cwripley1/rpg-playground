extends Node3D
## 3D looks for the level's rewards in the 2.5D view:
## - Chests are small wooden chests with a lid that swings open. They pop up with a
##   sparkle when the area's books are all found, and glow while the item rises out.
##   (The item itself is the chest's Reward sprite, which the sprite mirror shows.)
## - Books float and turn (sprite_mirror.gd), and burst into sparkles when picked up.

const WOOD := Color(0.55, 0.34, 0.18)
const BAND := Color(0.95, 0.75, 0.30)

var level: Node2D
var view: Node3D                # view_3d.gd, for to_3d and the sparkle maker
var chests := {}                # chest Area2D -> {root, lid, shown, open, light}


func _ready() -> void:
	for chest in get_tree().get_nodes_in_group("chests"):
		if level.is_ancestor_of(chest):
			add_chest(chest)
	for book in level.get_node("Books").find_children("*", "Area2D", true, false):
		book.tree_exiting.connect(_on_book_leaving.bind(book), CONNECT_ONE_SHOT)


func material(color: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.6 if metal > 0.0 else 0.85
	return m


func add_chest(chest: Node2D) -> void:
	var root := Node3D.new()
	add_child(root)
	var wood := material(WOOD)
	var band := material(BAND, 0.7)
	var body := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.72, 0.42, 0.5)
	body.mesh = b
	body.material_override = wood
	body.position.y = 0.21
	root.add_child(body)
	for x in [-0.25, 0.25]:
		var strap := MeshInstance3D.new()
		var s := BoxMesh.new()
		s.size = Vector3(0.07, 0.44, 0.52)
		strap.mesh = s
		strap.material_override = band
		strap.position = Vector3(x, 0.21, 0)
		root.add_child(strap)
	# The lid turns on a hinge along the back edge.
	var hinge := Node3D.new()
	hinge.position = Vector3(0, 0.42, -0.25)
	root.add_child(hinge)
	var lid := MeshInstance3D.new()
	var l := BoxMesh.new()
	l.size = Vector3(0.74, 0.16, 0.52)
	lid.mesh = l
	lid.material_override = wood
	lid.position = Vector3(0, 0.08, 0.26)
	hinge.add_child(lid)
	var lock := MeshInstance3D.new()
	var k := BoxMesh.new()
	k.size = Vector3(0.12, 0.12, 0.04)
	lock.mesh = k
	lock.material_override = band
	lock.position = Vector3(0, 0.02, 0.53)
	hinge.add_child(lock)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.5)
	light.light_energy = 0.0
	light.omni_range = 2.5
	light.position = Vector3(0, 0.9, 0)
	root.add_child(light)
	var open: bool = chest.is_open()
	hinge.rotation.x = -1.2 if open else 0.0
	chests[chest] = {root = root, lid = hinge, shown = chest.is_visible_in_tree(), open = open, light = light}
	root.visible = chest.is_visible_in_tree()
	chest.tree_exiting.connect(func(): root.queue_free(); chests.erase(chest), CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	for chest in chests:
		if not is_instance_valid(chest):
			continue
		var c: Dictionary = chests[chest]
		var root: Node3D = c.root
		root.position = view.to_3d(chest.global_position)
		var shown: bool = chest.is_visible_in_tree()
		if shown and not c.shown:
			pop_in(root)
		root.visible = shown
		c.shown = shown
		var open: bool = chest.is_open()
		if open and not c.open:
			open_lid(c)
		c.open = open
		var reward = chest.get("reward")         # untyped: it may already be freed
		var glowing: bool = is_instance_valid(reward) and reward.is_inside_tree()
		c.light.light_energy = lerpf(c.light.light_energy, 1.4 if glowing else 0.0, 0.15)


## The chest grows up out of the ground with a puff of sparkles.
func pop_in(root: Node3D) -> void:
	root.scale = Vector3.ONE * 0.05
	var grow := create_tween()
	grow.tween_property(root, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst(root.position + Vector3(0, 0.3, 0), Color(1.0, 0.9, 0.55), 24)


func open_lid(c: Dictionary) -> void:
	var swing := create_tween()
	swing.tween_property(c.lid, "rotation:x", -1.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst(c.root.position + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.4), 30)


func _on_book_leaving(book: Node2D) -> void:
	# Only when it was picked up, not when the whole level is closing.
	if book.has_method("id") and Progress.has_book(book.id()) and is_inside_tree() and not level.is_queued_for_deletion():
		burst(view.to_3d(book.global_position) + Vector3(0, 0.5, 0), Color(1.0, 0.6, 0.45), 20)


## A one-off puff of glowing sparkles that removes itself.
func burst(at: Vector3, color: Color, amount: int) -> void:
	var p: CPUParticles3D = view.sparkle_particles(color, amount)
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.9
	p.position = at
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, -2.5, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)
