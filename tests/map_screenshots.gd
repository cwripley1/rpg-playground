extends SceneTree
## Records the map screenshots in tests/screenshots. Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tests/map_screenshots.gd
var out := ProjectSettings.globalize_path("res://tests/screenshots/")

func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	progress.save_path = "user://screenshot_save.json"
	progress.reset()
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	var hud = current_scene.get_node("HUD")
	await shot("map_button")
	hud.open_map()
	await shot("map_screen")
	hud.close_map()
	# Later in a game: two gems and the jump boots found, the shrub cut, the hero by Tide Lake.
	progress.give_item(&"sword")
	progress.give_item(&"boots")
	progress.give_gem(&"stone")
	progress.give_gem(&"gale")
	progress.clear_blocker(&"Shrub")
	current_scene.get_node("Player").position = current_scene.get_node("Chests/TideLakeItem").position + Vector2(-24, 0)
	for i in 6: await process_frame
	hud.open_map()
	await shot("map_screen_later")
	# The Tide Lake map, fitted, then pinched in close.
	var map = hud.get_node("MapScreen")
	map.open_area("TideLake")
	await shot("map_area")
	map.zoom_at(map.to_screen(current_scene.get_node("Player").position), 2.5)
	await shot("map_area_zoomed")
	map.show_whole_map()
	progress.reset()
	quit()

func shot(name: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
