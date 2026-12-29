extends CharacterBody2D
## An armored spearman that patrols and charges forward spear-first at the hero.
## While his spear is raised, sword slashes clang off his guard (0 damage). When his
## charge hits the hero's front shield, he is knocked back and his defenses drop
## (State.VULNERABLE) for VULNERABLE_TIME seconds so the hero can slash and defeat him.
## Defeating him rolls HeartPickup (25%) and CoinPickup (50%).

signal defeated

enum State { PATROL, WINDUP, CHARGE, VULNERABLE }

const BURST := preload("res://fx/hit_burst.tscn")
const DEATH_SFX := preload("res://art/sfx/enemy_death.wav")
const CLANG_SFX := preload("res://art/sfx/clang.wav")
const CRUNCH_SOUNDS := [
	preload("res://art/sfx/sword_crunch.wav"),
	preload("res://art/sfx/sword_crunch_2.wav"),
]
const CHARGE_RANGE := 76.0      # distance at which the spearman locks on and winds up
const STRIKE_REACH := 19.0      # distance at which the charge contacts the hero
const WINDUP_TIME := 0.45       # telegraph before charging
const CHARGE_SPEED := 155.0     # pixels/sec during charge
const CHARGE_MAX_TIME := 0.72
const CHARGE_COOLDOWN := 1.05   # pause before another charge
const VULNERABLE_TIME := 2.4    # defenses dropped after rebounding off the hero's shield
const REBOUND_KNOCK := 34.0     # knockback after slamming into the hero's shield
const HIT_KNOCK := 14.0
const WALLS := 1

@export var patrol := Vector2(48, 0)
@export var speed := 38.0
@export var max_health := Items.GUARD_SWORD_HITS

var state: State = State.PATROL
var state_time := 0.0
var cooldown := 0.0
var health := 0
var charge_dir := Vector2.DOWN
var knock := Vector2.ZERO
var last_place := Vector2.ZERO
var clangs := 0                 # counted for tests
var rebounds := 0               # counted for tests

@onready var start := position
@onready var target := start + patrol
@onready var sprite: Sprite2D = $Sprite
@onready var sprite_at := sprite.position


func _ready() -> void:
	health = max_health
	add_to_group(Coop.FOLLOW_GROUP)
	add_to_group(&"guards")
	add_to_group(&"spear_guards")


func is_vulnerable() -> bool:
	return state == State.VULNERABLE


func _physics_process(delta: float) -> void:
	if Coop.follows_host():
		if position.distance_to(last_place) > 0.05:
			animate(last_place.direction_to(position))
		last_place = position
		return
	cooldown = maxf(0.0, cooldown - delta)
	if knock != Vector2.ZERO:
		slide_back(delta)
	match state:
		State.PATROL:
			var hero := _find_hero(CHARGE_RANGE)
			if hero and cooldown <= 0.0:
				charge_dir = global_position.direction_to(hero.global_position)
				if charge_dir == Vector2.ZERO:
					charge_dir = Vector2.DOWN
				state = State.WINDUP
				state_time = 0.0
				$Growl.pitch_scale = randf_range(0.82, 0.96)
				$Growl.play()
				animate(charge_dir)
				return
			velocity = position.direction_to(target) * speed
			if position.distance_to(target) < speed * delta:
				velocity = (target - position) / maxf(delta, 0.001)
			move_and_slide()
			var hit_wall := false
			for i in get_slide_collision_count():
				var col := get_slide_collision(i).get_collider()
				if col is Node and not col.is_in_group(&"heroes"):
					hit_wall = true
					break
			if position.distance_to(target) < 0.5 or hit_wall:
				target = start if target == start + patrol else start + patrol
			animate(position.direction_to(target))
		State.WINDUP:
			state_time += delta
			velocity = Vector2.ZERO
			# Coil slightly back from charge direction as a clear telegraph.
			sprite.position = sprite_at - charge_dir * minf(3.0, state_time * 7.0)
			sprite.modulate = Color(1.0 + sin(state_time * 28.0) * 0.25, 0.88, 0.82)
			animate(charge_dir)
			if state_time >= WINDUP_TIME:
				sprite.position = sprite_at
				sprite.modulate = Color.WHITE
				state = State.CHARGE
				state_time = 0.0
		State.CHARGE:
			state_time += delta
			velocity = charge_dir * CHARGE_SPEED
			move_and_slide()
			animate(charge_dir)
			var hero := _find_hero(STRIKE_REACH)
			if hero:
				_contact_hero(hero)
				return
			var hit_wall := false
			for i in get_slide_collision_count():
				var col := get_slide_collision(i).get_collider()
				if col is Node and not col.is_in_group(&"heroes"):
					hit_wall = true
					break
			if hit_wall or state_time >= CHARGE_MAX_TIME:
				state = State.PATROL
				state_time = 0.0
				cooldown = CHARGE_COOLDOWN * 0.7
		State.VULNERABLE:
			state_time += delta
			velocity = Vector2.ZERO
			# Dizzy wobble while defenses are down so the opening reads immediately.
			sprite.position = sprite_at + Vector2(sin(state_time * 24.0) * 1.4, 1.0)
			sprite.modulate = Color(0.82, 0.92, 1.15)
			if state_time >= VULNERABLE_TIME:
				sprite.position = sprite_at
				sprite.modulate = Color.WHITE
				state = State.PATROL
				state_time = 0.0
				cooldown = CHARGE_COOLDOWN


func _contact_hero(hero: Node2D) -> void:
	var blocked_before: int = int(hero.get("shields_blocked")) if hero.get("shields_blocked") != null else 0
	var on_friend: bool = hero.name == "Friend"
	if not on_friend and hero.has_method("hurt"):
		hero.hurt(false, global_position, false)
	var blocked_now: int = int(hero.get("shields_blocked")) if hero.get("shields_blocked") != null else 0
	if blocked_now > blocked_before:
		# Slammed into the hero's front shield: knocked back and defenses drop!
		rebounds += 1
		knock = -charge_dir * REBOUND_KNOCK
		state = State.VULNERABLE
		state_time = 0.0
		cooldown = CHARGE_COOLDOWN
		_play_clang()
	else:
		var burst := BURST.instantiate()
		burst.position = hero.position + Vector2(0, -7)
		hero.get_parent().add_child(burst)
		state = State.PATROL
		state_time = 0.0
		cooldown = CHARGE_COOLDOWN


func _find_hero(max_dist: float) -> Node2D:
	var nearest: Node2D = null
	for hero in get_tree().get_nodes_in_group(&"heroes"):
		if hero is Node2D and hero.is_inside_tree() and hero.health > 0 and not hero.is_falling():
			var gap: float = hero.global_position.distance_to(global_position)
			if gap <= max_dist and (nearest == null or gap < nearest.global_position.distance_to(global_position)):
				nearest = hero
	return nearest


func struck_by_sword(from: Vector2, damage := 1) -> void:
	if health <= 0:
		return
	if Coop.follows_host():
		Coop.strike_guard(self, from, damage)
		return
	take_hit(from, damage)


func take_hit(from: Vector2, damage := 1) -> void:
	if health <= 0:
		return
	if state != State.VULNERABLE:
		# Spear guard deflects direct slashes until knocked open by a shield block.
		clangs += 1
		knock = from.direction_to(global_position) * 8.0
		if knock == Vector2.ZERO:
			knock = Vector2.DOWN * 8.0
		sprite.modulate = Color(2.2, 2.2, 2.4)
		create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.16)
		_play_clang()
		return
	health = maxi(0, health - maxi(1, damage))
	knock = from.direction_to(global_position) * HIT_KNOCK
	if knock == Vector2.ZERO:
		knock = Vector2.DOWN * HIT_KNOCK
	show_hurt(health)
	Coop.guard_hurt(self, health)


func show_hurt(left: int) -> void:
	health = left
	$Hurt.stream = CRUNCH_SOUNDS[randi() % CRUNCH_SOUNDS.size()]
	$Hurt.pitch_scale = randf_range(0.90, 1.15)
	$Hurt.play()
	sprite.modulate = Color(4, 4, 4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.22)
	if left <= 0:
		defeat()


func _play_clang() -> void:
	var fx_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = CLANG_SFX
	sfx.pitch_scale = randf_range(0.94, 1.12)
	sfx.global_position = global_position
	fx_parent.add_child(sfx)
	sfx.finished.connect(sfx.queue_free, CONNECT_ONE_SHOT)
	sfx.play()


func defeat() -> void:
	remove_from_group(&"guards")
	remove_from_group(&"spear_guards")
	remove_from_group(Coop.FOLLOW_GROUP)
	collision_layer = 0
	var burst := BURST.instantiate()
	burst.position = position + Vector2(0, -4)
	burst.scale = Vector2(1.5, 1.5)
	burst.modulate = Color(1.0, 0.30, 0.42)
	get_parent().add_child(burst)
	var fx_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = DEATH_SFX
	sfx.volume_db = 1.5
	sfx.pitch_scale = randf_range(0.92, 1.08)
	sfx.global_position = global_position
	fx_parent.add_child(sfx)
	sfx.finished.connect(sfx.queue_free, CONNECT_ONE_SHOT)
	sfx.play()
	var dropped_heart := HeartPickup.rolls_heart(self)
	if dropped_heart:
		drop_heart()
	if CoinPickup.rolls_coin(self):
		drop_coin(Vector2(16, 0) if dropped_heart else Vector2.ZERO)
	defeated.emit()
	queue_free()


func drop_heart() -> void:
	var heart := HeartPickup.new()
	heart.name = "Heart_%s" % name
	var host := get_parent()
	if host.name == "Enemies" and host.get_parent() != null:
		host = host.get_parent()
	heart.position = host.to_local(global_position) if host is Node2D else position
	host.add_child.call_deferred(heart)


func drop_coin(offset := Vector2.ZERO) -> void:
	var coin := CoinPickup.new()
	coin.name = "Coin_%s" % name
	var host := get_parent()
	if host.name == "Enemies" and host.get_parent() != null:
		host = host.get_parent()
	var drop_pos := global_position + offset
	coin.position = host.to_local(drop_pos) if host is Node2D else position + offset
	host.add_child.call_deferred(coin)


func slide_back(delta: float) -> void:
	if knock == Vector2.ZERO:
		return
	var step := knock * minf(1.0, delta * 14.0)
	if step.length() < 0.2:
		step = knock
	knock -= step
	collision_mask = 2 | WALLS
	move_and_collide(step)
	collision_mask = 2
	if knock.length() < 0.2:
		knock = Vector2.ZERO


func animate(direction: Vector2) -> void:
	var facing := 0
	if absf(direction.x) > absf(direction.y):
		facing = 2 if direction.x < 0 else 3
	elif direction.y < 0:
		facing = 1
	sprite.frame = facing
