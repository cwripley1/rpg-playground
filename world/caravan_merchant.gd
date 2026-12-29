class_name CaravanMerchant
extends StaticBody2D
## A travelling goblin merchant parked with his wooden caravan cart in the starting glade.
## Walking up and pressing interact (E / green A button) lets the hero buy 1 heart for
## HEART_PRICE (2) gold coins. The 2.5D view renders the cart and goblin as 3D models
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


func setup(main_level: Node2D) -> void:
	name = "CaravanMerchant"
	level = main_level
	var stands: Node2D = main_level.get_node_or_null("GemStands")
	var base := Vector2i(29, 17)
	if stands:
		base = Vector2i((stands.position / TILE).floor())
	position = (Vector2(base) + FROM_STANDS) * TILE


func _ready() -> void:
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
	queue_redraw()


## Heroes can talk to the goblin from the front/sides of the cart.
func can_open_from(pos: Vector2) -> bool:
	var counter := global_position + Vector2(0, 8)
	return pos.distance_to(counter) <= INTERACT_REACH


## Sells 1 heart for HEART_PRICE (2) coins when hurt, or upgrades sword power
## (2 coins for Lv1 = 2 dmg, 4 coins for Lv2 = 3 dmg).
func try_open() -> bool:
	var player: Node = level.get_node_or_null("Player") if level else null
	var hud: Node = level.get_node_or_null("HUD") if level else null
	if player == null:
		return false
	if player.health < player.max_health:
		if not Progress.spend_coins(HEART_PRICE):
			if hud and hud.has_method("show_note"):
				hud.show_note("Goblin: Hearts cost %d coins each! You have %d." % [HEART_PRICE, Progress.coins])
			return false
		player.heal(1)
		if _buy_sfx:
			_buy_sfx.play()
		if hud and hud.has_method("show_note"):
			hud.show_note("Goblin: One heart for %d coins! Pleasure doin' business!" % HEART_PRICE)
		purchased.emit()
		return true
	# Full hearts: offer the next sword power upgrade (2 coins, then 4 coins).
	var level_idx := Progress.sword_level
	if level_idx >= Items.SWORD_UPGRADE_COSTS.size():
		if hud and hud.has_method("show_note"):
			hud.show_note("Goblin: Full hearts and max sword! Come back when you're hurt.")
		return false
	var cost: int = Items.SWORD_UPGRADE_COSTS[level_idx]
	if not Progress.spend_coins(cost):
		if hud and hud.has_method("show_note"):
			hud.show_note("Goblin: Sword Lv%d costs %d coins! You have %d." % [level_idx + 1, cost, Progress.coins])
		return false
	var next_lv: int = Progress.upgrade_sword()
	if _buy_sfx:
		_buy_sfx.play()
	if hud and hud.has_method("show_note"):
		hud.show_note("Goblin: Sword upgraded to Lv%d (%d dmg) for %d coins!" % [next_lv, Items.sword_damage(next_lv), cost])
	purchased.emit()
	return true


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
