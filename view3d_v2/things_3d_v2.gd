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
var chests := {}        # chest Area2D -> {root, lid, shown, open, light, reward_3d}
var blockers := {}      # shrub or cracked rock -> Node3D
var bombs := {}         # bomb Node2D -> {root, spark, body_mat, born}
var guards := {}        # guard CharacterBody2D -> {root, body, feet, weapon, flash_mats, last_pos, facing, was_flashing}
var books := {}         # book Area2D -> {root, tome, aura, phase}
var mossgate_3d := {}   # {node, roots, portal, keystone_mat, light}
var well_3d := {}       # {node, prompt}
var _mist_tex: Texture2D


func _ready() -> void:
	for chest in get_tree().get_nodes_in_group("chests"):
		if level.is_ancestor_of(chest):
			add_chest(chest)
	for book in level.get_node("Books").find_children("*", "Area2D", true, false):
		add_book(book)
		book.tree_exiting.connect(_on_book_leaving.bind(book), CONNECT_ONE_SHOT)
	for blocker in level.get_node("Blockers").get_children():
		add_blocker(blocker)
	if level.has_node("GroveWell"):
		add_well(level.get_node("GroveWell"))
	var gate := level.get_node_or_null("Mossgate")
	if gate:
		add_mossgate(gate)
	var enemies := level.get_node_or_null("Enemies")
	if enemies:
		for guard in enemies.get_children():
			add_guard(guard)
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

	# Floating green "A" interaction badge hovering above the chest when hero stands beside it
	var prompt := Node3D.new()
	prompt.visible = false
	var badge := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.24
	bc.bottom_radius = 0.24
	bc.height = 0.06
	bc.radial_segments = 16
	badge.mesh = bc
	badge.rotation.x = PI * 0.5
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.11, 0.62, 0.30)
	badge.material_override = bm
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prompt.add_child(badge)
	var ring_m := MeshInstance3D.new()
	var tr := TorusMesh.new()
	tr.inner_radius = 0.22
	tr.outer_radius = 0.26
	tr.rings = 16
	tr.ring_segments = 6
	ring_m.mesh = tr
	ring_m.rotation.x = PI * 0.5
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.62, 1.0, 0.72)
	ring_m.material_override = rm
	ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prompt.add_child(ring_m)
	var a_txt := Label3D.new()
	a_txt.text = "A"
	a_txt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	a_txt.pixel_size = 0.0085
	a_txt.font_size = 44
	a_txt.outline_size = 10
	a_txt.outline_modulate = Color(0.05, 0.22, 0.11)
	a_txt.modulate = Color.WHITE
	a_txt.no_depth_test = false
	a_txt.position.z = -0.05
	prompt.add_child(a_txt)
	prompt.position = Vector3(0.0, 1.30, 0.0)
	root.add_child(prompt)

	var open: bool = chest.is_open()
	hinge.rotation.x = -1.35 if open else 0.0
	chests[chest] = {root = root, lid = hinge, shown = chest.is_visible_in_tree(), open = open, light = light, reward_3d = null, prompt = prompt}
	root.visible = chest.is_visible_in_tree()
	chest.tree_exiting.connect(func():
		root.queue_free()
		chests.erase(chest), CONNECT_ONE_SHOT)


func _process(delta: float) -> void:
	var t_now := Time.get_ticks_msec() / 1000.0
	if not mossgate_3d.is_empty() and is_instance_valid(mossgate_3d.node):
		var opened: bool = mossgate_3d.node.is_open
		mossgate_3d.roots.visible = not opened
		mossgate_3d.portal.visible = opened
		mossgate_3d.keystone_mat.emission_energy_multiplier = (1.8 + sin(t_now * 2.5) * 0.4) if opened else 0.1
		mossgate_3d.light.light_energy = (1.5 + sin(t_now * 3.0) * 0.25) if opened else 0.0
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
	var hero_node: Node2D = view.hero() if view != null else null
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
		var can_interact: bool = shown and not open and hero_node != null and chest.can_open_from(hero_node.global_position)
		var prompt: Node3D = c.prompt
		prompt.visible = can_interact
		if can_interact:
			prompt.position.y = 1.30 + sin(t_now * 4.2) * 0.08
			if view.camera != null:
				prompt.look_at(view.camera.global_position, Vector3.UP)
		if not well_3d.is_empty() and is_instance_valid(well_3d.node):
			var w_in_reach: bool = hero_node != null and well_3d.node.can_open_from(hero_node.global_position)
			var w_prompt: Node3D = well_3d.prompt
			w_prompt.visible = w_in_reach
			if w_in_reach:
				w_prompt.position.y = 2.48 + sin(t_now * 4.2) * 0.08
				if view.camera != null:
					w_prompt.global_rotation = view.camera.global_rotation
		var reward = chest.get("reward")
		var glowing: bool = is_instance_valid(reward) and reward.is_inside_tree()
		c.light.light_energy = lerpf(c.light.light_energy, 2.0 if glowing else 0.0, 0.16)
		if glowing:
			if c.reward_3d == null or not is_instance_valid(c.reward_3d):
				c.reward_3d = _make_reward_model(chest)
				root.add_child(c.reward_3d)
			var r3: Node3D = c.reward_3d
			r3.visible = true
			var rise_y: float = (-reward.position.y) / 16.0
			r3.position = Vector3(0.0, 0.45 + rise_y, 0.08)
			r3.rotation.y = t_now * 2.8
			r3.scale = Vector3.ONE * 1.35 * clampf(reward.modulate.a, 0.05, 1.0)
		elif c.reward_3d != null and is_instance_valid(c.reward_3d):
			c.reward_3d.queue_free()
			c.reward_3d = null
	_update_guards(delta, t_now)
	_update_books(t_now)


func pop_in(root: Node3D) -> void:
	root.scale = Vector3.ONE * 0.05
	var grow := create_tween()
	grow.tween_property(root, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst(root.position + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.90, 0.52), 28)


func open_lid(c: Dictionary) -> void:
	var swing := create_tween()
	swing.tween_property(c.lid, "rotation:x", -1.35, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst(c.root.position + Vector3(0.0, 0.65, 0.0), Color(1.0, 0.85, 0.42), 34)


# --- Spinning 3D Chest Reward Models (items & Spirit Gems) ------------------------------

func _make_reward_model(chest: Node2D) -> Node3D:
	var root := Node3D.new()
	var item_id: StringName = chest.item
	var gem_id: StringName = chest.gem
	if gem_id != &"":
		var gem_colors := {
			&"stone": Color(1.0, 0.72, 0.24),
			&"gale": Color(0.42, 0.98, 0.62),
			&"tide": Color(0.24, 0.72, 1.0),
			&"ember": Color(1.0, 0.32, 0.20),
		}
		var col: Color = gem_colors.get(gem_id, Color(1.0, 0.85, 0.4))
		var gm := StandardMaterial3D.new()
		gm.albedo_color = col
		gm.emission_enabled = true
		gm.emission = col
		gm.emission_energy_multiplier = 1.65
		gm.roughness = 0.12
		gm.metallic = 0.25
		var oct := SphereMesh.new()
		oct.radius = 0.24
		oct.height = 0.56
		oct.radial_segments = 4
		oct.rings = 2
		var m := MeshInstance3D.new()
		m.mesh = view.faceted(oct)
		m.material_override = gm
		root.add_child(m)
		# Golden floating setting ring around the gem
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.28
		tm.outer_radius = 0.32
		tm.rings = 16
		tm.ring_segments = 5
		ring.mesh = tm
		ring.material_override = _mat(Color(1.0, 0.82, 0.32), 0.8, 0.25)
		ring.rotation_degrees = Vector3(65.0, 0.0, 20.0)
		root.add_child(ring)
		return root

	match item_id:
		&"sword":
			var steel := _mat(Color(0.88, 0.92, 0.98), 0.85, 0.22)
			var gold := _mat(Color(0.98, 0.78, 0.26), 0.80, 0.30)
			var grip := _mat(Color(0.42, 0.24, 0.12), 0.1, 0.82)
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.11, 0.54, 0.045)
			blade.mesh = bm
			blade.material_override = steel
			blade.position.y = 0.16
			root.add_child(blade)
			var tip := MeshInstance3D.new()
			var tp := CylinderMesh.new()
			tp.top_radius = 0.0
			tp.bottom_radius = 0.078
			tp.height = 0.16
			tp.radial_segments = 4
			tip.mesh = view.faceted(tp)
			tip.material_override = steel
			tip.position.y = 0.50
			tip.rotation.y = PI * 0.25
			tip.scale = Vector3(1.0, 1.0, 0.45)
			root.add_child(tip)
			var guard := MeshInstance3D.new()
			var gm2 := BoxMesh.new()
			gm2.size = Vector3(0.34, 0.065, 0.075)
			guard.mesh = gm2
			guard.material_override = gold
			guard.position.y = -0.10
			root.add_child(guard)
			var handle := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.036
			hm.bottom_radius = 0.036
			hm.height = 0.20
			handle.mesh = hm
			handle.material_override = grip
			handle.position.y = -0.22
			root.add_child(handle)
			var pommel := MeshInstance3D.new()
			var pm := SphereMesh.new()
			pm.radius = 0.055
			pm.height = 0.11
			pommel.mesh = pm
			pommel.material_override = gold
			pommel.position.y = -0.34
			root.add_child(pommel)
			root.rotation.z = -0.35
		&"boots":
			var leather := _mat(Color(0.58, 0.34, 0.16), 0.1, 0.72)
			var wing := _mat(Color(0.98, 0.96, 0.88), 0.0, 0.65)
			var cuff := _mat(Color(0.96, 0.76, 0.28), 0.75, 0.32)
			for side in [-1, 1]:
				var boot := Node3D.new()
				boot.position = Vector3(side * 0.15, -0.05, side * 0.04)
				var ankle := MeshInstance3D.new()
				var am := BoxMesh.new()
				am.size = Vector3(0.18, 0.28, 0.18)
				ankle.mesh = am
				ankle.material_override = leather
				ankle.position.y = 0.06
				boot.add_child(ankle)
				var toe := MeshInstance3D.new()
				var tm := BoxMesh.new()
				tm.size = Vector3(0.18, 0.12, 0.28)
				toe.mesh = tm
				toe.material_override = leather
				toe.position = Vector3(0.0, -0.06, 0.08)
				boot.add_child(toe)
				var trim := MeshInstance3D.new()
				var tr := BoxMesh.new()
				tr.size = Vector3(0.20, 0.06, 0.20)
				trim.mesh = tr
				trim.material_override = cuff
				trim.position.y = 0.20
				boot.add_child(trim)
				var w := MeshInstance3D.new()
				var wm := BoxMesh.new()
				wm.size = Vector3(0.04, 0.14, 0.20)
				w.mesh = wm
				w.material_override = wing
				w.position = Vector3(side * 0.12, 0.12, -0.08)
				w.rotation.x = 0.35
				boot.add_child(w)
				root.add_child(boot)
		&"flippers":
			var fin_mat := _mat(Color(0.16, 0.74, 0.88), 0.15, 0.32)
			var strap := _mat(Color(0.12, 0.38, 0.56), 0.2, 0.45)
			for side in [-1, 1]:
				var fin := Node3D.new()
				fin.position = Vector3(side * 0.16, 0.0, 0.0)
				var pad := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.20, 0.07, 0.42)
				pad.mesh = pm
				pad.material_override = fin_mat
				pad.position = Vector3(0.0, 0.0, 0.10)
				fin.add_child(pad)
				var foot := MeshInstance3D.new()
				var fm := BoxMesh.new()
				fm.size = Vector3(0.16, 0.14, 0.22)
				foot.mesh = fm
				foot.material_override = strap
				foot.position = Vector3(0.0, 0.06, -0.06)
				fin.add_child(foot)
				fin.rotation.x = -0.35
				root.add_child(fin)
		_:
			# Bombs (or default): cast-iron glossy sphere with brass collar
			var ball := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.24
			sp.height = 0.48
			ball.mesh = sp
			ball.material_override = _mat(Color(0.14, 0.16, 0.22), 0.65, 0.32)
			root.add_child(ball)
			var collar := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.09
			cm.bottom_radius = 0.11
			cm.height = 0.09
			collar.mesh = cm
			collar.material_override = _mat(Color(0.95, 0.76, 0.28), 0.78, 0.32)
			collar.position.y = 0.24
			root.add_child(collar)
			var fuse := MeshInstance3D.new()
			var fm := CylinderMesh.new()
			fm.top_radius = 0.025
			fm.bottom_radius = 0.025
			fm.height = 0.16
			fuse.mesh = fm
			fuse.material_override = _mat(Color(0.84, 0.70, 0.46))
			fuse.position = Vector3(0.03, 0.34, 0.0)
			fuse.rotation.z = -0.25
			root.add_child(fuse)
	return root


# --- 3D Polygonal Samurai Guards (replaces flat paper sprites!) --------------------------

func add_guard(guard: Node) -> void:
	if not is_instance_valid(guard) or guards.has(guard):
		return
	var root := Node3D.new()
	root.position = view.to_3d(guard.global_position)
	add_child(root)

	# Contact shadow disc anchored on the ground
	var shadow := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(0.92, 0.92)
	shadow.mesh = disc
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = load("res://view3d_v2/textures/blob_shadow.png")
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.albedo_color = Color(0.08, 0.12, 0.16, 0.65)
	shadow.material_override = sm
	shadow.position.y = 0.025
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow)

	var body_pivot := Node3D.new()
	root.add_child(body_pivot)

	var is_spear := guard.is_in_group(&"spear_guards")
	var tunic_mat := _mat(Color(0.68, 0.16, 0.18) if is_spear else Color(0.24, 0.48, 0.24), 0.05, 0.78)
	tunic_mat.emission_enabled = true
	tunic_mat.emission = Color.WHITE
	tunic_mat.emission_energy_multiplier = 0.0
	var armor_mat := _mat(Color(0.84, 0.24, 0.24) if is_spear else Color(0.36, 0.62, 0.28), 0.12, 0.68)
	armor_mat.emission_enabled = true
	armor_mat.emission = Color.WHITE
	armor_mat.emission_energy_multiplier = 0.0
	var hat_mat := _mat(Color(0.76, 0.82, 0.90) if is_spear else Color(0.84, 0.72, 0.44), 0.72 if is_spear else 0.0, 0.32 if is_spear else 0.85)
	hat_mat.emission_enabled = true
	hat_mat.emission = Color.WHITE
	hat_mat.emission_energy_multiplier = 0.0

	var skin_mat := _mat(Color(0.14, 0.16, 0.14), 0.0, 0.70) # shadowy ninja face under brim
	var sash_mat := _mat(Color(0.56, 0.34, 0.16), 0.1, 0.80)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.92, 0.56)

	var flash_mats: Array[StandardMaterial3D] = [tunic_mat, armor_mat, hat_mat]

	# Rounded green samurai torso + shoulder armor + belt sash
	var torso := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.24
	tcyl.bottom_radius = 0.30
	tcyl.height = 0.48
	tcyl.radial_segments = 8
	torso.mesh = view.faceted(tcyl)
	torso.material_override = tunic_mat
	torso.position.y = 0.40
	body_pivot.add_child(torso)

	var sash := MeshInstance3D.new()
	var sb := CylinderMesh.new()
	sb.top_radius = 0.295
	sb.bottom_radius = 0.305
	sb.height = 0.09
	sb.radial_segments = 8
	sash.mesh = view.faceted(sb)
	sash.material_override = sash_mat
	sash.position.y = 0.28
	body_pivot.add_child(sash)

	for sx in [-0.26, 0.26]:
		var pauldron := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.16, 0.16, 0.26)
		pauldron.mesh = pm
		pauldron.material_override = armor_mat
		pauldron.position = Vector3(sx, 0.56, 0.0)
		pauldron.rotation.z = -sx * 1.1
		body_pivot.add_child(pauldron)

	# Head shadowed beneath the bamboo hat + expressive glowing eyes
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.21
	hs.height = 0.38
	hs.radial_segments = 8
	hs.rings = 4
	head.mesh = view.faceted(hs)
	head.material_override = skin_mat
	head.position.y = 0.72
	body_pivot.add_child(head)

	for ex in [-0.075, 0.075]:
		var eye := MeshInstance3D.new()
		var eb := BoxMesh.new()
		eb.size = Vector3(0.065, 0.042, 0.04)
		eye.mesh = eb
		eye.material_override = eye_mat
		eye.position = Vector3(ex, 0.73, 0.19)
		body_pivot.add_child(eye)

	# Wide iconic woven conical bamboo hat (kasa) with dark brim trim & bronze finial
	var hat := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.04
	hc.bottom_radius = 0.42
	hc.height = 0.30
	hc.radial_segments = 10
	hat.mesh = view.faceted(hc)
	hat.material_override = hat_mat
	hat.position.y = 0.99
	body_pivot.add_child(hat)

	var finial := MeshInstance3D.new()
	var fs := SphereMesh.new()
	fs.radius = 0.06
	fs.height = 0.11
	fs.radial_segments = 6
	finial.mesh = view.faceted(fs)
	finial.material_override = _mat(Color(0.95, 0.74, 0.28), 0.78, 0.30)
	finial.position.y = 1.15
	body_pivot.add_child(finial)

	var brim := MeshInstance3D.new()
	var br := TorusMesh.new()
	br.inner_radius = 0.38
	br.outer_radius = 0.425
	br.rings = 10
	br.ring_segments = 4
	brim.mesh = br
	brim.material_override = sash_mat
	brim.position.y = 0.85
	brim.scale = Vector3(1.0, 0.45, 1.0)
	body_pivot.add_child(brim)

	# Bobbing feet
	var feet: Array[Node3D] = []
	for fx in [-0.14, 0.14]:
		var foot := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.14, 0.16, 0.22)
		foot.mesh = fm
		foot.material_override = sash_mat
		foot.position = Vector3(fx, 0.09, 0.02)
		body_pivot.add_child(foot)
		feet.append(foot)

	# Short spear / katana held clearly outside the guard's hat silhouette
	var weapon := Node3D.new()
	weapon.position = Vector3(0.42, 0.44, 0.12)
	var shaft := MeshInstance3D.new()
	var shm := CylinderMesh.new()
	shm.top_radius = 0.024
	shm.bottom_radius = 0.024
	shm.height = 0.88
	shaft.mesh = shm
	shaft.material_override = sash_mat
	shaft.position = Vector3(0.0, 0.28, 0.10)
	shaft.rotation.x = 0.52
	weapon.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tp := CylinderMesh.new()
	tp.top_radius = 0.0
	tp.bottom_radius = 0.055
	tp.height = 0.22
	tp.radial_segments = 4
	tip.mesh = view.faceted(tp)
	tip.material_override = _mat(Color(0.86, 0.90, 0.96), 0.85, 0.25)
	tip.position = Vector3(0.0, 0.72, 0.35)
	tip.rotation.x = 0.52
	weapon.add_child(tip)
	body_pivot.add_child(weapon)

	guards[guard] = {
		root = root, body = body_pivot, feet = feet, weapon = weapon,
		flash_mats = flash_mats, last_pos = guard.global_position, facing = 0.0,
		was_flashing = false,
	}
	guard.tree_exiting.connect(func():
		var dead: bool = is_instance_valid(guard) and guard.health <= 0
		var at := root.position
		root.queue_free()
		guards.erase(guard)
		if dead and is_inside_tree() and not level.is_queued_for_deletion():
			explode_mist(at), CONNECT_ONE_SHOT)


func _update_guards(delta: float, t_now: float) -> void:
	for guard in guards:
		if not is_instance_valid(guard):
			continue
		var g: Dictionary = guards[guard]
		var gp: Vector2 = guard.global_position
		var root: Node3D = g.root
		var body: Node3D = g.body
		root.position = view.to_3d(gp)
		root.visible = guard.is_visible_in_tree()
		if not root.visible:
			continue

		var move: Vector2 = gp - g.last_pos
		var moving := move.length() > 0.02
		g.last_pos = gp
		if moving:
			g.facing = atan2(move.x, move.y)
		elif guard.get("victim") != null and is_instance_valid(guard.victim):
			var to_v: Vector2 = guard.victim.global_position - gp
			g.facing = atan2(to_v.x, to_v.y)
		body.rotation.y = lerp_angle(body.rotation.y, g.facing, clampf(delta * 10.0, 0.0, 1.0))

		# Walk bounce & feet swing
		var phase := t_now * 9.0 + float(guard.get_instance_id() % 13)
		body.position.y = absf(sin(phase)) * 0.06 if moving else sin(t_now * 2.5) * 0.015
		var feet: Array = g.feet
		feet[0].position.z = sin(phase) * 0.09 if moving else 0.02
		feet[1].position.z = -sin(phase) * 0.09 if moving else 0.02

		# Telegraph attack wind-up & stunned recoil tilt
		var wind: float = guard.get("wind_up") if guard.get("wind_up") != null else -1.0
		var stun: float = guard.get("stunned") if guard.get("stunned") != null else 0.0
		var target_pitch := 0.0
		if stun > 0.05:
			target_pitch = -0.35
		elif wind >= 0.0:
			target_pitch = -0.22
		body.rotation.x = lerpf(body.rotation.x, target_pitch, clampf(delta * 14.0, 0.0, 1.0))
		g.weapon.rotation.x = lerpf(g.weapon.rotation.x, -0.55 if wind >= 0.0 else 0.0, clampf(delta * 12.0, 0.0, 1.0))

		# Mirror the white hit-flash from enemy.gd's sprite.modulate & puff purple-red sparks on hit
		var spr: Sprite2D = guard.get_node_or_null("Sprite")
		var flash := clampf((spr.modulate.r - 1.0) / 3.0, 0.0, 1.0) if spr else 0.0
		var flashing_now := flash > 0.65
		if flashing_now and not g.was_flashing:
			burst(root.position + Vector3(0.0, 0.55, 0.0), Color(0.96, 0.24, 0.52), 12)
		g.was_flashing = flashing_now
		for fm in g.flash_mats:
			fm.emission_energy_multiplier = flash * 2.4


func _get_mist_tex() -> Texture2D:
	if _mist_tex != null:
		return _mist_tex
	var size := 48
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (size - 1) * 0.5
	for y in size:
		for x in size:
			var dx := (x - half) / half
			var dy := (y - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.65)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_mist_tex = ImageTexture.create_from_image(img)
	return _mist_tex


func explode_mist(at: Vector3) -> void:
	# Deep crimson-violet flash illuminating the ground where the guard vanished
	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.18, 0.52)
	light.light_energy = 5.5
	light.omni_range = 4.6
	light.position = at + Vector3(0.0, 0.65, 0.0)
	add_child(light)
	var fade := create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.52)
	fade.tween_callback(light.queue_free)

	# Expanding purple-red mist shockwave ring along the floor
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.20
	tm.outer_radius = 0.36
	tm.rings = 20
	tm.ring_segments = 6
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_color = Color(0.92, 0.18, 0.52, 0.90)
	ring.material_override = rm
	ring.position = at + Vector3(0.0, 0.18, 0.0)
	ring.scale = Vector3(0.35, 0.35, 0.35)
	add_child(ring)
	var tw := create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(3.1, 0.35, 3.1), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.48)
	tw.chain().tween_callback(ring.queue_free)

	# Billowing soft purple-red mist clouds (white radial mask tinted by color_ramp!)
	var mist := CPUParticles3D.new()
	mist.one_shot = true
	mist.explosiveness = 0.90
	mist.amount = 34
	mist.lifetime = 0.95
	var q := QuadMesh.new()
	q.size = Vector2(0.92, 0.92)
	var mm := StandardMaterial3D.new()
	mm.albedo_texture = _get_mist_tex()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mm.vertex_color_use_as_albedo = true
	mm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = mm
	mist.mesh = q
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = 0.24
	mist.direction = Vector3.UP
	mist.spread = 115.0
	mist.initial_velocity_min = 0.9
	mist.initial_velocity_max = 2.8
	mist.damping_min = 1.6
	mist.damping_max = 2.8
	mist.gravity = Vector3(0.0, 0.55, 0.0)
	mist.scale_amount_min = 0.55
	mist.scale_amount_max = 1.35
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.55))
	sc.add_point(Vector2(0.35, 1.35))
	sc.add_point(Vector2(1.0, 2.05))
	mist.scale_amount_curve = sc
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.22, 0.44, 0.95))
	grad.add_point(0.32, Color(0.76, 0.12, 0.52, 0.82))
	grad.add_point(0.68, Color(0.42, 0.08, 0.50, 0.48))
	grad.set_color(grad.get_point_count() - 1, Color(0.20, 0.03, 0.26, 0.0))
	mist.color_ramp = grad
	mist.position = at + Vector3(0.0, 0.52, 0.0)
	add_child(mist)
	mist.emitting = true
	get_tree().create_timer(1.5).timeout.connect(mist.queue_free)

	# Sharp ruby-crimson & royal-violet sparkles bursting out through the mist
	burst(at + Vector3(0.0, 0.55, 0.0), Color(1.0, 0.24, 0.54), 26)
	burst(at + Vector3(0.0, 0.48, 0.0), Color(0.70, 0.20, 0.96), 18)


# --- 3D Enchanted Leather Tomes (replaces flat paper book sprites!) -----------------------

func add_book(book: Node2D) -> void:
	if not is_instance_valid(book) or books.has(book):
		return
	var root := Node3D.new()
	root.position = view.to_3d(book.global_position)
	add_child(root)

	# Soft grounded contact shadow
	var shadow := MeshInstance3D.new()
	var sh_p := PlaneMesh.new()
	sh_p.size = Vector2(0.76, 0.76)
	shadow.mesh = sh_p
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = load("res://view3d_v2/textures/blob_shadow.png")
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.albedo_color = Color(0.08, 0.12, 0.16, 0.56)
	shadow.material_override = sm
	shadow.position.y = 0.02
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow)

	# Warm pulsing golden aura glow disc on the ground
	var aura := MeshInstance3D.new()
	var au_p := PlaneMesh.new()
	au_p.size = Vector2(1.05, 1.05)
	aura.mesh = au_p
	var am := StandardMaterial3D.new()
	am.albedo_texture = _get_mist_tex()
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	am.albedo_color = Color(1.0, 0.68, 0.30, 0.42)
	aura.material_override = am
	aura.position.y = 0.028
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(aura)

	# Tilted rotating 3D tome matching art/book.png's red-orange cover & plum spine palette
	var tome := Node3D.new()
	tome.position.y = 0.56
	root.add_child(tome)

	var cover_mat := _mat(Color(0.84, 0.28, 0.20), 0.08, 0.58)
	cover_mat.emission_enabled = true
	cover_mat.emission = Color(0.90, 0.28, 0.18)
	cover_mat.emission_energy_multiplier = 0.16

	var spine_mat := _mat(Color(0.50, 0.18, 0.32), 0.12, 0.55)
	var pages_mat := _mat(Color(0.95, 0.92, 0.86), 0.0, 0.85)
	var gold_mat := _mat(Color(0.96, 0.78, 0.32), 0.80, 0.28)
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.78, 0.30)
	gold_mat.emission_energy_multiplier = 0.32
	var ribbon_mat := _mat(Color(0.76, 0.10, 0.22), 0.0, 0.72)

	# Front & back leather hardcover boards
	for side_z in [-0.095, 0.095]:
		var board := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.46, 0.58, 0.045)
		board.mesh = bm
		board.material_override = cover_mat
		board.position = Vector3(0.015, 0.0, side_z)
		tome.add_child(board)

	# Thick cream ivory page block nestled between the boards
	var pages := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.42, 0.52, 0.15)
	pages.mesh = pm
	pages.material_override = pages_mat
	pages.position = Vector3(0.025, 0.0, 0.0)
	tome.add_child(pages)

	# Rounded deep-plum leather spine binding
	var spine := MeshInstance3D.new()
	var spm := CylinderMesh.new()
	spm.top_radius = 0.12
	spm.bottom_radius = 0.12
	spm.height = 0.585
	spm.radial_segments = 10
	spine.mesh = spm
	spine.material_override = spine_mat
	spine.position = Vector3(-0.20, 0.0, 0.0)
	tome.add_child(spine)

	# Two raised gold spine bands
	for by in [-0.15, 0.15]:
		var band := MeshInstance3D.new()
		var bdm := CylinderMesh.new()
		bdm.top_radius = 0.128
		bdm.bottom_radius = 0.128
		bdm.height = 0.042
		bdm.radial_segments = 10
		band.mesh = bdm
		band.material_override = gold_mat
		band.position = Vector3(-0.20, by, 0.0)
		tome.add_child(band)

	# Embossed gold front & back cover frame emblems + clasp bar
	for side_z in [-0.122, 0.122]:
		var emblem := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.18, 0.22, 0.016)
		emblem.mesh = em
		emblem.material_override = gold_mat
		emblem.position = Vector3(0.03, 0.04, side_z)
		tome.add_child(emblem)
		var bar := MeshInstance3D.new()
		var brm := BoxMesh.new()
		brm.size = Vector3(0.24, 0.038, 0.016)
		bar.mesh = brm
		bar.material_override = gold_mat
		bar.position = Vector3(0.03, -0.13, side_z)
		tome.add_child(bar)

	# Gold brass clasp holding the page edge closed
	var clasp := MeshInstance3D.new()
	var clm := BoxMesh.new()
	clm.size = Vector3(0.045, 0.075, 0.21)
	clasp.mesh = clm
	clasp.material_override = gold_mat
	clasp.position = Vector3(0.245, 0.0, 0.0)
	tome.add_child(clasp)

	# Crimson silk bookmark ribbon hanging below the page block
	var ribbon := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.065, 0.16, 0.018)
	ribbon.mesh = rbm
	ribbon.material_override = ribbon_mat
	ribbon.position = Vector3(0.08, -0.32, 0.02)
	ribbon.rotation.z = 0.08
	tome.add_child(ribbon)

	# Slight inviting tilt so the high camera clearly sees cover, pages, AND plum spine!
	tome.rotation.x = -0.36
	var phase := float(book.get_instance_id() % 17) * 0.41
	books[book] = {root = root, tome = tome, aura = aura, phase = phase}


func _update_books(t_now: float) -> void:
	for book in books:
		if not is_instance_valid(book):
			continue
		var b: Dictionary = books[book]
		var root: Node3D = b.root
		var tome: Node3D = b.tome
		var phase: float = b.phase
		root.position = view.to_3d(book.global_position)
		root.visible = book.is_visible_in_tree()
		if not root.visible:
			continue
		tome.position.y = 0.56 + sin(t_now * 2.8 + phase) * 0.075
		tome.rotation.y = t_now * 1.45 + phase
		var pulse := 0.94 + sin(t_now * 3.4 + phase) * 0.10
		b.aura.scale = Vector3(pulse, 1.0, pulse)


func _on_book_leaving(book: Node2D) -> void:
	var b: Dictionary = books.get(book, {})
	books.erase(book)
	if not b.is_empty() and is_instance_valid(b.root):
		b.root.queue_free()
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


func add_well(well: Node2D) -> void:
	var root := Node3D.new()
	root.name = "GroveWell3D"
	root.position = view.to_3d(well.global_position)
	add_child(root)

	var stone := _tex_mat("rock_tex.png", Color(0.68, 0.72, 0.64), 0.92)
	var wood := _tex_mat("wood_planks.png", Color(0.76, 0.56, 0.34), 0.85)
	var roof_mat := _mat(Color(0.32, 0.44, 0.28), 0.92)

	# Cylindrical stone rim base
	var rim := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.78
	cyl.bottom_radius = 0.82
	cyl.height = 0.68
	cyl.radial_segments = 12
	rim.mesh = cyl
	rim.material_override = stone
	rim.position.y = 0.34
	root.add_child(rim)

	# Dark inner shaft
	var shaft := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.56
	scyl.bottom_radius = 0.56
	scyl.height = 0.70
	scyl.radial_segments = 12
	shaft.mesh = scyl
	shaft.material_override = _mat(Color(0.04, 0.06, 0.09), 0.4)
	shaft.position.y = 0.35
	root.add_child(shaft)

	# Wooden side posts & windlass roller
	for sx in [-0.74, 0.74]:
		var post := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.14, 1.48, 0.14)
		post.mesh = pb
		post.material_override = wood
		post.position = Vector3(sx, 1.06, 0.0)
		root.add_child(post)

	var roller := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 0.08
	rc.bottom_radius = 0.08
	rc.height = 1.44
	roller.mesh = rc
	roller.material_override = wood
	roller.rotation.z = PI * 0.5
	roller.position = Vector3(0.0, 1.38, 0.0)
	root.add_child(roller)

	# Rope dropping into the well
	var rope := MeshInstance3D.new()
	var rpc := CylinderMesh.new()
	rpc.top_radius = 0.03
	rpc.bottom_radius = 0.03
	rpc.height = 0.96
	rope.mesh = rpc
	rope.material_override = _mat(Color(0.76, 0.64, 0.40), 0.9)
	rope.position = Vector3(0.0, 0.92, 0.0)
	root.add_child(rope)

	# Slanted little mossy roof
	for side in [-1, 1]:
		var eave := MeshInstance3D.new()
		var eb := BoxMesh.new()
		eb.size = Vector3(1.86, 0.12, 0.88)
		eave.mesh = eb
		eave.material_override = roof_mat
		eave.position = Vector3(0.0, 1.88, side * 0.34)
		eave.rotation.x = side * 0.42
		root.add_child(eave)

	# Subtle warm golden beacon inside the well while StoneGrove/WellBook hasn't been collected
	if not Progress.has_book(&"StoneGrove/WellBook"):
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.82, 0.36)
		glow.light_energy = 1.35
		glow.omni_range = 3.2
		glow.position = Vector3(0.0, 1.05, 0.0)
		root.add_child(glow)

	# Floating green "A" button badge + "Climb down" label when hero stands beside the well
	var prompt := Node3D.new()
	prompt.name = "WellPrompt"
	prompt.visible = false
	var badge := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.24
	bc.bottom_radius = 0.24
	bc.height = 0.05
	bc.radial_segments = 16
	badge.mesh = bc
	badge.rotation.x = PI * 0.5
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.16, 0.62, 0.34)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	badge.material_override = bm
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	badge.position = Vector3(-0.88, 0.0, 0.0)
	prompt.add_child(badge)
	var a_txt := Label3D.new()
	a_txt.text = "A"
	a_txt.font_size = 56
	a_txt.pixel_size = 0.0065
	a_txt.modulate = Color.WHITE
	a_txt.outline_size = 8
	a_txt.outline_modulate = Color(0.08, 0.24, 0.12)
	a_txt.position = Vector3(-0.88, 0.0, 0.04)
	prompt.add_child(a_txt)
	var desc := Label3D.new()
	desc.text = "Climb down"
	desc.font_size = 42
	desc.pixel_size = 0.0065
	desc.modulate = Color.WHITE
	desc.outline_size = 8
	desc.outline_modulate = Color(0.08, 0.12, 0.10)
	desc.position = Vector3(0.38, 0.0, 0.04)
	prompt.add_child(desc)
	prompt.position = Vector3(0.0, 2.38, 0.55)
	root.add_child(prompt)
	well_3d = {node = well, prompt = prompt}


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


func add_mossgate(gate: Node2D) -> void:
	var root := Node3D.new()
	root.name = "Mossgate3D"
	root.position = view.to_3d(gate.global_position)
	add_child(root)

	var stone := _tex_mat("rock_tex.png", Color(0.68, 0.72, 0.64), 0.92)
	var moss := _tex_mat("dark_grass_tile.png", Color(0.42, 0.68, 0.34), 0.95)
	var bark := _tex_mat("bark_tex.png", Color(0.56, 0.42, 0.26), 0.92)

	# Carved stone archway pillars & heavy mossy lintel
	for sx in [-0.72, 0.72]:
		var pillar := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.42, 1.48, 0.54)
		pillar.mesh = pb
		pillar.material_override = stone
		pillar.position = Vector3(sx, 0.74, -0.10)
		root.add_child(pillar)
	var lintel := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(1.96, 0.42, 0.62)
	lintel.mesh = lb
	lintel.material_override = stone
	lintel.position = Vector3(0.0, 1.56, -0.10)
	root.add_child(lintel)

	var moss_cap := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(2.02, 0.14, 0.68)
	moss_cap.mesh = mb
	moss_cap.material_override = moss
	moss_cap.position = Vector3(0.0, 1.80, -0.10)
	root.add_child(moss_cap)

	# Stone gem keystone carved in the lintel
	var keystone_mat := _mat(Color(1.0, 0.74, 0.28), 0.2, 0.3)
	keystone_mat.emission_enabled = true
	keystone_mat.emission = Color(1.0, 0.74, 0.28)
	keystone_mat.emission_energy_multiplier = 1.8 if gate.is_open else 0.1
	var keystone := MeshInstance3D.new()
	var ks := BoxMesh.new()
	ks.size = Vector3(0.22, 0.22, 0.12)
	keystone.mesh = ks
	keystone.material_override = keystone_mat
	keystone.position = Vector3(0.0, 1.54, 0.22)
	keystone.rotation.z = PI * 0.25
	root.add_child(keystone)

	# Dark subterranean backing recess
	var back := MeshInstance3D.new()
	var bkb := BoxMesh.new()
	bkb.size = Vector3(1.08, 1.38, 0.18)
	back.mesh = bkb
	back.material_override = _mat(Color(0.04, 0.06, 0.05), 0.0, 1.0)
	back.position = Vector3(0.0, 0.69, -0.20)
	root.add_child(back)

	# Tangled sealing roots (shown while sealed)
	var roots := Node3D.new()
	root.add_child(roots)
	for spec in [
		[Vector3(0.0, 0.72, 0.06), Vector3(0.14, 1.32, 0.14), Vector3(0.0, 0.0, 0.62)],
		[Vector3(0.0, 0.68, 0.09), Vector3(0.14, 1.32, 0.14), Vector3(0.0, 0.0, -0.58)],
		[Vector3(0.0, 0.42, 0.12), Vector3(1.16, 0.12, 0.12), Vector3(0.0, 0.0, 0.12)],
		[Vector3(0.0, 0.98, 0.12), Vector3(1.12, 0.12, 0.12), Vector3(0.0, 0.0, -0.10)],
	]:
		var vine := MeshInstance3D.new()
		var vb := BoxMesh.new()
		vb.size = spec[1]
		vine.mesh = vb
		vine.material_override = bark
		vine.position = spec[0]
		vine.rotation = spec[2]
		roots.add_child(vine)
	roots.visible = not gate.is_open

	# Glowing subterranean doorway threshold (shown when open)
	var portal := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.96, 1.24, 0.08)
	portal.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.28, 0.68, 0.36, 0.55)
	portal.material_override = pmat
	portal.position = Vector3(0.0, 0.64, -0.06)
	portal.visible = gate.is_open
	root.add_child(portal)

	var light := OmniLight3D.new()
	light.light_color = Color(0.75, 0.96, 0.58)
	light.light_energy = 1.5 if gate.is_open else 0.0
	light.omni_range = 3.8
	light.position = Vector3(0.0, 0.9, 0.45)
	root.add_child(light)

	mossgate_3d = {node = gate, roots = roots, portal = portal, keystone_mat = keystone_mat, light = light}

