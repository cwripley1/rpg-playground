extends SceneTree
## Records the blockers in the 2.5D view, before and after: the shrub the sword cuts, the
## cracked rock a bomb breaks, and swimming in deep water. Needs a screen:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x720 --script tests/view3d_blockers_screenshots.gd -- --view3d
var out := ProjectSettings.globalize_path("res://tests/screenshots/view3d/")


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	progress.save_path = "user://view3d_blockers_save.json"
	progress.reset()
	for id in [&"sword", &"bombs", &"flippers"]:
		progress.give_item(id)
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	var main = current_scene
	for guard in main.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node2D = main.get_node("Player")
	# The shrub on the north path, then cut.
	var shrub: Node2D = main.get_node("Blockers/Shrub")
	player.position = shrub.position + Vector2(0, 14)
	player.facing = 0
	var look: Node3D = main.get_node("View3D")
	for i in 40: await process_frame
	player.position = shrub.position + Vector2(14, 26)     # step aside for the picture, so the shrub shows
	for i in 30: await process_frame
	await shot("shrub_before")
	player.position = shrub.position + Vector2(0, 14)
	for i in 3: await physics_frame
	Engine.time_scale = 0.12            # this machine draws slowly, so slow things down to catch them
	player.swing_sword()
	for i in 4: await process_frame
	await shot("shrub_cut")
	Engine.time_scale = 1.0
	# The cracked rock in the shrine wall, a bomb beside it, and the blast.
	var rock: Node2D = main.get_node("Blockers/ShrineWall")
	player.position = rock.position + Vector2(-26, 22)
	player.facing = 0
	progress.choose_item(&"bombs")
	for i in 40: await process_frame
	await shot("rock_before")
	player.position = rock.position + Vector2(-14, 10)
	player.facing = 3
	for i in 3: await physics_frame
	player.use_item()
	player.position = rock.position + Vector2(-30, 26)
	Engine.time_scale = 0.25
	for i in 6: await process_frame
	await shot("bomb_lit")
	var bomb: Node = null
	for node in main.get_children():
		if node.scene_file_path == "res://items/bomb.tscn":
			bomb = node
	while is_instance_valid(bomb) and not bomb.burst:
		await process_frame
	for i in 2: await process_frame
	await shot("rock_blast")
	Engine.time_scale = 1.0
	# Swimming in the lake with the flippers.
	var water: Node2D = main.get_node("Blockers/TideLakeWater")
	player.position = water.position
	for i in 40: await process_frame
	await shot("swimming")
	quit()


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
