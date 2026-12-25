extends CharacterBody3D
## The hero in the 2.5D hub test: a flat picture standing up in a 3D world. It uses the
## same sprite sheets, controls and items as the 2D hero (player/player.gd), so the HUD
## buttons work the same. One tile of the 2D map is one unit here.

signal health_changed(health: int)
signal items_changed

const FACING_VECTORS := [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]
const SWING_FRAMES := 6
const SWING_FPS := 18.0
const WALK_FPS := 15.0
const PIXEL := 1.0 / 32.0       # the 2D game draws the 64-pixel frames at half size on 16-pixel tiles
const JUMP_LENGTH := 0.4
const HOLES := 4                # physics layer 3, the same as the 2D game

@export var speed := 6.25       # tiles a second, as in the 2D game (100 pixels a second)

var health := 3
var max_health := 3
var facing := 2                 # sprite sheet row: 0 up, 1 left, 2 down, 3 right
var walk_time := 0.0
var jump_time := -1.0
var swing_time := -1.0
var active_item: StringName:
	get: return Progress.active_item

var sprite: Sprite3D
var slash: Sprite3D
var dust: CPUParticles3D
var art: Node3D                 # holds the pictures, leaning back toward the camera
var grunt: AudioStreamPlayer
var swish: AudioStreamPlayer


func _ready() -> void:
	add_to_group("heroes")
	collision_layer = 2
	collision_mask = 1 | HOLES
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.0
	shape.shape = capsule
	shape.position.y = 0.5
	add_child(shape)

	art = Node3D.new()
	art.rotation_degrees.x = -18.0          # leans back a little so he reads well from above
	add_child(art)
	sprite = make_sprite(load("res://art/hero_green_cloak.png"), 9, 4)
	slash = make_sprite(load("res://art/hero_slash.png"), 6, 4)
	slash.hide()

	# A soft dark spot under his feet, on top of the sun's shadow, so he sits on the ground.
	var blob := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.45)
	quad.orientation = PlaneMesh.FACE_Y
	blob.mesh = quad
	var blob_mat := StandardMaterial3D.new()
	blob_mat.albedo_texture = load("res://art/shadow.png")
	blob_mat.albedo_color = Color(0, 0, 0, 0.45)
	blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob.material_override = blob_mat
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.position.y = 0.02
	add_child(blob)

	dust = CPUParticles3D.new()
	dust.amount = 10
	dust.lifetime = 0.5
	dust.emitting = false
	dust.local_coords = false
	var puff := SphereMesh.new()
	puff.radius = 0.05
	puff.height = 0.1
	puff.radial_segments = 6
	puff.rings = 3
	var puff_mat := StandardMaterial3D.new()
	puff_mat.albedo_color = Color(0.86, 0.78, 0.62, 0.7)
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = puff_mat
	dust.mesh = puff
	dust.direction = Vector3.UP
	dust.spread = 60.0
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.7
	dust.gravity = Vector3(0, -0.6, 0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	dust.position.y = 0.05
	add_child(dust)

	grunt = AudioStreamPlayer.new()
	grunt.stream = load("res://art/sfx/grunt.wav")
	grunt.volume_db = -4.0
	add_child(grunt)
	swish = AudioStreamPlayer.new()
	swish.stream = load("res://art/sfx/swish.wav")
	swish.volume_db = -2.0
	add_child(swish)
	Progress.changed.connect(items_changed.emit)


func _exit_tree() -> void:
	Progress.changed.disconnect(items_changed.emit)


func make_sprite(texture: Texture2D, columns: int, rows: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = texture
	s.hframes = columns
	s.vframes = rows
	s.frame_coords = Vector2i(0, facing)
	s.pixel_size = PIXEL
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD   # crisp edges, and a shadow in his own shape
	s.shaded = false              # the pixel art keeps its own colors, as in the 2D game
	s.double_sided = true
	s.position.y = 0.875
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	art.add_child(s)
	return s


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if is_swinging():
		stick = Vector2.ZERO
	velocity = Vector3(stick.x, 0, stick.y) * speed
	set_collision_mask_value(3, not is_jumping())
	move_and_slide()
	position.y = 0.0
	animate(stick, delta)
	dust.emitting = stick.length() > 0.5 and not is_jumping()
	if Input.is_action_just_pressed("attack"):
		swing_sword()
	if Input.is_action_just_pressed("use_item"):
		use_item()
	update_jump(delta)
	update_swing(delta)


# --- The same items API as the 2D hero, which the HUD calls --------------------

func give_item(id: StringName) -> void:
	Progress.give_item(id)


func has_item(id: StringName) -> bool:
	return Progress.has_item(id)


func choose_item(id: StringName) -> void:
	Progress.choose_item(id)


func chest_in_reach() -> Node:
	return null                 # the test hub has no chests


func swing_sword() -> void:
	if not has_item(Items.SWORD) or swing_time >= 0.0:
		return
	swing_time = 0.0
	sprite.hide()
	slash.frame_coords = Vector2i(0, facing)
	slash.show()
	grunt.pitch_scale = randf_range(0.9, 1.1)
	grunt.play()
	swish.pitch_scale = randf_range(0.9, 1.1)
	swish.play()
	var reach: Vector3 = global_position + FACING_VECTORS[facing] * 0.75
	for node in get_tree().get_nodes_in_group("cuttable"):
		if node is Node3D and node.global_position.distance_to(reach) <= 0.9:
			node.cut()


func use_item() -> void:
	if active_item == &"boots" and jump_time < 0.0:
		jump_time = 0.0


func is_jumping() -> bool:
	return jump_time >= 0.0


func is_swinging() -> bool:
	return swing_time >= 0.0


func update_jump(delta: float) -> void:
	if jump_time < 0.0:
		return
	jump_time += delta
	if jump_time >= JUMP_LENGTH and over_hole():
		jump_time = JUMP_LENGTH
	elif jump_time >= JUMP_LENGTH:
		jump_time = -1.0
		art.position.y = 0.0
	else:
		art.position.y = sin(jump_time / JUMP_LENGTH * PI) * 0.65


func over_hole() -> bool:
	for hole in get_tree().get_nodes_in_group("holes"):
		var gap: Vector3 = (hole.global_position - global_position).abs()
		if gap.x < 0.5 + 0.3 and gap.z < 0.5 + 0.3:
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
		slash.frame_coords = Vector2i(frame, facing)


func animate(direction: Vector2, delta: float) -> void:
	if direction == Vector2.ZERO:
		walk_time = 0.0
	else:
		walk_time += delta
		facing = pick_facing(direction)
	var step := 0 if direction == Vector2.ZERO else 1 + int(walk_time * WALK_FPS) % 8
	sprite.frame_coords = Vector2i(step, facing)


## Same as the 2D hero: keeps the facing steady when the stick is held near a diagonal.
func pick_facing(direction: Vector2) -> int:
	var horizontal := 1 if direction.x < 0 else 3
	var vertical := 0 if direction.y < 0 else 2
	var ax := absf(direction.x)
	var ay := absf(direction.y)
	if direction.y > 0.0:
		if facing == horizontal and ax >= ay * 0.3:
			return facing
		if facing == vertical and ax < ay * 0.5:
			return facing
		return horizontal if ax >= ay * 0.4 else vertical
	if facing == horizontal and ax > 0.0 and ax * 1.5 >= ay:
		return facing
	if facing == vertical and ay > 0.0 and ay * 1.5 >= ax:
		return facing
	return horizontal if ax > ay else vertical
