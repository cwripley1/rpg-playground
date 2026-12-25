extends Node2D
## A bomb the hero sets down. It blinks, then bursts and calls blast() on anything
## nearby that has it, such as a cracked rock.

const FUSE := 1.2               # seconds before it bursts
const RADIUS := 24.0

var time := 0.0
var burst := false

@onready var sprite: Sprite2D = $Sprite
@onready var flash: Sprite2D = $Flash


func _process(delta: float) -> void:
	time += delta
	if not burst:
		sprite.visible = time < FUSE * 0.6 or int(time * 12) % 2 == 0    # blinks faster near the end
		if time >= FUSE:
			explode()
	elif time >= FUSE + 0.25:
		queue_free()


func explode() -> void:
	burst = true
	sprite.hide()
	flash.show()
	for node in get_tree().get_nodes_in_group("blastable"):
		if node is Node2D and node.global_position.distance_to(global_position) <= RADIUS:
			node.blast()
