extends SceneTree
## Records the co-op screenshots in tests/screenshots. Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tests/coop_screenshots.gd
## The friend's hero is fed pretend updates, as if a second phone sent them.
## With -- --view3d it records the 2.5D view into tests/screenshots/view3d.
var out := ProjectSettings.globalize_path("res://tests/screenshots/" + ("view3d/" if "--view3d" in OS.get_cmdline_user_args() else ""))


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	root.get_node("Coop").friend_name = "Pixel 8"
	var level = current_scene.get_node("CoopLevel")
	var player: Node2D = current_scene.get_node("Player")
	# The friend stands beside the hero, facing left, mid-step.
	var look: Array = level.look_of(player)
	look[1][2] = 9 * 1 + 3          # walk sheet row 1 (left), column 3
	level.on_friend_hero(player.position + Vector2(20, 2), look)
	await shot("coop_two_heroes")
	level._together.show()
	await shot("coop_playing_together")
	level._on_friend_left()
	await shot("coop_friend_left")
	level._notice.hide()

	# The Play together screens.
	var coop = root.get_node("Coop")
	var hud = current_scene.get_node("HUD")
	hud.open_settings()
	await shot("coop_settings_button")
	hud._on_play_together_pressed()
	var menu = level.menu
	await shot("coop_menu")
	menu.show_hosting()
	await shot("coop_hosting")
	menu.show_join()
	coop.stop_browsing()        # show made-up games instead of listening
	menu._view = "join"
	coop.games = {"192.168.1.40": {"name": "Pixel 8", "version": coop.version(), "seen": 1e9},
			"192.168.1.52": {"name": "Galaxy S24", "version": "1.0.20", "seen": 1e9}}
	menu._on_games_changed()
	await shot("coop_join_list")
	coop.games = {}
	menu.show_join("Both phones need the same version of the game. This one has 1.0.21 and the host has 1.0.20. Update both, then try again.")
	await shot("coop_join_refused")
	menu.show_playing()
	await shot("coop_menu_playing")
	quit()


func shot(name: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
