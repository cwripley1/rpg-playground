extends Area2D
## The Mossgate at the back of Stone Grove: a mossy stone door sealed by roots until
## all five of Stone Grove's journal pages are found. Once open, walking into it (or
## pressing the action button) enters Dungeon 1: Rootstone Hollow.

signal needs_pages(text: String)

const DUNGEON_SCENE := "res://dungeon/rootstone_hollow.tscn"
const REACH := 24.0

var is_open := false
var _entering := false
var _entry_grace := 0.35        # brief pause after spawning in front of the door so we don't re-enter immediately

@onready var seal_shape: CollisionShape2D = $Seal/Shape


func _ready() -> void:
	add_to_group(&"interactables")
	add_to_group(&"mossgate")
	body_entered.connect(_on_body_entered)
	_apply_state()


func _physics_process(delta: float) -> void:
	if _entry_grace > 0.0:
		_entry_grace = maxf(0.0, _entry_grace - delta)
	if _entry_grace <= 0.0 and is_open and not _entering:
		for body in get_overlapping_bodies():
			_on_body_entered(body)
			if _entering:
				break


func set_open(open: bool, play_sfx := true) -> void:
	if is_open == open:
		_apply_state()
		return
	is_open = open
	_apply_state()
	if is_open and play_sfx:
		DungeonSfx.play(self, &"stone_grind", 1.0, 0.03)
		DungeonSfx.play(self, &"puzzle_chime", 1.0, 0.0)


func _apply_state() -> void:
	if is_instance_valid(seal_shape):
		seal_shape.set_deferred("disabled", is_open)
	queue_redraw()


func can_open_from(at: Vector2) -> bool:
	return global_position.distance_to(at) <= REACH


func try_open() -> void:
	if is_open:
		enter_dungeon()
	else:
		var found := Progress.books_found_in(&"StoneGrove")
		needs_pages.emit("Sealed by roots. Find Stone Grove's 5 pages (%d of 5)." % found)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group(&"heroes") or body.name == "Friend":
		return
	if _entry_grace > 0.0:
		return
	if is_open:
		enter_dungeon()
	else:
		var found := Progress.books_found_in(&"StoneGrove")
		needs_pages.emit("Sealed by roots. Find Stone Grove's 5 pages (%d of 5)." % found)


func enter_dungeon() -> void:
	if _entering or not is_open:
		return
	_entering = true
	DungeonSfx.play(self, &"stone_grind", 0.0, 0.03)
	Coop.change_scene_together(DUNGEON_SCENE, &"")


func _draw() -> void:
	# Carved mossy stone archway
	var stone := Color(0.46, 0.49, 0.45)
	var stone_dark := Color(0.30, 0.33, 0.30)
	var moss := Color(0.28, 0.56, 0.28)
	draw_rect(Rect2(-11, -11, 22, 18), stone_dark)
	draw_rect(Rect2(-10, -10, 20, 16), stone)
	# Moss cap along the lintel
	draw_rect(Rect2(-10, -11, 20, 4), moss)
	# Stone gem symbol on keystone
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -10), Vector2(3, -7), Vector2(0, -4), Vector2(-3, -7),
	]), Color(0.95, 0.72, 0.28) if is_open else Color(0.55, 0.54, 0.46))
	# Inner doorway opening
	if is_open:
		draw_rect(Rect2(-6, -3, 12, 10), Color(0.06, 0.09, 0.07))
		draw_rect(Rect2(-4, -1, 8, 8), Color(0.18, 0.32, 0.20, 0.55))
	else:
		draw_rect(Rect2(-6, -3, 12, 10), Color(0.24, 0.26, 0.23))
		# Tangled sealing roots
		var root_col := Color(0.36, 0.25, 0.14)
		draw_line(Vector2(-7, -2), Vector2(7, 5), root_col, 2.2)
		draw_line(Vector2(7, -2), Vector2(-7, 6), root_col, 2.2)
		draw_line(Vector2(-6, 2), Vector2(6, 1), Color(0.28, 0.44, 0.22), 1.6)
