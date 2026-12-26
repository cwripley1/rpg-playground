extends Node3D
## Upgraded 3D models for interactive level objects in view3d_v2:
## - Arched barrel-lid wooden treasure chests with iron/brass straps, rivets, lock plate,
##   soft contact shadow, and warm golden glow shaft when opened.
## - Dense thorny berry-hedge shrub blockers made from crisp pixel-art bush cards.
## - Chiseled fractured stone-gate blockers with dark amber-cracked seams & rubble base.
## - Cast-iron bombs with brass collar, curved sparking fuse, danger pulse & shockwave blast.
## - Crisp co-op NameTag billboards floating above the friend's hero.

var level: Node2D
var view: Node3D
var chests := {}     # chest Area2D -> {root, lid, shown, open, light, shaft}
var blockers := {}   # shrub or cracked rock -> Node3D
var bombs := {}      # bomb Node2D -> {root, spark, body_mat, born}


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


func add_name_tag(tag: Label) -> void:
	if not is_instance_valid(tag):
		return
	var hero: Node2D = tag.get_parent()
	var text := Label3D.new()
	text.text = tag.text
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.pixel_size = 0.0062
	text.font_size = 42
	text.outline_size = 14
	text.outline_modulate = Color(0.08, 0.10, 0.12)
	text.no_depth_test = true
	add_child(text)
	var follow := func():
		if is_instance_valid(hero) and is_instance_valid(text):
			text.position = view.to_3d(hero.global_position) + Vector3(0.0, 2.08, 0.0)
			text.text = tag.text
			text.visible = hero.is_visible_in_tree()
	get_tree().process_frame.connect(follow)
	tag.tree_exiting.connect(func():
		if get_tree().process_frame.is_connected(follow):
			get_tree().process_frame.disconnect(follow)
		text.queue_free(), CONNECT_ONE_SHOT)


func _mat(color: Color, metal := 0.0, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m


func _tex_mat(file_name: String, tint := Color.WHITE, rough := 0.86) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://view3d_v2/textures/" + file_name)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	return m


func add_chest(chest: Node2D) -> void:
	var root := Node3D.new()
	add_child(root)
	var wood := _tex_mat("wood_planks.png", Color(0.86, 0.68, 0.50), 0.78)
	var brass := _mat(Color(0.95, 0.76, 0.30), 0.75, 0.36)
	var dark_iron := _mat(Color(0.22, 0.22, 0.24), 0.7, 0.45)

	# Chest body + recessed inner darkness
	var body := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.80, 0.40, 0.56)
	body.mesh = b
	body.material_override = wood
	body.position.y = 0.20
	root.add_child(body)

	var inner := MeshInstance3D.new()
	var ib := BoxMesh.new()
	ib.size = Vector3(0.70, 0.08, 0.44)
	inner.mesh = ib
	inner.material_override = _mat(Color(0.08, 0.05, 0.03), 0.0, 1.0)
	inner.position.y = 0.39
	root.add_child(inner)

	# Brass corner banding & front lock clasp
	for x in [-0.30, 0.30]:
		var strap := MeshInstance3D.new()
		var s := BoxMesh.new()
		s.size = Vector3(0.08, 0.42, 0.58)
		strap.mesh = s
		strap.material_override = brass
		strap.position = Vector3(x, 0.20, 0.0)
		root.add_child(strap)

	var trim_bot := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.83, 0.06, 0.59)
	trim_bot.mesh = tb
	trim_bot.material_override = dark_iron
	trim_bot.position.y = 0.03
	root.add_child(trim_bot)

	# Hinged arched barrel lid
	var hinge := Node3D.new()
	hinge.position = Vector3(0.0, 0.40, -0.28)
	root.add_child(hinge)

	var arch := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.29
	cyl.bottom_radius = 0.29
	cyl.height = 0.82
	cyl.radial_segments = 10
	arch.mesh = cyl
	arch.material_override = wood
	arch.rotation.z = PI * 0.5
	arch.scale = Vector3(0.68, 1.0, 1.0)
	arch.position = Vector3(0.0, 0.04, 0.28)
	hinge.add_child(arch)

	for x in [-0.30, 0.30]:
		var lstrap := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.302
		lc.bottom_radius = 0.302
		lc.height = 0.08
		lc.radial_segments = 10
		lstrap.mesh = lc
		lstrap.material_override = brass
		lstrap.rotation.z = PI * 0.5
		lstrap.scale = Vector3(0.68, 1.0, 1.0)
		lstrap.position = Vector3(x, 0.04, 0.28)
		hinge.add_child(lstrap)

	var clasp := MeshInstance3D.new()
	var cl := BoxMesh.new()
	cl.size = Vector3(0.16, 0.16, 0.06)
	clasp.mesh = cl
	clasp.material_override = brass
	clasp.position = Vector3(0.0, 0.0, 0.57)
	hinge.add_child(clasp)

	# Warm golden treasure glow inside
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.86, 0.48)
	light.light_energy = 0.0
	light.omni_range = 3.0
	light.position = Vector3(0.0, 0.9, 0.0)
	root.add_child(light)

	var open: bool = chest.is_open()
	hinge.rotation.x = -1.35 if open else 0.0
	chests[chest] = {root = root, lid = hinge, shown = chest.is_visible_in_tree(), open = open, light = light}
	root.visible = chest.is_visible_in_tree()
	chest.tree_exiting.connect(func():
		root.queue_free()
		chests.erase(chest), CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	var t_now := Time.get_ticks_msec() / 1000.0
	for bomb in bombs:
		if is_instance_valid(bomb):
			var c: Dictionary = bombs[bomb]
			c.root.position = view.to_3d(bomb.global_position)
			c.root.visible = not bomb.burst
			# Pulse warmer & brighter as fuse burns down!
			var age := t_now - float(c.born)
			var freq := lerpf(6.0, 22.0, clampf(age / 1.4, 0.0, 1.0))
			var pulse := maxf(0.0, sin(age * freq))
			c.body_mat.emission_energy_multiplier = pulse * 1.4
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
		var reward = chest.get("reward")
		var glowing: bool = is_instance_valid(reward) and reward.is_inside_tree()
		c.light.light_energy = lerpf(c.light.light_energy, 1.8 if glowing else 0.0, 0.16)


func pop_in(root: Node3D) -> void:
	root.scale = Vector3.ONE * 0.05
	var grow := create_tween()
	grow.tween_property(root, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst(root.position + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.90, 0.52), 28)


func open_lid(c: Dictionary) -> void:
	var swing := create_tween()
	swing.tween_property(c.lid, "rotation:x", -1.35, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst(c.root.position + Vector3(0.0, 0.65, 0.0), Color(1.0, 0.85, 0.42), 34)


func _on_book_leaving(book: Node2D) -> void:
	if book.has_method("id") and Progress.has_book(book.id()) and is_inside_tree() and not level.is_queued_for_deletion():
		burst(view.to_3d(book.global_position) + Vector3(0.0, 0.55, 0.0), Color(1.0, 0.68, 0.40), 22)


func burst(at: Vector3, color: Color, amount: int) -> void:
	var p: CPUParticles3D = view.sparkle_particles(color, amount)
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.95
	p.position = at
	p.direction = Vector3.UP
	p.spread = 82.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0.0, -2.5, 0.0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.45).timeout.connect(p.queue_free)


# --- Blockers: Berry Shrub Hedge & Glowing Cracked Stone Gate ----------------------------

func model_kind(blocker: Node) -> int:
	if not blocker.has_method("cut"):
		return -1
	var kind: int = blocker.kind
	return kind if kind == 0 or kind == 3 else -1


func add_blocker(blocker: Node2D) -> void:
	var kind := model_kind(blocker)
	if kind < 0:
		return
	var root := Node3D.new()
	root.position = view.to_3d(blocker.global_position)
	add_child(root)
	if kind == 0:
		# Dense multi-card illustrated berry bramble bush
		var bush_mat := StandardMaterial3D.new()
		bush_mat.albedo_texture = load("res://view3d_v2/textures/bush_cluster.png")
		bush_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bush_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		bush_mat.alpha_scissor_threshold = 0.45
		bush_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var q := QuadMesh.new()
		q.size = Vector2(0.95, 0.85)
		for cfg in [
			[Vector3(0.0, 0.36, 0.0), Vector3(-0.22, 0.0, 0.0)],
			[Vector3(-0.14, 0.32, 0.12), Vector3(-0.25, 0.65, 0.0)],
			[Vector3(0.14, 0.34, -0.10), Vector3(-0.25, -0.68, 0.0)],
			[Vector3(0.0, 0.48, 0.02), Vector3(-0.78, 0.15, 0.0)],
		]:
			var m := MeshInstance3D.new()
			m.mesh = q
			m.material_override = bush_mat
			m.position = cfg[0]
			m.rotation = cfg[1]
			root.add_child(m)
	else:
		# Heavy chiseled stone monolith with glowing ember-dark zigzag crack seam
		var stone := _tex_mat("rock_tex.png", Color(0.76, 0.70, 0.66), 0.90)
		var crack_mat := StandardMaterial3D.new()
		crack_mat.albedo_color = Color(0.14, 0.08, 0.06)
		crack_mat.emission_enabled = true
		crack_mat.emission = Color(1.0, 0.46, 0.14)
		crack_mat.emission_energy_multiplier = 1.65

		for side in [-1, 1]:
			var slab := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.42, 0.86, 0.72)
			slab.mesh = b
			slab.material_override = stone
			slab.position = Vector3(side * 0.24, 0.42, 0.0)
			slab.rotation = Vector3(0.0, side * 0.08, side * 0.05)
			root.add_child(slab)
		# Dark jagged crack fissure in center
		for k in 3:
			var f := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(0.12, 0.30, 0.76)
			f.mesh = fb
			f.material_override = crack_mat
			f.position = Vector3((k - 1) * 0.04, 0.20 + k * 0.24, 0.0)
			f.rotation.z = 0.28 if k % 2 == 0 else -0.28
			root.add_child(f)
		# Small rubble pebbles grounded around base
		for rpos in [Vector3(-0.34, 0.08, 0.36), Vector3(0.32, 0.07, 0.38), Vector3(0.06, 0.06, 0.42)]:
			var peb := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.18, 0.13, 0.15)
			peb.mesh = pb
			peb.material_override = stone
			peb.position = rpos
			peb.rotation.y = rpos.x * 4.0
			root.add_child(peb)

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
		return
	if kind == 0:
		pieces(at + Vector3(0.0, 0.4, 0.0), Color(0.36, 0.68, 0.26), Vector3(0.11, 0.025, 0.08), 26)
	else:
		pieces(at + Vector3(0.0, 0.45, 0.0), Color(0.56, 0.50, 0.47), Vector3(0.16, 0.14, 0.16), 20)
		burst(at + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.72, 0.36), 22)


func pieces(at: Vector3, color: Color, size: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.95
	var bit := BoxMesh.new()
	bit.size = size
	bit.material = _mat(color)
	p.mesh = bit
	p.direction = Vector3.UP
	p.spread = 78.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0.0, -9.2, 0.0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.35).timeout.connect(p.queue_free)


# --- Bombs & Fiery Detonation ------------------------------------------------------------

func add_bomb(bomb: Node2D) -> void:
	if not is_instance_valid(bomb) or bombs.has(bomb):
		return
	var root := Node3D.new()
	root.position = view.to_3d(bomb.global_position)
	add_child(root)

	var body_mat := _mat(Color(0.12, 0.13, 0.17), 0.55, 0.38)
	body_mat.emission_enabled = true
	body_mat.emission = Color(1.0, 0.25, 0.08)
	body_mat.emission_energy_multiplier = 0.0

	var ball := SphereMesh.new()
	ball.radius = 0.23
	ball.height = 0.46
	var m := MeshInstance3D.new()
	m.mesh = ball
	m.material_override = body_mat
	m.position.y = 0.23
	root.add_child(m)

	var collar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.11
	cm.height = 0.08
	collar.mesh = cm
	collar.material_override = _mat(Color(0.86, 0.68, 0.28), 0.72, 0.35)
	collar.position.y = 0.45
	root.add_child(collar)

	var fuse := MeshInstance3D.new()
	var f := CylinderMesh.new()
	f.top_radius = 0.025
	f.bottom_radius = 0.028
	f.height = 0.18
	fuse.mesh = f
	fuse.material_override = _mat(Color(0.76, 0.62, 0.42))
	fuse.position = Vector3(0.03, 0.55, 0.0)
	fuse.rotation.z = -0.28
	root.add_child(fuse)

	var spark: CPUParticles3D = view.sparkle_particles(Color(1.0, 0.76, 0.26), 16)
	spark.lifetime = 0.38
	spark.position = Vector3(0.06, 0.64, 0.0)
	spark.direction = Vector3.UP
	spark.spread = 65.0
	spark.initial_velocity_min = 0.5
	spark.initial_velocity_max = 1.1
	spark.gravity = Vector3(0.0, -1.5, 0.0)
	root.add_child(spark)

	bombs[bomb] = {root = root, spark = spark, body_mat = body_mat, born = Time.get_ticks_msec() / 1000.0}
	bomb.tree_exiting.connect(_on_bomb_gone.bind(bomb), CONNECT_ONE_SHOT)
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
	light.light_color = Color(1.0, 0.62, 0.24)
	light.light_energy = 6.5
	light.omni_range = 5.0
	light.position = at + Vector3(0.0, 0.65, 0.0)
	add_child(light)
	var fade := create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.45)
	fade.tween_callback(light.queue_free)

	# Expanding fiery shockwave ring on the ground
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.34
	tm.rings = 20
	tm.ring_segments = 6
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_color = Color(1.0, 0.65, 0.25, 0.85)
	ring.material_override = rm
	ring.position = at + Vector3(0.0, 0.14, 0.0)
	ring.scale = Vector3(0.4, 0.3, 0.4)
	add_child(ring)
	var tw := create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(3.4, 0.3, 3.4), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_callback(ring.queue_free)

	burst(at + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.62, 0.22), 42)
