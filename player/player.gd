extends CharacterBody2D
## The hero. Reads the move actions, walks, and animates.

signal health_changed(health: int)
signal items_changed            # something was picked up, or the active item changed

const FACING_VECTORS := [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]
const BOMB := preload("res://items/bomb.tscn")
const SWING_FRAMES := 6         # columns in hero_slash.png
const SWING_FPS := 18.0

@export var speed := 80.0       # pixels per second
@export var max_health := 3
## What the hero carries at the start of a new game. The chests hand out the rest.
@export var start_items: Array[StringName] = []

var health := max_health
var facing := 2                 # which way the sword and items go: 0 up, 1 left, 2 down, 3 right
## The sprite sheet row: the four above, then 4 up-left, 5 up-right, 6 down-left,
## 7 down-right.
var view_row := 2
var walk_time := 0.0
## What the hero carries lives in Progress, so it is saved and lasts through Play again.
var owned: Array[StringName]:
	get: return Progress.items
var active_item: StringName:       # the wheel item the item button uses
	get: return Progress.active_item
var jump_time := -1.0           # seconds into a jump, or -1 when on the ground
var swing_time := -1.0          # seconds into a sword swing, or -1

@onready var sprite: Sprite2D = $Sprite
@onready var safe_timer: Timer = $SafeTimer
@onready var slash: Sprite2D = $Slash
@onready var sprite_y := sprite.position.y


func _ready() -> void:
	Progress.changed.connect(items_changed.emit)
	for id in start_items:
		give_item(id)


func _exit_tree() -> void:
	Progress.changed.disconnect(items_changed.emit)


func _physics_process(delta: float) -> void:
	# The keyboard and the on-screen stick both press these same four actions.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if is_swinging():
		direction = Vector2.ZERO    # stand still while the sword swings
	velocity = direction * speed
	# Holes only stop us on the ground, and deep water only until we have the flippers.
	set_collision_mask_value(3, not is_jumping())
	set_collision_mask_value(4, not has_item(&"flippers"))
	move_and_slide()            # moves us, and slides along walls
	animate(direction, delta)
	# The keyboard and the on-screen buttons both press these actions too.
	if Input.is_action_just_pressed("attack"):
		swing_sword()
	if Input.is_action_just_pressed("use_item"):
		use_item()
	if Input.is_action_just_pressed("interact"):
		var chest := chest_in_reach()
		if chest:
			chest.try_open()
	update_jump(delta)
	update_swing(delta)


## Chests call this. The first wheel item picked up becomes the active one.
func give_item(id: StringName) -> void:
	Progress.give_item(id)


func has_item(id: StringName) -> bool:
	return Progress.has_item(id)


func choose_item(id: StringName) -> void:
	Progress.choose_item(id)


## A closed chest close enough to open with the action button, or null.
func chest_in_reach() -> Node:
	for chest in get_tree().get_nodes_in_group("chests"):
		if chest.can_open_from(global_position):
			return chest
	return null


func swing_sword() -> void:
	if not has_item(Items.SWORD) or swing_time >= 0.0:
		return
	swing_time = 0.0
	var forward: Vector2 = FACING_VECTORS[facing]
	# The slash sheet has the hero swinging the sword in each direction, so swap
	# the walking picture for it until the swing ends.
	sprite.hide()
	slash.frame_coords = Vector2i(0, view_row)
	slash.show()
	play_sound($Grunt)
	play_sound($Swish)
	# Anything in the "cuttable" group that the blade reaches gets cut(), like a shrub.
	for node in get_tree().get_nodes_in_group("cuttable"):
		if node is Node2D and node.global_position.distance_to(global_position + forward * 12) <= 14:
			node.cut()


func use_item() -> void:
	match active_item:
		&"boots":
			if jump_time < 0.0:
				jump_time = 0.0
		&"bombs":
			var bomb := BOMB.instantiate()
			bomb.position = position + FACING_VECTORS[facing] * 8
			get_parent().add_child(bomb)
		_:
			pass                # flippers work by themselves in deep water, so there's nothing to press


func is_jumping() -> bool:
	return jump_time >= 0.0


func update_jump(delta: float) -> void:
	if jump_time < 0.0:
		return
	jump_time += delta
	const LENGTH := 0.4         # seconds in the air
	if jump_time >= LENGTH and over_hole():
		jump_time = LENGTH          # still over a hole, so keep going until we're past it
	elif jump_time >= LENGTH:
		jump_time = -1.0
		sprite.position.y = sprite_y
	else:
		sprite.position.y = sprite_y - sin(jump_time / LENGTH * PI) * 10
	slash.position.y = sprite.position.y


## True while any part of us is above a hole.
func over_hole() -> bool:
	for hole in get_tree().get_nodes_in_group("holes"):
		var gap: Vector2 = (hole.global_position - global_position).abs()
		if gap.x < 8 + 5 and gap.y < 8 + 5:     # half a tile, plus our radius
			return true
	return false


func update_swing(delta: float) -> void:
	if swing_time < 0.0:
		return
	swing_time += delta
	var frame := int(swing_time * SWING_FPS)
	if frame >= SWING_FRAMES:
		swing_time = -1.0
		slash.hide()
		sprite.show()
	else:
		slash.frame_coords = Vector2i(frame, view_row)


func is_swinging() -> bool:
	return swing_time >= 0.0


## Plays a sound a little higher or lower each time, so it doesn't sound canned.
func play_sound(player: AudioStreamPlayer2D) -> void:
	player.pitch_scale = randf_range(0.9, 1.1)
	player.play()


func animate(direction: Vector2, delta: float) -> void:
	if direction == Vector2.ZERO:
		walk_time = 0.0
	else:
		walk_time += delta
		facing = pick_facing(direction)
		view_row = pick_view(direction)
	# Each row is one direction. Column 0 is standing still, and columns 1 to 8
	# are the walk cycle, shown at 12 frames per second.
	var step := 0 if direction == Vector2.ZERO else 1 + int(walk_time * 12) % 8
	sprite.frame_coords = Vector2i(step, view_row)


## The art has four directions, so a diagonal shows one of its two. Keep the one we
## already face until the other clearly leads, so a stick held near 45 degrees
## doesn't flicker the hero between two rows.
func pick_facing(direction: Vector2) -> int:
	var horizontal := 1 if direction.x < 0 else 3
	var vertical := 0 if direction.y < 0 else 2
	var ax := absf(direction.x)
	var ay := absf(direction.y)
	if facing == horizontal and ax > 0.0 and ax * 1.5 >= ay:
		return facing
	if facing == vertical and ay > 0.0 and ay * 1.5 >= ax:
		return facing
	return horizontal if ax > ay else vertical


const VIEW_ANGLES := [-90.0, 180.0, 90.0, 0.0, -135.0, -45.0, 135.0, 45.0]  # per sheet row
const VIEW_BY_SECTOR := [3, 7, 2, 6, 1, 4, 0, 5]   # 45 degree sectors from right, clockwise


## Picks one of the eight sheet rows for the way we walk. Stays on the current row
## until the stick is 30 degrees off it, so it doesn't flicker on a boundary.
func pick_view(direction: Vector2) -> int:
	var angle := rad_to_deg(direction.angle())
	if absf(angle_difference(deg_to_rad(angle), deg_to_rad(VIEW_ANGLES[view_row]))) <= deg_to_rad(30.0):
		return view_row
	return VIEW_BY_SECTOR[posmod(roundi(angle / 45.0), 8)]


## Enemies call this when they touch us.
func hurt() -> void:
	if not safe_timer.is_stopped():
		return                  # hit a moment ago, so we are safe for now
	health -= 1
	health_changed.emit(health)
	safe_timer.start()
	modulate.a = 0.4            # see-through while safe


func _on_safe_timer_timeout() -> void:
	modulate.a = 1.0
