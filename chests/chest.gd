extends Area2D
## A treasure chest with one item or one Spirit Gem in it. Each area has two, which stay
## hidden until all five of the area's books are found. Standing next to it and pressing
## the action button (E) opens it and gives what's inside. It is saved as opened in Progress, so it stays open and gives
## nothing a second time.

signal opened_now(text: String)  # the HUD shows this as a short note

const CLOSED := preload("res://art/world/chest_closed.png")
const OPEN := preload("res://art/world/chest_open.png")

@export var area: StringName = &""   # the area whose books bring it out, like "StoneGrove"
@export var item: StringName = &""
@export var gem: StringName = &""

@onready var sprite: Sprite2D = $Sprite


const REACH := 20.0              # how close the hero must stand to open it

func _ready() -> void:
	add_to_group(Coop.SHARED_GROUP)
	add_to_group("chests")  # in co-op the host decides, so it opens once for both
	hide()
	monitoring = false
	sprite.texture = OPEN if is_open() else CLOSED


func is_open() -> bool:
	return Progress.is_opened(name)


## The area's books are all found, so the chest shows up and can be opened.
func appear() -> void:
	show()
	set_deferred("monitoring", true)


## True when a hero at this spot could open it now.
func can_open_from(at: Vector2) -> bool:
	return visible and not is_open() and global_position.distance_to(at) <= REACH


## The hero pressed the action button next to it.
func try_open() -> void:
	if visible and not is_open():
		Coop.shared(self, &"open")


func open() -> void:
	if is_open():
		return
	Progress.open_chest(name)
	if item:
		Progress.give_item(item)
	if gem:
		Progress.give_gem(gem)
	sprite.texture = OPEN
	var what: String = "the " + Items.NAMES.get(item, "").to_lower() if item else "the " + Progress.GEM_NAMES.get(gem, "")
	opened_now.emit("You found %s!" % what)
