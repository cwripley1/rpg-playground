extends ColorRect
## The Play together screens, opened from the settings cog: host a game, join one
## found on the Wi-Fi or by typed address, and leave. The level's CoopLevel adds it.
## While it is open the game waits, unless two phones are already playing together.

const BUTTON_HEIGHT := 16
const LOOKING := "Looking for games on this Wi-Fi..."

var _box: VBoxContainer
var _title: Label
var _status: Label
var _games: VBoxContainer
var _address: LineEdit
var _view := ""
var _paused_before := false
var join_only := false          # opened from the start screen: only joining, and Back closes it


func _init() -> void:
	name = "CoopMenu"
	color = UiStyle.SHADE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


## Takes its look from the settings screen, so the two match.
func build(settings: Control) -> void:
	if settings:
		theme = settings.theme
	var panel := PanelContainer.new()
	panel.name = "Panel"
	if settings and settings.has_node("Panel"):
		panel.add_theme_stylebox_override("panel", settings.get_node("Panel").get_theme_stylebox("panel"))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	_box = VBoxContainer.new()
	_box.name = "Box"
	_box.add_theme_constant_override("separation", 3)
	_box.custom_minimum_size = Vector2(180, 0)
	panel.add_child(_box)
	Coop.games_changed.connect(_on_games_changed)
	Coop.failed.connect(_on_failed)


func _exit_tree() -> void:
	for pair in [[Coop.games_changed, _on_games_changed], [Coop.failed, _on_failed]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


func open() -> void:
	if not visible:
		_paused_before = get_tree().paused
	get_tree().paused = _paused_before or not Coop.in_session()
	show()
	if Coop.in_session():
		show_playing()
	elif Coop.state == Coop.State.HOSTING:
		show_hosting()
	else:
		show_choose()


## Opens straight on Join a game, for the start screen, where there's no game to host.
func open_join() -> void:
	join_only = true
	if not visible:
		_paused_before = get_tree().paused
	show()
	show_join()


func close() -> void:
	if Coop.is_browsing():
		Coop.stop_browsing()
	hide()
	get_tree().paused = _paused_before


# --- The views ---------------------------------------------------------------

func show_choose(status := "") -> void:
	_start_view("choose", "Play together")
	_label("Two phones on the same Wi-Fi, with the same version of the game.", true)
	_status = _label(status, true)
	_status.name = "Status"
	_button("Host a game", "Host", _on_host_pressed)
	_button("Join a game", "Join", show_join)
	_button("Back", "Back", close)


func show_hosting() -> void:
	_start_view("hosting", "Hosting a game")
	_label("Waiting for a friend. On their phone: settings, Play together, Join a game.", true)
	var addresses := Coop.local_addresses()
	_label("This phone: " + (addresses[0] if addresses else "not on Wi-Fi"))
	_button("Stop hosting", "StopHosting", _on_stop_hosting_pressed)
	_button("Back to the game", "Back", close)


func show_join(status := "") -> void:
	_start_view("join", "Join a game")
	_status = _label(status, true)
	_status.name = "Status"
	_games = VBoxContainer.new()
	_games.name = "Games"
	_games.add_theme_constant_override("separation", 3)
	_box.add_child(_games)
	_address = LineEdit.new()
	_address.name = "Address"
	_address.placeholder_text = "Or type the host's address"
	_address.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_address.text_submitted.connect(func(_text): _on_join_address_pressed())
	_box.add_child(_address)
	_button("Join this address", "JoinAddress", _on_join_address_pressed)
	_button("Back", "Back", _on_join_back_pressed)
	if not Coop.is_browsing():
		Coop.start_browsing()
	_on_games_changed()


func show_joining(address: String) -> void:
	_start_view("joining", "Joining")
	_label("Connecting to %s..." % address, true)
	_button("Cancel", "Cancel", _on_cancel_join_pressed)


func show_playing() -> void:
	_start_view("playing", "Playing together")
	_label("With " + (Coop.friend_name if Coop.friend_name != "" else "your friend"), true)
	_button("Leave co-op", "Leave", _on_leave_pressed)
	_button("Back to the game", "Back", close)


# --- Buttons ----------------------------------------------------------------

func _on_host_pressed() -> void:
	if Coop.host():
		show_hosting()


func _on_stop_hosting_pressed() -> void:
	Coop.leave()
	show_choose()


func _on_join_back_pressed() -> void:
	Coop.stop_browsing()
	if join_only:
		close()
	else:
		show_choose()


func _on_join_address_pressed() -> void:
	_join(_address.text)


func _join(address: String) -> void:
	address = address.strip_edges()
	Coop.join(address)
	if Coop.state == Coop.State.JOINING:
		show_joining(address)


func _on_cancel_join_pressed() -> void:
	Coop.leave()
	show_join()


func _on_leave_pressed() -> void:
	Coop.leave()
	close()


func _on_games_changed() -> void:
	if _view != "join" or not is_instance_valid(_games):
		return
	for child in _games.get_children():
		_games.remove_child(child)
		child.queue_free()
	for address in Coop.games:
		var game: Dictionary = Coop.games[address]
		var button := _button("%s  %s" % [game.name, address], "Game", _join.bind(address), _games)
		if game.version != Coop.version():
			button.text += "  (v%s)" % game.version     # it will be refused; say why up front
	if _status.text == "" or _status.text == LOOKING:
		_status.text = "" if Coop.games else LOOKING


func _on_failed(reason: String) -> void:
	if not visible:
		return
	if _view in ["joining", "join"] or join_only:
		show_join(reason)
	else:
		show_choose(reason)


# --- Helpers ----------------------------------------------------------------

func _start_view(view: String, title: String) -> void:
	_view = view
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_title = _label(title)
	_title.name = "Title"
	UiStyle.style_title(_title)


func _label(text: String, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(150, 0)
	_box.add_child(label)
	return label


func _button(text: String, node_name: String, action: Callable, parent: Control = null) -> Button:
	var button := Button.new()
	button.text = text
	button.name = node_name
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	button.pressed.connect(action)
	(parent if parent else _box).add_child(button)
	return button
