class_name HeartPickup
extends Area2D
## A heart a defeated guard sometimes leaves behind (DROP_CHANCE). After a moment, walking
## over it gives a hero one heart back, up to their full hearts. It bobs gently, blinks near the end, and is
## gone after LIFETIME seconds if nobody takes it.

const DROP_CHANCE := 0.40
## The chance in use; tests set it to 0 or 1 to know what a defeat leaves.
static var drop_chance := DROP_CHANCE
const LIFETIME := 9.0
const BLINK_AFTER := 6.5
const PICKUP_DELAY := 0.5       # pops out first, so the hero sees it before taking it
const TEXTURE := preload("res://art/heart.png")
const FULL_FRAME := 4           # art/heart.png has 5 frames, from empty (0) to full (4)
const PICKUP_SOUND := preload("res://art/sfx/crystal_ping.wav")

## In co-op, how many guards have fallen so far this run, by their place in the level.
## Both phones count the same defeats, so they decide the same drop without sending anything.
static var _defeats := {}

var age := 0.0
var sprite: Sprite2D


## Whether this guard's defeat leaves a heart: about one time in four. Playing alone it's a
## plain roll. In co-op the roll comes from the guard's place in the level and how many
## times it has fallen this run, so both phones agree.
static func rolls_heart(guard: Node) -> bool:
	# The Coop autoload is looked up by path so tests that preload this class still compile.
	var coop := guard.get_node_or_null(^"/root/Coop")
	if coop == null or not coop.in_session():
		return randf() < drop_chance
	var key := String(guard.get_path())
	var n: int = _defeats.get(key, 0)
	_defeats[key] = n + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s#%d" % [key, n])
	return rng.randf() < drop_chance


func _ready() -> void:
	add_to_group(&"heart_pickups")
	collision_layer = 0
	collision_mask = 2          # heroes
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	add_child(shape)
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = TEXTURE
	sprite.hframes = 5
	sprite.frame = FULL_FRAME
	add_child(sprite)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	age += delta
	sprite.position.y = -3.0 + sin(age * 4.0) * 1.5
	if age >= BLINK_AFTER:
		sprite.visible = fmod(age * 8.0, 1.0) < 0.6
	if age >= LIFETIME:
		queue_free()
		return
	if age >= PICKUP_DELAY:
		for body in get_overlapping_bodies():
			_on_body_entered(body)


func _on_body_entered(body: Node) -> void:
	if is_queued_for_deletion() or age < PICKUP_DELAY or not body.has_method("heal"):
		return
	if body.get("health") != null and body.get("max_health") != null and body.health >= body.max_health:
		return                  # full hearts: leave it for later, or for a friend
	body.heal(1)
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = PICKUP_SOUND
	sfx.pitch_scale = 1.5
	sfx.global_position = global_position
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	parent.add_child(sfx)
	sfx.finished.connect(sfx.queue_free, CONNECT_ONE_SHOT)
	sfx.play()
	queue_free()
