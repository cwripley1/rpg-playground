class_name WarpPad
extends Area2D
## F7 Teleport Pad for Room 9 (Heart of the Roots).
## Lights up once the Stone gem is taken; stepping on it teleports the hero (and
## co-op friend together) back to the Life Tree glade beside Maren's statue.

signal warped

var active := false
var _warping := false
var _pulse := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	add_to_group(&"warp_pads")
	add_to_group(Coop.SHARED_GROUP)
	z_index = -1
	var shape := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 9.0
	shape.shape = circ
	add_child(shape)
	body_entered.connect(_on_body_entered)
	queue_redraw()


func set_active(on: bool) -> void:
	active = on
	queue_redraw()


func _process(delta: float) -> void:
	if active:
		_pulse += delta
		queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not active or _warping:
		return
	if not body.is_in_group(&"heroes") or body.name == "Friend":
		return
	Coop.shared(self, &"trigger_warp")


func trigger_warp() -> void:
	if _warping or not active:
		return
	_warping = true
	DungeonSfx.play(self, &"warp_chime", 1.0, 0.0)
	warped.emit()
	Coop.change_scene_together(Coop.MAIN_LEVEL, &"glade_statue")


func _draw() -> void:
	if not active:
		draw_circle(Vector2.ZERO, 9.0, Color(0.24, 0.28, 0.24, 0.45))
		draw_arc(Vector2.ZERO, 8.0, 0, TAU, 18, Color(0.36, 0.42, 0.34, 0.6), 1.5)
		return
	var glow := 0.72 + 0.28 * sin(_pulse * 4.0)
	draw_circle(Vector2.ZERO, 10.5, Color(0.42, 0.95, 0.52, 0.25 * glow))
	draw_arc(Vector2.ZERO, 9.5, 0, TAU, 24, Color(0.65, 1.0, 0.68, 0.9 * glow), 2.0)
	draw_arc(Vector2.ZERO, 5.5, 0, TAU, 18, Color(1.0, 0.90, 0.48, 0.95 * glow), 1.5)
	draw_circle(Vector2.ZERO, 2.5, Color(1.0, 0.98, 0.85, glow))
