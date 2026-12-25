extends SceneTree
## Plays the game with pretend key presses and touches, and checks what happens.
## Run it with: godot --headless --path . --script tests/play_test.gd

var failures := 0


func _initialize() -> void:
	run()


func run() -> void:
	change_scene_to_file("res://main.tscn")
	await frames(10)
	await test_keyboard()
	await test_touch_stick()
	await test_losing_and_restarting()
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

	press(KEY_LEFT, true)
	await frames(200)
	press(KEY_LEFT, false)
	await frames(3)
	check(player.position.x > 32, "trees stop the ninja at the edge of the map")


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
	check(player.position == before, "letting go of the stick stops the ninja")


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


## Finds a path to each book with real key presses. The guards are removed, so this
## only checks that no book is walled in.
func test_every_book_can_be_collected() -> void:
	for guard in current_scene.get_node("Enemies").get_children():
		guard.queue_free()
	var player := current_scene.get_node("Player")
	var obstacles: TileMapLayer = current_scene.get_node("Obstacles")
	var grid := AStarGrid2D.new()
	grid.region = obstacles.get_used_rect()
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for cell in obstacles.get_used_cells():
		grid.set_point_solid(cell)

	for book in current_scene.get_node("Books").get_children():
		var book_name := book.name
		var start := obstacles.local_to_map(player.position)
		var path := grid.get_id_path(start, obstacles.local_to_map(book.position))
		check(not path.is_empty(), "%s can be reached" % book_name)
		for cell in path:
			await walk_to(player, obstacles.map_to_local(cell))
		for key in [KEY_W, KEY_A, KEY_S, KEY_D]:
			press(key, false)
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
