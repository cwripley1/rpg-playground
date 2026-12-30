extends SceneTree
## Checks the story "The Keeper of Lanternvale" (story/): the dialogue box, the opening,
## Kit, Maren's statue, the journal pages, the gem lines, Corvin and the Life Tree.
## Run it with: godot --headless --path . --script tests/story_test.gd
## With -- --view3d-v2 it also checks the Life Tree and the 3D models in the 2.5D view.
## The story's scripts use the autoloads, so this test reaches them through the level
## and load(), never by class name, which would compile them before the autoloads exist.

var failures := 0
var Progress: Node


func _initialize() -> void:
	Dialogue.instant = false    # this test taps through the box itself
	run()


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await process_frame


func run() -> void:
	Progress = root.get_node("Progress")
	Progress.save_path = "user://story_test_save.json"
	Progress.reset()
	change_scene_to_file("res://main.tscn")
	await frames(5)
	await test_opening()
	await test_box_taps_and_keys()
	await test_keeper_statue()
	await test_kit_follows_and_talks()
	await test_hints()
	await test_journal_pages()
	await test_gem_lines()
	await test_corvin()
	await test_old_saves_skip_the_opening()
	if "--view3d-v2" in OS.get_cmdline_user_args():
		await test_view3d_v2()
	test_life_tree_leaves()
	await test_caravan_merchant()
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func story() -> Node:
	return current_scene.get_node("Story")


func dialogue() -> Node:
	return current_scene.get_node("Story/Dialogue")


## Taps through every line that is showing, as a player would.
func tap_through() -> void:
	var guard := 0
	while dialogue().is_open() and guard < 200:
		dialogue().advance()
		await frames(1)
		guard += 1


func test_opening() -> void:
	check(not dialogue().is_open(), "the box waits a moment before Kit speaks")
	await create_timer(1.2).timeout
	check(dialogue().is_open(), "a new game opens with Kit talking")
	check(paused, "playing alone, the game pauses while the box is open")
	check(dialogue().speaker == StoryLines.KIT and dialogue().text == StoryLines.OPENING[0][1], "Kit's first line wakes the hero")
	check(dialogue().portrait.texture == Dialogue.PORTRAITS[StoryLines.KIT] and dialogue().name_label.text == "Kit", "the box shows Kit's portrait and name")
	check(Progress.has_seen_story(&"opening"), "the opening is saved as seen")
	var saved := FileAccess.get_file_as_string(Progress.save_path)
	check("opening" in saved, "and written to the save file")
	await tap_through()
	check(not dialogue().is_open() and not paused, "after the last line the box closes and the game goes on")
	check(dialogue().history.size() == StoryLines.OPENING.size(), "every opening line was shown (%d)" % dialogue().history.size())
	reload_current_scene()
	await frames(5)
	await create_timer(1.2).timeout
	check(not dialogue().is_open(), "the opening shows only once per save")


func test_box_taps_and_keys() -> void:
	var box := dialogue()
	var hud := current_scene.get_node("HUD")
	var blips_before: int = box.voice_blips
	box.say([[StoryLines.KIT, "A long line that takes a little while to type out in full."], [StoryLines.CORVIN, "Second line."], [StoryLines.PAGE, "Journal note."]])
	await create_timer(0.22).timeout
	check(box.text_label.visible_characters < box.text.length(), "the line types out")
	check(box.voice_blips == blips_before + 1, "Kit says Listen! once instead of repeating talking blips (%d)" % (box.voice_blips - blips_before))
	check(box.voice_player.stream == Dialogue.WISP_LISTEN, "Kit uses the Listen! voice clip")
	check(box.wisp_music != null and box.wisp_music.playing, "Night Elf wisp music plays while Kit talks")
	check(not hud.get_node("Joystick").visible and not hud.get_node("ActionButtons").visible, "touch controls hide while the dialogue box is open")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(100, 100)
	root.push_input(touch)
	await frames(1)
	check(box.is_open() and box.text_label.visible_characters == box.text.length(), "a tap shows the rest of the line")
	var blips_before_corvin: int = box.voice_blips
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	root.push_input(key)
	await create_timer(0.14).timeout
	check(box.speaker == StoryLines.CORVIN and box.name_label.text == "Corvin", "a key goes on to the next line, with its own speaker")
	check(box.portrait.texture == Dialogue.PORTRAITS[StoryLines.CORVIN], "and their portrait")
	check(box.voice_blips > blips_before_corvin and box.voice_player.stream in Dialogue.VOICES[StoryLines.CORVIN], "Corvin speaks with Corvin's deeper voice clips")
	box.advance()
	box.advance()
	await create_timer(0.10).timeout
	check(box.speaker == StoryLines.PAGE and box.voice_player.stream in Dialogue.VOICES[StoryLines.PAGE], "Maren's journal uses soft page ticks")
	await tap_through()
	check(not box.is_open() and not paused, "the box closes after the last line")
	check(not box.voice_player.playing, "voice stops cleanly when the box closes")
	check(hud.get_node("Joystick").visible and hud.get_node("ActionButtons").visible, "touch controls return once the box closes")


func test_keeper_statue() -> void:
	var keeper: StaticBody2D = story().keeper
	var stands: Node2D = current_scene.get_node("GemStands")
	check(keeper != null and keeper.collision_layer & 1, "Maren's statue is solid, like a boulder")
	var cell := Vector2i((keeper.position / 16.0).floor())
	check(cell == Vector2i((stands.position / 16.0).floor()) + story().KEEPER_FROM_STANDS, "she stands beside the shrine door (%s)" % cell)
	var player: CharacterBody2D = current_scene.get_node("Player")
	var start := player.position
	var door: Node2D = current_scene.get_node("Blockers/ShrineWall")
	player.position = Vector2(door.position.x, start.y)
	check(not player.test_move(player.transform, Vector2(0, door.position.y + 14 - player.position.y)),
			"the path from the start up to the shrine door stays clear")
	player.position = keeper.position + Vector2(0, 18)
	check(player.test_move(player.transform, Vector2(0, -16)), "walking into the statue bumps into it")
	player.position = start


func test_kit_follows_and_talks() -> void:
	var player: Node2D = current_scene.get_node("Player")
	var kit: Node2D = story().kits.get(player)
	check(kit != null and kit.is_in_group(&"wisps"), "Kit floats beside the hero")
	player.position += Vector2(48, 0)
	await create_timer(1.0).timeout
	check(kit.position.distance_to(kit.target()) < 4.0 and kit.position.distance_to(player.position) < 20.0,
			"Kit glides after the hero to its shoulder (%.1f px off)" % kit.position.distance_to(kit.target()))
	player.position -= Vector2(48, 0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_T
	key.pressed = true
	root.push_input(key)
	await frames(2)
	check(dialogue().is_open() and dialogue().speaker == StoryLines.KIT, "T talks to Kit")
	check(dialogue().text == StoryLines.hint(Progress.items, Progress.gems, "Shrine", -1), "Kit says what to do next")
	await tap_through()
	story().talk_button.pressed.emit()
	await frames(1)
	check(dialogue().is_open(), "so does the Talk button")
	await tap_through()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = story().kit_on_screen()
	root.push_input(touch, true)
	await frames(3)
	check(not dialogue().is_open(), "tapping near Kit does not accidentally open dialogue")


func test_hints() -> void:
	check("Stone Grove" in StoryLines.hint([], [], "Shrine", -1), "with nothing found, Kit points to Stone Grove")
	check("Gale Cliffs" in StoryLines.hint([&"sword"], [&"stone"], "Shrine", -1), "with the sword, to Gale Cliffs")
	check("Tide Lake" in StoryLines.hint([&"sword", &"boots"], [&"stone", &"gale"], "", -1), "with the boots, to Tide Lake")
	check("Ember Caves" in StoryLines.hint([&"sword", &"boots", &"flippers"], [&"stone", &"gale", &"tide"], "", -1), "with the flippers, to the Ember Caves")
	check("shrine door" in StoryLines.hint([&"bombs"], [&"stone", &"gale", &"tide", &"ember"], "EmberCaves", 0), "with all four gems, home")
	check("3 of Maren's pages" in StoryLines.hint([], [], "StoneGrove", 3), "in an area, how many pages are left")


func test_journal_pages() -> void:
	var books := current_scene.get_node("Books/GaleCliffs").get_children()
	books[0].collect()
	await frames(1)
	check(dialogue().is_open(), "picking up a book opens the box")
	check(dialogue().history[-1] == StoryLines.AREA_FIRST[&"GaleCliffs"], "Kit says the first page in an area is Maren's")
	await tap_through()
	check(dialogue().history[-1] == [StoryLines.PAGE, StoryLines.PAGES[&"GaleCliffs"][0]], "then reads her first page")
	var before: int = dialogue().history.size()
	books[1].collect()
	await frames(1)
	check(dialogue().history.size() == before + 1 and dialogue().history[-1] == [StoryLines.PAGE, StoryLines.PAGES[&"GaleCliffs"][1]],
			"the next book is the next page, without Kit's remark again")
	await tap_through()
	var pages := 0
	for area in StoryLines.PAGES:
		pages += StoryLines.PAGES[area].size()
	check(pages == 20, "there are 20 pages, five for each area's books")
	var secret_found := false
	for page in StoryLines.PAGES[&"EmberCaves"]:
		secret_found = secret_found or "chose you" in page
	check(secret_found, "the Ember Caves pages hold Maren's secret")


func test_gem_lines() -> void:
	var before: int = dialogue().history.size()
	Progress.give_gem(&"stone")
	await create_timer(story().GEM_WAIT - 1.0).timeout
	check(not dialogue().is_open(), "the chest's fanfare plays before Kit speaks")
	await create_timer(1.5).timeout
	check(dialogue().is_open() and dialogue().history[-1] == StoryLines.GEMS[&"stone"], "Kit has a line for the Stone gem")
	await tap_through()
	check(Progress.has_seen_story(&"gem_stone"), "it is saved as seen")
	check(dialogue().history.size() == before + 1, "one line, once")


func test_corvin() -> void:
	var corvin: Node2D = story().corvin
	check(not corvin.visible, "Corvin isn't in the shrine before the hero has the bombs")
	Progress.give_item(&"bombs")
	await frames(1)
	check(corvin.visible, "he waits there once the hero has the bombs")
	var player: Node2D = current_scene.get_node("Player")
	var stands: Node = current_scene.get_node("GemStands")
	stands._on_room_body_entered(player)
	await frames(1)
	check(dialogue().is_open() and dialogue().speaker == StoryLines.CORVIN, "walking in, Corvin speaks")
	stands._on_room_body_entered(player)
	await frames(1)
	check(not current_scene.get_node("HUD/Note").visible, "re-entering while Corvin speaks doesn't overlap the gems note")
	await tap_through()
	check(dialogue().history[-1] == StoryLines.CORVIN_WAITING[-1], "and Kit answers him")
	check(not stands.is_lit, "without all four gems the shrine stays dark")


func test_caravan_merchant() -> void:
	var caravan: Node2D = current_scene.get_node_or_null("CaravanMerchant")
	check(caravan != null, "the goblin merchant caravan stands in the starting glade")
	if caravan == null:
		return
	var player: Node2D = current_scene.get_node("Player")
	check(caravan.can_open_from(caravan.global_position + Vector2(0, 14)), "hero can interact from in front of the cart")
	check(caravan.try_open() and caravan.is_shop_open(), "pressing interact opens the goblin shop menu")
	# Full hearts + base sword: upgrades sword to Lv1 (2 coins), then Lv2 (4 coins), then refuses.
	Progress.sword_level = 0
	Progress.coins = 7
	player.heal_full()
	check(not caravan.buy_heart() and Progress.coins == 7, "won't sell a heart when hearts are already full")
	check(caravan.buy_sword_upgrade() and Progress.sword_level == 1 and Progress.coins == 5
			and Items.sword_damage(Progress.sword_level) == 2,
			"upgrades sword to Lv1 (2 dmg) for 2 coins")
	check(caravan.buy_sword_upgrade() and Progress.sword_level == 2 and Progress.coins == 1
			and Items.sword_damage(Progress.sword_level) == 3,
			"upgrades sword to Lv2 (3 dmg) for 4 coins")
	check(not caravan.buy_sword_upgrade() and Progress.coins == 1,
			"won't upgrade sword past max level")
	# Hurt, but fewer than 2 coins: refused.
	player.health = player.max_health - 1
	Progress.coins = 1
	check(not caravan.buy_heart() and Progress.coins == 1 and player.health == player.max_health - 1,
			"won't sell a heart for fewer than 2 coins")
	# Hurt, with 2+ coins: buys 1 heart for 2 coins.
	Progress.coins = 4
	check(caravan.buy_heart() and Progress.coins == 2 and player.health == player.max_health,
			"sells 1 heart for 2 coins and heals the hero")
	caravan.close_shop()
	check(not caravan.is_shop_open(), "closing the shop hides the menu and resumes play")
	Progress.coins = 0
	Progress.sword_level = 0


func test_old_saves_skip_the_opening() -> void:
	var path := "user://story_test_old_save.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 2, "items": ["sword"], "gems": ["stone"]}))
	file.close()
	Progress.save_path = path
	Progress.load_game()
	check(Progress.has_seen_story(&"opening"), "a game saved before the story skips the opening")
	Progress.save_path = "user://story_test_save.json"
	Progress.reset()
	check(not Progress.has_seen_story(&"opening"), "a new game has seen nothing yet")


func test_view3d_v2() -> void:
	Progress.reset()
	Progress.mark_story(&"opening")
	reload_current_scene()
	await frames(5)
	var view := current_scene.get_node_or_null("View3D")
	check(view != null and view.get_script().resource_path.ends_with("view_3d_v2.gd"), "the 2.5D view is on")
	var glade: Node = view.get_node_or_null("Glade")
	check(glade != null and glade.get_node_or_null("LifeTree/Canopy") != null, "the glade has the Life Tree and its canopy")
	check(is_equal_approx(glade.greenness, 0.0), "with no gems its leaves are grey")
	Progress.give_gem(&"stone")
	Progress.give_gem(&"gale")
	await create_timer(1.5).timeout
	check(absf(glade.greenness - 0.45) < 0.02, "with two gems they're halfway green (%.2f)" % glade.greenness)
	current_scene.get_node("GemStands").is_lit = true
	await create_timer(1.5).timeout
	check(glade.greenness > 0.99 and glade.bloom > 0.99, "lit, the tree is fully green and glowing")
	var models: Node = view.get_node("Story3D")
	check(models.keeper_model != null and models.keeper_model.find_child("Lantern", true, false) != null, "Maren's statue is a 3D model")
	check(models.kit_models.size() >= 1, "Kit is a 3D wisp")
	check(models.corvin_model != null, "so is Corvin")
	var player: Node2D = current_scene.get_node("Player")
	var area_before: float = view.glade_camera
	player.position = Vector2(10 * 16, 20 * 16)
	await create_timer(2.0).timeout
	check(area_before > 0.5 and view.glade_camera < 0.01, "the camera pulls back in the glade and comes in again outside it")


func test_life_tree_leaves() -> void:
	var glade: GDScript = load("res://view3d_v2/glade_v2.gd")
	check(glade.leaf_state(0, false) == Vector2(0.0, 0.0), "no gems: grey leaves")
	check(glade.leaf_state(4, false).x > glade.leaf_state(2, false).x and glade.leaf_state(2, false).x > glade.leaf_state(1, false).x,
			"each gem makes the leaves greener")
	check(glade.leaf_state(4, true) == Vector2(1.0, 1.0), "lit: fully green and glowing")
