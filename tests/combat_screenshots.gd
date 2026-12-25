extends SceneTree
## Records the combat screenshots in tests/screenshots. Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tests/combat_screenshots.gd
var out := ProjectSettings.globalize_path("res://tests/screenshots/")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	progress.save_path = "user://screenshot_save.json"
	progress.reset()
	progress.give_item(&"sword")
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	var main = current_scene
	var player = main.get_node("Player")
	var guard = main.get_node("Enemies/Enemy1")
	guard.speed = 0.0
	player.position = guard.position + Vector2(-14, 0)
	# The first strike: wait for its hit to land, then catch the burst as it grows.
	while guard.hits < 1:
		await physics_frame
	await create_timer(0.12).timeout
	await shot("combat_guard_hit")
	player.position = guard.position + Vector2(-80, 40)
	for id in progress.GEMS:
		progress.give_gem(id)
	for i in 40: await process_frame
	await shot("combat_seven_hearts")
	quit()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
