extends SceneTree
## Records every screen of the game, phone-shaped, in tests/screenshots/screens: the start
## screen and its save files, the heart and gem bar, settings, the item wheel, the map and an
## area map, the end message, and the game with Full and with Lighter graphics.
## With `-- --view3d` they are drawn over the 2.5D view, in tests/screenshots/screens/view3d.
## Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x720 --script tests/screens_screenshots.gd -- --view3d
var view3d := "--view3d" in OS.get_cmdline_user_args()
var out := ProjectSettings.globalize_path("res://tests/screenshots/screens/" + ("view3d/" if view3d else ""))


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	var graphics = root.get_node("Graphics")
	graphics.settings_path = "user://screenshot_settings.cfg"
	graphics.set_lighter(false)
	progress.slot_pattern = "user://screens_slot_%d.json"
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
	progress.use_slot(3)
	progress.give_item(&"sword")
	progress.collect_book(&"StoneGrove/Book1")
	change_scene_to_file("res://start/start_screen.tscn")
	for i in 10: await process_frame
	await shot("start_screen")
	current_scene.ask_delete(3)
	await shot("start_delete")
	current_scene.get_node("Confirm").hide()
	current_scene.join_friend()
	await shot("start_join")

	# File 1 in play: the game with its heart and gem bar.
	progress.use_slot(1)
	change_scene_to_file("res://main.tscn")
	for i in 30: await process_frame
	var main = current_scene
	for guard in main.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	var hud = main.get_node("HUD")
	main.get_node("Player").position = main.get_node("Chests/StoneGroveItem").position + Vector2(0, 24)
	for i in 40: await process_frame
	await shot("game_full")
	hud.open_settings()
	await shot("settings")
	hud._on_graphics_pressed()        # Full -> Lighter, as a tap on the Graphics button does
	await shot("settings_lighter")
	hud.close_settings()
	for i in 20: await process_frame
	await shot("game_lighter")
	graphics.set_lighter(false)
	hud.open_wheel()
	await shot("item_wheel")
	hud.close_wheel()
	hud.open_map()
	await shot("map")
	hud.get_node("MapScreen").open_area("StoneGrove")
	await shot("map_area")
	hud.close_map()
	hud.show_message(StoryLines.END_MESSAGE)
	await shot("end_message")
	for number in range(1, 4):
		progress.delete_slot(number)
	quit()


func shot(file: String) -> void:
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
