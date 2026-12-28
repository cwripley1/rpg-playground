extends SceneTree
## Pictures of Room 7's root door cutscene in the shipped 2.5D view, saved in
## tests/screenshots/door_cutscene/: the camera on Room 7's bars as they sink, then in
## Room 1 on the root door before, while and after it opens, then back on the hero.
## Run with:
##   xvfb-run -a ~/godot/godot --path . --rendering-driver opengl3 --resolution 1600x720 \
##     --script tests/door_cutscene_screenshots.gd -- --view3d-v2
var out := ProjectSettings.globalize_path("res://tests/screenshots/door_cutscene/")
var progress: Node


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	progress = root.get_node("Progress")
	progress.save_path = "user://door_cutscene_screenshot_save.json"
	root.get_node("Graphics").lighter = false
	progress.reset()
	for id in [&"rsh_enter", &"rsh_sword_taken"]:
		progress.mark_story(id)
	progress.give_item(&"sword")
	change_scene_to_file("res://dungeon/rootstone_hollow.tscn")
	await wait(1.5)
	var d: Node = current_scene
	var player: Node2D = d.player
	close_dialogue(d)

	d.load_room("7", &"south")
	await wait(1.0)
	hide_note(d)
	var stones: Array = []
	for n in ["TurningStone1", "TurningStone2", "TurningStone3"]:
		stones.append(d.room_root.get_node(n))
	player.position = stones[2].position + Vector2(0, 15)
	for st in stones:
		while not st.is_aligned():
			st.struck_by_sword(player.position)
			await wait(0.15)
	var bars: DungeonDoor = d.room_root.get_node("Door_East")
	while not (d._cam_amount > 0.99 and bars.is_opening()):
		if not bars.is_open and d._cam_amount > 0.99:
			hide_note(d)
			await shot("1_pan_to_bars")
			while not bars.is_open:
				await process_frame
		await process_frame
	await wait(0.4)
	await shot("2_bars_sinking")
	while d.current_room_id != "1":
		await process_frame
	await wait(0.7)
	await shot("3_root_door_shut")
	await wait(0.75)
	await shot("4_root_door_opening")
	await wait(1.2)
	await shot("5_root_door_open")
	while d.current_room_id != "7":
		await process_frame
	await wait(0.45)
	await shot("6_back_to_hero")
	await d.cutscene_finished
	await wait(0.6)
	close_dialogue(d)
	await shot("7_whole_room_again")
	quit()


func close_dialogue(d: Node) -> void:
	var box: Node = d.get_node_or_null("Story/Dialogue")
	if box and box.has_method("close_all"):
		box.close_all()


func hide_note(d: Node) -> void:
	var note := d.get_node_or_null("HUD/Note") as CanvasItem
	if note:
		note.hide()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
