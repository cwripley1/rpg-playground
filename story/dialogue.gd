class_name Dialogue
extends CanvasLayer
## The story's pop-up box: the speaker's portrait and name, and their line typing out.
## A tap anywhere, or any key, shows the rest of the line, then goes on to the next one.
## story/story.gd adds one to the level as "Dialogue".
##
## Playing alone, the game pauses while the box is open. In co-op the world keeps going
## for your friend, and only your own hero waits (Player.held) until the box closes.

signal finished                 # the last line of a set was closed
signal line_shown(speaker: StringName, text: String)   # tests and screenshots listen

const PORTRAITS := {
	StoryLines.KIT: preload("res://art/story/kit_portrait.png"),
	StoryLines.CORVIN: preload("res://art/story/corvin_portrait.png"),
	StoryLines.PAGE: preload("res://art/story/page_portrait.png"),
}
const SPEAKER_COLORS := {
	StoryLines.KIT: Color(0.68, 0.98, 0.72),
	StoryLines.CORVIN: Color(0.78, 0.84, 0.96),
	StoryLines.PAGE: Color(0.98, 0.84, 0.48),
}
const CHARS_PER_SECOND := 52.0
## Tests set this: every line is logged and the box closes at once, without pausing,
## so a test can play through the story without tapping.
static var instant := false
const MARGIN := 6.0
const HEIGHT := 58.0

var player: Node                # this phone's hero, held still in co-op
var queue: Array = []           # lines still to show: [speaker, text]
var speaker: StringName = &""
var text := ""
var shown := 0.0                # how many characters are showing
var history: Array = []         # every line shown, for tests: [speaker, text]
var _paused_before := false
var _open := false
var _hidden_controls: Array[CanvasItem] = []

var panel: PanelContainer
var portrait: TextureRect
var name_label: Label
var accent_rule: ColorRect
var text_label: Label
var more: Label


func _ready() -> void:
	name = "Dialogue"
	layer = 20                  # over the HUD, under nothing
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	panel.hide()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiStyle.small_theme()
	add_child(root)

	panel = PanelContainer.new()
	panel.name = "Box"
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.13, 0.14, 0.95)
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 2
	box.border_color = Color(UiStyle.GOLD, 0.82)
	box.set_corner_radius_all(6)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 3)
	box.content_margin_left = 6.0
	box.content_margin_top = 5.0
	box.content_margin_right = 8.0
	box.content_margin_bottom = 4.0
	panel.add_theme_stylebox_override("panel", box)
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = MARGIN + 20.0
	panel.offset_right = -MARGIN - 20.0
	panel.offset_top = -HEIGHT - MARGIN
	panel.offset_bottom = -MARGIN
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)

	portrait = TextureRect.new()
	portrait.name = "Portrait"
	portrait.custom_minimum_size = Vector2(46, 46)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait)

	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)

	name_label = Label.new()
	name_label.name = "Speaker"
	name_label.add_theme_color_override("font_color", UiStyle.GOLD)
	name_label.add_theme_color_override("font_outline_color", UiStyle.INK)
	name_label.add_theme_constant_override("outline_size", 2)
	words.add_child(name_label)

	accent_rule = ColorRect.new()
	accent_rule.name = "Rule"
	accent_rule.custom_minimum_size = Vector2(0, 1)
	accent_rule.color = Color(UiStyle.GOLD, 0.35)
	accent_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(accent_rule)

	text_label = Label.new()
	text_label.name = "Text"
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.add_theme_color_override("font_color", UiStyle.TEXT)
	text_label.add_theme_color_override("font_outline_color", UiStyle.INK)
	text_label.add_theme_constant_override("outline_size", 1)
	words.add_child(text_label)

	more = Label.new()
	more.name = "More"
	more.text = "Tap to go on >"
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	more.add_theme_color_override("font_color", Color(0.97, 0.85, 0.52))
	more.add_theme_color_override("font_outline_color", UiStyle.INK)
	more.add_theme_constant_override("outline_size", 2)
	words.add_child(more)


func is_open() -> bool:
	return _open


## Shows these lines one after another. Lines given while the box is open wait their turn.
func say(lines: Array) -> void:
	if instant:
		for line in lines:
			history.append(line)
			line_shown.emit(line[0], line[1])
		finished.emit.call_deferred()
		return
	for line in lines:
		queue.append(line)
	if not _open:
		_open_box()
		_next()


## Shows the lines and waits until the last one is closed.
func say_and_wait(lines: Array) -> void:
	say(lines)
	if _open:
		await finished
	elif instant:
		await get_tree().process_frame


## A tap or a key: finish typing the line, or go on to the next.
func advance() -> void:
	if not _open:
		return
	if shown < text.length():
		shown = text.length()
		_show_text()
		return
	_next()


## Closes the box and drops any lines still waiting (tests, and leaving the level).
func close_all() -> void:
	queue.clear()
	if _open:
		_close_box()


func _next() -> void:
	if queue.is_empty():
		_close_box()
		return
	var line: Array = queue.pop_front()
	speaker = line[0]
	text = line[1]
	shown = 0.0
	name_label.text = StoryLines.NAMES.get(speaker, "")
	var col: Color = SPEAKER_COLORS.get(speaker, UiStyle.GOLD)
	name_label.add_theme_color_override("font_color", col)
	accent_rule.color = Color(col, 0.35)
	portrait.texture = PORTRAITS.get(speaker)
	history.append([speaker, text])
	_show_text()
	line_shown.emit(speaker, text)


func _show_text() -> void:
	var count := mini(int(shown), text.length())
	text_label.text = text
	text_label.visible_characters = count
	more.modulate.a = 1.0 if count >= text.length() else 0.0


func _process(delta: float) -> void:
	if not _open:
		return
	if shown < text.length():
		shown += delta * CHARS_PER_SECOND
		_show_text()
	else:
		more.modulate.a = 0.62 + 0.38 * sin(Time.get_ticks_msec() / 240.0)


func _open_box() -> void:
	_open = true
	_hide_hud_clutter()
	panel.show()
	if _in_coop():
		_hold(true)             # the friend keeps playing; only this hero waits
	else:
		_paused_before = get_tree().paused
		get_tree().paused = true


func _close_box() -> void:
	_open = false
	panel.hide()
	_restore_hud_clutter()
	if _in_coop():
		_hold.call_deferred(false)  # a frame later, so the closing tap doesn't swing the sword
	else:
		get_tree().paused = _paused_before
	finished.emit()


## Hides bottom touch controls (and any lingering banner note) so they never bleed
## behind the dialogue panel, remembering only the ones that were visible.
func _hide_hud_clutter() -> void:
	_hidden_controls.clear()
	var hud := _hud()
	if hud == null:
		return
	for node_name in ["Joystick", "ActionButtons", "WheelButtonSpot"]:
		var c := hud.get_node_or_null(node_name) as CanvasItem
		if c and c.visible:
			c.hide()
			_hidden_controls.append(c)
	var note := hud.get_node_or_null("Note") as CanvasItem
	if note and note.visible:
		note.hide()


func _restore_hud_clutter() -> void:
	var hud := _hud()
	var menu_open := false
	if hud:
		for node_name in ["Settings", "MapScreen", "ItemWheel", "Message"]:
			var overlay := hud.get_node_or_null(node_name) as CanvasItem
			if overlay and overlay.visible:
				menu_open = true
				break
	if not menu_open:
		for c in _hidden_controls:
			if is_instance_valid(c):
				c.show()
	_hidden_controls.clear()


func _hud() -> Node:
	if get_parent() and get_parent().get("main"):
		return get_parent().main.get_node_or_null("HUD")
	return null


## Looked up by path, so tests can use this class before the autoloads are set up.
func _in_coop() -> bool:
	var coop := get_node_or_null(^"/root/Coop")
	return coop != null and coop.in_session()


func _hold(on: bool) -> void:
	if is_instance_valid(player) and "held" in player:
		player.held = on


func _input(event: InputEvent) -> void:
	if not _open:
		return
	var pressed := false
	if event is InputEventScreenTouch:
		pressed = event.pressed
	elif event is InputEventMouseButton:
		# a tap on a phone also arrives as a pretend mouse click; count it once
		pressed = event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION
	elif event is InputEventKey:
		pressed = event.pressed and not event.echo
	if pressed:
		advance()
		get_viewport().set_input_as_handled()
