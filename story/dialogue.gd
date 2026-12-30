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
const WISP_LISTEN := preload("res://art/sfx/kit_listen.wav")
const WISP_MUSIC := preload("res://art/music/wisp_theme.wav")
const VOICES := {
	StoryLines.KIT: [WISP_LISTEN],
	StoryLines.CORVIN: [
		preload("res://art/sfx/corvin_talk_1.wav"),
		preload("res://art/sfx/corvin_talk_2.wav"),
		preload("res://art/sfx/corvin_talk_3.wav"),
		preload("res://art/sfx/corvin_talk_4.wav"),
	],
	StoryLines.PAGE: [
		preload("res://art/sfx/page_tick_1.wav"),
		preload("res://art/sfx/page_tick_2.wav"),
	],
}
const VOICE_SETTINGS := {
	StoryLines.CORVIN: {"step": 0.108, "pitch_min": 0.94, "pitch_max": 1.04, "db": -2.0},
	StoryLines.PAGE: {"step": 0.068, "pitch_min": 0.92, "pitch_max": 1.12, "db": -8.0},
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
var voice_blips := 0            # how many voice syllables have played, for tests
var voice_player: AudioStreamPlayer  # last player triggered, for tests
var wisp_music: AudioStreamPlayer    # serene Night Elf melody while Kit speaks
var _music_was_paused := false
var _paused_level_music := false
var _kit_greeted := false
var _voice_players: Array[AudioStreamPlayer] = []
var _voice_slot := 0
var _voice_cooldown := 0.0
var _last_clip := -1
var _last_shown_chars := 0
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
	_build_voices()
	panel.hide()


func _build_voices() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Voice%d" % i
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_voice_players.append(p)
	voice_player = _voice_players[0]
	wisp_music = AudioStreamPlayer.new()
	wisp_music.name = "WispMusic"
	wisp_music.process_mode = Node.PROCESS_MODE_ALWAYS
	var theme_stream: AudioStream = WISP_MUSIC.duplicate()
	if theme_stream is AudioStreamWAV:
		theme_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		theme_stream.loop_end = int(12.0 * theme_stream.mix_rate)
	wisp_music.stream = theme_stream
	wisp_music.volume_db = -8.0
	add_child(wisp_music)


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
		_last_shown_chars = text.length()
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
	_last_shown_chars = 0
	_voice_cooldown = 0.0
	_last_clip = -1
	name_label.text = StoryLines.NAMES.get(speaker, "")
	var col: Color = SPEAKER_COLORS.get(speaker, UiStyle.GOLD)
	name_label.add_theme_color_override("font_color", col)
	accent_rule.color = Color(col, 0.35)
	portrait.texture = PORTRAITS.get(speaker)
	history.append([speaker, text])
	if speaker == StoryLines.KIT:
		if not _kit_greeted:
			_kit_greeted = true
			_play_kit_listen()
		_set_wisp_music(true)
	else:
		_kit_greeted = false
		_set_wisp_music(false)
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
	if _voice_cooldown > 0.0:
		_voice_cooldown = maxf(0.0, _voice_cooldown - delta)
	if shown < text.length():
		shown += delta * CHARS_PER_SECOND
		var count := mini(int(shown), text.length())
		if count > _last_shown_chars:
			_on_chars_typed(_last_shown_chars, count)
			_last_shown_chars = count
		_show_text()
	else:
		more.modulate.a = 0.62 + 0.38 * sin(Time.get_ticks_msec() / 240.0)


## Plays N64-style character talking syllables as letters appear, with brief natural
## pauses at punctuation and subtle pitch inflection for questions and exclamations.
func _on_chars_typed(from_idx: int, to_idx: int) -> void:
	var voiced_char := ""
	var voiced_idx := -1
	for i in range(from_idx, to_idx):
		var ch := text.substr(i, 1)
		if ch in [".", "!", "?"]:
			_voice_cooldown = maxf(_voice_cooldown, 0.09)
		elif ch == ",":
			_voice_cooldown = maxf(_voice_cooldown, 0.05)
		elif _is_speech_char(ch):
			voiced_char = ch
			voiced_idx = i
	if voiced_idx >= 0 and _voice_cooldown <= 0.0:
		_play_voice_blip(voiced_char, voiced_idx)


func _is_speech_char(ch: String) -> bool:
	var code := ch.unicode_at(0)
	return (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or (code >= 48 and code <= 57)


func _play_voice_blip(ch: String, idx: int) -> void:
	if speaker == StoryLines.KIT:
		return                  # Kit only says "Listen!" once + plays gentle Night Elf music
	var clips: Array = VOICES.get(speaker, [])
	if clips.is_empty() or _voice_players.is_empty():
		return
	var cfg: Dictionary = VOICE_SETTINGS.get(speaker, {"step": 0.08, "pitch_min": 0.95, "pitch_max": 1.08, "db": -3.0})
	# Pick a lively syllable from the character & position without repeating the previous clip
	var pick := (ch.unicode_at(0) + idx * 3 + voice_blips) % clips.size()
	if clips.size() > 1 and pick == _last_clip:
		pick = (pick + 1) % clips.size()
	_last_clip = pick
	# Inflect pitch slightly upward for questions / exclamations, down for quiet ellipses
	var tail := text.substr(idx, mini(14, text.length() - idx))
	var frac := float((ch.unicode_at(0) * 17 + idx * 7) % 100) / 100.0
	var pitch := lerpf(cfg.pitch_min, cfg.pitch_max, frac)
	if "?" in tail:
		pitch *= 1.08
	elif "!" in tail:
		pitch *= 1.05
	elif text.strip_edges() == "...":
		pitch *= 0.90
	var p := _voice_players[_voice_slot]
	_voice_slot = (_voice_slot + 1) % _voice_players.size()
	p.stream = clips[pick]
	p.pitch_scale = pitch
	p.volume_db = cfg.db
	p.play()
	voice_player = p
	voice_blips += 1
	_voice_cooldown = cfg.step


func _play_kit_listen() -> void:
	if _voice_players.is_empty():
		return
	var p := _voice_players[0]
	p.stream = WISP_LISTEN
	p.pitch_scale = randf_range(0.98, 1.06)
	p.volume_db = -3.0
	p.play()
	voice_player = p
	voice_blips += 1


func _set_wisp_music(active: bool) -> void:
	if wisp_music == null:
		return
	var level_music: AudioStreamPlayer = null
	if get_parent() and get_parent().get("main"):
		level_music = get_parent().main.get_node_or_null("Music") as AudioStreamPlayer
	if active:
		if not wisp_music.playing:
			if level_music and not _paused_level_music:
				_music_was_paused = level_music.stream_paused
				level_music.stream_paused = true
				_paused_level_music = true
			wisp_music.play()
	else:
		if wisp_music.playing:
			wisp_music.stop()
		if _paused_level_music:
			if level_music:
				level_music.stream_paused = _music_was_paused
			_paused_level_music = false


func _stop_voices() -> void:
	for p in _voice_players:
		if is_instance_valid(p):
			p.stop()
	_kit_greeted = false
	_set_wisp_music(false)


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
	_stop_voices()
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
