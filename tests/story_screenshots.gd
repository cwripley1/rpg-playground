extends SceneTree
## Pictures of the story in the shipped 2.5D view, saved in tests/screenshots/story/:
## the Life Tree glade with no gems, two gems and lit, Maren's statue, Kit beside the hero,
## Kit's dialogue, a journal page, Corvin, and the glade in Lighter graphics.
## Run with:
##   xvfb-run -a ~/godot/godot --path . --rendering-driver opengl3 --resolution 1600x720 \
##     --script tests/story_screenshots.gd -- --view3d-v2
var out := ProjectSettings.globalize_path("res://tests/screenshots/story/")
var progress: Node


func _initialize() -> void:
	Dialogue.instant = false
	DirAccess.make_dir_recursive_absolute(out)
	progress = root.get_node("Progress")
	progress.save_path = "user://story_screenshot_save.json"
	root.get_node("Graphics").lighter = false
	progress.reset()
	change_scene_to_file("res://main.tscn")
	await wait(2.4)
	var box: Node = current_scene.get_node("Story/Dialogue")
	await finish_typing(box)
	await shot("1_opening_kit")           # a new game: Kit wakes the hero
	box.close_all()
	await freeze_guards()
	var player: Node2D = current_scene.get_node("Player")
	var start := player.position
	await wait(1.5)
	await shot("2_glade_grey")            # no gems: the Life Tree is grey
	player.position = start + Vector2(-30, -14)
	await wait(1.5)
	await shot("3_statue_and_kit")        # Maren's statue at the shrine door, Kit beside the hero
	var book: Node = current_scene.get_node("Books/StoneGrove").get_child(0)
	book.collect()
	await wait(0.2)
	box.advance()                         # finish Kit's remark, then advance to the page
	box.advance()
	await finish_typing(box)
	await shot("4_journal_page")
	box.close_all()
	progress.give_gem(&"stone")
	progress.give_gem(&"gale")
	player.position = start
	await wait(5.0)
	box.close_all()
	await wait(0.5)
	box.close_all()
	await wait(1.2)
	await shot("5_glade_two_gems")        # two gems: greener
	progress.give_item(&"bombs")
	player.position = current_scene.get_node("GemStands").position + Vector2(0, 32)
	await wait(1.2)
	if not box.is_open():
		current_scene.get_node("GemStands")._on_room_body_entered(player)
		await wait(0.4)
	await finish_typing(box)
	await shot("6_corvin")
	box.close_all()
	# Dismiss the shrine's transient note before taking the clean Lighter graphics shot
	var note := current_scene.get_node_or_null("HUD/Note") as CanvasItem
	if note:
		note.hide()
	root.get_node("Graphics").set_lighter(true)
	player.position = start
	await wait(1.5)
	await shot("7_glade_lighter")         # Lighter graphics: no light shafts or fireflies
	root.get_node("Graphics").set_lighter(false)
	for gem in [&"tide", &"ember"]:
		progress.give_gem(gem)
	await wait(5.0)
	box.close_all()
	await wait(0.5)
	box.close_all()
	current_scene.get_node("GemStands").light()
	await wait(3.5)
	await finish_typing(box)
	await shot("8_glade_lit_ending")      # the gems are home: green and glowing, Kit's last word
	quit()


func finish_typing(box: Node) -> void:
	if box.is_open() and box.shown < box.text.length():
		box.advance()
	await wait(0.2)


func freeze_guards() -> void:
	for guard in current_scene.get_node("Enemies").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
