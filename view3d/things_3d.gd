extends Node3D
## 3D looks for the level's rewards in the 2.5D view:
## - Chests are small wooden chests with a lid that swings open. They pop up with a
##   sparkle when the area's books are all found, and glow while the item rises out.
##   (The item itself is the chest's Reward sprite, which the sprite mirror shows.)
## - Books float and turn (sprite_mirror.gd), and burst into sparkles when picked up.
## - Shrubs are leafy bushes that burst into leaves when the sword cuts them; cracked
##   rocks are split boulders that break into pieces when a bomb goes off.
## - Bombs are round black bombs with a sparking fuse, and go off with a flash of light.

const WOOD := Color(0.55, 0.34, 0.18)
const BAND := Color(0.95, 0.75, 0.30)

var level: Node2D
var view: Node3D                # view_3d.gd, for to_3d and the sparkle maker
var chests := {}                # chest Area2D -> {root, lid, shown, open, light}
var blockers := {}              # shrub or cracked rock -> its 3D model
var bombs := {}                 # bomb Node2D -> {root, spark}


func _ready() -> void:
	for chest in get_tree().get_nodes_in_group("chests"):
		if level.is_ancestor_of(chest):
			add_chest(chest)
	for book in level.get_node("Books").find_children("*", "Area2D", true, false):
		book.tree_exiting.connect(_on_book_leaving.bind(book), CONNECT_ONE_SHOT)
	for blocker in level.get_node("Blockers").get_children():
		add_blocker(blocker)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node.scene_file_path == "res://items/bomb.tscn" and level.is_ancestor_of(node):
		add_bomb.call_deferred(node)
	elif node is Label and node.name == "NameTag" and level.is_ancestor_of(node):
		add_name_tag.call_deferred(node)


## The friend's phone name floats over their hero in co-op, as in 2D.
func add_name_tag(tag: Label) -> void:
	if not is_instance_valid(tag):
		return
	var hero: Node2D = tag.get_parent()
	var text := Label3D.new()
	text.text = tag.text
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.pixel_size = 0.006
	text.font_size = 40
	text.outline_size = 12
	text.outline_modulate = Color(0.08, 0.11, 0.11)
	text.no_depth_test = true
	add_child(text)
	var follow := func():
		if is_instance_valid(hero) and is_instance_valid(text):
			text.position = view.to_3d(hero.global_position) + Vector3(0, 2.05, 0)
			text.text = tag.text
			text.visible = hero.is_visible_in_tree()
	get_tree().process_frame.connect(follow)
	tag.tree_exiting.connect(func():
		get_tree().process_frame.disconnect(follow)
		text.queue_free(), CONNECT_ONE_SHOT)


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
	for bomb in bombs:
		if is_instance_valid(bomb):
			var c: Dictionary = bombs[bomb]
			c.root.position = view.to_3d(bomb.global_position)
			c.root.visible = not bomb.burst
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


# --- Blockers ---------------------------------------------------------------------------

## Which blockers get a 3D model (the rest are pits and water, which the world draws).
func model_kind(blocker: Node) -> int:
	if not blocker.has_method("cut"):
		return -1
	var kind: int = blocker.kind
	return kind if kind == 0 or kind == 3 else -1      # SHRUB or CRACKED_ROCK in blockers/blocker.gd


func add_blocker(blocker: Node2D) -> void:
	var kind := model_kind(blocker)
	if kind < 0:
		return
	var root := Node3D.new()
	root.position = view.to_3d(blocker.global_position)
	add_child(root)
	if kind == 0:
		var leaves := material(Color(0.30, 0.55, 0.22))
		var light := material(Color(0.40, 0.66, 0.27))
		for i in 4:
			var ball := SphereMesh.new()
			ball.radius = 0.3 - (i % 2) * 0.05
			ball.height = ball.radius * 1.7
			ball.radial_segments = 6
			ball.rings = 3
			var m := MeshInstance3D.new()
			m.mesh = view.faceted(ball)
			m.material_override = leaves if i % 2 == 0 else light
			m.position = Vector3(-0.2 + (i % 3) * 0.2, 0.28 + (i / 2) * 0.12, (i - 1.5) * 0.06)
			root.add_child(m)
	else:
		var stone := material(Color(0.50, 0.45, 0.43))
		for side in [-1, 1]:
			var half := SphereMesh.new()
			half.radius = 0.4
			half.height = 0.8
			half.radial_segments = 6
			half.rings = 3
			var m := MeshInstance3D.new()
			m.mesh = view.faceted(half)
			m.material_override = stone
			m.scale = Vector3(0.55, 0.9, 1.0)
			m.position = Vector3(side * 0.2, 0.34, 0)
			m.rotation.z = side * 0.12
			root.add_child(m)
		var crack := MeshInstance3D.new()
		var c := BoxMesh.new()
		c.size = Vector3(0.05, 0.7, 0.85)
		crack.mesh = c
		crack.material_override = material(Color(0.12, 0.10, 0.09))
		crack.position = Vector3(0, 0.34, 0)
		root.add_child(crack)
	blockers[blocker] = root
	blocker.tree_exiting.connect(_on_blocker_leaving.bind(blocker, kind), CONNECT_ONE_SHOT)


func _on_blocker_leaving(blocker: Node2D, kind: int) -> void:
	var root: Node3D = blockers.get(blocker)
	blockers.erase(blocker)
	if root == null:
		return
	var at := root.position
	root.queue_free()
	if not Progress.is_cleared(blocker.name) or not is_inside_tree():
		return                  # the level is closing, not the blocker being cleared
	if kind == 0:
		pieces(at + Vector3(0, 0.4, 0), Color(0.38, 0.66, 0.25), Vector3(0.09, 0.02, 0.06), 22)
	else:
		pieces(at + Vector3(0, 0.4, 0), Color(0.50, 0.45, 0.43), Vector3(0.14, 0.12, 0.14), 16)


## A one-off spray of small pieces (leaves or bits of rock) that fall and are gone.
func pieces(at: Vector3, color: Color, size: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.9
	var bit := BoxMesh.new()
	bit.size = size
	bit.material = material(color)
	p.mesh = bit
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -9.0, 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.3).timeout.connect(p.queue_free)


# --- Bombs ------------------------------------------------------------------------------

func add_bomb(bomb: Node2D) -> void:
	if not is_instance_valid(bomb) or bombs.has(bomb):
		return
	var root := Node3D.new()
	root.position = view.to_3d(bomb.global_position)
	add_child(root)
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	var m := MeshInstance3D.new()
	m.mesh = ball
	m.material_override = material(Color(0.10, 0.10, 0.13), 0.4)
	m.position.y = 0.2
	root.add_child(m)
	var fuse := MeshInstance3D.new()
	var f := CylinderMesh.new()
	f.top_radius = 0.025
	f.bottom_radius = 0.025
	f.height = 0.14
	fuse.mesh = f
	fuse.material_override = material(Color(0.75, 0.62, 0.42))
	fuse.position.y = 0.45
	root.add_child(fuse)
	var spark: CPUParticles3D = view.sparkle_particles(Color(1.0, 0.7, 0.25), 14)
	spark.lifetime = 0.4
	spark.position.y = 0.53
	spark.direction = Vector3.UP
	spark.spread = 60.0
	spark.initial_velocity_min = 0.4
	spark.initial_velocity_max = 0.9
	spark.gravity = Vector3(0, -1.5, 0)
	root.add_child(spark)
	bombs[bomb] = {root = root, spark = spark}
	bomb.tree_exiting.connect(_on_bomb_gone.bind(bomb), CONNECT_ONE_SHOT)
	# Its flash: a burst of light and sparks when it goes off.
	var watch := func():
		if is_instance_valid(bomb) and bomb.burst:
			boom(view.to_3d(bomb.global_position))
	bomb.get_node("Flash").visibility_changed.connect(watch, CONNECT_ONE_SHOT)


func _on_bomb_gone(bomb: Node2D) -> void:
	var c: Dictionary = bombs.get(bomb, {})
	bombs.erase(bomb)
	if not c.is_empty():
		c.root.queue_free()


func boom(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 5.0
	light.omni_range = 4.0
	light.position = at + Vector3(0, 0.6, 0)
	add_child(light)
	var fade := create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.4)
	fade.tween_callback(light.queue_free)
	burst(at + Vector3(0, 0.3, 0), Color(1.0, 0.6, 0.25), 36)

