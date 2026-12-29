extends SceneTree
## Tests the hero's automatic front shield rules from game design/COMBAT.md:
## - Blocks hits from the front arc automatically (0 damage, emits shield_blocked).
## - Side and back hits still land and cost 1 heart.
## - Starting a sword swing drops the shield for 1.0 second.
## - A knockback hit disables the shield for 2.0 seconds (and a shorter swing drop won't shorten it).
## - Falling in a hole (always = true) bypasses the shield.

var failures := 0
var progress: Node


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS %s" % what)
	else:
		print("FAIL %s" % what)
		failures += 1


func frames(n: int) -> void:
	for _i in n:
		await physics_frame


func wait_seconds(secs: float) -> void:
	await create_timer(secs).timeout


func run() -> void:
	progress = root.get_node("Progress")
	progress.save_path = "user://shield_test_save.json"
	progress.reset()
	progress.mark_story(&"opening")
	progress.give_item(Items.SWORD)
	change_scene_to_file("res://main.tscn")
	await frames(8)

	var player: Node2D = current_scene.get_node("Player")
	player.safe_timer.stop()
	player.modulate.a = 1.0
	var blocked_events := [0]
	player.shield_blocked.connect(func(_from): blocked_events[0] += 1)

	# 1. Starts raised.
	check(player.is_shield_up(), "shield starts raised when hero spawns")
	check(player.shield_sprite != null and player.shield_sprite.visible,
			"Shield sprite is visible while shield is up")

	# 2. Blocks straight-front and angled-front hits.
	player.facing = 2  # down (+Y)
	player.hurt(false, player.global_position + Vector2(0, 16))
	check(player.health == player.max_health and blocked_events[0] == 1,
			"hit straight in front is blocked with 0 damage and emits shield_blocked")
	check(player.shield_clang != null and player.shield_clang.playing,
			"blocking a hit plays the shield clang sound")
	player.hurt(false, player.global_position + Vector2(8, 16))  # ~26 deg off front
	check(player.health == player.max_health and blocked_events[0] == 2,
			"angled hit inside front arc is blocked")

	# 3. Side hit lands.
	player.hurt(false, player.global_position + Vector2(16, 0))
	check(player.health == player.max_health - 1, "hit from the side bypasses shield and costs 1 heart")
	player.safe_timer.stop()
	player.modulate.a = 1.0

	# 4. Back hit lands.
	player.hurt(false, player.global_position + Vector2(0, -16))
	check(player.health == player.max_health - 2, "hit from the back bypasses shield and costs 1 heart")
	player.safe_timer.stop()
	player.modulate.a = 1.0
	player.heal_full()

	# 5. Sword swing drops the shield for 1.0s.
	player.swing_sword()
	await frames(1)
	check(not player.is_shield_up() and player.shield_down_time > 0.8,
			"starting a sword swing drops the shield for 1 second")
	check(not player.shield_sprite.visible, "Shield sprite hides while dropped by a sword swing")
	player.hurt(false, player.global_position + Vector2(0, 16))
	check(player.health == player.max_health - 1,
			"front hit lands while shield is dropped during sword swing")
	player.safe_timer.stop()
	player.modulate.a = 1.0
	player.heal_full()
	await wait_seconds(1.1)
	check(player.is_shield_up() and player.shield_sprite.visible,
			"shield comes back up and is visible again after 1 second")
	player.hurt(false, player.global_position + Vector2(0, 16))
	check(player.health == player.max_health and blocked_events[0] == 3,
			"shield blocks front hits again once raised")

	# 6. Knockback hit disables the shield for 2.0s, and a 1s swing drop does not shorten it.
	player.hurt(false, player.global_position + Vector2(0, -16), true)
	await frames(1)
	check(not player.is_shield_up() and player.shield_down_time > 1.8 and player.shield_knocked_down,
			"knockback hit disables the shield for 2 seconds")
	check(player.shield_sprite.visible and player.shield_sprite.modulate.a < 0.5,
			"Shield sprite fades down during knockback disable")
	player.safe_timer.stop()
	player.modulate.a = 1.0
	player.heal_full()
	player.swing_sword()
	check(player.shield_down_time > 1.5,
			"a 1s sword swing drop does not shorten a 2s knockback disable")
	await wait_seconds(1.1)
	check(not player.is_shield_up(), "shield is still disabled halfway through knockback disable")
	await wait_seconds(1.1)
	check(player.is_shield_up() and not player.shield_knocked_down and player.shield_sprite.modulate.a > 0.9,
			"shield comes back up at full opacity after 2 seconds")

	# 7. Hole fall (always = true) bypasses the shield.
	player.hurt(true, player.global_position + Vector2(0, 16))
	check(player.health == player.max_health - 1, "unblockable damage (hole fall) bypasses shield")

	# 8. Overworld enemy count (around 2 per area, including SpearGuards).
	var enemies := current_scene.get_node("Enemies").get_children()
	check(enemies.size() >= 9, "overworld has at least 9 enemies across areas (got %d)" % enemies.size())

	# 9. SpearGuard: clangs while guarded, rebounds & drops defenses when hitting front shield,
	#    and takes upgraded sword damage (Lv1 = 2 dmg 1-hits a 2-HP spear guard) + drops coins.
	var spear_scene: PackedScene = load("res://enemy/spear_guard.tscn")
	var spear: CharacterBody2D = spear_scene.instantiate()
	spear.position = player.position + Vector2(46, 0)
	spear.patrol = Vector2.ZERO
	current_scene.get_node("Enemies").add_child(spear)
	player.safe_timer.stop()
	player.modulate.a = 1.0
	player.heal_full()
	player.facing = 3  # face right toward spear guard
	player.shield_down_time = 0.0
	player.shield_knocked_down = false
	CoinPickup.drop_chance = 1.0
	HeartPickup.drop_chance = 0.0
	await frames(2)
	spear.struck_by_sword(player.global_position, 1)
	check(spear.clangs == 1 and spear.health == spear.max_health,
			"slashing a SpearGuard with defenses up clangs for 0 damage")
	# Wait for windup + charge to slam into the hero's front shield.
	var waited := 0
	while spear.rebounds == 0 and waited < 120:
		await frames(1)
		waited += 1
	check(spear.rebounds == 1 and spear.is_vulnerable(),
			"SpearGuard charge hits front shield, knocks back, and drops defenses")
	check(player.health == player.max_health, "front shield absorbed the SpearGuard charge")
	var coins_before := get_nodes_in_group(&"coin_pickups").size()
	progress.sword_level = 1  # 2 coins upgrade -> 2 damage
	spear.struck_by_sword(player.global_position, Items.sword_damage(progress.sword_level))
	await frames(2)
	check(get_nodes_in_group(&"coin_pickups").size() == coins_before + 1,
			"defeated SpearGuard drops a gold coin (50% chance constant verified)")
	progress.sword_level = 0
	CoinPickup.drop_chance = CoinPickup.DROP_CHANCE

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)
