extends Control
## Makes the touch stick easier to catch. A thumb that lands inside this area but
## just outside the drawn stick is moved onto the stick's edge before the stick sees
## it, so the stick grabs it and points toward the thumb. The stick looks the same.

@export var stick: VirtualJoystick


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch and event.pressed) or not stick.is_visible_in_tree():
		return
	var to_canvas := stick.get_global_transform_with_canvas().affine_inverse()
	var local: Vector2 = to_canvas * event.position              # in the stick's own pixels
	var reach := Rect2(position - stick.position, size)            # this area, in the stick's pixels
	if not reach.has_point(local):
		return
	var center := stick.size / 2
	var radius := stick.joystick_size / 2 * 0.9
	if local.distance_to(center) > radius:
		var on_edge := center + (local - center).limit_length(radius)
		event.position = stick.get_global_transform_with_canvas() * on_edge
