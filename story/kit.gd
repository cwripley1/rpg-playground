class_name Kit
extends Node2D
## Kit, the grumpy wisp who lives in Maren's lantern. One floats beside each hero's
## shoulder: it glides toward a point beside the hero, with no path-finding, and stays on
## the side away from where the hero is facing. The 2.5D view draws it as a 3D wisp
## (view3d_v2/story_3d_v2.gd); without the view it is a small picture.

const SMALL := preload("res://art/story/kit_small.png")
const SIDE := Vector2(11, -7)   # beside the shoulder, in level pixels
const GLIDE := 6.0              # how fast it catches up
const SNAP := 64.0              # farther off than this, it jumps straight there

var hero: Node2D
var side := 1.0                 # 1 on the hero's right, -1 on the left
var bob := 0.0


func _ready() -> void:
	add_to_group(&"wisps")
	process_mode = Node.PROCESS_MODE_ALWAYS     # still floats while a box pauses the game
	var picture := Sprite2D.new()
	picture.name = "KitPicture"
	picture.texture = SMALL
	add_child(picture)
	if hero:
		position = target()


## Where Kit wants to be: beside the hero's shoulder.
func target() -> Vector2:
	return hero.position + Vector2(SIDE.x * side, SIDE.y)


func _process(delta: float) -> void:
	if not is_instance_valid(hero):
		queue_free()
		return
	var facing: int = hero.get("facing") if "facing" in hero else 2
	if facing == 3:
		side = -1.0             # facing right: float on the left, out of the way
	elif facing == 1:
		side = 1.0
	var goal := target()
	if position.distance_to(goal) > SNAP:
		position = goal
	else:
		position = position.lerp(goal, 1.0 - exp(-GLIDE * delta))
	bob += delta
	$KitPicture.position.y = sin(bob * 2.4) * 1.5
	visible = hero.visible
