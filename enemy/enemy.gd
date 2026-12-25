extends Area2D
## A guard that walks back and forth, and hurts the player on touch.

@export var patrol := Vector2(96, 0)   # how far to walk from the start point
@export var speed := 40.0

var walk_time := 0.0

@onready var start := position
@onready var target := start + patrol
@onready var sprite: Sprite2D = $Sprite


func _physics_process(delta: float) -> void:
	position = position.move_toward(target, speed * delta)
	if position == target:
		# Turn around: swap between the two ends of the patrol.
		target = start if target != start else start + patrol

	# Only the player is on the physics layer that this area looks at.
	for body in get_overlapping_bodies():
		body.hurt()

	animate(position.direction_to(target), delta)


func animate(direction: Vector2, delta: float) -> void:
	walk_time += delta
	var facing := 0                    # same sheet layout as the player
	if absf(direction.x) > absf(direction.y):
		facing = 2 if direction.x < 0 else 3
	elif direction.y < 0:
		facing = 1
	sprite.frame_coords = Vector2i(facing, int(walk_time * 6) % 4)
