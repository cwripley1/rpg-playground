extends SceneTree
## Checks the 2.5D hub test without a screen: it loads, the hero walks with the stick
## actions, stops at the shrine's rock wall, and the sword cuts the shrub on the north path.
## Run: godot --headless --fixed-fps 60 --path . --script tests/hub_25d_test.gd
var failed := 0


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1


func run() -> void:
	var progress = root.get_node("Progress")
	progress.save_path = "user://hub_25d_test_save.json"
	progress.reset()
	change_scene_to_file("res://hub3d/hub_3d.tscn")
	for i in 5: await process_frame
	var hub: Node3D = current_scene
	var hero: CharacterBody3D = hub.get_node("Hero")
	check(hero != null, "the hub loads with the hero")
	check(progress.has_item(&"sword") and progress.has_item(&"boots"), "the hero has the sword and boots")
	var start := hero.position
	Input.action_press("move_left")
	for i in 30: await physics_frame
	Input.action_release("move_left")
	check(hero.position.x < start.x - 1.0, "walking left moves the hero left")
	# Walk up into the boulder wall in front of the inner shrine.
	hero.position = start
	Input.action_press("move_up")
	for i in 90: await physics_frame
	Input.action_release("move_up")
	check(hero.position.z > 20.5, "the shrine's rock wall stops the hero (z %.2f)" % hero.position.z)
	# Stand under the shrub on the north path, face up and swing.
	var shrub: Node3D = null
	for node in get_nodes_in_group("cuttable"):
		shrub = node
	check(shrub != null, "the north path has a shrub")
	hero.position = shrub.position + Vector3(0, 0, 0.9)
	hero.facing = 0
	for i in 3: await physics_frame
	Input.action_press("attack")
	await physics_frame
	Input.action_release("attack")
	for i in 5: await physics_frame
	check(not is_instance_valid(shrub), "the sword cuts the shrub")
	print("%d failed" % failed)
	quit(1 if failed else 0)
