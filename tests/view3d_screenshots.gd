extends SceneTree
## Records the 2.5D view screenshots in tests/screenshots/view3d, phone-shaped. Needs a screen:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x720 --script tests/view3d_screenshots.gd -- --view3d
var out := ProjectSettings.globalize_path("res://tests/screenshots/view3d/")


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	progress.save_path = "user://view3d_screenshot_save.json"
	progress.reset()
	progress.give_item(&"sword")
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	var main = current_scene
	for guard in main.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node2D = main.get_node("Player")
	var start := player.position
	var spots := {"shrine": start + Vector2(0, -24)}
	var view = main.get_node("View3D")
	for chest: Node2D in main.get_node("Chests").get_children():
		if chest.name.ends_with("Item"):
			# Stand just below the chest, or above it if below isn't open ground.
			var below: Vector2 = chest.position + Vector2(0, 24)
			var cell := Vector2i(below / 16.0)
			var open: bool = view.char_at(cell.x, cell.y) in ".:sc=f"
			spots[String(chest.area).to_snake_case()] = below if open else chest.position + Vector2(0, -24)
	for spot in spots:
		player.position = spots[spot]
		for i in 45: await process_frame
		await shot(spot)
	# All four gems home: the shrine lights up.
	player.position = start + Vector2(0, -40)
	for i in 30: await process_frame
	main.get_node("GemStands").light()
	for i in 50: await process_frame
	await shot("shrine_win")
	# The hero mid-swing, and walking, back at the shrine.
	player.position = start
	for i in 30: await process_frame
	Engine.time_scale = 0.05            # this machine draws slowly, so slow the swing down to catch it
	player.facing = 3
	player.swing_sword()
	for i in 2: await process_frame
	await shot("sword")
	quit()


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
