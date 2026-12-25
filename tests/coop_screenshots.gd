extends SceneTree
## Records the co-op screenshots in tests/screenshots. Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tests/coop_screenshots.gd
## The friend's hero is fed pretend updates, as if a second phone sent them.
var out := ProjectSettings.globalize_path("res://tests/screenshots/")


func _initialize() -> void:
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
	level.show_notice("Your friend left. You're playing alone now.")
	level._on_friend_left()
	await shot("coop_friend_left")
	quit()


func shot(name: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
