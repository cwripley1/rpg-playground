class_name WardenBoss
extends CharacterBody2D
## The Warden of Rootstone Hollow (Room 8 guardian, E5 miniboss + E2 weakness puzzle).
## A root-and-stone colossus twice the hero's size:
## - Front is solid stone: sword strikes bounce off with a clang.
## - Moves: Stomp (telegraphed crack ring, then slam) and Charge (straight rush).
## - Weakness: bait its Charge into one of the four standing stones -> gets stuck for
##   a few seconds with its glowing root knot on its back exposed!
## - Phase 1: 3 hits on the knot (stomp + charge).
## - Phase 2: 3 more hits; two small guards drop in, and each stone hit breaks that stone
##   once the stun ends (capped at 2 broken stones so at least 2 always remain).

signal phase_two_started
signal defeated
signal stone_broken(stone: Node2D)

enum State { IDLE, STOMP_WINDUP, STOMP_SLAM, CHARGE_WINDUP, CHARGING, STUNNED, DEFEATED }

const MAX_HEALTH := 6
const STOMP_RADIUS := 34.0
const STOMP_WINDUP_TIME := 0.72
const STOMP_SLAM_TIME := 0.35
const CHARGE_WINDUP_TIME := 0.55
const CHARGE_SPEED := 152.0
const CHARGE_MAX_TIME := 1.7
const STUN_TIME := 3.4
const IDLE_TIME := 1.15
const MAX_BROKEN_STONES := 2
const BURST := preload("res://fx/hit_burst.tscn")
const DEATH_SFX := preload("res://art/sfx/enemy_death.wav")

var health := MAX_HEALTH
var phase := 1
var state := State.IDLE
var state_time := 0.0
var facing_vec := Vector2.DOWN
var charge_dir := Vector2.DOWN
var sword_reach := 25.0
var flash := 0.0
var clang_flash := 0.0
var clangs := 0                 # counted for tests
var broken_stones := 0
var stuck_stone: Node2D = null
var _next_move_charge := true
var _hit_invuln := 0.0
var _stomp_hit_done := false


func _ready() -> void:
	collision_layer = 16
	collision_mask = 1 | 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group(&"sword_targets")
	add_to_group(&"wardens")
	add_to_group(Coop.FOLLOW_GROUP)
	add_to_group(Coop.SHARED_GROUP)
	var shape := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 12.0
	shape.shape = circ
	add_child(shape)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 4.0)
	if clang_flash > 0.0:
		clang_flash = maxf(0.0, clang_flash - delta * 5.0)
	if _hit_invuln > 0.0:
		_hit_invuln = maxf(0.0, _hit_invuln - delta)
	if Coop.follows_host():
		queue_redraw()
		return
	if state == State.DEFEATED:
		state_time += delta
		queue_redraw()
		return
	state_time += delta
	match state:
		State.IDLE:
			velocity = Vector2.ZERO
			var hero := _nearest_hero()
			if hero:
				facing_vec = global_position.direction_to(hero.global_position)
			if state_time >= IDLE_TIME and hero != null:
				if _next_move_charge or global_position.distance_to(hero.global_position) > 48.0:
					_start_charge_windup(hero)
				else:
					_start_stomp_windup()
				_next_move_charge = not _next_move_charge
		State.STOMP_WINDUP:
			velocity = Vector2.ZERO
			if state_time >= STOMP_WINDUP_TIME:
				_do_stomp_slam()
		State.STOMP_SLAM:
			velocity = Vector2.ZERO
			if state_time >= STOMP_SLAM_TIME:
				_enter_state(State.IDLE)
		State.CHARGE_WINDUP:
			velocity = Vector2.ZERO
			var hero := _nearest_hero()
			if hero and state_time < CHARGE_WINDUP_TIME * 0.65:
				charge_dir = global_position.direction_to(hero.global_position)
				facing_vec = charge_dir
			if state_time >= CHARGE_WINDUP_TIME:
				_enter_state(State.CHARGING)
		State.CHARGING:
			velocity = charge_dir * CHARGE_SPEED
			var hit := move_and_collide(velocity * delta)
			if hit:
				var col := hit.get_collider()
				if col is Node and col.is_in_group(&"warden_stones"):
					_stick_in_stone(col)
				elif col is Node and col.is_in_group(&"heroes"):
					if col.name != "Friend" and col.has_method("hurt"):
						col.hurt(false, global_position)
					_spawn_burst(col.global_position)
					_enter_state(State.IDLE)
				else:
					DungeonSfx.play(self, &"pillar_thud", -2.0, 0.05)
					_enter_state(State.IDLE)
			elif state_time >= CHARGE_MAX_TIME:
				_enter_state(State.IDLE)
		State.STUNNED:
			velocity = Vector2.ZERO
			if state_time >= STUN_TIME:
				_finish_stun()
	queue_redraw()


func _enter_state(next: State) -> void:
	state = next
	state_time = 0.0
	_stomp_hit_done = false


func _start_stomp_windup() -> void:
	_enter_state(State.STOMP_WINDUP)
	DungeonSfx.play(self, &"growl", -1.0, 0.06)


func _do_stomp_slam() -> void:
	_enter_state(State.STOMP_SLAM)
	DungeonSfx.play(self, &"warden_stomp", 1.5, 0.04)
	if not _stomp_hit_done:
		_stomp_hit_done = true
		for hero in get_tree().get_nodes_in_group(&"heroes"):
			if not is_instance_valid(hero) or hero.name == "Friend":
				continue
			if hero.global_position.distance_to(global_position) <= STOMP_RADIUS:
				if hero.has_method("hurt"):
					hero.hurt(false, global_position)
				_spawn_burst(hero.global_position)


func _start_charge_windup(hero: Node2D) -> void:
	charge_dir = global_position.direction_to(hero.global_position)
	facing_vec = charge_dir
	_enter_state(State.CHARGE_WINDUP)
	DungeonSfx.play(self, &"growl", 0.5, 0.05)


func _stick_in_stone(stone: Node2D) -> void:
	stuck_stone = stone
	facing_vec = charge_dir
	_enter_state(State.STUNNED)
	DungeonSfx.play(self, &"pillar_thud", 2.0, 0.03)
	_spawn_burst(global_position + facing_vec * 10.0)


func _finish_stun() -> void:
	if phase >= 2 and broken_stones < MAX_BROKEN_STONES and is_instance_valid(stuck_stone):
		broken_stones += 1
		var doomed := stuck_stone
		stuck_stone = null
		DungeonSfx.play(self, &"warden_stomp", 0.5, 0.05)
		stone_broken.emit(doomed)
		doomed.queue_free()
	else:
		stuck_stone = null
	_enter_state(State.IDLE)


## World position of the vulnerable root knot on the Warden's back.
func knot_global_position() -> Vector2:
	return global_position - facing_vec.normalized() * 11.0


func is_knot_exposed() -> bool:
	return state == State.STUNNED


func struck_by_sword(from: Vector2) -> void:
	if state == State.DEFEATED or _hit_invuln > 0.0:
		return
	var to_hero := global_position.direction_to(from)
	var from_behind := to_hero.dot(-facing_vec.normalized()) > 0.1
	if is_knot_exposed() and from_behind:
		Coop.shared(self, &"damage_knot")
	else:
		# Solid stone front: sword bounces off with a clang.
		clangs += 1
		clang_flash = 1.0
		DungeonSfx.play(self, &"clang", 1.0, 0.05)
		_spawn_burst(global_position + to_hero * 10.0, Color(1.0, 0.96, 0.72))


func damage_knot() -> void:
	if state == State.DEFEATED or health <= 0:
		return
	_hit_invuln = 0.22
	health -= 1
	flash = 1.0
	DungeonSfx.play(self, &"sword_crunch", 2.0, 0.08)
	_spawn_burst(knot_global_position(), Color(0.95, 0.35, 0.48))
	if health == 3 and phase == 1:
		phase = 2
		DungeonSfx.play(self, &"growl", 2.0, 0.02)
		phase_two_started.emit()
	if health <= 0:
		_die()


func _die() -> void:
	_enter_state(State.DEFEATED)
	remove_from_group(&"sword_targets")
	remove_from_group(Coop.FOLLOW_GROUP)
	collision_layer = 0
	collision_mask = 0
	var sfx := AudioStreamPlayer.new()
	sfx.stream = DEATH_SFX
	sfx.volume_db = 2.0
	sfx.pitch_scale = 0.78
	get_tree().current_scene.add_child(sfx)
	sfx.finished.connect(sfx.queue_free, CONNECT_ONE_SHOT)
	sfx.play()
	_spawn_burst(global_position, Color(0.55, 0.92, 0.45))
	defeated.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.9)
	tw.tween_callback(queue_free)


func _nearest_hero() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for hero in get_tree().get_nodes_in_group(&"heroes"):
		if not is_instance_valid(hero) or not hero is Node2D or not hero.is_inside_tree():
			continue
		if hero.get("health") != null and hero.health <= 0:
			continue
		var d := global_position.distance_to(hero.global_position)
		if d < best_d:
			best_d = d
			best = hero
	return best


func _spawn_burst(at: Vector2, tint := Color.WHITE) -> void:
	var b := BURST.instantiate()
	b.global_position = at
	b.modulate = tint
	if get_parent():
		get_parent().add_child(b)


func _draw() -> void:
	# Stomp telegraph ring of cracks on the floor
	if state == State.STOMP_WINDUP or state == State.STOMP_SLAM:
		var prog := clampf(state_time / STOMP_WINDUP_TIME, 0.0, 1.0) if state == State.STOMP_WINDUP else 1.0
		var ring_col := Color(0.95, 0.55, 0.24, 0.85) if state == State.STOMP_SLAM else Color(0.92, 0.78, 0.40, 0.35 + 0.45 * prog)
		draw_arc(Vector2.ZERO, STOMP_RADIUS * (0.4 + 0.6 * prog), 0, TAU, 28, ring_col, 2.2)
		for i in 8:
			var ang := i * TAU / 8.0
			var r0 := 10.0
			var r1 := STOMP_RADIUS * prog
			draw_line(Vector2.from_angle(ang) * r0, Vector2.from_angle(ang) * r1, ring_col, 1.2)

	# Charge telegraph arrow
	if state == State.CHARGE_WINDUP:
		var end_pt := charge_dir * 32.0
		draw_line(Vector2.ZERO, end_pt, Color(1.0, 0.45, 0.25, 0.7), 2.5)

	# Contact shadow
	draw_circle(Vector2(0, 5), 14.0, Color(0, 0, 0, 0.38))

	# Body of root and stone (~2x hero size)
	var stone := Color(0.46, 0.48, 0.44).lerp(Color.WHITE, flash * 0.85)
	var moss := Color(0.28, 0.56, 0.28).lerp(Color.WHITE, flash * 0.7)
	var root := Color(0.38, 0.26, 0.15).lerp(Color.WHITE, flash * 0.7)
	if clang_flash > 0.0:
		stone = stone.lerp(Color(1.0, 0.96, 0.75), clang_flash * 0.6)
	var lift := -4.0 * sin(clampf(state_time / STOMP_WINDUP_TIME, 0.0, 1.0) * PI) if state == State.STOMP_WINDUP else 0.0
	draw_circle(Vector2(0, lift), 13.0, root)
	draw_circle(Vector2(0, lift - 1.0), 11.0, stone)
	# Mossy stone shoulders
	draw_rect(Rect2(-12, lift - 9, 24, 7), moss)

	# Front stone visor / eyes
	var f := facing_vec.normalized()
	var perp := Vector2(-f.y, f.x)
	var face_center := f * 7.5 + Vector2(0, lift - 1.0)
	draw_circle(face_center + perp * 3.5, 2.0, Color(0.95, 0.76, 0.28))
	draw_circle(face_center - perp * 3.5, 2.0, Color(0.95, 0.76, 0.28))

	# Vulnerable root knot on its back
	var back_pt := -f * 9.5 + Vector2(0, lift)
	if is_knot_exposed():
		var glow := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 90.0)
		draw_circle(back_pt, 6.5, Color(1.0, 0.85, 0.28, 0.45 * glow))
		draw_circle(back_pt, 4.2, Color(0.55, 1.0, 0.42))
		draw_circle(back_pt, 2.0, Color(1.0, 0.96, 0.70))
	else:
		draw_circle(back_pt, 3.5, Color(0.32, 0.44, 0.22))
