extends SceneTree
## Renders comprehensive screenshots of view3d_v2 into tests/screenshots/view3d_v2/.
## Run with:
##   xvfb-run -a ~/godot/godot --path . --rendering-driver opengl3 --resolution 1600x720 --script tests/view3d_v2_screenshots.gd -- --view3d-v2
var out := ProjectSettings.globalize_path("res://tests/screenshots/view3d_v2/")


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	DirAccess.make_dir_recursive_absolute(out)
	var progress = root.get_node("Progress")
	progress.save_path = "user://view3d_v2_screenshot_save.json"
	progress.reset()
	for id in [&"sword", &"bombs", &"flippers"]:
		progress.give_item(id)
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	var main = current_scene
	for guard in main.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node2D = main.get_node("Player")
	var view = main.get_node("View3D")
	var start := player.position

	# 1. All five main areas
	var spots := {"shrine": start + Vector2(0, -24), "stone_grove": main.get_node("Mossgate").position + Vector2(0, 32)}
	for chest: Node2D in main.get_node("Chests").get_children():
		if chest.name.ends_with("Item"):
			var below: Vector2 = chest.position + Vector2(0, 24)
			var cell := Vector2i(below / 16.0)
			var open: bool = view.char_at(cell.x, cell.y) in ".:sc=f"
			spots[String(chest.area).to_snake_case()] = below if open else chest.position + Vector2(0, -24)
	for spot in spots:
		player.position = spots[spot]
		for i in 45: await process_frame
		await shot(spot)

	# 2. Shrub blocker
	var shrub: Node2D = main.get_node("Blockers/Shrub")
	player.position = shrub.position + Vector2(14, 24)
	player.facing = 0
	for i in 40: await process_frame
	await shot("shrub_before")

	# 3. Cracked rock blocker + bomb lit
	var rock: Node2D = main.get_node("Blockers/ShrineWall")
	player.position = rock.position + Vector2(-24, 20)
	progress.choose_item(&"bombs")
	for i in 40: await process_frame
	await shot("rock_before")

	# 4. Swimming in Tide Lake water
	var water: Node2D = main.get_node("Blockers/TideLakeWater")
	player.position = water.position
	for i in 40: await process_frame
	await shot("swimming")

	# 5. Chest opened with item rising
	var chest: Node2D = main.get_node("Chests/GaleCliffsItem")
	player.position = chest.position + Vector2(-26, 12)
	chest.appear()
	for i in 30: await process_frame
	chest.open()
	for i in 12: await process_frame
	await shot("chest_open")

	# 6. Shrine entrance village dressing & lanterns
	player.position = start + Vector2(0, 48)
	for i in 45: await process_frame
	await shot("shrine_entrance")

	# 7. Shrine lit win state
	player.position = start + Vector2(0, -40)
	for i in 30: await process_frame
	main.get_node("GemStands").light()
	for i in 55: await process_frame
	await shot("shrine_win")
	quit()


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
