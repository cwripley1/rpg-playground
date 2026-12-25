extends SceneTree
## Saves the 2D hub and the 2.5D hub test from the same spot, to compare them.
## Needs a screen, so on Linux run it under xvfb-run:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x720 --script tools/screenshot_hub_25d.gd -- <output folder>


func _initialize() -> void:
	run()


func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var progress = root.get_node("Progress")
	progress.save_path = "user://hub_screenshot_save.json"
	progress.reset()
	progress.give_item(&"sword")
	progress.give_item(&"boots")
	change_scene_to_file("res://main.tscn")
	for i in 15: await process_frame
	for guard in current_scene.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node2D = current_scene.get_node("Player")
	player.position += Vector2(0, -24)
	for i in 10: await process_frame
	await shot(out, "hub_2d")
	change_scene_to_file("res://hub3d/hub_3d.tscn")
	for i in 30: await process_frame
	var hero: Node3D = current_scene.get_node("Hero")
	hero.position.z -= 1.5
	for i in 40: await process_frame
	await shot(out, "hub_25d")
	# Walking into the grass west of the shrine, to show it part around him.
	hero.position = Vector3(21.6, 0, 26.4)
	hero.facing = 2
	for i in 40: await process_frame
	await shot(out, "hub_25d_grass")
	# South by the pond, with trees between him and the camera: they should fade.
	hero.position = Vector3(30.0, 0, 27.4)
	hero.facing = 2
	for i in 40: await process_frame
	await shot(out, "hub_25d_north")
	quit()


func shot(out: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out.path_join(file + ".png"))
	print("saved ", file)
