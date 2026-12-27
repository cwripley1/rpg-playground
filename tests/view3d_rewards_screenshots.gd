extends SceneTree
## Records books, chests appearing and the item rising, in the 2.5D view. Needs a screen:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x720 --script tests/view3d_rewards_screenshots.gd -- --view3d
var out := ProjectSettings.globalize_path("res://tests/screenshots/view3d/")


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	progress.save_path = "user://view3d_rewards_save.json"
	progress.reset()
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	var main = current_scene
	for guard in main.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node2D = main.get_node("Player")
	var chest: Node2D = main.get_node("Chests/StoneGroveItem")
	var books: Array = main.get_node("Books/StoneGrove").get_children()
	# The books of Stone Grove, floating, with the hero beside one.
	player.position = books[0].position + Vector2(-20, 6)
	for i in 40: await process_frame
	await shot("books")
	# Pick them all up: the two chests pop up.
	player.position = chest.position + Vector2(-26, 12)
	for i in 20: await process_frame
	Engine.time_scale = 0.15            # this machine draws slowly, so slow things down to catch them
	for book in books:
		book.collect()
	for i in 4: await process_frame
	await shot("chests_appear")
	for i in 30: await process_frame
	# Open the item chest: the lid swings up and the sword rises out with a glow.
	chest.open()
	for i in 8: await process_frame
	await shot("item_rising")
	Engine.time_scale = 1.0
	quit()


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
