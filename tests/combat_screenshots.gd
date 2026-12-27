extends SceneTree
## Records the combat screenshots in tests/screenshots. Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tests/combat_screenshots.gd
## With -- --view3d on the command line it records the 2.5D view into tests/screenshots/view3d.
var out := ProjectSettings.globalize_path("res://tests/screenshots/" + ("view3d/" if "--view3d" in OS.get_cmdline_user_args() else ""))


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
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
	# A sword hit back: the guard flashes white and is knocked back.
	await create_timer(1.2).timeout
	player.position = guard.position + Vector2(-13, 0)
	player.facing = 3
	await physics_frame
	player.swing_sword()
	await create_timer(0.08).timeout
	await shot("combat_sword_hit")
	player.position = guard.position + Vector2(-80, 40)
	for id in progress.GEMS:
		progress.give_gem(id)
	for i in 40: await process_frame
	await shot("combat_seven_hearts")
	# Halfway down a pit.
	var pit = main.get_node("Blockers/Pit1")
	player.position = pit.position + Vector2(-20, 0)
	await create_timer(0.6).timeout
	Input.action_press("move_right")
	while not player.is_falling():
		await physics_frame
	Input.action_release("move_right")
	await create_timer(0.2).timeout
	await shot("combat_falling")
	quit()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
