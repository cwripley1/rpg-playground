extends SceneTree
## Plays the game with pretend key presses and touches, and checks what happens.
## Run it with: godot --headless --path . --script tests/play_test.gd

var failures := 0
var Progress: Node              # the autoload, found once the tree is up


func _initialize() -> void:
	run()


func run() -> void:
	# The tests use their own save file and start from a new game.
	Progress = root.get_node("Progress")
	Progress.save_path = "user://test_save.json"
	Progress.reset()
	change_scene_to_file("res://main.tscn")
	await frames(10)
	await test_keyboard()
	await test_touch_stick()
	await test_sword_and_item_buttons()
	await test_item_wheel()
	await test_settings_and_updates()
	await test_losing_and_restarting()
	await test_progress_is_saved()
	await test_every_area_can_be_reached()
	await test_every_book_can_be_collected()
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func test_keyboard() -> void:
	var player := current_scene.get_node("Player")
	var before: Vector2 = player.position
	press(KEY_D, true)
	await frames(15)
	press(KEY_D, false)
	await frames(3)
	check(player.position.x > before.x + 10, "the D key walks right")

	var start: Vector2 = player.position
	player.position = Vector2(72, 360)  # in Stone Grove, near the west edge
	press(KEY_LEFT, true)
	await frames(100)
	press(KEY_LEFT, false)
	await frames(3)
	check(player.position.x > 32, "trees stop the hero at the edge of the map")
	player.position = start


func test_touch_stick() -> void:
	var player := current_scene.get_node("Player")
	var before: Vector2 = player.position
	var center := screen_center(current_scene.get_node("HUD/Joystick"))
	touch(center, true)
	drag(center, Vector2(100, 0))
	await frames(20)
	check(player.position.x > before.x + 10, "the touch stick walks right")
	touch(center + Vector2(100, 0), false)
	await frames(3)
	before = player.position
	await frames(10)
	check(player.position == before, "letting go of the stick stops the hero")


func test_sword_and_item_buttons() -> void:
	var player := current_scene.get_node("Player")
	await tap_button(current_scene.get_node("HUD/ActionButtons/Sword"))
	check(player.is_swinging() and player.slash.visible and not player.sprite.visible,
			"the sword button plays the slash")
	check(player.get_node("Grunt").playing and player.get_node("Swish").playing,
			"the slash grunts and swishes")
	var before: Vector2 = player.position
	press(KEY_D, true)
	await frames(5)
	press(KEY_D, false)
	check(player.position == before, "the hero stands still while slashing")
	await frames(20)
	check(not player.is_swinging() and player.sprite.visible and not player.slash.visible,
			"the slash ends by itself")

	check(player.active_item == &"boots", "the jump boots start as the active item")
	await tap_button(current_scene.get_node("HUD/ActionButtons/Item"))
	check(player.is_jumping(), "the item button jumps with the boots")
	await frames(40)
	check(not player.is_jumping(), "the hero lands again")


func test_item_wheel() -> void:
	var player := current_scene.get_node("Player")
	var hud := current_scene.get_node("HUD")
	var wheel_button: TouchScreenButton = hud.get_node("WheelButtonSpot/WheelButton")
	await tap_button(wheel_button)
	check(paused and hud.wheel.visible, "the wheel button pauses and opens the wheel")
	var flippers: TextureButton = hud.slots[&"flippers"]
	check(flippers.disabled and flippers.get_node("Icon").texture == null,
			"an item not found yet shows as an empty slot")

	await tap(screen_center(flippers))
	check(hud.wheel.visible and player.active_item == &"boots", "tapping an empty slot does nothing")

	player.give_item(&"bombs")      # as a chest will
	var bombs: TextureButton = hud.slots[&"bombs"]
	check(not bombs.disabled, "a found item fills its slot")
	await tap(screen_center(bombs))
	check(player.active_item == &"bombs" and not hud.wheel.visible and not paused,
			"picking an item makes it active, closes the wheel and unpauses")
	check(hud.get_node("ActionButtons/Item/Icon").texture == Items.icon(&"bombs"),
			"the item button shows the active item")

	press(KEY_K, true)
	await frames(2)
	press(KEY_K, false)
	check(current_scene.has_node("Bomb"), "the K key sets down a bomb")
	await frames(120)
	check(not current_scene.has_node("Bomb"), "the bomb bursts and is gone")

	press(KEY_TAB, true)
	await frames(2)
	press(KEY_TAB, false)
	check(paused and hud.wheel.visible, "Tab opens the wheel")
	await tap(Vector2(4, 4))
	check(not paused and not hud.wheel.visible, "tapping outside the slots closes the wheel")


func test_settings_and_updates() -> void:
	var updates := root.get_node("Updates")
	var hud := current_scene.get_node("HUD")
	check(updates.is_dev_build() and updates.state == updates.State.NOT_CHECKED,
		"an editor build doesn't check for updates by itself")
	check(updates.is_newer(updates.parse_version("v1.0.10"), updates.parse_version("1.0.9")),
		"1.0.10 counts as newer than 1.0.9")
	check(not updates.is_newer(updates.parse_version("v1.0.4"), updates.parse_version("1.0.4")),
		"the same version is not an update")

	var cog: Control = hud.get_node("Cog")
	var cog_rect := cog.get_global_rect()
	var view := cog.get_viewport_rect()
	check(cog_rect.end.x <= view.end.x and cog_rect.position.y >= 0 and cog_rect.position.x > view.size.x * 0.8,
		"the cog sits at the top right")
	await tap(screen_center(cog))
	await frames(3)
	check(paused and hud.get_node("Settings").visible, "the cog opens settings and pauses the game")

	ProjectSettings.set_setting("application/config/version", "1.0.3")
	updates.handle_release('{"tag_name": "v1.0.3", "html_url": "https://github.com/cwripley1/rpg-playground/releases/tag/v1.0.3"}')
	await frames(2)
	check(hud.get_node("Settings/Panel/Box/Status").text == "You have the newest version."
		and not hud.get_node("Settings/Panel/Box/GetUpdate").visible, "the newest version says so")

	updates.handle_release('{"tag_name": "v1.0.7", "html_url": "https://github.com/cwripley1/rpg-playground/releases/tag/v1.0.7"}')
	await frames(2)
	check(hud.get_node("Settings/Panel/Box/GetUpdate").visible and hud.get_node("Cog/UpdateDot").visible
		and updates.release_page.ends_with("/v1.0.7"), "a newer release shows Get the update")

	updates.handle_release("not json")
	await frames(2)
	check(updates.state == updates.State.FAILED, "a bad answer counts as a failed check")

	await tap(screen_center(hud.get_node("Settings/Panel/Box/Close")))
	await frames(3)
	check(not paused and not hud.get_node("Settings").visible and hud.get_node("Joystick").visible,
		"Close goes back to the game")

	updates.handle_release('{"tag_name": "v1.0.7", "html_url": "https://github.com/cwripley1/rpg-playground/releases/tag/v1.0.7"}')
	await frames(2)
	check(hud.get_node("UpdateNotice").visible and not paused, "an update found while playing shows a note and keeps playing")
	hud.get_node("UpdateNotice").hide()

	ProjectSettings.set_setting("application/config/version", "dev")
	updates.state = updates.State.NOT_CHECKED
	updates.checked.emit(updates.state)


func test_losing_and_restarting() -> void:
	var player := current_scene.get_node("Player")
	var guard := current_scene.get_node("Enemies").get_child(0)
	for hit in 3:
		player.position = guard.position
		await frames(4)
		player.safe_timer.stop()
	check(paused and current_scene.get_node("HUD/Message").visible, "three hits end the game")

	var button := screen_center(current_scene.get_node("HUD/Message/Box/PlayAgain"))
	touch(button, true)
	await frames(3)
	touch(button, false)
	await frames(10)
	check(not paused and current_scene.get_node("Player").health == 3, "Play again restarts")


## Items, gems, chests and blockers go into Progress, which saves them, loads them again,
## and keeps them through Play again.
func test_progress_is_saved() -> void:
	var hud := current_scene.get_node("HUD")
	for id in [&"sword", &"boots", &"flippers", &"bombs"]:
		Progress.give_item(id)
	check([&"sword", &"boots", &"flippers", &"bombs"].all(Progress.has_item), "every item can be given")
	check(not Progress.has_gem(&"tide"), "a gem not found yet is missing")
	check(hud.get_node("Gems/tide").texture.resource_path.ends_with("gem_empty.png"),
			"a gem not found yet shows as an empty slot")
	for id in Progress.GEMS:
		Progress.give_gem(id)
	check(Progress.GEMS.all(Progress.has_gem) and Progress.has_all_gems(), "every gem can be given")
	check(hud.get_node("Gems/tide").texture.resource_path.ends_with("gem_tide.png"),
			"a found gem fills its slot")
	Progress.open_chest(&"TideLake")
	Progress.clear_blocker(&"Shrub")
	Progress.choose_item(&"flippers")

	Progress.items.clear()          # forget what's in memory, then read the save file
	Progress.gems.clear()
	Progress.load_game()
	check(Progress.has_item(&"bombs") and Progress.has_gem(&"ember") and Progress.active_item == &"flippers",
			"items, gems and the active item load again from the save")
	check(Progress.is_opened(&"TideLake") and Progress.is_cleared(&"Shrub") and not Progress.is_opened(&"StoneGrove"),
			"opened chests and cleared blockers load again from the save")

	var player := current_scene.get_node("Player")
	var guard := current_scene.get_node("Enemies").get_child(0)
	for hit in 3:
		player.position = guard.position
		await frames(4)
		player.safe_timer.stop()
	var button := screen_center(current_scene.get_node("HUD/Message/Box/PlayAgain"))
	await tap(button)
	await frames(10)
	hud = current_scene.get_node("HUD")
	check(not paused and Progress.has_item(&"bombs") and Progress.has_all_gems()
			and hud.get_node("Gems/stone").texture.resource_path.ends_with("gem_stone.png"),
			"Play again keeps items and gems")

	# Back to how the other tests expect it: the starting items only.
	Progress.reset()
	for id in current_scene.get_node("Player").start_items:
		Progress.give_item(id)


## Builds a walking grid from the map: trees, boulders and deep water are solid.
## Blocker spots count as open, since the blockers themselves come later.
func walk_grid() -> AStarGrid2D:
	var ground: TileMapLayer = current_scene.get_node("Ground")
	var obstacles: TileMapLayer = current_scene.get_node("Obstacles")
	var grid := AStarGrid2D.new()
	grid.region = ground.get_used_rect()
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for cell in obstacles.get_used_cells():
		grid.set_point_solid(cell)
	for cell in ground.get_used_cells():
		var data := ground.get_cell_tile_data(cell)
		if data and data.get_collision_polygons_count(0) > 0:
			grid.set_point_solid(cell)
	return grid


## Walks a found path with real key presses. Returns false if there is no path.
func walk_path(player: Node2D, grid: AStarGrid2D, goal: Vector2) -> bool:
	var ground: TileMapLayer = current_scene.get_node("Ground")
	var path := grid.get_id_path(ground.local_to_map(player.position), ground.local_to_map(goal))
	if path.is_empty():
		return false
	for cell in path:
		await walk_to(player, ground.map_to_local(cell))
	for key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		press(key, false)
	await frames(2)
	return true


## Walks from the shrine out to each area's chest spot and back. The guards are removed,
## so this only checks that the map has a way into every area.
func test_every_area_can_be_reached() -> void:
	for guard in current_scene.get_node("Enemies").get_children():
		guard.queue_free()
	await frames(2)
	var player := current_scene.get_node("Player")
	var grid := walk_grid()
	var shrine: Vector2 = player.position
	check(current_scene.current_area() == "Shrine", "the hero starts at the shrine")
	for spot: Marker2D in current_scene.get_node("Chests").get_children():
		var reached: bool = await walk_path(player, grid, spot.position)
		check(reached and player.position.distance_to(spot.position) <= 3,
				"the chest spot in %s can be reached" % spot.name)
		check(current_scene.current_area() == spot.name, "the hero is in %s there" % spot.name)
		await walk_path(player, grid, shrine)
	for blocker: Marker2D in current_scene.get_node("Blockers").get_children():
		check(not grid.is_point_solid(Vector2i(blocker.position / 16)),
				"the %s spot is on open ground" % blocker.name)


## Finds a path to each book with real key presses.
func test_every_book_can_be_collected() -> void:
	var player := current_scene.get_node("Player")
	var grid := walk_grid()
	for book in current_scene.get_node("Books").get_children():
		var book_name := book.name
		var reached: bool = await walk_path(player, grid, book.position)
		check(reached, "%s can be reached" % book_name)
	await frames(3)
	check(current_scene.found == current_scene.total and paused, "finding every book wins")


func walk_to(player: Node2D, goal: Vector2) -> void:
	for frame in 200:
		var gap := goal - player.position
		if gap.length() <= 2 or paused:
			return
		press(KEY_D, gap.x > 1)
		press(KEY_A, gap.x < -1)
		press(KEY_S, gap.y > 1)
		press(KEY_W, gap.y < -1)
		await physics_frame


## Presses and lets go of an on-screen button, the way a finger does.
func tap_button(button: TouchScreenButton) -> void:
	var center := button.texture_normal.get_size() / 2
	await tap(root.get_final_transform() * button.get_global_transform_with_canvas() * center)


func tap(at: Vector2) -> void:
	touch(at, true)
	await frames(2)
	touch(at, false)
	await frames(2)


func check(passed: bool, what: String) -> void:
	print("PASS " if passed else "FAIL ", what)
	if not passed:
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func press(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func touch(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	Input.parse_input_event(event)


func drag(from: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = from + by
	event.relative = by
	Input.parse_input_event(event)


## Where a control's center is in window pixels, which is what touches use.
func screen_center(control: Control) -> Vector2:
	return root.get_final_transform() * control.get_global_rect().get_center()
