class_name DungeonDoor
extends Node2D
## A doorway in Rootstone Hollow: open passage, sliding stone door, iron bars,
## the Stone-gem root door, or the southern exit back to Stone Grove.

signal entered(door: DungeonDoor)
signal bumped_locked(text: String)

enum Kind { OPEN, STONE, BARS, ROOT_DOOR, EXIT }

const REACH := 22.0

var side: StringName = &"north"
var kind: Kind = Kind.OPEN
var target_room := ""
var target_side: StringName = &"south"
var is_open := true
var glowing := false
## How far open the door looks, from 0 (shut) to 1 (open). It only sits between the two
## while open_slowly() plays, so the player can watch the door open.
var open_t := 1.0
var locked_note := ""
var _open_tween: Tween
var _triggered := false
var _grace := 0.28

var seal_body: StaticBody2D
var seal_shape: CollisionShape2D
var trigger_area: Area2D
var trigger_shape: CollisionShape2D


func setup(p_side: StringName, p_kind: Kind, p_target_room: String, p_target_side: StringName,
		p_open := true, p_locked_note := "") -> void:
	side = p_side
	kind = p_kind
	target_room = p_target_room
	target_side = p_target_side
	is_open = p_open
	locked_note = p_locked_note


func _ready() -> void:
	add_to_group(&"dungeon_doors")
	if locked_note != "":
		add_to_group(&"interactables")
	var horiz := side in [&"north", &"south"]
	var box_size := Vector2(22, 12) if horiz else Vector2(12, 22)

	seal_body = StaticBody2D.new()
	seal_body.name = "Seal"
	seal_body.collision_layer = 1
	seal_body.collision_mask = 0
	seal_shape = CollisionShape2D.new()
	var srect := RectangleShape2D.new()
	srect.size = box_size
	seal_shape.shape = srect
	seal_body.add_child(seal_shape)
	add_child(seal_body)

	# Outer backstop behind the doorway trigger so a hero can never walk past the room edge during grace
	var backstop := StaticBody2D.new()
	backstop.name = "Backstop"
	backstop.collision_layer = 1
	backstop.collision_mask = 0
	var bshape := CollisionShape2D.new()
	var brect := RectangleShape2D.new()
	brect.size = Vector2(24, 6) if horiz else Vector2(6, 24)
	bshape.shape = brect
	var out_dir := Vector2.UP if side == &"north" else (Vector2.DOWN if side == &"south" else (Vector2.LEFT if side == &"west" else Vector2.RIGHT))
	bshape.position = out_dir * 9.0
	backstop.add_child(bshape)
	add_child(backstop)

	trigger_area = Area2D.new()
	trigger_area.name = "Trigger"
	trigger_area.collision_layer = 0
	trigger_area.collision_mask = 2
	trigger_area.monitorable = false
	trigger_shape = CollisionShape2D.new()
	var trect := RectangleShape2D.new()
	trect.size = Vector2(18, 12) if horiz else Vector2(12, 18)
	trigger_shape.shape = trect
	trigger_area.add_child(trigger_shape)
	trigger_area.body_entered.connect(_on_trigger_body_entered)
	add_child(trigger_area)

	_apply_state()


func _physics_process(delta: float) -> void:
	if _grace > 0.0:
		_grace = maxf(0.0, _grace - delta)
	if _grace <= 0.0 and is_open and not _triggered and is_instance_valid(trigger_area) and trigger_area.monitoring:
		for body in trigger_area.get_overlapping_bodies():
			_on_trigger_body_entered(body)
			if _triggered:
				break


func set_open(open: bool, play_sfx := false) -> void:
	if is_open == open:
		_apply_state()
		return
	is_open = open
	_apply_state()
	if play_sfx:
		DungeonSfx.play(self, &"stone_grind", 0.0, 0.04)


## Opens the door with a short animation instead of all at once: the bars or the roots
## sink into the floor while the stone grinds. The passage is open as soon as it starts.
func open_slowly(duration := 1.0) -> void:
	if _open_tween:
		_open_tween.kill()
	var was_open := is_open
	is_open = true
	_apply_state()
	if was_open:
		return
	open_t = 0.0
	DungeonSfx.play(self, &"stone_grind", 0.0, 0.04)
	_open_tween = create_tween()
	_open_tween.tween_method(_set_open_t, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func is_opening() -> bool:
	return is_open and open_t < 1.0


func _set_open_t(t: float) -> void:
	open_t = t
	queue_redraw()


func set_glowing(on: bool) -> void:
	glowing = on
	queue_redraw()


func _apply_state() -> void:
	if not (_open_tween and _open_tween.is_running()):
		open_t = 1.0 if is_open else 0.0
	if is_instance_valid(seal_shape):
		seal_shape.set_deferred("disabled", is_open)
	if is_instance_valid(trigger_area):
		trigger_area.set_deferred("monitoring", is_open)
	queue_redraw()


func can_open_from(at: Vector2) -> bool:
	return not is_open and locked_note != "" and global_position.distance_to(at) <= REACH


func try_open() -> void:
	if not is_open and locked_note != "":
		bumped_locked.emit(locked_note)


func _on_trigger_body_entered(body: Node2D) -> void:
	if _triggered or not is_open or _grace > 0.0:
		return
	if not body.is_in_group(&"heroes") or body.name == "Friend":
		return
	_triggered = true
	entered.emit(self)


func _draw() -> void:
	var horiz := side in [&"north", &"south"]
	var w := 24.0 if horiz else 14.0
	var h := 14.0 if horiz else 24.0
	var frame := Rect2(-w * 0.5, -h * 0.5, w, h)
	# Outer stone lintel
	draw_rect(frame, Color(0.32, 0.35, 0.31))
	var inner := frame.grow(-2.5)
	if is_open:
		var floor_col := Color(0.14, 0.22, 0.16) if kind == Kind.EXIT else Color(0.10, 0.12, 0.11)
		if glowing:
			floor_col = Color(0.28, 0.42, 0.22)
		draw_rect(inner, floor_col)
		if kind == Kind.EXIT:
			# Daylight spilling from Stone Grove
			draw_rect(inner.grow(-2.0), Color(0.45, 0.65, 0.36, 0.5))
		elif glowing:
			draw_rect(inner.grow(-2.0), Color(0.95, 0.78, 0.34, 0.55))
		if open_t >= 1.0:
			return
		# Still opening: the barrier shrinks into the floor toward the room's wall.
		var left := 1.0 - open_t
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, left) if horiz else Vector2(left, 1.0))
	_draw_barrier(inner, horiz)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_barrier(inner: Rect2, horiz: bool) -> void:
	match kind:
		Kind.STONE:
			draw_rect(inner, Color(0.45, 0.48, 0.43))
			draw_rect(inner.grow(-2.0), Color(0.36, 0.39, 0.35))
		Kind.BARS:
			draw_rect(inner, Color(0.08, 0.10, 0.09))
			var bar_col := Color(0.62, 0.65, 0.68)
			if horiz:
				for i in 4:
					var bx := inner.position.x + 2.5 + i * (inner.size.x - 5.0) / 3.0
					draw_line(Vector2(bx, inner.position.y), Vector2(bx, inner.end.y), bar_col, 2.0)
			else:
				for i in 4:
					var by := inner.position.y + 2.5 + i * (inner.size.y - 5.0) / 3.0
					draw_line(Vector2(inner.position.x, by), Vector2(inner.end.x, by), bar_col, 2.0)
		Kind.ROOT_DOOR:
			draw_rect(inner, Color(0.26, 0.22, 0.16))
			draw_line(inner.position, inner.end, Color(0.42, 0.30, 0.16), 2.5)
			draw_line(Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), Color(0.32, 0.48, 0.24), 2.0)
			# Stone gem symbol (K2)
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -4), Vector2(4, 0), Vector2(0, 4), Vector2(-4, 0),
			]), Color(0.95, 0.74, 0.30) if glowing else Color(0.62, 0.58, 0.46))
		_:
			draw_rect(inner, Color(0.4, 0.4, 0.4))
