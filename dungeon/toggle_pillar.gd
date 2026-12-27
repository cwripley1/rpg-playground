class_name TogglePillar
extends StaticBody2D
## Linked stone pillar for Room 5 (Crystal Pillars).
## group_state == 0: Moss pillar (raised in state 0, lowered in state 1).
## group_state == 1: Root pillar (raised in state 1, lowered in state 0).

var group_state := 0            # 0 = moss up, 1 = root up
var raised := true
var height_t := 1.0             # 0 lowered .. 1 raised, animated smoothly for 2D & 3D
var shape: CollisionShape2D


func setup(p_group_state: int, initial_room_state := 0) -> void:
	group_state = p_group_state
	raised = (initial_room_state == group_state)
	height_t = 1.0 if raised else 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"toggle_pillars")
	shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(15, 15)
	shape.shape = rect
	add_child(shape)
	shape.disabled = not raised
	queue_redraw()


func set_room_state(room_state: int) -> void:
	var want := (room_state == group_state)
	if want == raised:
		return
	raised = want
	if raised:
		_nudge_overlapping_heroes()
	if is_instance_valid(shape):
		shape.set_deferred("disabled", not raised)
	queue_redraw()


func _nudge_overlapping_heroes() -> void:
	for hero in get_tree().get_nodes_in_group(&"heroes"):
		if not is_instance_valid(hero) or hero.name == "Friend":
			continue
		var gap: Vector2 = hero.global_position - global_position
		if absf(gap.x) < 11.0 and absf(gap.y) < 11.0:
			var push := Vector2(0, 14) if gap.y >= 0 else Vector2(0, -14)
			if absf(gap.x) > absf(gap.y):
				push = Vector2(14, 0) if gap.x >= 0 else Vector2(-14, 0)
			hero.global_position += push


func _process(delta: float) -> void:
	var target := 1.0 if raised else 0.0
	if not is_equal_approx(height_t, target):
		height_t = move_toward(height_t, target, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	var rim := Color(0.24, 0.42, 0.24) if group_state == 0 else Color(0.46, 0.30, 0.16)
	# Recessed floor socket
	draw_rect(Rect2(-7.5, -7.5, 15, 15), rim.darkened(0.45))
	if height_t > 0.05:
		var lift := height_t * 5.0
		var body_col := Color(0.40, 0.56, 0.38) if group_state == 0 else Color(0.56, 0.38, 0.24)
		var top_col := Color(0.42, 0.78, 0.42) if group_state == 0 else Color(0.86, 0.56, 0.26)
		draw_rect(Rect2(-6.5, -6.5 - lift, 13, 13 + lift), body_col)
		draw_rect(Rect2(-6.5, -6.5 - lift, 13, 8), top_col)
		# Crisp rune mark on top
		draw_rect(Rect2(-2, -4 - lift, 4, 3), top_col.lightened(0.35))
	else:
		draw_rect(Rect2(-5.5, -5.5, 11, 11), rim.darkened(0.15))
