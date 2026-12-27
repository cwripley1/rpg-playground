extends SceneTree
## Checks the 2.5D view without a screen: it builds the map, hides the 2D level but not
## the HUD, and its pictures follow the 2D game. Run with the view on:
##   godot --headless --path . --script tests/view3d_test.gd -- --view3d
var failed := 0


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	run()


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1


func run() -> void:
	var progress = root.get_node("Progress")
	progress.save_path = "user://view3d_test_save.json"
	progress.reset()
	change_scene_to_file("res://main.tscn")
	for i in 5: await process_frame
	var main: Node2D = current_scene
	var view = main.get_node_or_null("View3D")
	check(view != null, "the level gets a 2.5D view when --view3d is given")
	if view == null:
		finish()
		return
	check(view.rows.size() == 40 and view.width == 60, "the view read the 60 by 40 map text")
	check(not root.get_canvas_cull_mask_bit(1) and main.visibility_layer == 2, "the 2D level is moved to a layer the screen leaves out")
	var hud: CanvasLayer = main.get_node("HUD")
	check(hud.get_child(0).visibility_layer & root.canvas_cull_mask != 0, "the HUD still shows")
	var player: Node2D = main.get_node("Player")
	var twin: Sprite3D = view.mirror.twins.get(player.get_node("Sprite"))
	check(twin != null and twin.visible, "the hero has a 3D picture")
	player.position += Vector2(48, 0)
	for i in 3: await process_frame
	check(is_equal_approx(twin.position.x, player.global_position.x / 16.0), "the hero's picture follows him (x %.2f)" % twin.position.x)
	check(twin.frame == player.get_node("Sprite").frame, "it shows the same walk frame")
	var books: int = main.get_node("Books").find_children("Sprite", "Sprite2D", true, false).size()
	check(view.mirror.twins.size() >= books, "books, chests, guards and blockers get pictures too (%d)" % view.mirror.twins.size())
	# Chests are 3D models that show up with the chest and open with it.
	var chest: Node2D = main.get_node("Chests/GaleCliffsItem")
	var model: Dictionary = view.get_node("Things").chests.get(chest, {})
	check(not model.is_empty() and not model.root.visible, "a hidden chest has a hidden 3D model")
	chest.appear()
	for i in 2: await process_frame
	check(model.root.visible, "it shows when the chest appears")
	chest.open()
	for i in 30: await process_frame
	check(model.lid.rotation.x < -1.0, "its lid swings open when the chest opens")
	check(not view.mirror.twins.has(chest.get_node("Sprite")) and view.mirror.twins.has(chest.reward), "the flat chest picture is left out, but the item rising out of it shows")
	check(main.has_node("Mossgate"), "Stone Grove has the Mossgate entrance")
	# Shrubs and cracked rocks are 3D models that go when cleared; bombs are 3D bombs.
	var things = view.get_node("Things")
	var shrub: Node2D = main.get_node("Blockers/Shrub")
	var bush: Node3D = things.blockers.get(shrub)
	check(bush != null and not view.mirror.twins.has(shrub.get_node("Sprite")), "the shrub is a 3D bush, not a flat picture")
	shrub.cut()
	for i in 2: await process_frame
	check(not is_instance_valid(bush), "cutting the shrub takes its bush away")
	progress.give_item(&"bombs")
	progress.choose_item(&"bombs")
	player.use_item()
	for i in 2: await process_frame
	check(things.bombs.size() == 1, "a bomb set down is a 3D bomb")
	for i in 120:
		if things.bombs.is_empty():
			break
		await physics_frame
	check(things.bombs.is_empty(), "and it's gone once it has gone off")
	# Holes are dug into the 3D ground, so their flat 2D pictures get no twin.
	var pit: Node2D = main.get_node("Blockers/Pit1")
	var pit_cell := Vector2i(pit.position / 16.0)
	check(view.floor_of(pit_cell.x, pit_cell.y) == "pit", "a pit is dug into the 3D ground")
	check(not view.mirror.twins.has(pit.get_node("Sprite")), "and its flat picture isn't drawn on top")
	# Falling into it drops the hero's picture down the hole.
	player.position = pit.position + Vector2(-20, 0)
	for i in 3: await physics_frame
	var standing := twin.position.y
	Input.action_press("move_right")
	while not player.is_falling():
		await physics_frame
	Input.action_release("move_right")
	for i in 12: await physics_frame
	await process_frame
	check(twin.position.y < standing - 0.2, "falling drops the hero's picture into the pit (%.2f from %.2f)" % [twin.position.y, standing])
	while player.is_falling():
		await physics_frame
	# Anything added later gets a picture too, and loses it when it goes.
	var extra := Sprite2D.new()
	extra.texture = load("res://art/book.png")
	main.add_child(extra)
	for i in 2: await process_frame
	check(view.mirror.twins.has(extra), "a sprite added later gets a picture")
	extra.queue_free()
	for i in 2: await process_frame
	check(not view.mirror.twins.has(extra), "and loses it when it goes")
	await check_lighter_graphics(main, view)
	change_scene_to_file("res://start/start_screen.tscn")
	for i in 3: await process_frame
	check(root.get_canvas_cull_mask_bit(1), "leaving the level shows 2D again")
	finish()


## Settings has a Graphics button: Lighter turns the heavier effects down, it is saved, and
## Full brings them all back.
func check_lighter_graphics(main: Node, view: Node) -> void:
	var graphics = root.get_node("Graphics")
	graphics.settings_path = "user://test_settings.cfg"
	graphics.set_lighter(false)
	await process_frame
	if view.find_children("*", "MultiMeshInstance3D", true, false).is_empty():
		# Without a screen the view skips its world, so build the grass and sparkles here.
		# They are added after the view started, as a new area's grass would be.
		view.build_grass()
		view.build_particles()
		for i in 2: await process_frame
	var hud = main.get_node("HUD")
	var button: Button = hud.get_node_or_null("Settings/Panel/Box/Graphics")
	check(button != null and button.text == "Graphics: Full", "settings has a Graphics button set to Full")
	var grass: Array = []
	var particles: Array = []
	for node in view.find_children("*", "MultiMeshInstance3D", true, false):
		if preload("res://view3d/lighter.gd").is_grass(node):
			grass.append(node)
	for node in view.find_children("*", "CPUParticles3D", true, false):
		if not node.one_shot:
			particles.append(node)
	var sun: DirectionalLight3D = view.find_children("*", "DirectionalLight3D", true, false)[0]
	var env: Environment = view.find_children("*", "WorldEnvironment", true, false)[0].environment
	var blades := 0
	for node in grass:
		blades += node.multimesh.instance_count
	check(not grass.is_empty() and sun.shadow_enabled and env.glow_enabled and not particles.is_empty()
			and particles.all(func(p): return p.visible), "Full graphics: grass, shadows, glow and sparkles")
	hud.open_settings()
	button.pressed.emit()
	await process_frame
	var shown := 0
	for node in grass:
		shown += node.multimesh.visible_instance_count
	check(button.text == "Graphics: Lighter", "a tap switches it to Lighter")
	check(shown > 0 and shown <= blades / 3, "Lighter keeps a quarter of the grass blades (%d of %d)" % [shown, blades])
	check(not sun.shadow_enabled and not env.glow_enabled and particles.all(func(p): return not p.visible),
			"Lighter turns off the shadows, the glow and the sparkles")
	var saved := ConfigFile.new()
	saved.load("user://test_settings.cfg")
	check(saved.get_value("graphics", "lighter", false) == true, "the choice is saved on the phone")
	graphics.load_settings()
	check(graphics.lighter, "and read back next time")
	button.pressed.emit()
	await process_frame
	check(sun.shadow_enabled and env.glow_enabled and particles.all(func(p): return p.visible)
			and grass.all(func(n): return n.multimesh.visible_instance_count == -1), "Full brings everything back")
	hud.close_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))


func finish() -> void:
	print("%d failed" % failed)
	quit(1 if failed else 0)
