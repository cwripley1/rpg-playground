class_name CoinPickup
extends Area2D
## A gold coin a defeated guard sometimes leaves behind (DROP_CHANCE, 50%). After a moment,
## walking over it adds one coin to the hero's count (Progress.coins). It bobs gently, blinks
## near the end, and is gone after LIFETIME seconds if nobody takes it.

const DROP_CHANCE := 0.5
## The chance in use; tests set it to 0 or 1 to know what a defeat leaves.
static var drop_chance := DROP_CHANCE
const LIFETIME := 9.0
const BLINK_AFTER := 6.5
const PICKUP_DELAY := 0.5       # pops out first, so the hero sees it before taking it
const TEXTURE := preload("res://art/coin.png")
const SPIN_FRAMES := 8          # 8 angled 3D frames in art/coin.png (128x16)
const SPIN_FPS := 10.0
const PICKUP_SOUND := preload("res://art/sfx/crystal_ping.wav")

## In co-op, how many guards have fallen so far this run, by their place in the level.
## Both phones count the same defeats, so they decide the same drop without sending anything.
static var _defeats := {}

var age := 0.0
var sprite: Sprite2D
var shadow: Polygon2D


## Whether this guard's defeat leaves a gold coin: about half the time. Playing alone it's a
## plain roll. In co-op the roll comes from the guard's place in the level and how many
## times it has fallen this run, so both phones agree.
static func rolls_coin(guard: Node) -> bool:
	# The Coop autoload is looked up by path so tests that preload this class still compile.
	var coop := guard.get_node_or_null(^"/root/Coop")
	if coop == null or not coop.in_session():
		return randf() < drop_chance
	var key := String(guard.get_path())
	var n: int = _defeats.get(key, 0)
	_defeats[key] = n + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("coin:%s#%d" % [key, n])
	return rng.randf() < drop_chance


func _ready() -> void:
	add_to_group(&"coin_pickups")
	collision_layer = 0
	collision_mask = 2          # heroes
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	add_child(shape)
	# Soft ellipse shadow grounded beneath the bobbing coin to sell height/depth.
	shadow = Polygon2D.new()
	shadow.name = "Shadow"
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(Vector2(cos(a) * 5.0, sin(a) * 2.1))
	shadow.polygon = pts
	shadow.color = Color(0.05, 0.03, 0.01, 0.42)
	shadow.position = Vector2(0, 3.0)
	add_child(shadow)
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = TEXTURE
	sprite.hframes = SPIN_FRAMES
	sprite.frame = 0
	add_child(sprite)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	age += delta
	var bob := sin(age * 4.5)
	sprite.position.y = -4.0 + bob * 1.6
	sprite.frame = int(age * SPIN_FPS) % SPIN_FRAMES
	var shadow_scale := 0.85 - bob * 0.14
	shadow.scale = Vector2(shadow_scale, shadow_scale)
	if age >= BLINK_AFTER:
		var vis := fmod(age * 8.0, 1.0) < 0.6
		sprite.visible = vis
		shadow.visible = vis
	if age >= LIFETIME:
		queue_free()
		return
	if age >= PICKUP_DELAY:
		for body in get_overlapping_bodies():
			_on_body_entered(body)


func _on_body_entered(body: Node) -> void:
	if is_queued_for_deletion() or age < PICKUP_DELAY or not body.has_method("collect_coin"):
		return
	body.collect_coin(1)
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = PICKUP_SOUND
	sfx.pitch_scale = 1.85
	sfx.global_position = global_position
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	parent.add_child(sfx)
	sfx.finished.connect(sfx.queue_free, CONNECT_ONE_SHOT)
	sfx.play()
	queue_free()
