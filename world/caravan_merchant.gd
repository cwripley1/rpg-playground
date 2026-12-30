class_name CaravanMerchant
extends StaticBody2D
## A travelling goblin merchant parked with his wooden caravan cart in the starting glade.
## Walking up and pressing interact (E / green A button) opens a shop menu where the hero
## can choose to buy 1 heart (2 coins) or upgrade sword power (2 coins for Lv1 = 2 dmg,
## 4 coins for Lv2 = 3 dmg). The 2.5D view renders the cart and goblin as 3D models
## (view3d_v2/caravan_3d_v2.gd).

signal purchased

const HEART_PRICE := 2
const TILE := 16.0
## Offset in tiles from the inner shrine's gem stands (29, 17).
## Player spawns at (+0, +6); this puts the cart cleanly on the open right lawn, visible at start.
const FROM_STANDS := Vector2(5.1, 5.8)
const INTERACT_REACH := 38.0
const BUY_SOUND := preload("res://art/sfx/crystal_ping.wav")

var level: Node2D
var _buy_sfx: AudioStreamPlayer2D
var shop_layer: CanvasLayer
var shop_overlay: ColorRect
var _coins_label: Label
var _status_label: Label
var _heart_btn: Button
var _sword_btn: Button


func setup(main_level: Node2D) -> void:
	name = "CaravanMerchant"
	level = main_level
	var stands: Node2D = main_level.get_node_or_null("GemStands")
	var base := Vector2i(29, 17)
	if stands:
		base = Vector2i((stands.position / TILE).floor())
	position = (Vector2(base) + FROM_STANDS) * TILE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 1             # solid like a boulder: heroes stop against the cart
	collision_mask = 0
	add_to_group(&"interactables")
	add_to_group(&"caravan_merchant")
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(40, 22)
	shape.shape = box
	shape.position = Vector2(0, -2)
	add_child(shape)
	_buy_sfx = AudioStreamPlayer2D.new()
	_buy_sfx.stream = BUY_SOUND
	_buy_sfx.pitch_scale = 1.4
	add_child(_buy_sfx)
	_build_shop_ui()
	Progress.changed.connect(_refresh_shop)
	queue_redraw()


func _exit_tree() -> void:
	if Progress.changed.is_connected(_refresh_shop):
		Progress.changed.disconnect(_refresh_shop)


func _unhandled_input(event: InputEvent) -> void:
	if shop_overlay and shop_overlay.visible and event.is_action_pressed("ui_cancel"):
		close_shop()
		get_viewport().set_input_as_handled()


## Heroes can talk to the goblin from the front/sides of the cart.
func can_open_from(pos: Vector2) -> bool:
	var counter := global_position + Vector2(0, 8)
	return pos.distance_to(counter) <= INTERACT_REACH


func is_shop_open() -> bool:
	return shop_overlay != null and shop_overlay.visible


## Pressing A / E opens the goblin merchant's shop menu.
func try_open() -> bool:
	if is_shop_open():
		return false
	open_shop()
	return true


func open_shop() -> void:
	if shop_overlay == null:
		return
	_status_label.text = "Pick an item to buy."
	_refresh_shop()
	shop_overlay.show()
	var hud: Node = level.get_node_or_null("HUD") if level else null
	if hud:
		var actions := hud.get_node_or_null("ActionButtons") as CanvasItem
		if actions:
			actions.hide()
	get_tree().paused = not Coop.in_session()


func close_shop() -> void:
	if shop_overlay == null:
		return
	shop_overlay.hide()
	var hud: Node = level.get_node_or_null("HUD") if level else null
	if hud:
		var actions := hud.get_node_or_null("ActionButtons") as CanvasItem
		if actions:
			actions.show()
	get_tree().paused = false


## Buys 1 heart for HEART_PRICE (2) coins when hurt.
func buy_heart() -> bool:
	var player: Node = level.get_node_or_null("Player") if level else null
	if player == null:
		return false
	if player.health >= player.max_health:
		_set_status("Your hearts are already full!")
		return false
	if not Progress.spend_coins(HEART_PRICE):
		_set_status("Need %d coins (you have %d)." % [HEART_PRICE, Progress.coins])
		return false
	player.heal(1)
	if _buy_sfx:
		_buy_sfx.play()
	_set_status("Bought +1 heart for %d coins!" % HEART_PRICE)
	_refresh_shop()
	purchased.emit()
	return true


## Upgrades sword power (2 coins for Lv1 = 2 dmg, 4 coins for Lv2 = 3 dmg).
func buy_sword_upgrade() -> bool:
	var level_idx := Progress.sword_level
	if level_idx >= Items.SWORD_UPGRADE_COSTS.size():
		_set_status("Your sword is already max level!")
		return false
	var cost: int = Items.SWORD_UPGRADE_COSTS[level_idx]
	if not Progress.spend_coins(cost):
		_set_status("Need %d coins (you have %d)." % [cost, Progress.coins])
		return false
	var next_lv: int = Progress.upgrade_sword()
	if _buy_sfx:
		_buy_sfx.play()
	_set_status("Sword upgraded to Lv%d (%d dmg)!" % [next_lv, Items.sword_damage(next_lv)])
	_refresh_shop()
	purchased.emit()
	return true


func _set_status(msg: String) -> void:
	if _status_label:
		_status_label.text = msg


func _refresh_shop() -> void:
	if _coins_label == null:
		return
	var player: Node = level.get_node_or_null("Player") if level else null
	_coins_label.text = "Coins: %d" % Progress.coins
	var full_hearts: bool = player != null and player.health >= player.max_health
	_heart_btn.text = "+1 Heart  (%d coins)%s" % [HEART_PRICE, " — Full" if full_hearts else ""]
	_heart_btn.disabled = full_hearts or Progress.coins < HEART_PRICE

	var lv := Progress.sword_level
	if lv >= Items.SWORD_UPGRADE_COSTS.size():
		_sword_btn.text = "Sword Power  (MAX — %d dmg)" % Items.sword_damage(lv)
		_sword_btn.disabled = true
	else:
		var cost: int = Items.SWORD_UPGRADE_COSTS[lv]
		var next_dmg: int = Items.sword_damage(lv + 1)
		_sword_btn.text = "Sword Lv%d (%d dmg)  (%d coins)" % [lv + 1, next_dmg, cost]
		_sword_btn.disabled = Progress.coins < cost


func _build_shop_ui() -> void:
	shop_layer = CanvasLayer.new()
	shop_layer.name = "ShopLayer"
	shop_layer.layer = 6
	shop_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(shop_layer)

	shop_overlay = ColorRect.new()
	shop_overlay.name = "ShopMenu"
	shop_overlay.visible = false
	shop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop_overlay.color = UiStyle.SHADE
	shop_overlay.theme = UiStyle.small_theme()
	shop_overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			close_shop()
	)
	shop_layer.add_child(shop_overlay)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", UiStyle.panel(Vector4(10, 8, 10, 8)))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -110.0
	panel.offset_top = -54.0
	panel.offset_right = 110.0
	panel.offset_bottom = 54.0
	shop_overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Goblin Shop"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_title(title)
	box.add_child(title)

	_coins_label = Label.new()
	_coins_label.name = "Coins"
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coins_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.34))
	box.add_child(_coins_label)

	_heart_btn = Button.new()
	_heart_btn.name = "BuyHeart"
	_heart_btn.custom_minimum_size = Vector2(180, 18)
	_heart_btn.pressed.connect(buy_heart)
	box.add_child(_heart_btn)

	_sword_btn = Button.new()
	_sword_btn.name = "BuySword"
	_sword_btn.custom_minimum_size = Vector2(180, 18)
	_sword_btn.pressed.connect(buy_sword_upgrade)
	box.add_child(_sword_btn)

	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)

	var close_btn := Button.new()
	close_btn.name = "Close"
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(180, 16)
	close_btn.pressed.connect(close_shop)
	box.add_child(close_btn)


## Simple 2D fallback when playing without the 2.5D view.
func _draw() -> void:
	# Shadow
	draw_rect(Rect2(-22, 6, 44, 6), Color(0.05, 0.04, 0.02, 0.35))
	# Wheels
	draw_circle(Vector2(-12, 8), 5.0, Color(0.32, 0.19, 0.09))
	draw_circle(Vector2(12, 8), 5.0, Color(0.32, 0.19, 0.09))
	# Wooden cart bed
	draw_rect(Rect2(-19, -8, 38, 16), Color(0.48, 0.30, 0.15))
	# Striped canvas canopy
	draw_rect(Rect2(-18, -20, 36, 13), Color(0.92, 0.87, 0.74))
	draw_rect(Rect2(-10, -20, 6, 13), Color(0.68, 0.24, 0.20))
	draw_rect(Rect2(4, -20, 6, 13), Color(0.68, 0.24, 0.20))
	# Goblin merchant standing in front
	draw_circle(Vector2(0, 4), 4.5, Color(0.36, 0.56, 0.22))
	draw_rect(Rect2(-4, 6, 8, 7), Color(0.42, 0.26, 0.14))
	draw_circle(Vector2(-1.6, 3.2), 1.0, Color(0.98, 0.88, 0.30))
	draw_circle(Vector2(1.6, 3.2), 1.0, Color(0.98, 0.88, 0.30))
	# Tiny red heart offered on counter
	draw_circle(Vector2(-9, 2), 2.5, Color(0.92, 0.22, 0.26))
