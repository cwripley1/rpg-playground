extends SceneTree
## Pictures of Rootstone Hollow in the shipped 2.5D view, saved in tests/screenshots/dungeon/:
## the room-locked camera with the hero at each side of a room, and Room 5's crystals
## asleep, partly awake and all awake with the north door open, and a heart a guard left.
## Run with:
##   xvfb-run -a ~/godot/godot --path . --rendering-driver opengl3 --resolution 1600x720 \
##     --script tests/dungeon_screenshots.gd -- --view3d-v2
var out := ProjectSettings.globalize_path("res://tests/screenshots/dungeon/")
var progress: Node


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	progress = root.get_node("Progress")
	progress.save_path = "user://dungeon_screenshot_save.json"
	root.get_node("Graphics").lighter = false
	progress.reset()
	progress.mark_story(&"rsh_enter")
	progress.mark_story(&"rsh_sword_taken")
	progress.give_item(&"sword")
	change_scene_to_file("res://dungeon/rootstone_hollow.tscn")
	await wait(1.5)
	var d: Node = current_scene
	var player: Node2D = d.player
	close_dialogue(d)

	# The camera keeps the whole room in view wherever the hero stands.
	d.load_room("3", &"north")
	await wait(1.2)
	hide_note(d)
	await shot("1_camera_north_side")
	player.position = d.cell_center(9, 9)
	await wait(1.2)
	await shot("2_camera_south_side")

	# Room 5: three crystals with 1, 2 and 3 dots, woken in that order.
	d.load_room("5", &"east")
	await wait(1.2)
	hide_note(d)
	await shot("3_crystals_asleep")
	var room: Node = d.room_root
	player.position = room.get_node("Crystal2").position + Vector2(0, 14)
	room.get_node("Crystal2").struck_by_sword(player.position)
	await wait(1.2)
	await shot("4_first_crystal_awake")
	room.get_node("Crystal2").struck_by_sword(player.position)
	await wait(0.4)
	player.position = room.get_node("Crystal1").position + Vector2(14, 0)
	room.get_node("Crystal1").struck_by_sword(player.position)
	await wait(0.4)
	player.position = room.get_node("Crystal3").position + Vector2(14, 0)
	room.get_node("Crystal3").struck_by_sword(player.position)
	await wait(1.4)
	await shot("5_all_awake_door_open")

	# A defeated guard can leave a heart (drop chance forced to 1 for the picture).
	HeartPickup.drop_chance = 1.0
	d.load_room("3", &"north")
	await wait(0.8)
	hide_note(d)
	var guard: Node = d.room_root.get_node("PatrolGuard")
	player.position = d.cell_center(9, 5)
	guard.take_hit(player.position)
	guard.take_hit(player.position)
	await wait(1.2)
	await shot("6_guard_heart")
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
