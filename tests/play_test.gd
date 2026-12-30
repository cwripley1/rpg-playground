extends SceneTree
## Plays the game with pretend key presses and touches, and checks what happens.
## Run it with: godot --headless --path . --script tests/play_test.gd

var failures := 0
var Progress: Node              # the autoload, found once the tree is up


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	run()


func run() -> void:
	HeartPickup.drop_chance = 0.0       # guards leave no hearts unless a test asks for one
	# The tests use their own save file and start from a new game.
	Progress = root.get_node("Progress")
	Progress.save_path = "user://test_save.json"
	Progress.reset()
	Progress.give_item(&"sword")    # as the Stone Grove and Gale Cliffs chests would
	Progress.give_item(&"boots")
	change_scene_to_file("res://main.tscn")
	await frames(10)
	await test_keyboard()
	await test_touch_stick()
	await test_diagonal_walking()
	await test_sword_and_item_buttons()
	await test_item_wheel()
	await test_settings_and_updates()
	await test_map()
	await test_gems_add_hearts()
	await test_guards_attack()
	await test_last_heart_fall()
	await test_sword_hurts_guards()
	await test_progress_is_saved()
	await test_blockers()
	await test_books_bring_out_chests()
	await test_every_area_can_be_reached()
	await test_every_book_can_be_reached()
	await test_save_files()
	await test_start_screen()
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

	# A thumb that lands a little outside the drawn stick still catches it.
	var stick: Control = current_scene.get_node("HUD/Joystick")
	var reach: Control = current_scene.get_node("HUD/StickReach")
	var miss: Vector2 = root.get_final_transform() * (stick.get_global_rect().get_center() + Vector2(44, 0))
	touch(miss, true)
	drag(miss, Vector2(100, 0))
	await frames(20)
	check(player.position.x > before.x + 10, "a touch just outside the drawn stick still walks")
	touch(miss + Vector2(100, 0), false)
	await frames(3)

	var wheel: TouchScreenButton = current_scene.get_node("HUD/WheelButtonSpot/WheelButton")
	var wheel_rect := Rect2(wheel.global_position, wheel.texture_normal.get_size())
	check(reach.size.x >= stick.size.x * 1.5 and stick.size == Vector2(72, 72),
			"the stick catches touches in an area 1.5 times as wide, and is drawn the same size")
	check(not reach.get_global_rect().intersects(wheel_rect), "the stick's touch area stays clear of the item wheel button")


func test_diagonal_walking() -> void:
	var player := current_scene.get_node("Player")
	var start: Vector2 = player.position
	player.facing = 2
	press(KEY_S, true)
	press(KEY_D, true)
	await frames(10)
	check(player.facing == 3, "walking down and right shows the right-facing pose")
	var moved: Vector2 = player.position - start
	check(moved.x > 2 and moved.y > 2, "down and right walks diagonally")
	press(KEY_S, false)
	await frames(5)
	check(player.facing == 3, "letting go of down keeps the hero facing right")
	press(KEY_D, false)
	await frames(3)
	player.position = start
	# A stick wobbling around 45 degrees must not flip the sprite back and forth.
	player.facing = 3
	var flips := 0
	var last: int = player.facing
	for i in 20:
		var angle := deg_to_rad(45.0 + (8.0 if i % 2 == 0 else -8.0))
		player.animate(Vector2(cos(angle), sin(angle)), 0.016)
		if player.facing != last:
			flips += 1
			last = player.facing
	check(flips == 0, "a stick near the diagonal keeps one facing")
	player.animate(Vector2(0.2, 1.0).normalized(), 0.016)
	check(player.facing == 2, "a mostly-down stick turns the hero down")
	player.animate(Vector2(-1.0, 1.0).normalized(), 0.016)
	check(player.facing == 1, "down and left shows the left-facing pose")
	for i in 20:
		var wobble := deg_to_rad(110.0 + (3.0 if i % 2 == 0 else -3.0))
		player.animate(Vector2(cos(wobble), sin(wobble)), 0.016)
	check(player.facing == 1, "a stick near the down-left edge keeps the side pose")
	player.facing = 2
	player.animate(Vector2(0.0, 1.0), 0.016)
	check(player.facing == 2, "straight down shows the front pose")
	check(player.sprite.vframes == 6, "the walk sheet has the up-left and up-right rows")
	player.animate(Vector2(1.0, -1.0).normalized(), 0.016)
	check(player.sprite.frame_coords.y == 5, "up and right shows the up-right pose")
	player.animate(Vector2(-1.0, -1.0).normalized(), 0.016)
	check(player.sprite.frame_coords.y == 4, "up and left shows the up-left pose")
	player.animate(Vector2(0.0, -1.0), 0.016)
	check(player.sprite.frame_coords.y == 0, "straight up shows the back")
	player.animate(Vector2(1.0, -0.15).normalized(), 0.016)
	check(player.sprite.frame_coords.y == 3, "nearly sideways shows the side pose")
	player.animate(Vector2(1.0, -1.0).normalized(), 0.016)
	var wobbles := 0
	for i in 20:
		var tilt := deg_to_rad(-67.0 + (5.0 if i % 2 == 0 else -5.0))
		player.animate(Vector2(cos(tilt), sin(tilt)), 0.016)
		if player.sprite.frame_coords.y != 5:
			wobbles += 1
	check(wobbles == 0, "a stick near the up-right edge keeps the up-right pose")
	check(player.facing in [0, 3], "the sword still points up or right on an up-right slant")
	player.animate(Vector2.ZERO, 0.016)
	check(player.sprite.frame_coords == Vector2i(0, 5), "stopping keeps the up-right pose, standing")
	player.animate(Vector2(0.0, 1.0), 0.016)
	player.animate(Vector2.ZERO, 0.016)


func test_sword_and_item_buttons() -> void:
	var player := current_scene.get_node("Player")
	player.position = Vector2(472, 376)
	await frames(2)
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

	DisplayServer.clipboard_set("")
	await tap(screen_center(hud.get_node("Settings/Panel/Box/Share")))
	await frames(2)
	# The headless test machine has no clipboard, so read what was sent to it there.
	var copied: String = DisplayServer.clipboard_get() if DisplayServer.get_name() != "headless" else hud.last_shared
	check(copied.contains("RPG Playground") and copied.contains("https://github.com/cwripley1/rpg-playground/releases/latest")
		and hud.get_node("Settings/Panel/Box/Share").text.begins_with("Copied"), "Share with friends copies an invite with the download link")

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


func test_map() -> void:
	var hud := current_scene.get_node("HUD")
	var player := current_scene.get_node("Player")
	var map = hud.get_node("MapScreen")
	var button: Control = hud.get_node("MapButton")
	var rect := button.get_global_rect()
	var view := button.get_viewport_rect()
	check(rect.end.x <= view.end.x and rect.position.x > view.size.x * 0.8 and rect.end.y < view.size.y * 0.4
		and not rect.intersects(hud.get_node("Cog").get_global_rect()), "the map button sits at the top right, under the cog")
	await tap(screen_center(button))
	await frames(3)
	check(paused and map.visible and not hud.get_node("Joystick").visible and not hud.get_node("ActionButtons").visible,
		"the map button opens the map and pauses the game")
	var ground: TileMapLayer = current_scene.get_node("Ground")
	check(map.cells == ground.get_used_rect() and map.map_texture.get_size() == Vector2(ground.get_used_rect().size),
		"the map is drawn from the level's own tiles, one dot per tile")
	var image: Image = map.map_texture.get_image()
	var water := Vector2i(-1, -1)
	var water_layer: TileMapLayer = current_scene.get_node("Water")
	for cell in water_layer.get_used_cells():
		if ground.get_cell_alternative_tile(cell) == 1:                 # deep water, not a blocker
			water = cell
			break
	var blue := image.get_pixelv(water - map.cells.position)
	check(water.x >= 0 and blue.b > blue.r and blue.b > blue.g, "deep water shows blue on the map")
	var shrine: Area2D = current_scene.get_node("Areas/Shrine")
	var half: Vector2 = shrine.get_node("Shape").shape.size / 2
	var shrine_on_map := Rect2(map.to_map(shrine.position - half), Vector2.ZERO).expand(map.to_map(shrine.position + half))
	check(map.map_rect.has_point(map.hero_point()) and shrine_on_map.has_point(map.hero_point()),
		"the hero's marker is on the map, inside the shrine where the hero stands")
	var hole := current_scene.get_node("Blockers/Hole")
	var shrub := current_scene.get_node("Blockers/Shrub")
	check(map.still_blocks(hole) == not Progress.has_item(&"boots") and map.still_blocks(shrub) == not Progress.is_cleared(&"Shrub"),
		"a blocker shows as in the way until it's cleared or the hero has its item")
	var start_point: Vector2 = map.hero_point()
	var books_left: int = map.remaining_books().size()
	var books_in_level := 0
	for group in current_scene.get_node("Books").get_children():
		for book in group.get_children():
			if not Progress.has_book(book.id()):
				books_in_level += 1
	check(books_left > 0 and books_left == books_in_level, "the map shows a book for each book still to find")
	await tap(root.get_final_transform() * (map.map_rect.position + Vector2(2, 2)))
	await frames(3)
	check(not paused and not map.visible and hud.get_node("Joystick").visible and button.visible,
		"tapping outside the areas closes the map and goes back to the game")

	player.position += Vector2(48, 0)
	press(KEY_M, true)
	await frames(2)
	press(KEY_M, false)
	await frames(2)
	check(paused and map.visible and map.hero_point().x > start_point.x, "the M key opens the map, and the marker follows the hero")
	press(KEY_TAB, true)
	await frames(2)
	press(KEY_TAB, false)
	await frames(2)
	check(not hud.wheel.visible, "the item wheel stays shut while the map is open")
	await test_area_map(map)
	await press_escape()
	check(not paused and not map.visible, "Escape closes the map")
	player.position -= Vector2(48, 0)


## Tapping an area on the map opens its own map, which pinches, drags and goes back.
func test_area_map(map: Control) -> void:
	var grove: Rect2 = map.area_world_rect("StoneGrove")
	await tap(root.get_final_transform() * map.to_map(grove.get_center()))
	await frames(2)
	check(map.area == "StoneGrove" and map.get_node("Back").visible and map.view_scale == map.fit_scale,
		"tapping an area opens its own map, fitted to the screen")
	var middle: Vector2 = map.view_rect().get_center()
	var to_window := func(p: Vector2) -> Vector2: return root.get_final_transform() * p
	# Two fingers move apart, then back together.
	touch_at(to_window.call(middle - Vector2(20, 0)), true, 0)
	touch_at(to_window.call(middle + Vector2(20, 0)), true, 1)
	await frames(2)
	for step in 4:
		drag_to(to_window.call(middle + Vector2(20 + 10 * (step + 1), 0)), 1, Vector2(10, 0) * root.get_final_transform().get_scale())
		await frames(1)
	var zoomed_in: float = map.view_scale
	check(zoomed_in > map.fit_scale * 1.5, "spreading two fingers zooms the area map in")
	for step in 4:
		drag_to(to_window.call(middle + Vector2(60 - 10 * (step + 1), 0)), 1, Vector2(-10, 0) * root.get_final_transform().get_scale())
		await frames(1)
	check(map.view_scale < zoomed_in, "pinching two fingers together zooms back out")
	touch_at(to_window.call(middle + Vector2(20, 0)), false, 1)
	touch_at(to_window.call(middle - Vector2(20, 0)), false, 0)
	await frames(2)
	# One finger drags the map along.
	var before: Vector2 = map.view_center
	touch_at(to_window.call(middle), true, 0)
	await frames(1)
	drag_to(to_window.call(middle - Vector2(30, 0)), 0, Vector2(-30, 0) * root.get_final_transform().get_scale())
	await frames(1)
	touch_at(to_window.call(middle - Vector2(30, 0)), false, 0)
	await frames(2)
	check(map.view_center.x > before.x and map.area == "StoneGrove", "dragging one finger moves the area map")
	# A computer's mouse wheel zooms too.
	var scale_before: float = map.view_scale
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = to_window.call(middle)
	Input.parse_input_event(wheel)
	await frames(2)
	check(map.view_scale > scale_before, "the mouse wheel zooms the area map in")
	# A found book leaves the map.
	var grove_books: Array = map.remaining_books("StoneGrove")
	var book: Node = grove_books[0]
	Progress.collect_book(book.id())
	check(map.remaining_books("StoneGrove").size() == grove_books.size() - 1, "a found book's icon leaves the map")
	Progress.books.erase(book.id())
	Progress.save_game()
	await press_escape()
	check(map.visible and map.area == "" and not map.get_node("Back").visible, "Escape on an area map goes back to the whole map")
	await tap(root.get_final_transform() * map.to_map(grove.get_center()))
	await frames(2)
	await tap_button_control(map.get_node("Back"))
	check(map.visible and map.area == "", "the Back button goes back to the whole map")


func press_escape() -> void:
	for down in [true, false]:
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE       # ui_cancel listens for the key, not its place
		escape.pressed = down
		Input.parse_input_event(escape)
		await frames(2)


func tap_button_control(control: Control) -> void:
	await tap(screen_center(control))
	await frames(2)


func touch_at(at: Vector2, down: bool, index: int) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	event.index = index
	Input.parse_input_event(event)


func drag_to(at: Vector2, index: int, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	event.relative = relative
	event.index = index
	Input.parse_input_event(event)


## Each Spirit Gem adds a heart and fills them all again. The book count and gem
## slots move right to make room.
func test_gems_add_hearts() -> void:
	var player := current_scene.get_node("Player")
	var hud := current_scene.get_node("HUD")
	var book_x: float = hud.get_node("BookIcon").position.x
	check(player.max_health == 3 and player.health == 3 and hud.hearts.size() == 3,
			"a new game starts with three hearts")
	player.health = 1
	player.health_changed.emit(1)
	check(hud.hearts.filter(func(h): return h.frame == hud.FULL_HEART).size() == 1, "a lost heart shows empty")
	Progress.give_gem(&"stone")
	await frames(2)
	check(player.max_health == 4 and player.health == 4, "a gem adds a heart and fills them all")
	check(hud.hearts.size() == 4 and hud.hearts.all(func(h): return h.frame == hud.FULL_HEART),
			"the heart meter shows four full hearts")
	check(hud.get_node("BookIcon").position.x == book_x + hud.HEART_SPACING, "the book count moves over for the new heart")
	for id in Progress.GEMS:
		Progress.give_gem(id)
	await frames(30)                # let the new hearts pop in
	check(player.max_health == 7 and player.health == 7 and hud.hearts.size() == 7, "all four gems make seven hearts")
	var last_gem: Node2D = hud.get_node("Gems").get_child(3)
	var last_heart: Node2D = hud.hearts[6]
	check(last_heart.position.x + hud.get_node("Hearts").position.x + 8 < hud.get_node("BookIcon").position.x - 4
			and hud.get_node("Gems").position.x + last_gem.position.x + 6 < 290,
			"seven hearts, the book count and the gems fit along the top, clear of the cog")
	player.health = 2
	Progress.reset()                # a new game forgets the gems, and the extra hearts go
	Progress.give_item(&"sword")
	Progress.give_item(&"boots")
	await frames(2)
	check(player.max_health == 3 and player.health == 2 and hud.hearts.size() == 3, "a new game is back to three hearts")
	player.health = 3
	player.health_changed.emit(3)


## Guards are solid, and a guard with the hero in reach growls and strikes once a
## second: each strike shows a small burst, plays the hit sound and takes a heart.
## Three strikes end the game, and Play again starts with full hearts.
func test_guards_attack() -> void:
	var player := current_scene.get_node("Player")
	var guard := current_scene.get_node("Enemies").get_child(0)
	guard.speed = 0.0               # hold it still, so the test knows where it stands
	player.position = guard.position + Vector2(-40, 0)
	await frames(3)
	Input.action_press("move_right")
	check(await until(func(): return guard.growls >= 1, 1.5) and guard.get_node("Growl").playing,
			"a guard with the hero in reach growls")
	check(player.health == 3 and guard.hits == 0, "the growl comes before the hit")
	check(await until(func(): return player.shields_blocked == 1, 1.0) and player.health == 3,
			"facing the guard automatically blocks its strike with the shield")
	Input.action_release("move_right")
	player.facing = 1               # turn back to the guard so its strikes land
	check(await until(func(): return player.health == 2, 1.5), "the strike from behind takes one heart")
	var first_hit := Time.get_ticks_msec()
	var bursts := root.get_tree().get_nodes_in_group(&"hit_bursts")
	check(bursts.size() >= 1 and bursts[-1].get_node("Hit").playing, "the hit shows a small burst and plays the hit sound")
	await frames(20)
	check(player.position.x < guard.position.x - 8, "the hero bumps into a guard instead of walking through it")
	check(await until(func(): return player.health == 1, 1.5), "the guard strikes again")
	var gap := (Time.get_ticks_msec() - first_hit) / 1000.0
	check(gap > 0.85 and gap < 1.25, "the guard strikes once a second (%.2f s)" % gap)
	check(await until(func(): return paused, 1.5) and current_scene.get_node("HUD/Message").visible,
			"three hits end the game")
	check(current_scene.get_node("HUD/Message/Box/Label").text == "The guards caught you!", "the end message says so")
	check(guard.hits == 4, "one blocked strike plus three hits that landed")

	var button := screen_center(current_scene.get_node("HUD/Message/Box/PlayAgain"))
	touch(button, true)
	await frames(3)
	touch(button, false)
	await frames(10)
	check(not paused and current_scene.get_node("Player").health == 3, "Play again restarts with full hearts")

	# A hero who steps back before the strike lands gets away with it.
	player = current_scene.get_node("Player")
	guard = current_scene.get_node("Enemies").get_child(0)
	guard.speed = 0.0
	player.position = guard.position + Vector2(-16, 0)
	await frames(3)
	check(guard.wind_up >= 0.0, "a hero stepping into reach starts a strike")
	player.position = guard.position + Vector2(-60, 0)
	await seconds(0.5)
	check(player.health == 3 and guard.hits == 0, "stepping back in time dodges the strike")
	player.position = current_scene.get_node("Player").position + Vector2(0, 40)
	await frames(2)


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

	# A save from before chests handed out the items is read as a new game.
	var old_save := FileAccess.open(Progress.save_path, FileAccess.WRITE)
	old_save.store_string(JSON.stringify({"version": 1, "items": ["sword", "boots"], "active_item": "boots"}))
	old_save.close()
	Progress.load_game()
	check(not Progress.has_item(&"sword") and not Progress.has_item(&"boots"),
			"an old save with the sword and boots starts a new game with nothing")
	for id in [&"sword", &"boots", &"flippers", &"bombs"]:
		Progress.give_item(id)
	for id in Progress.GEMS:
		Progress.give_gem(id)

	var player := current_scene.get_node("Player")
	player.health = 1
	player.hurt()
	await frames(2)
	var button := screen_center(current_scene.get_node("HUD/Message/Box/PlayAgain"))
	await tap(button)
	await frames(10)
	hud = current_scene.get_node("HUD")
	check(not paused and Progress.has_item(&"bombs") and Progress.has_all_gems()
			and hud.get_node("Gems/stone").texture.resource_path.ends_with("gem_stone.png"),
			"Play again keeps items and gems")
	check(current_scene.get_node("Player").health == 7 and hud.hearts.size() == 7,
			"Play again starts with a heart for each gem found")

	# Back to how the other tests expect it: the starting items only.
	Progress.reset()
	Progress.give_item(&"sword")
	Progress.give_item(&"boots")


## Each blocker stops the hero without its item, and lets the hero through with it.
func test_blockers() -> void:
	Progress.reset()                # a new game with no items at all, and every blocker back
	change_scene_to_file("res://main.tscn")
	await frames(10)
	for guard in current_scene.get_node("Enemies").get_children():
		guard.queue_free()
	var player := current_scene.get_node("Player")
	var blockers := current_scene.get_node("Blockers")
	Progress.reset()                # the hero's start items, given on load, are taken away too

	for blocker_name in ["Shrub", "Hole", "DeepWater", "ShrineWall"]:
		var blocker: Node2D = blockers.get_node(blocker_name)
		var into := blocker_direction(blocker)
		player.position = blocker.position - into * 24
		await hold(into, 50 if blocker_name != "Hole" else 20)
		if blocker_name == "Hole":
			await test_falling(player, blocker, into)
		check(passed(player, blocker, into) == false, "the %s stops the hero without its item" % blocker_name)

	Progress.give_item(&"sword")
	var shrub: Node2D = blockers.get_node("Shrub")
	await stand_before(player, shrub)
	await press_key(KEY_J)
	await frames(3)
	check(not is_instance_valid(shrub) and Progress.is_cleared(&"Shrub"), "the sword cuts the shrub down")
	await hold(Vector2.UP, 60)        # the swing holds the hero still for a moment first
	check(player.position.y < 184 - 12, "the hero walks through where the shrub was")

	Progress.give_item(&"boots")
	Progress.choose_item(&"boots")
	var hole: Node2D = blockers.get_node("Hole")
	var into := blocker_direction(hole)
	player.position = hole.position - into * 24     # walking up to it now would fall in
	await frames(2)
	press(KEY_D, true)
	await press_key(KEY_K)
	await frames(40)
	press(KEY_D, false)
	await frames(3)
	check(passed(player, hole, into) and not player.is_jumping(), "the jump boots jump over the hole")

	Progress.give_item(&"flippers")
	var water: Node2D = blockers.get_node("DeepWater")
	await stand_before(player, water)
	await hold(blocker_direction(water), 30)
	check(passed(player, water, blocker_direction(water)), "the flippers swim through the deep water")
	await test_water_still_blocks(player, water)

	Progress.give_item(&"bombs")
	Progress.choose_item(&"bombs")
	var rock: Node2D = blockers.get_node("ShrineWall")
	await stand_before(player, rock)
	await press_key(KEY_K)
	await frames(100)
	check(not is_instance_valid(rock) and Progress.is_cleared(&"ShrineWall"), "a bomb breaks the cracked rock")
	await hold(Vector2.UP, 30)
	check(player.position.y < 328 - 12, "the hero walks into the inner shrine")

	# A reload keeps the cut shrub and broken rock gone.
	change_scene_to_file("res://main.tscn")
	await frames(10)
	blockers = current_scene.get_node("Blockers")
	check(not blockers.has_node("Shrub") and not blockers.has_node("ShrineWall") and blockers.has_node("Hole"),
			"cleared blockers stay gone after a reload")


## Deep water away from the blockers stays a wall, flippers or not, though it's now only a
## picture on its own animated Water layer: the solid ground under it does the stopping.
func test_water_still_blocks(player: Node2D, blocker: Node2D) -> void:
	var ground: TileMapLayer = current_scene.get_node("Ground")
	var water: TileMapLayer = current_scene.get_node("Water")
	var into := blocker_direction(blocker)
	var side := Vector2(into.y, into.x) * 16 * 2      # two tiles along the water from the blocker
	var spot: Vector2 = blocker.position + side
	var cell := ground.local_to_map(spot)
	var data := ground.get_cell_tile_data(cell)
	check(water.get_cell_source_id(cell) >= 0 and data and data.get_collision_polygons_count(0) > 0,
		"deep water is drawn on the Water layer, over solid ground")
	var source := water.tile_set.get_source(water.get_cell_source_id(cell)) as TileSetAtlasSource
	check(source and source.get_tile_animation_frames_count(water.get_cell_atlas_coords(cell)) > 1,
		"the water is animated")
	check(not water.collision_enabled, "the Water layer itself is only a picture")
	player.position = spot - into * 24
	await hold(into, 50)
	check((player.position - spot).dot(into) < -8, "deep water still stops the hero, even with the flippers")


## Walking into a hole without jumping: the hero falls with a sound, loses a heart, and
## starts again at the hole's edge on the side he came from. Losing the last heart in a
## fall ends the run.
func test_falling(player: Node2D, hole: Node2D, into: Vector2) -> void:
	check(player.is_falling() and player.get_node("Fall").playing, "walking into a hole falls in, with a falling sound")
	check(player.health == 3, "the heart goes when the fall ends")
	await frames(45)
	check(not player.is_falling() and player.health == 2, "the fall costs one heart")
	check((player.position - hole.position).dot(into) < -10 and player.get_node("Sprite").modulate.a == 1.0,
			"the hero starts again at the edge, on the side he walked in from")
	await frames(30)                # see-through for a moment after the fall


## Falling with the last heart ends the run, and Play again starts with full hearts.
func test_last_heart_fall() -> void:
	var player := current_scene.get_node("Player")
	var pit: Node2D = current_scene.get_node("Blockers/Pit1")
	player.position = pit.position + Vector2(-24, 0)
	player.health = 1
	player.health_changed.emit(1)
	await frames(2)
	await hold(Vector2.RIGHT, 20)
	await frames(45)
	check(paused and current_scene.get_node("HUD/Message").visible, "falling with the last heart ends the run")
	current_scene.get_node("HUD")._on_play_again_pressed()
	await frames(10)
	check(not paused and current_scene.get_node("Player").health == 3, "Play again after a fall starts with full hearts")


## The sword fights back: each hit flashes the guard, knocks it back and stops its
## strike for a moment, and two hits defeat it with a burst.
func test_sword_hurts_guards() -> void:
	var player := current_scene.get_node("Player")
	var total_guards: int = current_scene.get_node("Enemies").get_child_count()
	var guard := current_scene.get_node("Enemies").get_child(0)
	guard.speed = 0.0
	check(Progress.has_item(&"sword"), "the hero has the sword for this test")
	check(guard.max_health == Items.GUARD_SWORD_HITS and Items.GUARD_SWORD_HITS == 2, "a guard takes two sword hits")
	for hit in Items.GUARD_SWORD_HITS:
		player.position = guard.position + Vector2(-13, 0)
		player.facing = 3           # facing the guard, to the right
		await frames(2)
		var before: Vector2 = guard.position
		await press_key(KEY_J)
		if hit == 0:
			check(guard.health == guard.max_health - 1 and is_instance_valid(guard) and guard.get_node("Hurt").playing,
					"a sword hit hurts the guard, with a cry")
			check(guard.get_node("Sprite").modulate.r > 1.5, "the guard flashes white")
			check(guard.wind_up < 0.0 and guard.stunned > 0.0, "a hit stops the guard's strike for a moment")
			await frames(10)
			check(guard.position.x > before.x + 8, "the hit knocks the guard back")
		if hit == Items.GUARD_SWORD_HITS - 1:
			check(not is_instance_valid(guard) or guard.is_queued_for_deletion(), "two sword hits defeat a guard")
			check(root.get_tree().get_nodes_in_group(&"hit_bursts").size() > 0, "a defeated guard goes with a burst")
		await frames(25)            # the swing ends
	await frames(2)
	check(current_scene.get_node("Enemies").get_child_count() == total_guards - 1, "the other guards are still there")
	current_scene.get_node("HUD")._on_play_again_pressed()
	await frames(10)
	check(current_scene.get_node("Enemies").get_child_count() == total_guards, "Play again brings the guards back")


## Which way the hero walks into a blocker: away from the shrine's middle.
func blocker_direction(blocker: Node2D) -> Vector2:
	var away: Vector2 = blocker.position - current_scene.get_node("GemStands").position
	if blocker.name in ["ShrineWall", "Shrub"]:
		return Vector2.UP           # into the inner shrine from outside, and north out of the glade
	if absf(away.x) > absf(away.y):
		return Vector2(signf(away.x), 0)
	return Vector2(0, signf(away.y))


## True once the hero is on the far side of a blocker.
func passed(player: Node2D, blocker: Node2D, into: Vector2) -> bool:
	return (player.position - blocker.position).dot(into) > 8


## Puts the hero right in front of a blocker, facing it.
func stand_before(player: Node2D, blocker: Node2D) -> void:
	var into := blocker_direction(blocker)
	player.position = blocker.position - into * 24
	await hold(into, 15)


func hold(direction: Vector2, count: int) -> void:
	var key: Key = {Vector2.UP: KEY_W, Vector2.DOWN: KEY_S, Vector2.LEFT: KEY_A, Vector2.RIGHT: KEY_D}[direction]
	press(key, true)
	await frames(count)
	press(key, false)
	await frames(2)


func press_key(key: Key) -> void:
	press(key, true)
	await frames(2)
	press(key, false)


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
	# Pits off the paths aren't walls, but walking into one costs a heart, so go round them.
	var blockers := current_scene.get_node_or_null("Blockers")
	if blockers:
		for pit in blockers.get_children():
			if String(pit.name).begins_with("Pit"):
				grid.set_point_solid(ground.local_to_map(pit.position))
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


## Walks to the open tile beside a chest that's closest to walk to.
func walk_next_to(player: Node2D, grid: AStarGrid2D, chest: Node2D) -> void:
	var cell := map_cell(chest.position)
	var best: Array[Vector2i] = []
	for dir: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		var side := cell + dir
		if grid.is_in_boundsv(side) and not grid.is_point_solid(side):
			var path := grid.get_id_path(map_cell(player.position), side)
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
	if best.is_empty():
		return
	await walk_path(player, grid, Vector2(best[-1] * 16) + Vector2(8, 8))


func map_cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / 16), floori(at.y / 16))


## A new game starts with nothing. Picking up Stone Grove's five books beeps each time
## and wakes the Mossgate after the fifth. In Gale Cliffs (and other areas), five books
## bring out two chests; each chest gives what's in it once and stays open after a reload.
func test_books_bring_out_chests() -> void:
	Progress.reset()
	change_scene_to_file("res://main.tscn")
	await frames(10)
	for guard in current_scene.get_node("Enemies").get_children():
		guard.queue_free()
	var player := current_scene.get_node("Player")
	var hud := current_scene.get_node("HUD")
	var grid := walk_grid()
	var mossgate := current_scene.get_node("Mossgate")
	check(not player.has_item(&"sword"), "a new game starts with no items")
	check(not mossgate.is_open, "the Mossgate starts sealed by roots")

	var books := current_scene.get_node("Books/StoneGrove").get_children()
	var beeps := 0
	for i in books.size():
		var book: Node2D = books[i]
		await walk_path(player, grid, book.position)
		await frames(2)
		if current_scene.beep.playing:
			beeps += 1
	check(not mossgate.is_open and Progress.books_found_in(&"StoneGrove") == 1,
			"one book doesn't open the Mossgate yet")
	check(hud.get_node("BookCount").text == "1 / 2", "the count shows Stone Grove's books")
	# Second Stone Grove page is down the Stone Grove Well
	Progress.collect_book(&"StoneGrove/WellBook")
	current_scene._on_book_collected("StoneGrove")
	await frames(2)
	if current_scene.beep.playing:
		beeps += 1
	check(beeps == 2, "every book pickup plays the reward beep")
	check(mossgate.is_open and Progress.has_dungeon(&"rsh_mossgate_open"), "the second Stone Grove book wakes the Mossgate")
	check(hud.get_node("Note").visible and hud.get_node("Note").text == "The Mossgate opened!",
			"a note says the Mossgate opened")

	# Gale Cliffs' two books still bring out its two chests (boots & Gale gem).
	Progress.give_item(&"sword")
	for blocker in current_scene.get_node("Blockers").get_children():
		blocker.queue_free()
	await frames(2)
	player.position = Vector2(29 * 16 + 8, 8 * 16 + 8)
	var item_chest := current_scene.get_node("Chests/GaleCliffsItem")
	var gem_chest := current_scene.get_node("Chests/GaleCliffsGem")
	check(not item_chest.visible and not gem_chest.visible, "the Gale Cliffs chests start hidden")
	var gale_books := current_scene.get_node("Books/GaleCliffs").get_children()
	for i in gale_books.size():
		var book: Node2D = gale_books[i]
		await walk_path(player, grid, book.position)
		await frames(2)
	check(item_chest.visible and gem_chest.visible, "the second Gale Cliffs book brings out both chests")
	check(hud.get_node("Note").visible and hud.get_node("Note").text == "Two chests appeared!",
			"a note says the chests appeared")

	await frames(3)                 # the chests turn solid
	await walk_next_to(player, grid, item_chest)
	await hold(Vector2(map_cell(item_chest.position) - map_cell(player.position)), 20)
	check(player.position.distance_to(item_chest.position) >= 11, "a chest is solid: the hero stops at it")
	check(not item_chest.is_open(), "walking into a chest doesn't open it")
	check(hud.get_node("ActionButtons/Sword").action == &"interact" and hud.get_node("ActionButtons/Open/Icon").modulate.a > 0.9, "the action button lights up next to a chest")
	await tap_button(hud.get_node("ActionButtons/Sword"))
	check(player.has_item(&"boots") and item_chest.is_open(), "the action button opens the chest, which gives the jump boots")
	check(item_chest.has_node("Reward") and item_chest.fanfare.playing, "the item rises out of the chest with a fanfare")
	var music: AudioStreamPlayer = current_scene.get_node("Music")
	check(music.stream_paused, "the music pauses while the reward tune plays")
	await frames(40)
	check(item_chest.has_node("Reward") and item_chest.get_node("Reward").position.y <= -20,
			"the item floats up above the chest")
	check(item_chest.fanfare.playing, "the fanfare is still playing a moment later")
	check(item_chest.fanfare.stream.get_length() >= 3.0, "the reward tune lasts a few seconds")
	await create_timer(item_chest.fanfare.stream.get_length() + 0.3).timeout
	check(not music.stream_paused, "the music carries on once the reward tune ends")
	check(hud.get_node("Note").text == "You found the jump boots!", "a note says what was found")
	# Open the gem chest with E.
	player.heal_full()
	player.position = gem_chest.position + Vector2(16, 0)   # the open sand beside it, not the boulder below
	await frames(3)
	await press_key(KEY_E)
	await frames(2)
	check(Progress.has_gem(&"gale") and gem_chest.is_open(), "the E key opens the gem chest, which gives the Gale gem")
	check(not current_scene.get_node("Chests/TideLakeItem").visible, "other areas' chests stay hidden")

	change_scene_to_file("res://main.tscn")
	await frames(10)
	mossgate = current_scene.get_node("Mossgate")
	item_chest = current_scene.get_node("Chests/GaleCliffsItem")
	check(mossgate.is_open and item_chest.visible and item_chest.is_open() and current_scene.get_node("Books/StoneGrove").get_child_count() == 0,
			"after a reload the books stay found, Mossgate stays open, and chests stay open")
	Progress.items.erase(&"boots")  # if the chest gave twice, the boots would come back
	current_scene.get_node("Player").position = item_chest.position + Vector2(0, 16)
	await frames(2)
	await press_key(KEY_E)
	await frames(2)
	check(not Progress.has_item(&"boots"), "an opened chest gives nothing a second time")


## Walks from the shrine out to each area's landmark (Mossgate or chest spot) and back.
func test_every_area_can_be_reached() -> void:
	Progress.reset()                # a new game, with the hero at the shrine and every book back
	change_scene_to_file("res://main.tscn")
	await frames(10)
	for guard in current_scene.get_node("Enemies").get_children():
		guard.queue_free()
	# The blockers have their own test above, so take them away to check the map itself.
	for blocker in current_scene.get_node("Blockers").get_children():
		blocker.queue_free()
	await frames(2)
	var player := current_scene.get_node("Player")
	var grid := walk_grid()
	var shrine: Vector2 = player.position
	check(current_scene.current_area() == "Shrine", "the hero starts at the shrine")
	var music: AudioStreamPlayer = current_scene.get_node("Music")
	var castle: AudioStream = load("res://art/music/castle_theme.ogg")
	var field: AudioStream = load("res://art/theme_plain.ogg")
	check(music.stream == castle and music.playing, "the shrine's castle tune plays at the start")
	check(castle.get_length() >= 30.0 and castle.loop, "the castle tune is a long loop")
	var mossgate: Node2D = current_scene.get_node("Mossgate")
	var grove_goal := mossgate.position + Vector2(0, 16)
	var reached_grove: bool = await walk_path(player, grid, grove_goal)
	check(reached_grove and player.position.distance_to(grove_goal) <= 3,
			"the Mossgate entrance in StoneGrove can be reached")
	check(current_scene.current_area() == "StoneGrove", "the hero is in StoneGrove there")
	await create_timer(current_scene.MUSIC_FADE + 0.3).timeout
	check(music.stream == field and music.playing and is_equal_approx(music.volume_db, current_scene.music_db),
			"the field theme fades in in StoneGrove")
	await walk_path(player, grid, shrine)
	await create_timer(current_scene.MUSIC_FADE + 0.3).timeout
	check(music.stream == castle and music.playing, "the castle tune comes back at the shrine")
	for spot: Node2D in current_scene.get_node("Chests").get_children():
		if not spot.name.ends_with("Item"):
			continue
		var reached: bool = await walk_path(player, grid, spot.position)
		check(reached and player.position.distance_to(spot.position) <= 3,
				"the chest spot in %s can be reached" % spot.area)
		check(current_scene.current_area() == spot.area, "the hero is in %s there" % spot.area)
		await walk_path(player, grid, shrine)


## Every book has a way to it from the shrine, once its area's blocker is open.
func test_every_book_can_be_reached() -> void:
	var player := current_scene.get_node("Player")
	var grid := walk_grid()
	var ground: TileMapLayer = current_scene.get_node("Ground")
	for group in current_scene.get_node("Books").get_children():
		var reachable := 0
		for book: Node2D in group.get_children():
			if not grid.get_id_path(ground.local_to_map(player.position), ground.local_to_map(book.position)).is_empty():
				reachable += 1
		var expected := 1 if group.name == "StoneGrove" else 2
		check(reachable == group.get_child_count() and reachable == expected,
				"all %d overworld books in %s can be reached" % [expected, group.name])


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


## Three save files keep three games apart, the old single save becomes file 1, and
## deleting a file empties it.
func test_save_files() -> void:
	Progress.slot_pattern = "user://test_slot_%d.json"
	for number in range(1, 4):
		Progress.delete_slot(number)
	check(range(1, 4).all(func(n): return Progress.slot_summary(n).empty), "three empty save files to start")

	# A save from before there were three files becomes save file 1.
	var old_path := "user://test_old_save.json"
	var old := FileAccess.open(old_path, FileAccess.WRITE)
	old.store_string(JSON.stringify({"version": Progress.SAVE_VERSION, "items": ["sword", "boots"],
			"gems": ["stone"], "books": ["StoneGrove/Book1", "StoneGrove/Book2"], "opened": [], "cleared": []}))
	old.close()
	Progress.move_old_save(old_path, Progress.slot_path(1))
	check(not FileAccess.file_exists(old_path), "the old save file is moved")
	var one: Dictionary = Progress.slot_summary(1)
	check(not one.empty and one.gems == 1 and one.books == 2 and one.items == 2, "and becomes save file 1 with everything in it")
	Progress.move_old_save(old_path, Progress.slot_path(1))
	check(Progress.slot_summary(1).books == 2, "moving it again changes nothing")

	Progress.use_slot(2)
	check(Progress.items.is_empty() and Progress.books.is_empty(), "an empty save file is a new game")
	Progress.give_item(&"flippers")
	Progress.give_gem(&"tide")
	Progress.use_slot(1)
	check(Progress.has_item(&"boots") and Progress.has_gem(&"stone") and not Progress.has_item(&"flippers"),
			"save file 1 loads its own game")
	Progress.use_slot(2)
	check(Progress.has_item(&"flippers") and Progress.has_gem(&"tide") and not Progress.has_gem(&"stone"),
			"save file 2 keeps its own game")
	check(Progress.slot_summary(3).empty, "save file 3 stays empty")
	Progress.delete_slot(2)
	check(Progress.slot_summary(2).empty and Progress.items.is_empty(), "deleting the save file in use empties it")
	check(Progress.slot_summary(1).books == 2, "and leaves the others alone")

	# Playing a friend's game writes nothing to this phone's files.
	Progress.use_slot(3)
	Progress.play_friends_game({"version": Progress.SAVE_VERSION, "items": ["bombs"], "gems": ["ember"]})
	Progress.give_item(&"sword")
	check(Progress.has_item(&"bombs") and Progress.has_item(&"sword") and Progress.slot == 0,
			"a friend's game plays the host's progress")
	check(Progress.slot_summary(3).empty, "and writes nothing to a save file")
	Progress.use_slot(3)
	check(Progress.saving and Progress.items.is_empty(), "picking a save file goes back to saving")


## The start screen shows the three files, asks before deleting one, and plays the one tapped.
func test_start_screen() -> void:
	change_scene_to_file("res://start/start_screen.tscn")
	await frames(5)
	check(current_scene.name == "StartScreen" and not paused, "the start screen opens")
	var slots: Node = current_scene.get_node("Box/Slots")
	check(slots.get_child_count() == 3, "it shows three save files")
	var one: Node = slots.get_node("Slot1")
	check(one.get_node("Play/Inside/Counts/Books/Count").text == "2/8" and one.get_node("Play/Inside/Items").text == "2 of 4 items",
			"save file 1 shows its books and items")
	check(one.get_node("Play/Inside/Counts/Hearts/Count").text == "4", "and its hearts: three, and one for its gem")
	check(one.get_node("Play/Inside/Gems/stone").texture.resource_path.ends_with("gem_stone.png")
			and one.get_node("Play/Inside/Gems/tide").texture.resource_path.ends_with("gem_empty.png"),
			"and which gems it has")
	check(slots.get_node("Slot2/Play/Inside/Status").text == "New game" and not slots.has_node("Slot2/Delete"),
			"an empty file says New game and has nothing to delete")
	var confirm: Control = current_scene.get_node("Confirm")
	one.get_node("Delete").pressed.emit()
	check(confirm.visible and "Delete save file 1?" in confirm.get_node("Panel/Box/Question").text, "Delete asks first")
	confirm.get_node("Panel/Box/Buttons/Keep").pressed.emit()
	check(not confirm.visible and not Progress.slot_summary(1).empty, "Keep it keeps the file")
	Progress.use_slot(2)
	Progress.give_item(&"sword")
	current_scene.show_slots()
	slots.get_node("Slot2/Delete").pressed.emit()
	confirm.get_node("Panel/Box/Buttons/Delete").pressed.emit()
	await frames(2)
	check(Progress.slot_summary(2).empty and slots.has_node("Slot2/Play/Inside/Status"), "Delete empties the file")
	slots.get_node("Slot1/Play").pressed.emit()
	await frames(10)
	check(current_scene.has_node("Player") and Progress.slot == 1 and Progress.has_gem(&"stone"),
			"tapping a file plays its game")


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


## Waits until test() is true or the time runs out, and says which.
func until(test: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await physics_frame
	return test.call()


func seconds(time: float) -> void:
	await create_timer(time).timeout
