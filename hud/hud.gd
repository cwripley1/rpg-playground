extends CanvasLayer
## Everything drawn on top of the game: hearts, book count, touch stick, the sword,
## item and action (open a chest) buttons, the item wheel, the end message, the settings cog and the map.

const FULL_HEART := 4           # frames in heart.png, from empty (0) to full (4)
const EMPTY_HEART := 0
const HEART_SPACING := 17       # pixels from one heart to the next
const WHEEL_RADIUS := 44.0      # how far the item slots sit from the wheel's center
const SLOT := preload("res://art/ui/slot.png")
const SLOT_PICKED := preload("res://art/ui/slot_picked.png")
const SLOT_EMPTY := preload("res://art/ui/slot_empty.png")

var player: Node                # set by main.gd
var slots := {}
var _note_tween: Tween                 # item id -> its button in the wheel
var _coins_shown := 0
var _sword_plate_style: StyleBoxFlat
var _open_plate_style: StyleBoxFlat
var _sword_a_label: Label
var _sword_plate: Panel
var _last_can_open := false

@onready var hearts: Array = $Hearts.get_children()
@onready var heart_template: Sprite2D = $Hearts/Heart1
## Where the book count and gem slots sit with 3 hearts. More hearts push them right.
@onready var _after_hearts := {$BookIcon: $BookIcon.position.x, $BookCount: $BookCount.position.x,
		$Gems: $Gems.position.x}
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
	# One slot per Spirit Gem along the top, empty until the gem is found.
	for i in Progress.GEMS.size():
		var gem := Sprite2D.new()
		gem.name = String(Progress.GEMS[i])
		gem.position = Vector2(i * 13, 0)
		$Gems.add_child(gem)
	Progress.changed.connect(show_gems)
	Progress.changed.connect(show_coins)
	show_gems()
	_coins_shown = Progress.coins
	show_coins()
	Updates.checked.connect(_on_update_checked)
	_on_update_checked(Updates.state)    # the check at launch may already be done
	_add_save_files_button()
	_add_graphics_button()
	_restyle()


## Gives every screen the shared look (hud/ui_style.gd): the menus, the map, the end
## message, the wheel, and plates behind the hearts and gems and the round buttons, so they
## read over the bright 2.5D world too.
func _restyle() -> void:
	var small := UiStyle.small_theme()
	var big := UiStyle.big_theme()
	for node: Control in [$Settings, $MapScreen, $UpdateNotice]:
		node.theme = small
	for node: Control in [$ItemWheel, $Message, $Note, $BookCount, $CoinCount]:
		node.theme = big
	$Settings.color = UiStyle.SHADE
	$ItemWheel.color = UiStyle.SHADE
	$Message.color = UiStyle.SHADE
	$Settings/Panel.add_theme_stylebox_override("panel", UiStyle.panel(Vector4(8, 6, 8, 8)))
	var box := $Settings/Panel/Box
	UiStyle.style_title(box.get_node("Title"))
	var line := UiStyle.underline()
	line.custom_minimum_size = Vector2(204, 3)
	box.add_child(line)
	box.move_child(line, box.get_node("Title").get_index() + 1)
	box.get_node("Version").modulate = Color.WHITE
	box.get_node("Version").add_theme_color_override("font_color", UiStyle.DIM)
	var notice := UiStyle.panel(Vector4(6, 2, 6, 3))
	for state in ["normal", "hover", "pressed", "focus"]:
		$UpdateNotice.add_theme_stylebox_override(state, notice)
	# The end message sits on a card of its own.
	var card := Panel.new()
	card.name = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiStyle.panel())
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -112.0
	card.offset_top = -44.0
	card.offset_right = 112.0
	card.offset_bottom = 44.0
	$Message.add_child(card)
	$Message.move_child(card, 0)
	UiStyle.style_title($Message/Box/Label)
	# A plate behind the hearts, book count and gems, sized by show_health.
	var bar := Panel.new()
	bar.name = "TopBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiStyle.plate())
	add_child(bar)
	move_child(bar, 0)
	_fit_top_bar()
	# A small plate behind the gold coin counter below the top bar.
	var coin_bar := Panel.new()
	coin_bar.name = "CoinBar"
	coin_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_bar.add_theme_stylebox_override("panel", UiStyle.plate())
	add_child(coin_bar)
	move_child(coin_bar, 1)
	_fit_coin_bar()
	# Round glass plates behind the settings cog and the map button.
	for button: Control in [$Cog, $MapButton]:
		var disc := Panel.new()
		disc.name = "Plate"
		disc.show_behind_parent = true
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.add_theme_stylebox_override("panel", UiStyle.plate(10))
		disc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.add_child(disc)
		button.move_child(disc, 0)
	# Raised glossy 3D medallion discs behind the mobile touch buttons, plus calmer stick ring.
	$Joystick.modulate.a = 0.48
	for entry in [[$ActionButtons/Sword, Vector2(28, 28), 14], [$ActionButtons/Item, Vector2(24, 24), 12],
			[$ActionButtons/Open, Vector2(24, 24), 12], [$WheelButtonSpot/WheelButton, Vector2(24, 24), 12]]:
		var btn: TouchScreenButton = entry[0]
		var sz: Vector2 = entry[1]
		var rad: int = entry[2]
		var disc := Panel.new()
		disc.name = "Plate"
		disc.show_behind_parent = true
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if btn == $ActionButtons/Open:
			var gb := StyleBoxFlat.new()
			gb.bg_color = Color(0.11, 0.56, 0.28, 0.92)
			gb.border_width_left = 1
			gb.border_width_top = 2
			gb.border_width_right = 1
			gb.border_width_bottom = 2
			gb.border_color = Color(0.55, 0.98, 0.65, 0.95)
			gb.set_corner_radius_all(rad)
			gb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
			gb.shadow_size = 3
			gb.shadow_offset = Vector2(0, 2)
			disc.add_theme_stylebox_override("panel", gb)
		else:
			disc.add_theme_stylebox_override("panel", UiStyle.medallion(rad))
		disc.size = sz
		btn.add_child(disc)
		btn.move_child(disc, 0)
		# Crisp top specular sheen arc for a 3D glass-button feel
		var sheen := Panel.new()
		sheen.name = "Sheen"
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.98, 0.90, 0.18 if btn == $ActionButtons/Open else 0.16)
		sb.set_corner_radius_all(rad)
		sheen.add_theme_stylebox_override("panel", sb)
		sheen.position = Vector2(3, 2)
		sheen.size = Vector2(sz.x - 6, sz.y * 0.42)
		disc.add_child(sheen)
	# Simplify touch buttons: hide separate Open button and turn Sword into a green "A"
	# button whenever an interactable object is nearby.
	$ActionButtons/Open/Icon.visible = false
	$ActionButtons/Open.visible = false
	_sword_plate = $ActionButtons/Sword.get_node_or_null("Plate") as Panel
	_sword_plate_style = UiStyle.medallion(14)
	_open_plate_style = StyleBoxFlat.new()
	_open_plate_style.bg_color = Color(0.11, 0.56, 0.28, 0.94)
	_open_plate_style.border_width_left = 1
	_open_plate_style.border_width_top = 2
	_open_plate_style.border_width_right = 1
	_open_plate_style.border_width_bottom = 2
	_open_plate_style.border_color = Color(0.55, 0.98, 0.65, 0.95)
	_open_plate_style.set_corner_radius_all(14)
	_open_plate_style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	_open_plate_style.shadow_size = 3
	_open_plate_style.shadow_offset = Vector2(0, 2)
	_sword_a_label = Label.new()
	_sword_a_label.name = "ALabel"
	_sword_a_label.text = "A"
	_sword_a_label.size = Vector2(28, 28)
	_sword_a_label.visible = false
	_sword_a_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sword_a_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sword_a_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sword_a_label.add_theme_font_override("font", UiStyle.FONT)
	_sword_a_label.add_theme_font_size_override("font_size", 16)
	_sword_a_label.add_theme_color_override("font_color", Color.WHITE)
	_sword_a_label.add_theme_color_override("font_outline_color", Color(0.06, 0.24, 0.12))
	_sword_a_label.add_theme_constant_override("outline_size", 3)
	$ActionButtons/Sword.add_child(_sword_a_label)


## Fades the hearts, book count, gems and cog out (or back in) without changing what
## they show.
func _show_top_bar(shown: bool) -> void:
	for node: CanvasItem in [$Hearts, $Gems, $BookIcon, $BookCount, $CoinIcon, $CoinCount, $Cog]:
		node.modulate.a = 1.0 if shown else 0.0
	for bar_name in ["TopBar", "CoinBar"]:
		var bar := get_node_or_null(bar_name) as CanvasItem
		if bar:
			bar.modulate.a = 1.0 if shown else 0.0


## The plate behind the hearts reaches just past the last gem, however many hearts show.
func _fit_top_bar() -> void:
	var bar := get_node_or_null("TopBar") as Panel
	if not bar:
		return
	var right: float = $Gems.position.x + (Progress.GEMS.size() - 1) * 13 + 9
	bar.position = Vector2(4, 3)
	bar.size = Vector2(right - 4, 22)


## Sizes the plate behind the gold coin counter to fit the current digit count.
func _fit_coin_bar() -> void:
	var bar := get_node_or_null("CoinBar") as Panel
	if not bar:
		return
	var digits: int = maxi(1, $CoinCount.text.length())
	bar.position = Vector2(4, 27)
	bar.size = Vector2(26 + digits * 8, 18)


func _process(_delta: float) -> void:
	# The main Sword button turns into a green A action button when an interactable is nearby.
	var can_open: bool = is_instance_valid(player) and player.interactable_in_reach() != null
	var open_icon: Sprite2D = $ActionButtons/Open/Icon
	open_icon.modulate.a = 1.0 if can_open else 0.3
	if can_open != _last_can_open:
		var sword_btn: TouchScreenButton = $ActionButtons/Sword
		if sword_btn.is_pressed():
			Input.action_release(sword_btn.action)
		_last_can_open = can_open
		sword_btn.action = &"interact" if can_open else &"attack"
		$ActionButtons/Sword/Icon.visible = not can_open
		if _sword_a_label:
			_sword_a_label.visible = can_open
		if _sword_plate:
			_sword_plate.add_theme_stylebox_override("panel", _open_plate_style if can_open else _sword_plate_style)
	if Input.is_action_just_pressed("item_wheel") and not $Settings.visible and not $MapScreen.visible:
		if wheel.visible:
			close_wheel()
		else:
			open_wheel()
	if $MapScreen.visible:
		if Input.is_action_just_pressed("ui_cancel") and $MapScreen.area != "":
			$MapScreen.show_whole_map()     # Escape on an area map goes back to the whole map
		elif Input.is_action_just_pressed("map") or Input.is_action_just_pressed("ui_cancel"):
			close_map()
	elif Input.is_action_just_pressed("map"):
		open_map()


## Shows `health` full hearts out of `most`. A heart added by a new gem pops in.
func show_health(health: int, most: int) -> void:
	while hearts.size() < most:
		var heart: Sprite2D = heart_template.duplicate()
		heart.name = "Heart%d" % (hearts.size() + 1)
		heart.position = Vector2(hearts.size() * HEART_SPACING, 0)
		$Hearts.add_child(heart)
		hearts.append(heart)
		heart.scale = Vector2(1.8, 1.8)
		create_tween().tween_property(heart, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	while hearts.size() > most and hearts.size() > 1:
		hearts.pop_back().free()        # a new game, with fewer gems
	for i in hearts.size():
		hearts[i].frame = FULL_HEART if i < health else EMPTY_HEART
	var shift := (hearts.size() - 3) * HEART_SPACING
	for node: Node2D in [$BookIcon, $Gems]:
		node.position.x = _after_hearts[node] + shift
	$BookCount.position.x = _after_hearts[$BookCount] + shift
	_fit_top_bar()


## A short note across the top, like "You found the sword!". It fades by itself.
func show_note(text: String) -> void:
	$Note.text = text
	$Note.modulate.a = 1.0
	$Note.show()
	if _note_tween:
		_note_tween.kill()
	_note_tween = create_tween()
	_note_tween.tween_interval(3.4 if text.length() > 36 else 2.5)
	_note_tween.tween_property($Note, "modulate:a", 0.0, 0.5)
	_note_tween.tween_callback($Note.hide)


## Shows found / total, or hides the count when total is -1 (between areas).
func show_books(found: int, total: int) -> void:
	$BookIcon.visible = total >= 0
	$BookCount.visible = total >= 0
	if total < 0:
		return
	$BookCount.text = "%d / %d" % [found, total]


## Shows what the hero carries on the buttons and in the wheel.
## A slot stays empty until its item is picked up.
func show_items() -> void:
	var sword_icon: Sprite2D = $ActionButtons/Sword/Icon
	sword_icon.modulate.a = 1.0 if player.has_item(Items.SWORD) else 0.25
	var item_icon: Sprite2D = $ActionButtons/Item/Icon
	var next_tex: Texture2D = Items.icon(player.active_item) if player.active_item else null
	if item_icon.texture != next_tex and next_tex != null:
		item_icon.scale = Vector2(1.45, 1.45)
		create_tween().tween_property(item_icon, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	item_icon.texture = next_tex
	for id in slots:
		var slot: TextureButton = slots[id]
		var owned: bool = player.has_item(id)
		slot.disabled = not owned
		slot.texture_normal = SLOT_EMPTY if not owned else (SLOT_PICKED if id == player.active_item else SLOT)
		slot.get_node("Icon").texture = Items.icon(id) if owned else null
	$ItemWheel/Center/Name.text = Items.NAMES.get(player.active_item, "No item yet")


## Fills a gem's slot once it is found, with a lively pop bounce.
func show_gems() -> void:
	for gem: Sprite2D in $Gems.get_children():
		var found := Progress.has_gem(StringName(gem.name))
		var next_tex: Texture2D = load("res://art/ui/gem_%s.png" % (gem.name if found else "empty"))
		if found and gem.texture != null and gem.texture != next_tex:
			gem.scale = Vector2(1.75, 1.75)
			create_tween().tween_property(gem, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		gem.texture = next_tex


## Shows the total gold coins collected, popping the icon when a new coin is picked up.
func show_coins() -> void:
	var count := Progress.coins
	$CoinCount.text = str(count)
	_fit_coin_bar()
	if count > _coins_shown:
		$CoinIcon.scale = Vector2(1.5, 1.5)
		create_tween().tween_property($CoinIcon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_coins_shown = count


## Pauses the game while the wheel is open.
func open_wheel() -> void:
	if $Message.visible:
		return                  # the game is over, so leave it paused as it is
	show_items()
	$ActionButtons.hide()
	wheel.show()
	get_tree().paused = not Coop.in_session()      # your friend keeps playing in co-op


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
	close_map()
	$Joystick.hide()
	$ActionButtons.hide()
	$WheelButtonSpot.hide()
	$MapButton.hide()
	$Message/Box/Label.text = text
	_fit_message_card()
	$Message.show()
	$Message/Box/PlayAgain.grab_focus()    # so Enter works too


## The end message's card is as wide as its words, with room around them.
func _fit_message_card() -> void:
	var card := $Message.get_node_or_null("Card") as Control
	if not card:
		return
	var half: float = maxf($Message/Box/Label.get_minimum_size().x, 160.0) / 2 + 14
	var box: Control = $Message/Box
	box.offset_left = -half + 8
	box.offset_right = half - 8
	card.offset_left = -half
	card.offset_right = half


func _on_play_again_pressed() -> void:
	if Coop.play_again():
		return                  # in co-op the host starts it again on both phones
	get_tree().paused = false
	get_tree().reload_current_scene()


# --- Map ----------------------------------------------------------------------

var _paused_before_map := false


## Pauses the game and shows the whole map with the hero's place on it. While playing
## together the game keeps going, as with the wheel and settings.
func open_map() -> void:
	if $MapScreen.visible or $Message.visible or $Settings.visible or wheel.visible:
		return
	_paused_before_map = get_tree().paused
	get_tree().paused = _paused_before_map or not Coop.in_session()   # co-op keeps playing
	for control in [$Joystick, $ActionButtons, $WheelButtonSpot, $MapButton, $UpdateNotice]:
		control.hide()
	_show_top_bar(false)        # the map's title sits where the hearts are
	$MapScreen.open(get_parent())


func close_map() -> void:
	if not $MapScreen.visible:
		return
	$MapScreen.hide()
	_show_top_bar(true)
	get_tree().paused = _paused_before_map
	if not $Message.visible:
		for control in [$Joystick, $ActionButtons, $WheelButtonSpot, $MapButton]:
			control.show()


# --- Settings and updates ---------------------------------------------------

var _paused_before_settings := false
var _share_tween: Tween
var last_shared := ""                     # the last message Share with friends copied
static var _told_about_update := false    # stays set after Play again reloads the level


func open_settings() -> void:
	if $Settings.visible:
		return
	$UpdateNotice.hide()
	_paused_before_settings = get_tree().paused
	get_tree().paused = _paused_before_settings or not Coop.in_session()
	for control in [$Joystick, $ActionButtons, $WheelButtonSpot, $MapButton]:
		control.hide()
	_show_update_state()
	$Settings/Panel/Box/PlayTogether.text = "Playing together" if Coop.in_session() else "Play together"
	$Settings.show()
	var get_update: Button = $Settings/Panel/Box/GetUpdate
	(get_update if get_update.visible else $Settings/Panel/Box/CheckUpdates).grab_focus()


func close_settings() -> void:
	$Settings.hide()
	get_tree().paused = _paused_before_settings
	if not $Message.visible:
		$Joystick.show()
		$WheelButtonSpot.show()
		$MapButton.show()
		$ActionButtons.visible = not wheel.visible


## Settings has a Save files button, just above Close, back to the start screen.
func _add_save_files_button() -> void:
	var box := $Settings/Panel/Box
	var button: Button = box.get_node("Close").duplicate(0)
	button.name = "SaveFiles"
	button.text = "Save files"
	button.pressed.connect(_on_save_files_pressed)
	box.add_child(button)
	box.move_child(button, box.get_node("Close").get_index())


## Back to the start screen. Your game is already saved. It ends co-op first: a joiner
## goes back on its own, and a host stops hosting.
func _on_save_files_pressed() -> void:
	close_settings()
	var was_friends_game := not Progress.saving
	Coop.leave()
	if was_friends_game:
		return                  # leaving takes a joiner back to the start screen
	get_tree().paused = false
	get_tree().change_scene_to_file(Coop.START_SCREEN)


func _on_play_together_pressed() -> void:
	close_settings()
	Coop.open_menu()


## The message "Share with friends" copies, ready to paste into a text or a chat.
const SHARE_MESSAGE := "Check out RPG Playground, a little adventure game I'm making for Android! Download it here: %s (tap RpgPlayground.apk under Assets)."


func _on_share_pressed() -> void:
	last_shared = SHARE_MESSAGE % Updates.RELEASES_PAGE
	DisplayServer.clipboard_set(last_shared)
	# Says so on the button itself for a moment, where the player is looking.
	var share: Button = $Settings/Panel/Box/Share
	share.text = "Copied! Paste it"
	if _share_tween:
		_share_tween.kill()
	_share_tween = create_tween()
	_share_tween.tween_interval(2.5)
	_share_tween.tween_callback(func(): share.text = "Share with friends")


## Settings has a Graphics button in the 2.5D view: Full, or Lighter for slower phones
## (settings/graphics.gd). It sits just above Save files.
func _add_graphics_button() -> void:
	if not Graphics.matters():
		return
	var box := $Settings/Panel/Box
	var button: Button = box.get_node("Close").duplicate(0)
	button.name = "Graphics"
	button.text = Graphics.label()
	button.pressed.connect(_on_graphics_pressed)
	box.add_child(button)
	box.move_child(button, box.get_node("SaveFiles").get_index())
	Graphics.changed.connect(func(_lighter): button.text = Graphics.label())


func _on_graphics_pressed() -> void:
	Graphics.toggle()


func _on_check_updates_pressed() -> void:
	Updates.check()


func _on_get_update_pressed() -> void:
	Updates.open_release_page()


func _on_update_checked(state: int) -> void:
	var available: bool = state == Updates.State.UPDATE_AVAILABLE
	$Cog/UpdateDot.visible = available
	# Tell the player once, without stopping the game, when the launch check finds one.
	if available and not $Settings.visible and not _told_about_update:
		_told_about_update = true
		$UpdateNotice.text = "Update %s is ready" % Updates.latest_version
		$UpdateNotice.show()
		$UpdateNotice/NoticeTimer.start()
	_show_update_state()


func _show_update_state() -> void:
	var box := $Settings/Panel/Box
	var version := Updates.current_version()
	box.get_node("Version").text = "Version " + version if not Updates.is_dev_build() else "Editor build"
	var status: Label = box.get_node("Status")
	var get_update: Button = box.get_node("GetUpdate")
	var check: Button = box.get_node("CheckUpdates")
	get_update.visible = false
	check.disabled = false
	match Updates.state:
		Updates.State.NOT_CHECKED:
			status.text = "Not checked yet."
		Updates.State.CHECKING:
			status.text = "Checking..."
			check.disabled = true
		Updates.State.UP_TO_DATE:
			status.text = "You have the newest version."
		Updates.State.UPDATE_AVAILABLE:
			status.text = "%s is out. Obtainium can install it." % Updates.latest_version
			get_update.visible = true
		Updates.State.DEV_BUILD:
			status.text = "Newest release: %s." % Updates.latest_version
			get_update.visible = true
		Updates.State.FAILED:
			status.text = "Couldn't reach GitHub. Try again later."
