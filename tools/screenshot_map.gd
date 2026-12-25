extends SceneTree
## Saves pictures of the map: the whole map shrunk to one picture, and the view at the
## shrine, at each chest spot and before each blocker. Needs a screen, so on Linux run it under xvfb-run:
##   xvfb-run godot --path . --script tools/screenshot_map.gd -- <output folder>


func _initialize() -> void:
	run()


func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	change_scene_to_file("res://main.tscn")
	for i in 10:
		await process_frame
	var main := current_scene
	for guard in main.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	for chest in main.get_node("Chests").get_children():
		chest.show()                # the chests are hidden until their books are found
	var player: Node2D = main.get_node("Player")
	var spots := {"Shrine": player.position}
	for chest: Node2D in main.get_node("Chests").get_children():
		if chest.name.ends_with("Item"):
			spots[chest.area] = chest.position
	# The hero standing just before each blocker, on the shrine's side of it.
	for blocker: Node2D in main.get_node("Blockers").get_children():
		var back: Vector2 = player.position - blocker.position
		back = Vector2(signf(back.x), 0) if absf(back.x) > absf(back.y) else Vector2(0, signf(back.y))
		spots["Blocker" + blocker.name] = blocker.position + back * 40
	for spot_name in spots:
		player.position = spots[spot_name]
		player.get_node("Camera").reset_smoothing()
		for i in 6:
			await process_frame
		root.get_texture().get_image().save_png(out.path_join("map_%s.png" % spot_name.to_snake_case()))

	# The whole map: hide the HUD, zoom the camera out and lift its limits.
	main.get_node("HUD").hide()
	var used: Rect2i = main.get_node("Ground").get_used_rect()
	var camera: Camera2D = player.get_node("Camera")
	camera.limit_left = -100000
	camera.limit_top = -100000
	camera.limit_right = 100000
	camera.limit_bottom = 100000
	player.position = Vector2(used.get_center() * 16)
	var view := root.get_visible_rect().size
	var fit := minf(view.x / (used.size.x * 16.0), view.y / (used.size.y * 16.0))
	camera.zoom = Vector2(fit, fit)
	camera.reset_smoothing()
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("map_whole.png"))
	quit()
