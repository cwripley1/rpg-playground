extends CharacterBody2D
## A guard that walks back and forth. The hero bumps into it instead of walking
## through. When a hero comes within reach, the guard stops, growls, and strikes:
## once a second for as long as the hero stays close. Each strike that lands shows a
## small explosion, plays the hit sound and takes one heart.
##
## In co-op the host's guards decide every strike, on either hero; the joiner's
## guards only follow the host's and show what it sends (see Coop.enemy_growl).

const BURST := preload("res://fx/hit_burst.tscn")
const REACH := 20.0             # from the guard's middle to the hero's, in pixels
const ATTACK_EVERY := 1.0       # seconds between strikes while the hero is in reach
const WIND_UP := 0.35           # from the growl to the hit landing
const LUNGE := 3.0              # how far the picture leans in as it strikes

@export var patrol := Vector2(96, 0)   # how far to walk from the start point
@export var speed := 40.0

var walk_time := 0.0
var cooldown := 0.0             # seconds until the guard may strike again
var wind_up := -1.0             # seconds into a strike, or -1
var victim: Node2D              # the hero the current strike is aimed at
var growls := 0                 # counted for the tests
var hits := 0
var last_place := Vector2.ZERO      # on the joiner, to face the way the host's guard went

@onready var start := position
@onready var target := start + patrol
@onready var sprite: Sprite2D = $Sprite
@onready var sprite_at := sprite.position


func _ready() -> void:
	add_to_group(Coop.FOLLOW_GROUP)    # in co-op, the joiner's guards follow the host's


func _physics_process(delta: float) -> void:
	if Coop.follows_host():
		# The host moves us, and decides every strike (see Coop.enemy_hit).
		if position.distance_to(last_place) > 0.05:
			animate(last_place.direction_to(position), delta)
		last_place = position
		return
	cooldown -= delta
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
	velocity = position.direction_to(target) * speed
	if position.distance_to(target) < speed * delta:
		velocity = (target - position) / delta
	move_and_slide()            # stops against the hero, instead of walking through
	if position.distance_to(target) < 0.5:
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
		victim.hurt()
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


func animate(direction: Vector2, delta: float) -> void:
	walk_time += delta
	var facing := 0                    # same sheet layout as the player
	if absf(direction.x) > absf(direction.y):
		facing = 2 if direction.x < 0 else 3
	elif direction.y < 0:
		facing = 1
	sprite.frame_coords = Vector2i(facing, int(walk_time * 6) % 4)
