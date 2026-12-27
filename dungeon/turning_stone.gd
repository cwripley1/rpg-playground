class_name TurningStone
extends StaticBody2D
## B6 Rotating Object for Room 7 (Turning Stones).
## Each sword hit rotates the standing stone 90 degrees clockwise (0=N, 1=E, 2=S, 3=W).
## When facing East (toward the bars and Room 1's root door), its carved face glows.

signal turned(dir: int)

const DIRS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

var facing_dir := 0             # 0=North, 1=East, 2=South, 3=West
var target_dir := 1             # East ("the heart of the roots")
var sword_reach := 21.0
var visual_angle := 0.0


func setup(initial_dir: int, p_target_dir := 1) -> void:
	facing_dir = posmod(initial_dir, 4)
	target_dir = posmod(p_target_dir, 4)
	visual_angle = facing_dir * PI * 0.5


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"sword_targets")
	add_to_group(&"turning_stones")
	add_to_group(Coop.SHARED_GROUP)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 14)
	shape.shape = rect
	add_child(shape)
	queue_redraw()


func is_aligned() -> bool:
	return facing_dir == target_dir


func struck_by_sword(_from: Vector2) -> void:
	Coop.shared(self, &"rotate_quarter")


func rotate_quarter() -> void:
	facing_dir = (facing_dir + 1) % 4
	DungeonSfx.play(self, &"stone_grind", 0.0, 0.05)
	if is_aligned():
		DungeonSfx.play(self, &"crystal_ping", -3.0, 0.03)
	turned.emit(facing_dir)
	queue_redraw()


func _process(delta: float) -> void:
	var target_ang := facing_dir * PI * 0.5
	var diff := wrapf(target_ang - visual_angle, -PI, PI)
	if absf(diff) > 0.01:
		visual_angle += diff * minf(1.0, delta * 12.0)
		queue_redraw()


func _draw() -> void:
	var lit := is_aligned()
	# Base plinth
	draw_circle(Vector2(0, 1), 8.0, Color(0.30, 0.34, 0.30))
	# Stone monolith body
	draw_rect(Rect2(-6.5, -7.5, 13, 14), Color(0.50, 0.54, 0.48) if not lit else Color(0.58, 0.70, 0.52))
	draw_rect(Rect2(-5.5, -6.5, 11, 6), Color(0.32, 0.58, 0.30))
	# Carved Stone-gem symbol pointing in facing_dir
	var dir_vec: Vector2 = Vector2(sin(visual_angle), -cos(visual_angle))
	var tip := dir_vec * 6.5
	var perp := Vector2(-dir_vec.y, dir_vec.x) * 3.2
	var gem_col := Color(0.98, 0.80, 0.30) if lit else Color(0.76, 0.74, 0.64)
	draw_colored_polygon(PackedVector2Array([
		tip, dir_vec * 1.0 + perp, -dir_vec * 2.0, dir_vec * 1.0 - perp,
	]), gem_col)
