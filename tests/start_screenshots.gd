extends SceneTree
## Records the start screen screenshots in tests/screenshots. Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tests/start_screenshots.gd
var out := ProjectSettings.globalize_path("res://tests/screenshots/")

func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	progress.slot_pattern = "user://screenshot_slot_%d.json"
	for number in range(1, 4):
		progress.delete_slot(number)
	# File 1 well on the way, file 2 empty, file 3 just started.
	progress.use_slot(1)
	for item in [&"sword", &"boots", &"flippers"]:
		progress.give_item(item)
	for gem in [&"stone", &"gale"]:
		progress.give_gem(gem)
	for area in ["StoneGrove", "GaleCliffs"]:
		for book in range(1, 6):
			progress.collect_book(StringName("%s/Book%d" % [area, book]))
	progress.collect_book(&"TideLake/Book1")
	progress.use_slot(3)
	progress.give_item(&"sword")
	progress.collect_book(&"StoneGrove/Book1")
	progress.collect_book(&"StoneGrove/Book2")
	change_scene_to_file("res://start/start_screen.tscn")
	for i in 10: await process_frame
	await shot("start_screen")
	current_scene.ask_delete(3)
	await shot("start_screen_delete")
	current_scene.get_node("Confirm").hide()
	current_scene.join_friend()
	await shot("start_screen_join")
	quit()

func shot(name: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
