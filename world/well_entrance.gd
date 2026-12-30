class_name WellEntrance
extends Node2D
## The old stone well in Stone Grove. Standing beside it and pressing the action button
## (E / green A button) climbs down inside the well where one of Maren's two Stone Grove
## journal pages is guarded by an enemy.

const WELL_SCENE := "res://dungeon/stone_grove_well.tscn"
const INTERACT_RANGE := 32.0
const BODY_RADIUS := 10.0

var _entering := false


func _ready() -> void:
	add_to_group(&"interactables")
	var body := StaticBody2D.new()
	body.name = "Rim"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	cs.shape = circle
	body.add_child(cs)
	add_child(body)
	queue_redraw()


func _draw() -> void:
	# Shadow
	draw_circle(Vector2(0, 2), 13.0, Color(0.06, 0.09, 0.06, 0.45))
	# Stone well rim
	draw_circle(Vector2.ZERO, 12.0, Color(0.42, 0.44, 0.40))
	draw_circle(Vector2.ZERO, 10.0, Color(0.56, 0.58, 0.52))
	# Dark shaft inside
	draw_circle(Vector2(0, 0.5), 7.2, Color(0.05, 0.07, 0.10))
	# Subtle water glint
	draw_arc(Vector2(0, 1.5), 4.0, 0.4, 2.2, 12, Color(0.26, 0.58, 0.72, 0.55), 1.2)
	# Timber roof posts & crossbeam
	draw_rect(Rect2(-12, -16, 3, 16), Color(0.42, 0.27, 0.14))
	draw_rect(Rect2(9, -16, 3, 16), Color(0.42, 0.27, 0.14))
	draw_rect(Rect2(-13, -18, 26, 4), Color(0.52, 0.34, 0.18))
	# Rope down into shaft
	draw_line(Vector2(0, -14), Vector2(0, 1), Color(0.76, 0.64, 0.40), 1.2)
	# Hint dot if well book is still uncollected
	if not Progress.has_book(&"StoneGrove/WellBook"):
		draw_circle(Vector2(0, -1), 2.2, Color(0.95, 0.82, 0.36, 0.85))


func can_open_from(at: Vector2) -> bool:
	return not _entering and global_position.distance_to(at) <= INTERACT_RANGE


func try_open() -> void:
	interact()


func interact() -> void:
	if _entering:
		return
	_entering = true
	Progress.spawn_at = &"grove_well"
	get_tree().change_scene_to_file(WELL_SCENE)
