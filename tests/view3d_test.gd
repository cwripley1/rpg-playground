extends SceneTree
## Checks the 2.5D view without a screen: it builds the map, hides the 2D level but not
## the HUD, and its pictures follow the 2D game. Run with the view on:
##   godot --headless --path . --script tests/view3d_test.gd -- --view3d
var failed := 0


func _initialize() -> void:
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
	var chest: Node2D = main.get_node("Chests/StoneGroveItem")
	var model: Dictionary = view.get_node("Things").chests.get(chest, {})
	check(not model.is_empty() and not model.root.visible, "a hidden chest has a hidden 3D model")
	chest.appear()
	for i in 2: await process_frame
	check(model.root.visible, "it shows when the chest appears")
	chest.open()
	for i in 30: await process_frame
	check(model.lid.rotation.x < -1.0, "its lid swings open when the chest opens")
	check(not view.mirror.twins.has(chest.get_node("Sprite")) and view.mirror.twins.has(chest.reward), "the flat chest picture is left out, but the item rising out of it shows")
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
	change_scene_to_file("res://start/start_screen.tscn")
	for i in 3: await process_frame
	check(root.get_canvas_cull_mask_bit(1), "leaving the level shows 2D again")
	finish()


func finish() -> void:
	print("%d failed" % failed)
	quit(1 if failed else 0)
