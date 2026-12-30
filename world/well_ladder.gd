extends Node2D
## Wooden ladder inside the Stone Grove Well. Interact (E / green A button) to climb back out.

signal climbed

const INTERACT_RANGE := 26.0


func _ready() -> void:
	add_to_group(&"interactables")
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-5, -14, 2, 18), Color(0.56, 0.36, 0.18))
	draw_rect(Rect2(3, -14, 2, 18), Color(0.56, 0.36, 0.18))
	for i in 4:
		draw_rect(Rect2(-4, -12 + i * 4, 8, 2), Color(0.68, 0.46, 0.24))


func can_open_from(at: Vector2) -> bool:
	return global_position.distance_to(at) <= INTERACT_RANGE


func try_open() -> void:
	interact()


func interact() -> void:
	climbed.emit()
