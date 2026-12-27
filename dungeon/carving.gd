class_name DungeonCarving
extends Node2D
## K1 Written Clue: Maren's carving on a dungeon wall or standing plaque.
## Walking up and pressing interact (E / green A button) reads the inscription.

signal read(lines: Array)

const REACH := 22.0

var lines: Array = []


func setup(p_lines: Array) -> void:
	lines = p_lines


func _ready() -> void:
	add_to_group(&"interactables")
	add_to_group(&"carvings")
	queue_redraw()


func can_open_from(at: Vector2) -> bool:
	return not lines.is_empty() and global_position.distance_to(at) <= REACH


func try_open() -> void:
	if not lines.is_empty():
		read.emit(lines)


func _draw() -> void:
	draw_rect(Rect2(-7, -6, 14, 12), Color(0.32, 0.36, 0.32))
	draw_rect(Rect2(-6, -5, 12, 10), Color(0.52, 0.56, 0.49))
	# Glowing rune lines
	for y in [-2, 0, 2]:
		draw_line(Vector2(-4, y), Vector2(4, y), Color(0.86, 0.96, 0.72), 1.2)
