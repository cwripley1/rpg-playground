extends CharacterBody2D
## A guard that walks back and forth. The hero bumps into it instead of walking
## through. When a hero comes within reach, the guard stops, growls, and strikes:
## once a second for as long as the hero stays close. Each strike that lands shows a
## small explosion, plays the hit sound and takes one heart.
##
## The hero's sword fights back: each hit flashes the guard, knocks it back a step and
## stops it striking for a moment. Two hits (Items.GUARD_SWORD_HITS) defeat it, with a burst, and it's gone
## until the level starts again. About one in four leaves a heart that heals (HeartPickup),
## and half leave a gold coin (CoinPickup).
##
## In co-op the host's guards decide every strike, on either hero, and every sword hit
## on a guard; the joiner's guards only follow the host's and show what it sends (see
## Coop.enemy_growl and Coop.strike_guard).

signal defeated

const BURST := preload("res://fx/hit_burst.tscn")
const DEATH_SFX := preload("res://art/sfx/enemy_death.wav")
const CRUNCH_SOUNDS := [
	preload("res://art/sfx/sword_crunch.wav"),
	preload("res://art/sfx/sword_crunch_2.wav"),
]
const REACH := 20.0             # from the guard's middle to the hero's, in pixels
const ATTACK_EVERY := 1.0       # seconds between strikes while the hero is in reach
const WIND_UP := 0.35           # from the growl to the hit landing
const LUNGE := 3.0              # how far the picture leans in as it strikes
const KNOCKBACK := 14.0         # how far a sword hit pushes the guard back
const STUN := 0.6               # seconds a sword hit stops the guard from striking
const WALLS := 1                # physics layer: a knocked-back guard stops at walls

@export var patrol := Vector2(96, 0)   # how far to walk from the start point
@export var patrol_loop: Array[Vector2] = []   # optional fixed loop waypoints (room coordinates)
@export var loop_pause_at := -1        # waypoint index to pause briefly on (e.g. a held plate)
@export var loop_pause_time := 1.2     # seconds to hold at loop_pause_at
@export var speed := 40.0
@export var max_health := Items.GUARD_SWORD_HITS     # sword hits to defeat it

var walk_time := 0.0
var cooldown := 0.0             # seconds until the guard may strike again
var wind_up := -1.0             # seconds into a strike, or -1
var victim: Node2D              # the hero the current strike is aimed at
var health := 0
var knock := Vector2.ZERO       # what's left of a knockback to slide
var stunned := 0.0              # seconds left of a sword hit's stun
var growls := 0                 # counted for the tests
var hits := 0
var last_place := Vector2.ZERO      # on the joiner, to face the way the host's guard went
var loop_index := 0
var loop_wait := 0.0

@onready var start := position
@onready var target := start + patrol
@onready var sprite: Sprite2D = $Sprite
@onready var sprite_at := sprite.position


func _ready() -> void:
	health = max_health
	if not patrol_loop.is_empty():
		loop_index = 0
		target = patrol_loop[0]
	add_to_group(Coop.FOLLOW_GROUP)    # in co-op, the joiner's guards follow the host's
	add_to_group(&"guards")            # the hero's sword looks for guards here


func _physics_process(delta: float) -> void:
	if Coop.follows_host():
		# The host moves us, and decides every strike (see Coop.enemy_hit).
		if position.distance_to(last_place) > 0.05:
			animate(last_place.direction_to(position), delta)
		last_place = position
		return
	cooldown -= delta
	if knock != Vector2.ZERO or stunned > 0.0:
		stunned -= delta
		slide_back(delta)
		return
	var hero := hero_in_reach()
	if wind_up >= 0.0:
		wind_up += delta
		if wind_up >= WIND_UP:
			land_strike()
	elif hero and cooldown <= 0.0:
		start_strike(hero)
	if hero or wind_up >= 0.0:
		# Stand and face the hero while fighting.
		var at: Node2D = victim if is_instance_valid(victim) else hero
		animate(position.direction_to(at.position), 0.0)
		return
	if loop_wait > 0.0:
		loop_wait -= delta
		velocity = Vector2.ZERO
		animate(Vector2.DOWN, 0.0)
		return
	velocity = position.direction_to(target) * speed
	if position.distance_to(target) < speed * delta:
		velocity = (target - position) / delta
	move_and_slide()            # stops against walls, bushes, and the hero
	var hit_wall := false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i).get_collider()
		if col is Node and not col.is_in_group(&"heroes"):
			hit_wall = true
			break
	if position.distance_to(target) < 0.5 or (hit_wall and patrol_loop.is_empty()):
		if not patrol_loop.is_empty():
			if loop_index == loop_pause_at:
				loop_wait = loop_pause_time
			loop_index = (loop_index + 1) % patrol_loop.size()
			target = patrol_loop[loop_index]
		else:
			# Turn around: swap between the two ends of the patrol.
			target = start if target == start + patrol else start + patrol
	animate(position.direction_to(target), delta)


## The nearest hero within reach: this phone's own, or the friend's in co-op.
func hero_in_reach() -> Node2D:
	var nearest: Node2D = null
	for hero in get_tree().get_nodes_in_group(&"heroes"):
		if hero is Node2D and hero.is_inside_tree() and hero.health > 0 and not hero.is_falling():
			var gap: float = hero.global_position.distance_to(global_position)
			if gap <= REACH and (nearest == null or gap < nearest.global_position.distance_to(global_position)):
				nearest = hero
	return nearest


func start_strike(hero: Node2D) -> void:
	victim = hero
	wind_up = 0.0
	cooldown = ATTACK_EVERY
	growl()
	Coop.enemy_growl(self)


## The strike lands if its hero is still close enough. A hero who stepped back in time
## gets away with it.
func land_strike() -> void:
	wind_up = -1.0
	if not is_instance_valid(victim) or victim.global_position.distance_to(global_position) > REACH + 6:
		return
	var on_friend: bool = victim.name == "Friend"   # the other phone's hero, in co-op
	show_strike(victim)
	if not on_friend:
		victim.hurt(false, global_position)
	Coop.enemy_hit(self, on_friend)


func growl() -> void:
	growls += 1
	$Growl.pitch_scale = randf_range(0.9, 1.05)
	$Growl.play()


## The guard leans in, and a burst goes off on the hero, with the hit sound.
func show_strike(hero: Node2D) -> void:
	hits += 1
	var toward := global_position.direction_to(hero.global_position)
	var lean := create_tween()
	lean.tween_property(sprite, "position", sprite_at + toward * LUNGE, 0.06)
	lean.tween_property(sprite, "position", sprite_at, 0.12)
	var burst := BURST.instantiate()
	burst.position = hero.position + Vector2(0, -7)
	hero.get_parent().add_child(burst)


## The hero's sword reached us. In co-op the joiner asks the host, which decides.
func struck_by_sword(from: Vector2, damage := 1) -> void:
	if health <= 0:
		return
	if Coop.follows_host():
		Coop.strike_guard(self, from, damage)
		return
	take_hit(from, damage)


## One sword hit: on the host, or playing alone.
func take_hit(from: Vector2, damage := 1) -> void:
	if health <= 0:
		return
	health = maxi(0, health - maxi(1, damage))
	wind_up = -1.0              # the strike it was winding up is lost
	stunned = STUN
	knock = from.direction_to(global_position) * KNOCKBACK
	if knock == Vector2.ZERO:
		knock = Vector2.DOWN * KNOCKBACK
	show_hurt(health)
	Coop.guard_hurt(self, health)


## Flashes white and cries out; at no health left, bursts and is gone.
func show_hurt(left: int) -> void:
	health = left
	$Hurt.stream = CRUNCH_SOUNDS[randi() % CRUNCH_SOUNDS.size()]
	$Hurt.pitch_scale = randf_range(0.90, 1.15)
	$Hurt.play()
	sprite.modulate = Color(4, 4, 4)
	var flash := create_tween()
	flash.tween_property(sprite, "modulate", Color.WHITE, 0.25)
	if left <= 0:
		defeat()


func defeat() -> void:
	remove_from_group(&"guards")
	remove_from_group(Coop.FOLLOW_GROUP)
	collision_layer = 0
	var burst := BURST.instantiate()
	burst.position = position + Vector2(0, -4)
	burst.scale = Vector2(1.5, 1.5)
	burst.modulate = Color(1.0, 0.30, 0.62)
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
	var mist := CPUParticles2D.new()
	mist.one_shot = true
	mist.explosiveness = 0.92
	mist.amount = 26
	mist.lifetime = 0.75
	mist.global_position = global_position + Vector2(0, -4)
	mist.spread = 180.0
	mist.initial_velocity_min = 18.0
	mist.initial_velocity_max = 62.0
	mist.gravity = Vector2(0, -18.0)
	mist.scale_amount_min = 2.5
	mist.scale_amount_max = 5.5
	var grad := Gradient.new()
	grad.set_color(0, Color(0.95, 0.22, 0.48, 0.92))
	grad.add_point(0.5, Color(0.58, 0.10, 0.56, 0.68))
	grad.set_color(grad.get_point_count() - 1, Color(0.24, 0.04, 0.28, 0.0))
	mist.color_ramp = grad
	fx_parent.add_child(mist)
	mist.emitting = true
	get_tree().create_timer(1.0).timeout.connect(mist.queue_free)
	var dropped_heart := HeartPickup.rolls_heart(self)
	if dropped_heart:
		drop_heart()
	if CoinPickup.rolls_coin(self):
		drop_coin(Vector2(16, 0) if dropped_heart else Vector2.ZERO)
	defeated.emit()
	queue_free()


## Leaves a heart where the guard fell (items/heart_pickup.gd).
func drop_heart() -> void:
	var heart := HeartPickup.new()
	heart.name = "Heart_%s" % name
	var host := get_parent()
	if host.name == "Enemies" and host.get_parent() != null:
		host = host.get_parent()    # keep the Enemies list for guards only
	heart.position = host.to_local(global_position) if host is Node2D else position
	host.add_child.call_deferred(heart)


## Leaves a gold coin where the guard fell (items/coin_pickup.gd).
func drop_coin(offset := Vector2.ZERO) -> void:
	var coin := CoinPickup.new()
	coin.name = "Coin_%s" % name
	var host := get_parent()
	if host.name == "Enemies" and host.get_parent() != null:
		host = host.get_parent()    # keep the Enemies list for guards only
	var drop_pos := global_position + offset
	coin.position = host.to_local(drop_pos) if host is Node2D else position + offset
	host.add_child.call_deferred(coin)


## Slides the knockback out over a few frames, stopping at walls.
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


func animate(direction: Vector2, delta: float) -> void:
	walk_time += delta
	var facing := 0                    # same sheet layout as the player
	if absf(direction.x) > absf(direction.y):
		facing = 2 if direction.x < 0 else 3
	elif direction.y < 0:
		facing = 1
	sprite.frame_coords = Vector2i(facing, int(walk_time * 6) % 4)
