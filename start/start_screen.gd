extends Control
## The first screen: three save files. Tap an empty one to start a new game there, or
## a used one to carry on. Each used one shows its gems, books, hearts and items at a glance,
## and has a Delete button that asks first. "Join a friend" joins a co-op game on the
## same Wi-Fi without a save file: the friend's phone keeps the progress.

const LEVEL := "res://main.tscn"
const MENU := preload("res://net/coop_menu.gd")
const FONT := preload("res://art/font_normal.ttf")
const BOOK := preload("res://art/book.png")
const HEART := preload("res://art/heart.png")
const SLOT_SIZE := Vector2(92, 76)

var menu: ColorRect             # the Play together screens, opened at Join a game
var _slots: HBoxContainer
var _confirm: ColorRect         # "Delete save file N?"
var _deleting := 0
var _panel_style: StyleBoxFlat


func _ready() -> void:
	get_tree().paused = false
	name = "StartScreen"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.small_theme()
	_panel_style = UiStyle.panel()
	_build()
	show_slots()


## Starts the level from save file `number`: a new game if it's empty.
func play(number: int) -> void:
	Progress.use_slot(number)
	get_tree().change_scene_to_file(LEVEL)


## Asks before deleting a save file.
func ask_delete(number: int) -> void:
	_deleting = number
	_confirm.get_node("Panel/Box/Question").text = "Delete save file %d?\nIts gems, books and items are lost." % number
	_confirm.show()
	_confirm.get_node("Panel/Box/Buttons/Keep").grab_focus()


func _on_delete_confirmed() -> void:
	Progress.delete_slot(_deleting)
	_confirm.hide()
	show_slots()


func _on_delete_cancelled() -> void:
	_confirm.hide()


func join_friend() -> void:
	menu.open_join()


## Draws the three save files from what's on the phone now.
func show_slots() -> void:
	for child in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for number in range(1, Progress.SLOT_COUNT + 1):
		_slots.add_child(_slot(number, Progress.slot_summary(number)))


# --- Building the screen ----------------------------------------------------

func _build() -> void:
	var back := Backdrop.new()
	back.name = "Backdrop"
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var title := Label.new()
	title.name = "Title"
	title.text = "RPG Playground"
	title.add_theme_font_size_override("font_size", 16)
	UiStyle.style_title(title)
	title.add_theme_constant_override("outline_size", 5)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "Pick a save file"
	hint.add_theme_color_override("font_outline_color", UiStyle.INK)
	hint.add_theme_constant_override("outline_size", 3)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	_slots = HBoxContainer.new()
	_slots.name = "Slots"
	_slots.add_theme_constant_override("separation", 6)
	_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_slots)
	var join := Button.new()
	join.name = "Join"
	join.text = "Join a friend"
	join.custom_minimum_size = Vector2(110, 16)
	join.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	join.pressed.connect(join_friend)
	box.add_child(join)
	var version := Label.new()
	version.name = "Version"
	version.text = "Editor build" if Updates.is_dev_build() else "Version " + Updates.current_version()
	version.add_theme_color_override("font_color", UiStyle.DIM)
	version.add_theme_color_override("font_outline_color", UiStyle.INK)
	version.add_theme_constant_override("outline_size", 3)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.position -= Vector2(4, 2)
	add_child(version)
	_confirm = _make_confirm()
	add_child(_confirm)
	# The Play together screens take their look from a node with this theme and a Panel.
	var look := Control.new()
	look.name = "Look"
	look.theme = theme
	look.visible = false
	var look_panel := PanelContainer.new()
	look_panel.name = "Panel"
	look_panel.add_theme_stylebox_override("panel", _panel_style)
	look.add_child(look_panel)
	add_child(look)
	menu = MENU.new()
	menu.build(look)
	add_child(menu)


## One save file: a big button showing what it holds, and a Delete button under a used one.
func _slot(number: int, summary: Dictionary) -> Control:
	var column := VBoxContainer.new()
	column.name = "Slot%d" % number
	column.add_theme_constant_override("separation", 3)
	var button := Button.new()
	button.name = "Play"
	button.custom_minimum_size = SLOT_SIZE
	for state in ["normal", "focus"]:
		button.add_theme_stylebox_override(state, _panel_style)
	var lit := UiStyle.panel_lit()
	for state in ["hover", "pressed"]:
		button.add_theme_stylebox_override(state, lit)
	button.pressed.connect(play.bind(number))
	column.add_child(button)
	var inside := VBoxContainer.new()
	inside.name = "Inside"
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	inside.add_theme_constant_override("separation", 3)
	button.add_child(inside)
	_text(inside, "File %d" % number, "Name")
	if summary.empty:
		_text(inside, "New game", "Status").modulate = Color(1, 1, 1, 0.75)
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0, 16)
		column.add_child(spacer)        # keeps the three files lined up
		return column
	var gems := HBoxContainer.new()
	gems.name = "Gems"
	gems.alignment = BoxContainer.ALIGNMENT_CENTER
	gems.add_theme_constant_override("separation", 2)
	gems.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gem in Progress.GEMS:
		var icon := TextureRect.new()
		icon.name = String(gem)
		icon.texture = load("res://art/ui/gem_%s.png" % (gem if gem in summary.found_gems else &"empty"))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gems.add_child(icon)
	inside.add_child(gems)
	var counts := HBoxContainer.new()   # books and hearts side by side
	counts.name = "Counts"
	counts.alignment = BoxContainer.ALIGNMENT_CENTER
	counts.add_theme_constant_override("separation", 8)
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(counts)
	_counted(counts, BOOK, "%d/%d" % [summary.books, Progress.BOOKS_IN_GAME], "Books")
	var heart := AtlasTexture.new()
	heart.atlas = HEART
	heart.region = Rect2(64, 0, 16, 16)  # the full heart
	_counted(counts, heart, str(summary.hearts), "Hearts")
	_text(inside, "%d of %d items" % [summary.items, Items.NAMES.size()], "Items")
	var delete := Button.new()
	delete.name = "Delete"
	delete.text = "Delete"
	delete.custom_minimum_size = Vector2(0, 16)
	delete.pressed.connect(ask_delete.bind(number))
	column.add_child(delete)
	return column


func _text(parent: Control, text: String, node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _counted(parent: Control, icon_texture: Texture2D, text: String, node_name: String) -> void:
	var row := HBoxContainer.new()
	row.name = node_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = icon_texture
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(10, 10)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	_text(row, text, "Count")
	parent.add_child(row)


func _make_confirm() -> ColorRect:
	var shade := ColorRect.new()
	shade.name = "Confirm"
	shade.color = UiStyle.SHADE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", _panel_style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	shade.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var question := Label.new()
	question.name = "Question"
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(question)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 6)
	box.add_child(buttons)
	for pair in [["Keep", "Keep it", _on_delete_cancelled], ["Delete", "Delete", _on_delete_confirmed]]:
		var button := Button.new()
		button.name = pair[0]
		button.text = pair[1]
		button.custom_minimum_size = Vector2(56, 16)
		button.pressed.connect(pair[2])
		buttons.add_child(button)
	return shade


## Behind the save files: a warm evening sky over rolling hills with little trees, in the
## colors of the 2.5D world. The hills drift slowly, nearest fastest. Drawn here, so it needs
## no picture and fits any screen shape.
class Backdrop extends Control:
	const SKY_TOP := Color(0.27, 0.43, 0.66)
	const SKY_LOW := Color(0.93, 0.74, 0.52)
	const HILLS := [Color(0.36, 0.47, 0.42), Color(0.25, 0.41, 0.27), Color(0.17, 0.30, 0.19)]
	const SPEEDS := [1.5, 3.0, 5.0]       # pixels a second
	var time := 0.0

	func _process(delta: float) -> void:
		time += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var low := h * 0.74            # the sky fades from blue to a warm glow above the hills
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, low), Vector2(0, low)]),
				PackedColorArray([SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW]))
		draw_rect(Rect2(0, low, w, h - low), SKY_LOW)
		for layer in HILLS.size():
			var base := h * (0.62 + layer * 0.12)
			var shift: float = time * SPEEDS[layer]
			var points := PackedVector2Array()
			var x := -8.0
			while x <= w + 8.0:
				var y := base - 9.0 * sin((x + shift) * 0.021 + layer * 1.7) - 4.0 * sin((x + shift) * 0.057 + layer)
				points.append(Vector2(x, y))
				x += 6.0
			points.append(Vector2(w + 8, h))
			points.append(Vector2(-8, h))
			draw_colored_polygon(points, HILLS[layer] as Color)
			# A few low-poly trees along the two nearer ridges.
			if layer > 0:
				var gap := 37.0 + layer * 11.0
				var tx := -fposmod(shift, gap) - gap
				var n := 0
				while tx < w + gap:
					n += 1
					if n % 3 != 1:
						var ty := base - 9.0 * sin((tx + shift) * 0.021 + layer * 1.7) - 4.0 * sin((tx + shift) * 0.057 + layer)
						var tall := 9.0 + layer * 3.0 + (n % 2) * 3.0
						draw_colored_polygon(PackedVector2Array([Vector2(tx - tall * 0.42, ty + 2),
								Vector2(tx, ty - tall), Vector2(tx + tall * 0.42, ty + 2)]), (HILLS[layer] as Color).darkened(0.18))
					tx += gap
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.INK, 0.22))   # keeps the text easy to read
