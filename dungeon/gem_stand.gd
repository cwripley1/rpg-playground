class_name RootGemStand
extends StaticBody2D
## A10 Placed-Item Stand for Room 9 (Heart of the Roots): holds the Stone gem until
## the hero takes it with the action button (E / green A button).

signal gem_taken(note: String)

const REACH := 22.0
const RISE := 18.0
const FANFARE := preload("res://art/sfx/chest_fanfare.wav")
const GEM_TEX := preload("res://art/ui/gem_stone.png")

var is_taken := false
var fanfare: AudioStreamPlayer2D
var reward: Sprite2D
var _bob := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"interactables")
	add_to_group(&"root_gem_stands")
	add_to_group(Coop.SHARED_GROUP)
	is_taken = Progress.has_dungeon(&"rsh_gem_taken") or Progress.has_gem(&"stone")

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 12)
	shape.shape = rect
	add_child(shape)

	fanfare = AudioStreamPlayer2D.new()
	fanfare.name = "Fanfare"
	fanfare.stream = FANFARE
	fanfare.volume_db = 2.0
	add_child(fanfare)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_taken:
		_bob += delta
		queue_redraw()


func can_open_from(at: Vector2) -> bool:
	return not is_taken and global_position.distance_to(at) <= REACH


func try_open() -> void:
	if not is_taken:
		Coop.shared(self, &"take")


func take() -> void:
	if is_taken:
		return
	is_taken = true
	Progress.set_dungeon(&"rsh_gem_taken")
	Progress.give_gem(&"stone")
	queue_redraw()
	_show_reward()
	gem_taken.emit("You found the Stone gem!")


func _show_reward() -> void:
	reward = Sprite2D.new()
	reward.name = "Reward"
	reward.texture = GEM_TEX
	reward.position = Vector2(0, -6)
	reward.z_index = 10
	add_child(reward)
	fanfare.play()
	var tween := create_tween()
	tween.tween_property(reward, "position:y", -6.0 - RISE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.6)
	tween.tween_property(reward, "modulate:a", 0.0, 0.5)
	tween.tween_callback(reward.queue_free)


func _draw() -> void:
	# Intertwined root pedestal
	draw_circle(Vector2(0, 2), 9.0, Color(0.32, 0.24, 0.14))
	draw_circle(Vector2(0, 0), 7.0, Color(0.46, 0.35, 0.20))
	draw_circle(Vector2(0, -1), 5.0, Color(0.28, 0.52, 0.26))
	if not is_taken:
		var y := -8.0 + sin(_bob * 3.0) * 1.5
		draw_circle(Vector2(0, y), 6.0, Color(1.0, 0.78, 0.30, 0.32))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, y - 5), Vector2(4.5, y), Vector2(0, y + 5), Vector2(-4.5, y),
		]), Color(1.0, 0.72, 0.26))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, y - 3), Vector2(2.2, y), Vector2(0, y + 3), Vector2(-2.2, y),
		]), Color(1.0, 0.94, 0.68))
