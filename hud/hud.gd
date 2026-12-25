extends CanvasLayer
## Everything drawn on top of the game: hearts, book count, touch stick, the sword and
## item buttons, the item wheel, and the end message.

const FULL_HEART := 4           # frames in heart.png, from empty (0) to full (4)
const EMPTY_HEART := 0
const WHEEL_RADIUS := 44.0      # how far the item slots sit from the wheel's center
const SLOT := preload("res://art/ui/slot.png")
const SLOT_PICKED := preload("res://art/ui/slot_picked.png")
const SLOT_EMPTY := preload("res://art/ui/slot_empty.png")

var player: Node                # set by main.gd
var slots := {}                 # item id -> its button in the wheel

@onready var hearts := $Hearts.get_children()
@onready var wheel: ColorRect = $ItemWheel


func _ready() -> void:
	# One slot per wheel item, spread evenly around a circle, the first one at the top.
	var template: TextureButton = $ItemWheel/Center/SlotTemplate
	for i in Items.WHEEL.size():
		var id: StringName = Items.WHEEL[i]
		var slot: TextureButton = template.duplicate()
		var angle := -PI / 2 + TAU * i / Items.WHEEL.size()
		slot.position = Vector2.from_angle(angle) * WHEEL_RADIUS - slot.size / 2
		slot.name = String(id)
		slot.show()
		slot.pressed.connect(_on_slot_pressed.bind(id))
		$ItemWheel/Center.add_child(slot)
		slots[id] = slot
	wheel.gui_input.connect(_on_wheel_background_input)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("item_wheel"):
		if wheel.visible:
			close_wheel()
		else:
			open_wheel()


func show_health(health: int) -> void:
	for i in hearts.size():
		hearts[i].frame = FULL_HEART if i < health else EMPTY_HEART


func show_books(found: int, total: int) -> void:
	$BookCount.text = "%d / %d" % [found, total]


## Shows what the hero carries on the buttons and in the wheel.
## A slot stays empty until its item is picked up.
func show_items() -> void:
	var sword_icon: Sprite2D = $ActionButtons/Sword/Icon
	sword_icon.modulate.a = 1.0 if player.has_item(Items.SWORD) else 0.25
	var item_icon: Sprite2D = $ActionButtons/Item/Icon
	item_icon.texture = Items.icon(player.active_item) if player.active_item else null
	for id in slots:
		var slot: TextureButton = slots[id]
		var owned: bool = player.has_item(id)
		slot.disabled = not owned
		slot.texture_normal = SLOT_EMPTY if not owned else (SLOT_PICKED if id == player.active_item else SLOT)
		slot.get_node("Icon").texture = Items.icon(id) if owned else null
	$ItemWheel/Center/Name.text = Items.NAMES.get(player.active_item, "No item yet")


## Pauses the game while the wheel is open.
func open_wheel() -> void:
	if $Message.visible:
		return                  # the game is over, so leave it paused as it is
	show_items()
	$ActionButtons.hide()
	wheel.show()
	get_tree().paused = true


func close_wheel() -> void:
	wheel.hide()
	$ActionButtons.show()
	get_tree().paused = false


func _on_slot_pressed(id: StringName) -> void:
	player.choose_item(id)
	close_wheel()


## A tap anywhere outside the slots closes the wheel and keeps the item as it was.
func _on_wheel_background_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close_wheel()


func show_message(text: String) -> void:
	if wheel.visible:
		close_wheel()
	$Joystick.hide()
	$ActionButtons.hide()
	$WheelButtonSpot.hide()
	$Message/Box/Label.text = text
	$Message.show()
	$Message/Box/PlayAgain.grab_focus()    # so Enter works too


func _on_play_again_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
