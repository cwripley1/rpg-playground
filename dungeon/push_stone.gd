class_name PushStone
extends StaticBody2D
## B1 Push Block: a mossy standing stone that slides one tile (16 px) when a hero
## pushes against it, and resets to its starting spot when the hero leaves the room.

signal moved(new_position: Vector2)

const TILE := 16.0
const PUSH_HOLD := 0.14         # seconds pushing before the stone slides
const SLIDE_TIME := 0.20        # seconds to slide one tile

var start_pos := Vector2.ZERO
var bounds := Rect2(24, 24, 256, 128)   # walkable room interior bounds
var sliding := false
var _push_dir := Vector2.ZERO
var _push_time := 0.0
var _slide_tween: Tween


func _ready() -> void:
	start_pos = position
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"push_stones")
	add_to_group(Coop.FOLLOW_GROUP)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 14)
	shape.shape = rect
	add_child(shape)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Coop.follows_host() or sliding:
		return
	var pushed := _detect_push_direction()
	if pushed == Vector2.ZERO:
		_push_dir = Vector2.ZERO
		_push_time = 0.0
		return
	if pushed != _push_dir:
		_push_dir = pushed
		_push_time = 0.0
	_push_time += delta
	if _push_time >= PUSH_HOLD:
		_push_time = 0.0
		try_push(pushed)


func _detect_push_direction() -> Vector2:
	for hero in get_tree().get_nodes_in_group(&"heroes"):
		if not is_instance_valid(hero) or hero.name == "Friend":
			continue
		if hero.get("held") or (hero.has_method("is_swinging") and hero.is_swinging()):
			continue
		# Read intended movement direction (before move_and_slide zeroes velocity into solid walls).
		var input_dir: Vector2 = hero.move_input if "move_input" in hero else Vector2.ZERO
		if input_dir.length() < 0.25:
			continue
		var gap: Vector2 = position - hero.position
		if absf(gap.x) > absf(gap.y):
			var dx := signf(gap.x)
			if absf(gap.x) <= 15.0 and absf(gap.y) <= 9.0 and signf(input_dir.x) == dx and absf(input_dir.x) > absf(input_dir.y) * 0.5:
				return Vector2(dx, 0)
		else:
			var dy := signf(gap.y)
			if absf(gap.y) <= 15.0 and absf(gap.x) <= 9.0 and signf(input_dir.y) == dy and absf(input_dir.y) > absf(input_dir.x) * 0.5:
				return Vector2(0, dy)
	return Vector2.ZERO


func try_push(dir: Vector2) -> bool:
	if sliding:
		return false
	var step := Vector2(roundf(dir.x), roundf(dir.y)).normalized()
	if step == Vector2.ZERO:
		return false
	var dest := position + step * TILE
	if not bounds.has_point(dest):
		return false
	if not _is_spot_clear(dest):
		return false
	sliding = true
	DungeonSfx.play(self, &"stone_grind", 0.0, 0.05)
	if _slide_tween:
		_slide_tween.kill()
	_slide_tween = create_tween()
	_slide_tween.tween_property(self, "position", dest, SLIDE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_callback(_finish_slide)
	return true


func _finish_slide() -> void:
	sliding = false
	moved.emit(position)


func _is_spot_clear(at: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	query.position = get_parent().to_global(at) if get_parent() is Node2D else at
	query.collision_mask = 1 | 16     # walls and guards
	query.exclude = [get_rid()]
	var hits := space.intersect_point(query, 4)
	return hits.is_empty()


func reset_to_start() -> void:
	if _slide_tween:
		_slide_tween.kill()
	sliding = false
	_push_time = 0.0
	position = start_pos


func _draw() -> void:
	# Shadow
	draw_rect(Rect2(-7, -5, 14, 13), Color(0, 0, 0, 0.35))
	# Mossy stone block
	draw_rect(Rect2(-7, -7, 14, 14), Color(0.42, 0.46, 0.42))
	draw_rect(Rect2(-6, -6, 12, 12), Color(0.56, 0.60, 0.54))
	# Moss patches on top
	draw_rect(Rect2(-6, -6, 8, 4), Color(0.28, 0.56, 0.28))
	draw_rect(Rect2(1, -4, 5, 3), Color(0.32, 0.62, 0.30))
	# Carved spiral / push mark
	draw_rect(Rect2(-2, 0, 4, 4), Color(0.36, 0.40, 0.36))
