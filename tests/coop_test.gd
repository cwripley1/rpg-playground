extends SceneTree
## Two copies of the game talk to each other on one computer, the way two phones
## on the same Wi-Fi would. tools/coop_test.sh starts them; each copy plays one part:
##   host     hosts a game and waits for a friend
##   join     finds the host by its announcement and joins, then leaves
##   badjoin  pretends to be an older version and must be refused
## Run one with: godot --headless --path . --script tests/coop_test.gd -- host

var failures := 0
var coop: Node
var starts := 0                 # how many times a level has started
var progress: Node              # the Progress autoload: what this phone has found


func _initialize() -> void:
	Dialogue.instant = true     # the story's lines are logged, not waited on (story/dialogue.gd)
	run()


func run() -> void:
	HeartPickup.drop_chance = 0.0       # guards leave no hearts unless a test asks for one
	await process_frame         # let the autoloads join the tree first
	coop = root.get_node("Coop")
	coop.extra_announce_targets.append("127.0.0.1")    # one computer: announce to itself too
	var role: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	# Each copy keeps its own save file and starts from a new game.
	progress = root.get_node("Progress")
	progress.slot_pattern = "user://coop_test_%s_%%d.json" % role
	for number in range(1, 4):
		progress.delete_slot(number)
	progress.use_slot(1)
	match role:
		"host":
			await play_host()
		"join":
			await play_join()
		"badjoin":
			await play_bad_join()
		_:
			check(false, "a part to play: host, join or badjoin")
	print("%s: %d failed" % [role, failures])
	quit(1 if failures > 0 else 0)


func play_host() -> void:
	await start_game()
	progress.give_item(&"boots")    # the joiner should get this from the host's save file
	var menu := await open_play_together()
	check(menu.visible and paused, "Play together opens its screen, and the game waits")
	tap(menu.get_node("Panel/Box/Host"))
	check(coop.is_host() and not coop.in_session(), "Host a game starts a game and waits for a friend")
	check(menu.get_node("Panel/Box/Title").text == "Hosting a game", "the host screen says it is waiting")
	check(await until(func(): return coop.in_session(), 20.0), "a friend joins the host")
	check(coop.friend_name != "", "the host knows the friend's phone name")
	check(await until(func(): return starts >= 2, 5.0), "the level starts fresh when the friend joins")
	check(await until(func(): return friend() != null, 10.0), "the friend's hero appears on the host's screen")
	if friend():
		check(friend().collision_layer == 0 and friend().process_mode == Node.PROCESS_MODE_DISABLED,
				"the friend's hero is only a picture here: nothing bumps into it")
		check(not friend().get_node("Camera").enabled, "the screen still follows the host's own hero")
		await story_in_coop()
		var start_x: float = friend().position.x
		await seconds(1.5)      # give the joiner time to see this hero before it moves
		await walk("move_right", 20)
		check(await until(func(): return friend() != null and friend().position.x < start_x - 10, 10.0),
				"the joiner's hero walks on the host's screen")
		await host_shared_world()
	check(await until(func(): return not coop.in_session(), 20.0), "the host notices the friend leave")
	await frames(2)
	check(friend() == null, "the friend's hero goes away when they leave")
	check(current_scene.get_node("CoopLevel/Notes/Notice").visible if current_scene.has_node("CoopLevel/Notes/Notice") else false,
			"a note says the friend left")
	check(coop.is_host(), "the host keeps the game open after the friend leaves")
	check(await until(func(): return coop.refused_count > 0, 20.0), "the host turns away a different version")
	check(not coop.in_session(), "the turned-away copy never counts as a friend")
	await seconds(1.0)          # let the refusal reach the other copy before closing
	coop.leave()
	check(coop.state == coop.State.SOLO, "leaving goes back to playing alone")


## The joiner joins from the start screen, with no save file of its own.
func play_join() -> void:
	coop.level_started.connect(func(): starts += 1)
	change_scene_to_file("res://start/start_screen.tscn")
	await frames(5)
	tap(current_scene.get_node("Box/Join"))
	var menu: ColorRect = current_scene.get_node("CoopMenu")
	check(menu.visible and menu.get_node("Panel/Box/Title").text == "Join a game", "Join a friend on the start screen opens Join a game")
	check(coop.is_browsing(), "Join a game listens for games")
	check(await until(func(): return coop.games.has("127.0.0.1"), 10.0), "the joiner hears the host's announcement")
	if coop.games.has("127.0.0.1"):
		check(coop.games["127.0.0.1"].version == coop.version(), "the announcement says the game's version")
	# This computer may also hear the host on its own network address, so look for this one.
	var listed := menu.get_node("Panel/Box/Games").get_children().filter(func(b): return "127.0.0.1" in b.text)
	check(listed.size() == 1, "the join screen lists the host's game")
	var errors: Array[String] = []
	coop.failed.connect(func(reason): errors.append(reason))
	if listed:
		tap(listed[0])
	check(await until(func(): return coop.in_session(), 10.0), "the joiner connects to the host")
	check(not coop.is_host() and coop.follows_host(), "the joiner follows the host")
	check(errors.is_empty(), "joining gives no error")
	check(not coop.is_browsing(), "the joiner stops listening once joined")
	check(await until(func(): return starts >= 1, 5.0), "the level starts on the joiner too")
	check(not progress.saving and progress.slot == 0 and progress.has_item(&"boots"),
			"the joiner plays the host's save file")
	check(await until(func(): return friend() != null, 10.0), "the host's hero appears on the joiner's screen")
	check(current_scene.get_node("CoopLevel/Notes/Together").visible, "the top of the screen says you're playing together")
	if friend():
		var start_x: float = friend().position.x
		check(await until(func(): return friend() != null and friend().position.x > start_x + 10, 10.0),
				"the host's hero walks on the joiner's screen")
		check(friend().get_node("Sprite").frame_coords.y == 3, "the host's hero faces the way it walked")
		check(await until(func(): return current_scene.get_node("Story").kits.size() == 2, 5.0), "both heroes have a Kit on the joiner's screen too")
	await walk("move_left", 20)
	await seconds(2.0)          # let the host see it
	await join_shared_world()
	var left := [false]
	coop.friend_left.connect(func(): left[0] = true)
	menu = await open_play_together()
	check(menu.get_node("Panel/Box/Title").text == "Playing together", "Play together shows you're playing together")
	tap(menu.get_node("Panel/Box/Leave"))
	check(left[0] and coop.state == coop.State.SOLO, "Leave co-op leaves")
	check(await until(func(): return current_scene and current_scene.name == "StartScreen", 5.0) and not paused,
			"and the joiner goes back to the start screen to pick a save file")
	check(range(1, 4).all(func(n): return progress.slot_summary(n).empty),
			"the joiner's own save files were never written")


## Kit and the story box with a friend (story/): each hero has a Kit, and the box never
## pauses the game in co-op; only this phone's hero waits while it is open.
func story_in_coop() -> void:
	var story: Node = current_scene.get_node("Story")
	check(await until(func(): return story.kits.size() == 2, 5.0), "both heroes have a Kit on the host's screen")
	var player: Node = current_scene.get_node("Player")
	var box: Node = story.dialogue
	Dialogue.instant = false
	box.say([[StoryLines.KIT, "Co-op."]])
	await frames(2)
	check(box.is_open() and not paused, "in co-op the story box doesn't pause the game")
	check(player.held, "only this phone's hero waits while it is open")
	box.close_all()
	await frames(2)
	check(not box.is_open() and not player.held, "and it walks again once the box closes")
	Dialogue.instant = true


## The host's part of the shared-world checks (T13). The joiner does its part at the same time.
func host_shared_world() -> void:
	var guard: Node2D = current_scene.get_node("Enemies/Enemy1")
	var before := guard.position
	check(await until(func(): return guard.position.distance_to(before) > 2.0, 1.0),
			"the host's guards walk their patrols")
	# The joiner picks up Book1; the host decides, and it's gone here too.
	check(await until(func(): return not current_scene.has_node("Books/StoneGrove/Book1"), 15.0),
			"a book the joiner picked up is gone on the host's screen")
	check(progress.books.size() == 1, "and it counts once on the host")
	await touch_book("Books/StoneGrove/Book2")
	check(not current_scene.has_node("Books/StoneGrove/Book2") and progress.books.size() == 2, "the host picks up a book")
	# The joiner's sword hits a guard: the host decides, and its guard is hurt.
	check(await until(func(): return guard.health == guard.max_health - 1, 20.0), "the joiner's sword hurts the host's guard")
	# The joiner walks up to a guard. The host's guard decides to strike the friend's hero.
	check(await until(func(): return guard.hits > 0, 20.0), "the host's guard strikes the friend's hero")
	check(current_scene.get_node("Player").health == 3, "each player has their own hearts: the host's are all there")
	check(await until(func(): return current_scene.get_node("HUD/Message").visible, 15.0), "the game ends on the host when the joiner is caught")
	check(current_scene.get_node("HUD/Message/Box/Label").text == "The guards caught your friend!", "the host is told the friend was caught")
	await seconds(1.0)          # as a player would, read the message first
	var before_starts := starts
	current_scene.get_node("HUD")._on_play_again_pressed()
	check(await until(func(): return starts > before_starts, 5.0), "Play again starts the level again for the host")
	await frames(5)
	check(not current_scene.get_node("HUD/Message").visible and progress.books.size() == 2
			and not current_scene.has_node("Books/StoneGrove/Book1"), "the new game keeps the books already found")
	check(await until(func(): return friend() != null, 10.0), "the friend's hero is back after Play again")


## The joiner's part of the shared-world checks (T13).
func join_shared_world() -> void:
	var guard: Node2D = current_scene.get_node("Enemies/Enemy1")
	var level = current_scene.get_node("CoopLevel")
	check(await until(func(): return level._followed.has("Enemies/Enemy1"), 5.0), "the joiner hears where the host's guards are")
	await seconds(0.3)
	check(guard.position.distance_to(level._followed["Enemies/Enemy1"]) < 6, "the joiner's guards follow the host's")
	await touch_book("Books/StoneGrove/Book1")
	check(await until(func(): return not current_scene.has_node("Books/StoneGrove/Book1"), 5.0), "a book the joiner touches is picked up once the host agrees")
	check(progress.books.size() == 1, "and it counts once on the joiner")
	check(await until(func(): return not current_scene.has_node("Books/StoneGrove/Book2"), 15.0), "a book the host picked up is gone on the joiner's screen")
	check(progress.books.size() == 2, "both phones count the same books")
	var hud = current_scene.get_node("HUD")
	hud.open_wheel()
	check(hud.wheel.visible and not paused, "in co-op the item wheel doesn't pause the game")
	hud.close_wheel()
	var player = current_scene.get_node("Player")
	var before_starts := starts
	# Swing the sword at a guard: the host decides the hit, and this phone sees it.
	progress.give_item(&"sword")
	player.position = guard.position + Vector2(-13, 0)
	player.facing = 3
	await seconds(0.3)          # the host only takes a hit from where it last saw this hero
	player.position = guard.position + Vector2(-13, 0)
	await frames(2)
	player.swing_sword()
	check(await until(func(): return guard.health == guard.max_health - 1, 5.0), "the joiner's sword hit reaches the host's guard")
	await seconds(1.0)          # let the guard's stun pass
	# Stand next to a guard. The host's guard strikes, and the joiner loses the heart.
	var growls_before: int = guard.growls
	player.position = guard.position + Vector2(-14, 0)
	player.facing = 1               # back turned to the guard so the front shield doesn't block
	check(await until(func(): return guard.growls > growls_before, 5.0), "the joiner hears the host's guard growl")
	check(await until(func(): return player.health == 2, 3.0), "the host's guard takes one of the joiner's hearts")
	check(guard.hits > 0, "the joiner sees the strike land on its hero")
	check(await until(func(): return paused, 5.0) and hud.get_node("Message/Box/Label").text == "The guards caught you!",
			"the joiner is caught after three strikes")
	check(await until(func(): return starts > before_starts, 15.0), "the host's Play again starts the level again for the joiner")
	await frames(5)
	check(not paused and progress.books.size() == 2, "the joiner's new game keeps the books already found")
	check(await until(func(): return friend() != null, 10.0), "the host's hero is back after Play again")
	await seconds(1.5)          # stay a moment, so the host sees this hero come back too


## Puts this phone's hero on a book, as if it walked there.
func touch_book(path: String) -> void:
	var book: Node2D = current_scene.get_node_or_null(path)
	if book:
		current_scene.get_node("Player").position = book.position
	await frames(4)


func play_bad_join() -> void:
	await start_game()
	coop.version_override = "0.0.1"
	var errors: Array[String] = []
	coop.failed.connect(func(reason): errors.append(reason))
	var menu := await open_play_together()
	tap(menu.get_node("Panel/Box/Join"))
	menu.get_node("Panel/Box/Address").text = "not an address"
	tap(menu.get_node("Panel/Box/JoinAddress"))
	check(errors.size() == 1 and "isn't an address" in errors[0], "a typed address that isn't one is caught")
	check("isn't an address" in menu.get_node("Panel/Box/Status").text, "the join screen says why")
	errors.clear()
	menu.get_node("Panel/Box/Address").text = "127.0.0.1"
	tap(menu.get_node("Panel/Box/JoinAddress"))
	check(menu.get_node("Panel/Box/Title").text == "Joining", "joining a typed address shows it is connecting")
	check(await until(func(): return not errors.is_empty(), 10.0), "a different version is refused")
	if not errors.is_empty():
		check("same version" in errors[0], "the refusal says both phones need the same version")
	await frames(1)
	check("same version" in menu.get_node("Panel/Box/Status").text, "the join screen shows the refusal")
	check(not coop.in_session() and coop.state == coop.State.SOLO, "a refused copy plays alone")


## Opens the level, like opening the app.
func start_game() -> void:
	coop.level_started.connect(func(): starts += 1)
	change_scene_to_file("res://main.tscn")
	await until(func(): return starts >= 1, 5.0)


## Opens settings, then Play together, as a player would with the cog.
func open_play_together() -> ColorRect:
	var hud = current_scene.get_node("HUD")
	hud.open_settings()
	tap(hud.get_node("Settings/Panel/Box/PlayTogether"))
	await process_frame
	return current_scene.get_node("CoopLevel/Notes/CoopMenu")


func tap(button: BaseButton) -> void:
	button.pressed.emit()


## The other player's hero on this screen, or null.
func friend() -> Node2D:
	return current_scene.get_node_or_null("Friend") if current_scene else null


func walk(action: StringName, count: int) -> void:
	Input.action_press(action)
	await frames(count)
	Input.action_release(action)
	await frames(3)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


## Waits until test() is true or the time runs out, and says which.
func until(test: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await process_frame
	return test.call()


func seconds(time: float) -> void:
	await create_timer(time).timeout


func check(passed: bool, what: String) -> void:
	print("PASS " if passed else "FAIL ", what)
	if not passed:
		failures += 1
