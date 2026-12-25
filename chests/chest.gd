extends Area2D
## A treasure chest. The first time the hero touches it, it opens and gives its item and
## its Spirit Gem. It is saved as opened in Progress under this node's name, so it stays
## open and gives nothing a second time.

signal opened_now(text: String)  # the HUD shows this as a short note

@export var item: StringName = &""
@export var gem: StringName = &""

const CLOSED := preload("res://art/world/chest_closed.png")
const OPEN := preload("res://art/world/chest_open.png")

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	sprite.texture = OPEN if is_open() else CLOSED


func is_open() -> bool:
	return Progress.is_opened(name)


func _on_body_entered(_body: Node2D) -> void:
	if is_open():
		return
	Progress.give_item(item)
	Progress.give_gem(gem)
	Progress.open_chest(name)
	sprite.texture = OPEN
	var found: Array[String] = []
	if item:
		found.append("the " + Items.NAMES.get(item, String(item)).to_lower())
	if gem:
		found.append("the " + Progress.GEM_NAMES.get(gem, String(gem)))
	opened_now.emit("You found %s!" % " and ".join(found))
