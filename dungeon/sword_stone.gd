class_name SwordStone
extends StaticBody2D
## Room 4's Sword Ring pedestal: holds the sword in a mossy stone until the hero
## pulls it free with the action button (E / green A button). Plays the chest fanfare,
## raises the sword over the stone, fills all hearts, and saves the sword as taken.

signal taken(note: String)

const REACH := 22.0
const RISE := 18.0
const FANFARE := preload("res://art/sfx/chest_fanfare.wav")

var is_taken := false
var fanfare: AudioStreamPlayer2D
var reward: Sprite2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"interactables")
	add_to_group(&"sword_stones")
	add_to_group(Coop.SHARED_GROUP)
	is_taken = Progress.has_dungeon(&"rsh_sword_taken") or Progress.has_item(Items.SWORD)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 12)
	shape.shape = rect
	add_child(shape)

	fanfare = AudioStreamPlayer2D.new()
	fanfare.name = "Fanfare"
	fanfare.stream = FANFARE
	fanfare.volume_db = 2.0
	add_child(fanfare)
	queue_redraw()


func can_open_from(at: Vector2) -> bool:
	return not is_taken and global_position.distance_to(at) <= REACH


func try_open() -> void:
	if not is_taken:
		Coop.shared(self, &"take")


func take() -> void:
	if is_taken:
		return
	is_taken = true
	Progress.set_dungeon(&"rsh_sword_taken")
	Progress.give_item(Items.SWORD)
	# Room 4's light fills all hearts the first time the hero takes the sword.
	for hero in get_tree().get_nodes_in_group(&"heroes"):
		if is_instance_valid(hero) and hero.name != "Friend" and hero.has_method("heal_full"):
			hero.heal_full()
	queue_redraw()
	_show_reward()
	taken.emit("You found the sword!")


func _show_reward() -> void:
	reward = Sprite2D.new()
	reward.name = "Reward"
	reward.texture = Items.icon(Items.SWORD)
	reward.position = Vector2(0, -6)
	reward.z_index = 10
	add_child(reward)
	fanfare.play()
	var tween := create_tween()
	tween.tween_property(reward, "position:y", -6.0 - RISE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.6)
	tween.tween_property(reward, "modulate:a", 0.0, 0.5)
	tween.tween_callback(reward.queue_free)


func _draw() -> void:
	# Pedestal stone
	draw_circle(Vector2(0, 1), 8.5, Color(0.36, 0.40, 0.35))
	draw_circle(Vector2(0, 0), 7.0, Color(0.54, 0.58, 0.51))
	draw_rect(Rect2(-5, -5, 10, 3), Color(0.28, 0.56, 0.28))
	# Slot in the stone
	draw_rect(Rect2(-3, -1, 6, 2), Color(0.16, 0.18, 0.16))
	if not is_taken:
		# Glowing sword hilt rising out of the stone
		draw_rect(Rect2(-1, -13, 2, 12), Color(0.86, 0.92, 0.98))
		draw_rect(Rect2(-4, -10, 8, 2), Color(0.95, 0.76, 0.30))
		draw_rect(Rect2(-1, -15, 2, 4), Color(0.55, 0.34, 0.18))
		draw_circle(Vector2(0, -15), 1.5, Color(0.98, 0.84, 0.36))
