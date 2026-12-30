class_name Kit
extends Node2D
## Kit, the grumpy wisp who lives in Maren's lantern. One floats beside each hero's
## shoulder: it glides toward a point beside the hero, with no path-finding, and stays on
## the side away from where the hero is facing. The 2.5D view draws it as a 3D wisp
## (view3d_v2/story_3d_v2.gd); without the view it is a small picture.

const SMALL := preload("res://art/story/kit_small.png")
const AMBIENT_SFX := preload("res://art/sfx/wisp_ambient.wav")
const AMBIENT_MIN := 14.0
const AMBIENT_MAX := 24.0
const SIDE := Vector2(11, -7)   # beside the shoulder, in level pixels
const GLIDE := 6.0              # how fast it catches up
const SNAP := 64.0              # farther off than this, it jumps straight there

var hero: Node2D
var side := 1.0                 # 1 on the hero's right, -1 on the left
var bob := 0.0
var _ambient_player: AudioStreamPlayer2D
var _ambient_wait := 9.0


func _ready() -> void:
	add_to_group(&"wisps")
	process_mode = Node.PROCESS_MODE_ALWAYS     # still floats while a box pauses the game
	var picture := Sprite2D.new()
	picture.name = "KitPicture"
	picture.texture = SMALL
	add_child(picture)
	# Only the player's own Kit chimes periodically so co-op doesn't double up.
	if name == "Kit":
		_ambient_player = AudioStreamPlayer2D.new()
		_ambient_player.name = "WispAmbient"
		_ambient_player.stream = AMBIENT_SFX
		_ambient_player.volume_db = -12.0
		add_child(_ambient_player)
		_ambient_wait = randf_range(8.0, 14.0)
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
	if _ambient_player and visible and not get_tree().paused:
		_ambient_wait -= delta
		if _ambient_wait <= 0.0:
			_ambient_player.pitch_scale = randf_range(0.93, 1.08)
			_ambient_player.play()
			_ambient_wait = randf_range(AMBIENT_MIN, AMBIENT_MAX)
