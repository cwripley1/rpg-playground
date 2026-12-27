class_name FloorPlate
extends Node2D
## A1 Held Plate and A2 Latching Plate.
## Held: stays pressed while weighed down by a hero, a push stone, or a guard.
## Latching: stays pressed once stepped on; can start hidden under a cuttable shrub
## with a telltale stone border peeking out (K4 fair clue).

signal state_changed(pressed: bool)

const DETECT_RADIUS := 11.5

var latching := false
var pressed := false
var covered_by: Node = null     # optional shrub covering a hidden latching plate


func setup(p_latching := false, p_initial_pressed := false) -> void:
	latching = p_latching
	pressed = p_initial_pressed


func _ready() -> void:
	add_to_group(&"floor_plates")
	add_to_group(Coop.SHARED_GROUP)
	z_index = -1
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if latching and pressed:
		return
	if is_instance_valid(covered_by) and not covered_by.is_queued_for_deletion():
		return
	var weighed := _is_weighed_down()
	if latching:
		if weighed:
			Coop.shared(self, &"latch")
	else:
		if weighed != pressed:
			pressed = weighed
			DungeonSfx.play(self, &"stone_grind", -3.0, 0.06)
			queue_redraw()
			state_changed.emit(pressed)


func latch() -> void:
	if pressed:
		return
	pressed = true
	DungeonSfx.play(self, &"stone_grind", -1.0, 0.04)
	DungeonSfx.play(self, &"puzzle_chime", 0.0, 0.0)
	queue_redraw()
	state_changed.emit(true)


func _is_weighed_down() -> bool:
	for group_name in [&"heroes", &"push_stones", &"guards"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(node) or not node is Node2D or not node.is_inside_tree():
				continue
			if node.has_method("is_falling") and node.is_falling():
				continue
			if node.global_position.distance_to(global_position) <= DETECT_RADIUS:
				return true
	return false


func _draw() -> void:
	# Distinctive stone border (K4 clue: visible even under a shrub)
	draw_rect(Rect2(-8, -8, 16, 16), Color(0.56, 0.58, 0.50))
	draw_rect(Rect2(-7, -7, 14, 14), Color(0.28, 0.30, 0.27))
	var inset := 2.0 if pressed else 0.0
	var pad_col := Color(0.86, 0.72, 0.30) if pressed else Color(0.46, 0.52, 0.44)
	draw_rect(Rect2(-5.5 + inset * 0.3, -5.5 + inset * 0.3, 11.0 - inset * 0.6, 11.0 - inset * 0.6), pad_col)
	if latching:
		# Subtle inner ring distinguishes latching plates
		draw_rect(Rect2(-2.5, -2.5, 5, 5), Color(0.98, 0.88, 0.52) if pressed else Color(0.34, 0.40, 0.32))
