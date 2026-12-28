class_name RootCrystal
extends StaticBody2D
## A4 Two-State Toggle Switch (crystal) for Room 5 (Crystal Pillars).
## Hitting it with the sword flips the room between state 0 ("moss up") and state 1 ("root up").
## It is also one of Room 5's A7 sequence switches: `order_mark` dots on its socket say when
## to wake it (1, 2 or 3), and `lit` shows that it was woken in the right turn.

signal toggled

var state := 0
## Short enough that a crystal can't be hit across a raised pillar row.
var sword_reach := 15.0
var flash := 0.0
var order_mark := 0             # how many dots on the socket (its turn in the order), 0 for none
var lit := false                # woken in the right turn


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"sword_targets")
	add_to_group(&"root_crystals")
	add_to_group(Coop.SHARED_GROUP)
	var shape := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 6.5
	shape.shape = circ
	add_child(shape)
	queue_redraw()


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 3.0)
		queue_redraw()


func set_crystal_state(s: int) -> void:
	state = s
	queue_redraw()


func set_lit(on: bool) -> void:
	lit = on
	queue_redraw()


func struck_by_sword(_from: Vector2) -> void:
	Coop.shared(self, &"flip")


func flip() -> void:
	flash = 1.0
	DungeonSfx.play(self, &"crystal_ping", 0.0, 0.04)
	toggled.emit()
	queue_redraw()


func _draw() -> void:
	# Base socket, with a sky-blue halo once woken in the right turn
	if lit:
		draw_circle(Vector2(0, 2), 9.0, Color(0.55, 0.95, 1.0, 0.55))
	draw_circle(Vector2(0, 2), 7.0, Color(0.32, 0.34, 0.31))
	# Order dots along the front of the socket
	for i in order_mark:
		var x := (float(i) - (order_mark - 1) * 0.5) * 3.4
		draw_circle(Vector2(x, 7.0), 1.3, Color(0.55, 0.95, 1.0) if lit else Color(0.88, 0.90, 0.80))
	var base_col := Color(0.34, 0.88, 0.50) if state == 0 else Color(0.95, 0.62, 0.26)
	var col := base_col.lerp(Color.WHITE, flash * 0.75)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -9), Vector2(6, -1), Vector2(3, 5), Vector2(-3, 5), Vector2(-6, -1),
	]), col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -7), Vector2(3, -1), Vector2(0, 3), Vector2(-3, -1),
	]), col.lightened(0.35))
