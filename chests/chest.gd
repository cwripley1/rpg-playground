extends Area2D
## A treasure chest with one item or one Spirit Gem in it. Each area has two, which stay
## hidden until all five of the area's books are found. A chest is solid, so the hero
## stops at it. Standing next to it and pressing the action button (E) opens it: what's
## inside rises into the air above it while a little fanfare plays, and the hero gets it.
## It is saved as opened in Progress, so it stays open and gives nothing a second time.

signal opened_now(text: String)  # the HUD shows this as a short note

const CLOSED := preload("res://art/world/chest_closed.png")
const OPEN := preload("res://art/world/chest_open.png")
const REACH := 20.0              # how close the hero must stand to open it
const RISE := 18.0               # how high the reward floats above the chest, in pixels

@export var area: StringName = &""   # the area whose books bring it out, like "StoneGrove"
@export var item: StringName = &""
@export var gem: StringName = &""

@onready var sprite: Sprite2D = $Sprite
@onready var body_shape: CollisionShape2D = $Body/Shape
@onready var fanfare: AudioStreamPlayer2D = $Fanfare

var reward: Sprite2D             # the item or gem shown above the chest just after opening


func _ready() -> void:
	add_to_group(Coop.SHARED_GROUP)  # in co-op the host decides, so it opens once for both
	add_to_group("chests")
	hide()
	monitoring = false
	body_shape.disabled = true
	sprite.texture = OPEN if is_open() else CLOSED


func _physics_process(_delta: float) -> void:
	# Turn solid once it's out, but never on top of a hero, who would get stuck inside it.
	if visible and body_shape.disabled and not hero_on_top():
		body_shape.disabled = false


func hero_on_top() -> bool:
	for hero in get_tree().get_nodes_in_group("heroes"):
		if hero is Node2D and absf(hero.global_position.x - global_position.x) < 12 \
				and absf(hero.global_position.y - global_position.y) < 12:
			return true
	return false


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
	show_reward()
	var what: String = "the " + Items.NAMES.get(item, "").to_lower() if item else ("the " + Progress.GEM_NAMES.get(gem, "") if gem else "a hidden treasure")
	opened_now.emit("You found %s!" % what)


## What was inside rises out of the chest and hangs in the air while the fanfare plays,
## then fades away.
func show_reward() -> void:
	reward = Sprite2D.new()
	reward.name = "Reward"
	if item:
		reward.texture = Items.icon(item)
	elif gem:
		reward.texture = load("res://art/ui/gem_%s.png" % gem)
	else:
		var heart := AtlasTexture.new()
		heart.atlas = load("res://art/heart.png")
		heart.region = Rect2(64, 0, 16, 16)
		reward.texture = heart
	reward.position = Vector2(0, -4)
	reward.z_index = 10             # in front of the hero standing beside the chest
	add_child(reward)
	fanfare.play()
	var tween := create_tween()
	tween.tween_property(reward, "position:y", -4.0 - RISE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.6)
	tween.tween_property(reward, "modulate:a", 0.0, 0.5)
	tween.tween_callback(reward.queue_free)
