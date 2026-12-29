extends CharacterBody2D
## The hero. Reads the move actions, walks, and animates.

signal health_changed(health: int)
signal items_changed            # something was picked up, or the active item changed
signal shield_blocked(from_pos: Vector2)  # front shield blocked an incoming hit

const FACING_VECTORS := [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]
const BOMB := preload("res://items/bomb.tscn")
const GRUNT_SOUNDS := [
	preload("res://art/sfx/grunt.wav"),
	preload("res://art/sfx/grunt_2.wav"),
	preload("res://art/sfx/grunt_3.wav"),
]
const SWING_FRAMES := 6         # columns in hero_slash.png
const SWING_FPS := 18.0
const WALK_FPS := 15.0          # walk frames a second, matched to the speed so feet don't slide
const FALL_TIME := 0.6          # seconds to fall out of sight into a hole
const FALL_REACH := 6.0         # the hero falls once its middle is this close to a hole's middle
const SHIELD_SWING_DROP := 1.0  # seconds the shield drops each time a sword swing starts
const SHIELD_KNOCKBACK_DISABLE := 2.0  # seconds a knockback hit disables the shield
const SHIELD_FRONT_COS := 0.5   # cos(60 deg): covers a 120-degree arc in front of the hero
const SHIELD_TEX := preload("res://art/shield.png")
const SHIELD_CLANG_SFX := preload("res://art/sfx/clang.wav")
const SHIELD_OFFSETS := [Vector2(0, -10), Vector2(-9, -3), Vector2(8, -2), Vector2(9, -3)]
const SHIELD_SCALES := [Vector2(0.85, 0.85), Vector2(0.76, 0.96), Vector2(1.0, 1.0), Vector2(0.76, 0.96)]

@export var speed := 100.0      # pixels per second
## Hearts at the start. Each Spirit Gem found adds one more, so 7 with all four.
@export var base_hearts := 3
## What the hero carries at the start of a new game. The chests hand out the rest.
@export var start_items: Array[StringName] = []

var health := 0                # set to max_health once the level starts
## Hearts the hero can hold. It comes from the gems in Progress, so it is saved with them.
var max_health: int:
	get: return base_hearts + Progress.gems.size()
var _gems_seen := 0
var facing := 2                 # which way the sword and items go: 0 up, 1 left, 2 down, 3 right
## The walk sheet row: the four above, then 4 up-left and 5 up-right.
var view_row := 2
var walk_time := 0.0
## What the hero carries lives in Progress, so it is saved and lasts through Play again.
var owned: Array[StringName]:
	get: return Progress.items
var active_item: StringName:       # the wheel item the item button uses
	get: return Progress.active_item
var coins: int:                    # gold coins collected, backed by Progress
	get: return Progress.coins
var jump_time := -1.0           # seconds into a jump, or -1 when on the ground
var swing_time := -1.0          # seconds into a sword swing, or -1
var swing_hit_guards := {}      # guard/target instance id -> true (hit at most once per swing)
var shield_down_time := 0.0     # seconds until the shield comes back up (0 = active)
var shield_knocked_down := false  # true while disabled by a knockback hit (for visuals)
var shields_blocked := 0        # counted for tests
var fall_time := -1.0           # seconds into a fall down a hole, or -1
var fall_into := Vector2.ZERO   # the middle of the hole we're falling into
var held := false               # true while a story box is open in co-op: the hero waits
var in_cutscene := false        # true while a cutscene plays (a door opening far away): the hero waits
var move_input := Vector2.ZERO  # intended movement direction before wall collision zeroes velocity
## The last place we stood clear of every hole. A fall starts again from here, at the
## edge of the hole on the side we walked in from.
var safe_place := Vector2.ZERO

var shield_sprite: Sprite2D
var shield_clang: AudioStreamPlayer2D
var _shield_flash := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var safe_timer: Timer = $SafeTimer
@onready var slash: Sprite2D = $Slash
@onready var sprite_y := sprite.position.y
@onready var sprite_scale := sprite.scale


func _ready() -> void:
	add_to_group("heroes")          # chests check that they don't turn solid on top of a hero, and guards look for heroes here
	health = max_health
	safe_place = position
	_gems_seen = Progress.gems.size()
	Progress.changed.connect(items_changed.emit)
	Progress.changed.connect(_on_progress_changed)
	_setup_shield_visual()
	shield_blocked.connect(_on_shield_blocked)
	for id in start_items:
		give_item(id)


func _exit_tree() -> void:
	Progress.changed.disconnect(items_changed.emit)
	Progress.changed.disconnect(_on_progress_changed)


## A new Spirit Gem adds a heart and fills them all again.
func _on_progress_changed() -> void:
	var gems := Progress.gems.size()
	if gems > _gems_seen:
		health = max_health
		health_changed.emit(health)
	elif gems < _gems_seen:
		health = mini(health, max_health)   # a new game forgot the gems
		health_changed.emit(health)
	_gems_seen = gems


## Gives back `amount` hearts, up to max_health (a heart a guard dropped).
func heal(amount := 1) -> void:
	if health <= 0:
		return
	health = mini(health + amount, max_health)
	health_changed.emit(health)


## Fills every heart back to max_health (used when pulling the sword in Rootstone Hollow).
func heal_full() -> void:
	health = max_health
	health_changed.emit(health)


## Adds `amount` gold coins to the hero's count (a coin a guard dropped).
func collect_coin(amount := 1) -> void:
	Progress.add_coins(amount)


func _physics_process(delta: float) -> void:
	if shield_down_time > 0.0:
		shield_down_time = maxf(0.0, shield_down_time - delta)
		if shield_down_time == 0.0:
			shield_knocked_down = false
	if is_falling():
		move_input = Vector2.ZERO
		update_fall(delta)
		return
	# The keyboard and the on-screen stick both press these same four actions.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if held or in_cutscene:
		direction = Vector2.ZERO    # Kit is talking (story/dialogue.gd), or a cutscene plays
	if is_swinging():
		direction = Vector2.ZERO    # stand still while the sword swings
	move_input = direction
	velocity = direction * speed
	# Deep water stops us until we have the flippers. Holes don't stop us: we fall in.
	set_collision_mask_value(4, not has_item(&"flippers"))
	move_and_slide()            # moves us, and slides along walls
	animate(direction, delta)
	if not is_jumping():
		var hole := hole_under()
		if hole:
			start_fall(hole)
			return
		if not over_hole():
			safe_place = position
	# The keyboard and the on-screen buttons both press these actions too.
	if held or in_cutscene:
		update_jump(delta)
		update_swing(delta)
		return
	if Input.is_action_just_pressed("attack"):
		swing_sword()
	if Input.is_action_just_pressed("use_item"):
		use_item()
	if Input.is_action_just_pressed("interact"):
		var target := interactable_in_reach()
		if target:
			target.try_open()
	update_jump(delta)
	update_swing(delta)
	_update_shield_visual(delta)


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


## A chest or dungeon interactable (sword stone, gem stand, carving, mossgate) in reach, or null.
func interactable_in_reach() -> Node:
	var chest := chest_in_reach()
	if chest:
		return chest
	for node in get_tree().get_nodes_in_group("interactables"):
		if node.has_method("can_open_from") and node.can_open_from(global_position):
			return node
	return null


func swing_sword() -> void:
	if not has_item(Items.SWORD) or swing_time >= 0.0:
		return
	swing_time = 0.0
	swing_hit_guards.clear()
	drop_shield(SHIELD_SWING_DROP, false)
	var forward: Vector2 = FACING_VECTORS[facing]
	# The slash sheet has the hero swinging the sword in each direction, so swap
	# the walking picture for it until the swing ends.
	sprite.hide()
	slash.frame_coords = Vector2i(0, facing)
	slash.show()
	$Grunt.stream = GRUNT_SOUNDS[randi() % GRUNT_SOUNDS.size()]
	$Grunt.pitch_scale = randf_range(0.95, 1.08)
	$Grunt.play()
	play_sound($Swish)
	# Anything in the "cuttable" group that the blade reaches gets cut(), like a shrub.
	for node in get_tree().get_nodes_in_group("cuttable"):
		if node is Node2D and node.global_position.distance_to(global_position + forward * 12) <= 14:
			node.cut()
	_check_sword_hits()


func _check_sword_hits() -> void:
	var forward: Vector2 = FACING_VECTORS[facing]
	var blade_center := global_position + forward * 10.0
	var dmg: int = Items.sword_damage(Progress.sword_level)
	for guard in get_tree().get_nodes_in_group(&"guards"):
		if guard is Node2D and not swing_hit_guards.has(guard.get_instance_id()):
			if guard.global_position.distance_to(blade_center) <= 19.0:
				swing_hit_guards[guard.get_instance_id()] = true
				guard.struck_by_sword(global_position, dmg)
	for target in get_tree().get_nodes_in_group(&"sword_targets"):
		if target is Node2D and not swing_hit_guards.has(target.get_instance_id()):
			var reach: float = target.get("sword_reach") if target.get("sword_reach") != null else 19.0
			if target.global_position.distance_to(blade_center) <= reach:
				swing_hit_guards[target.get_instance_id()] = true
				if target.has_method("struck_by_sword"):
					target.struck_by_sword(global_position)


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


## The hole our middle is over, or null. Only the edge over a hole isn't enough to fall.
func hole_under() -> Node2D:
	for hole in get_tree().get_nodes_in_group("holes"):
		var gap: Vector2 = (hole.global_position - global_position).abs()
		if gap.x < FALL_REACH and gap.y < FALL_REACH:
			return hole
	return null


func is_falling() -> bool:
	return fall_time >= 0.0


## We walked into a hole: drop out of sight into it, then start again at its edge.
func start_fall(hole: Node2D) -> void:
	fall_time = 0.0
	fall_into = hole.global_position
	velocity = Vector2.ZERO
	if is_swinging():
		swing_time = -1.0
		slash.hide()
		sprite.show()
	$Shadow.hide()
	play_sound($Fall)


func update_fall(delta: float) -> void:
	fall_time += delta
	var done := clampf(fall_time / FALL_TIME, 0.0, 1.0)
	# Slide to the middle of the hole while shrinking, turning and fading, as if falling away.
	global_position = global_position.lerp(fall_into, 1.0 - exp(-14.0 * delta))
	sprite.scale = sprite_scale * (1.0 - done * 0.9)
	sprite.position.y = sprite_y * (1.0 - done)     # sinks to the hole's middle
	sprite.rotation = done * PI
	sprite.modulate.a = 1.0 - done
	if fall_time < FALL_TIME:
		return
	fall_time = -1.0
	position = safe_place
	sprite.scale = sprite_scale
	sprite.position.y = sprite_y
	sprite.rotation = 0.0
	sprite.modulate.a = 1.0
	$Shadow.show()
	hurt(true)                  # a fall always costs a heart, even just after a guard's hit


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
		if frame <= 3:
			_check_sword_hits()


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
	# are the walk cycle, shown at WALK_FPS.
	var step := 0 if direction == Vector2.ZERO else 1 + int(walk_time * WALK_FPS) % 8
	sprite.frame_coords = Vector2i(step, view_row)


## The art has four directions, so a diagonal shows one of its two. Keep the one we
## already face until the other clearly leads, so a stick held near 45 degrees
## doesn't flicker the hero between two rows.
func pick_facing(direction: Vector2) -> int:
	var horizontal := 1 if direction.x < 0 else 3
	var vertical := 0 if direction.y < 0 else 2
	var ax := absf(direction.x)
	var ay := absf(direction.y)
	if direction.y > 0.0:
		# Going down at a slant shows the side pose, which reads better than
		# the front one. The front pose is only for walking (nearly) straight down.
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


## Walking up at a slant shows the up-left or up-right pose; walking nearly
## straight up shows the back, and nearly sideways the side. Each pose holds a
## little past its edge so a wobbling stick doesn't flicker between two.
func pick_view(direction: Vector2) -> int:
	if direction.y >= 0.0:
		return facing
	var ax := absf(direction.x)
	var ratio := ax / absf(direction.y)        # 0 is straight up, large is sideways
	var side := 1 if direction.x < 0 else 3
	var slant := 4 if direction.x < 0 else 5
	if view_row == slant and ratio >= 0.3 and ratio < 3.2:
		return slant
	if view_row == 0 and ratio < 0.55:
		return 0
	if view_row == side and ratio >= 1.8:
		return side
	if ratio < 0.41:
		return 0
	if ratio >= 2.41:
		return side
	return slant


## True when the hero's front shield is raised and ready to block.
func is_shield_up() -> bool:
	return health > 0 and shield_down_time <= 0.0 and not is_falling()


## Drops the shield for `duration` seconds without shortening an already longer disable.
func drop_shield(duration: float, from_knockback := false) -> void:
	if duration <= 0.0:
		return
	shield_down_time = maxf(shield_down_time, duration)
	if from_knockback:
		shield_knocked_down = true
	_update_shield_visual(0.0)


## True when an attack originating at `from_pos` arrives within the front shield arc.
func is_hit_in_front(from_pos: Vector2) -> bool:
	if from_pos == Vector2.INF:
		return false
	var to_attacker := global_position.direction_to(from_pos)
	if to_attacker == Vector2.ZERO:
		return false
	return FACING_VECTORS[facing].dot(to_attacker) >= SHIELD_FRONT_COS


## A guard's strike landed, or we fell down a hole: one heart less unless blocked by the shield.
## A knockback hit disables the shield for SHIELD_KNOCKBACK_DISABLE seconds.
func hurt(always := false, from_pos := Vector2.INF, knockback := false) -> void:
	if (not safe_timer.is_stopped() and not always) or health <= 0:
		return                  # hit a moment ago, so we are safe for now
	if not always and is_shield_up() and is_hit_in_front(from_pos):
		shields_blocked += 1
		shield_blocked.emit(from_pos)
		return
	if not always and knockback:
		drop_shield(SHIELD_KNOCKBACK_DISABLE, true)
	health -= 1
	health_changed.emit(health)
	safe_timer.start()
	modulate.a = 0.4            # see-through while safe


func _on_safe_timer_timeout() -> void:
	modulate.a = 1.0


func _setup_shield_visual() -> void:
	shield_sprite = Sprite2D.new()
	shield_sprite.name = "Shield"
	shield_sprite.texture = SHIELD_TEX
	shield_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(shield_sprite)
	shield_clang = AudioStreamPlayer2D.new()
	shield_clang.name = "ShieldClang"
	shield_clang.stream = SHIELD_CLANG_SFX
	add_child(shield_clang)
	_update_shield_visual(0.0)


func _update_shield_visual(delta: float) -> void:
	if shield_sprite == null:
		return
	if _shield_flash > 0.0:
		_shield_flash = maxf(0.0, _shield_flash - delta * 6.0)
	var up := is_shield_up()
	var knocked := shield_knocked_down and shield_down_time > 0.0
	shield_sprite.visible = up or knocked
	if not shield_sprite.visible:
		return
	var offset: Vector2 = SHIELD_OFFSETS[facing]
	var jump_dy := sprite.position.y - sprite_y
	var lower := 2.5 if knocked else 0.0
	var recoil: Vector2 = -FACING_VECTORS[facing] * (_shield_flash * 2.5)
	shield_sprite.position = offset + Vector2(0, jump_dy + lower) + recoil
	var base_scale: Vector2 = SHIELD_SCALES[facing]
	shield_sprite.scale = base_scale * (1.0 + _shield_flash * 0.25)
	shield_sprite.z_index = -1 if facing == 0 else 1
	var flash_col := Color(1.0 + _shield_flash * 2.5, 1.0 + _shield_flash * 2.5, 1.0 + _shield_flash * 2.0)
	flash_col.a = 0.28 if knocked else 1.0
	shield_sprite.modulate = flash_col


func _on_shield_blocked(_from_pos: Vector2) -> void:
	_shield_flash = 1.0
	if shield_clang:
		shield_clang.pitch_scale = randf_range(0.95, 1.12)
		shield_clang.play()
	if shield_sprite:
		var sparks := CPUParticles2D.new()
		sparks.one_shot = true
		sparks.explosiveness = 0.95
		sparks.amount = 10
		sparks.lifetime = 0.28
		sparks.global_position = shield_sprite.global_position
		sparks.spread = 160.0
		sparks.initial_velocity_min = 24.0
		sparks.initial_velocity_max = 58.0
		sparks.scale_amount_min = 1.5
		sparks.scale_amount_max = 2.6
		sparks.color = Color(1.0, 0.92, 0.45, 1.0)
		var fx_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
		fx_parent.add_child(sparks)
		sparks.emitting = true
		get_tree().create_timer(0.4).timeout.connect(sparks.queue_free)
