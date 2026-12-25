extends CharacterBody2D
## The hero. Reads the move actions, walks, and animates.

signal health_changed(health: int)

@export var speed := 80.0       # pixels per second
@export var max_health := 3

var health := max_health
var facing := 2                 # sprite sheet row: 0 up, 1 left, 2 down, 3 right
var walk_time := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var safe_timer: Timer = $SafeTimer


func _physics_process(delta: float) -> void:
	# The keyboard and the on-screen stick both press these same four actions.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()            # moves us, and slides along walls
	animate(direction, delta)


func animate(direction: Vector2, delta: float) -> void:
	if direction == Vector2.ZERO:
		walk_time = 0.0
	else:
		walk_time += delta
		if absf(direction.x) > absf(direction.y):
			facing = 1 if direction.x < 0 else 3
		else:
			facing = 0 if direction.y < 0 else 2
	# Each row is one direction. Column 0 is standing still, and columns 1 to 8
	# are the walk cycle, shown at 12 frames per second.
	var step := 0 if direction == Vector2.ZERO else 1 + int(walk_time * 12) % 8
	sprite.frame_coords = Vector2i(step, facing)


## Enemies call this when they touch us.
func hurt() -> void:
	if not safe_timer.is_stopped():
		return                  # hit a moment ago, so we are safe for now
	health -= 1
	health_changed.emit(health)
	safe_timer.start()
	sprite.modulate.a = 0.4     # see-through while safe


func _on_safe_timer_timeout() -> void:
	sprite.modulate.a = 1.0
