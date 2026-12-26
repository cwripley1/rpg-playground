class_name UiStyle
extends RefCounted
## The one look every screen shares: the start screen, settings, Play together, the map,
## the item wheel, the end message and the bar with hearts and gems. Panels are deep teal
## with a cream edge, round corners and a soft shadow, so they read over the bright 2.5D world
## as well as over the 2D one. Buttons are raised and press in, and the one in focus gets a
## gold edge. Change a color here and every screen follows.

const FONT := preload("res://art/font_normal.ttf")

const INK := Color(0.08, 0.11, 0.11)            # outlines and the darkest shade
const PANEL := Color(0.12, 0.17, 0.17, 0.94)
const EDGE := Color(0.93, 0.87, 0.72)           # cream, the panels' edge
const GOLD := Color(0.97, 0.79, 0.38)           # titles, focus and the picked item
const TEXT := Color(0.96, 0.93, 0.86)
const DIM := Color(0.96, 0.93, 0.86, 0.68)
const BUTTON := Color(0.22, 0.29, 0.28)
const BUTTON_LIT := Color(0.29, 0.38, 0.36)
const BUTTON_DOWN := Color(0.15, 0.2, 0.2)
const SHADE := Color(0.05, 0.08, 0.08, 0.62)    # dims the game behind a menu

static var _small: Theme
static var _big: Theme


## A panel: settings, the save files, the map's frame.
static func panel(margin := Vector4(8, 5, 8, 6)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.set_border_width_all(1)
	box.border_color = EDGE
	box.set_corner_radius_all(4)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 3
	box.shadow_offset = Vector2(0, 2)
	box.content_margin_left = margin.x
	box.content_margin_top = margin.y
	box.content_margin_right = margin.z
	box.content_margin_bottom = margin.w
	return box


## A lighter panel that sits on another, like a used save file when tapped.
static func panel_lit() -> StyleBoxFlat:
	var box := panel()
	box.bg_color = Color(0.2, 0.27, 0.26, 0.96)
	box.border_color = GOLD
	return box


## A glossy 3D dark-glass pill with a warm-gold bevel rim for HUD elements over the 2.5D world.
static func plate(radius := 7) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.12, 0.14, 0.72)
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 2
	box.border_color = Color(GOLD, 0.65)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	box.shadow_size = 3
	box.shadow_offset = Vector2(0, 2)
	return box


## A raised glossy medallion disc for displaying 3D-feeling items and Spirit Gems.
static func medallion(radius := 11) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.11, 0.18, 0.21, 0.85)
	box.border_width_left = 1
	box.border_width_top = 2
	box.border_width_right = 1
	box.border_width_bottom = 2
	box.border_color = Color(GOLD, 0.78)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	box.shadow_size = 3
	box.shadow_offset = Vector2(0, 2)
	return box


static func button(state: String) -> StyleBox:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(3)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 3.0
	box.border_color = INK
	match state:
		"normal", "disabled":
			box.bg_color = BUTTON if state == "normal" else Color(BUTTON, 0.5)
			box.border_width_bottom = 2         # its lower lip makes it look raised
		"hover":
			box.bg_color = BUTTON_LIT
			box.border_width_bottom = 2
		"pressed":
			box.bg_color = BUTTON_DOWN
			box.border_width_top = 2            # pressed in
			box.content_margin_top = 3.0
			box.content_margin_bottom = 2.0
		"focus":
			box.draw_center = false
			box.set_border_width_all(1)
			box.border_color = GOLD
			box.set_expand_margin_all(1)
	return box


## The small text theme of the menus: 8-pixel font, buttons, labels and panels.
static func small_theme() -> Theme:
	if _small == null:
		_small = _make_theme(8)
	return _small


## The large text theme of the notes, the book count and the end message.
static func big_theme() -> Theme:
	if _big == null:
		_big = _make_theme(16)
	return _big


static func _make_theme(font_size: int) -> Theme:
	var spaced := FontVariation.new()
	spaced.base_font = FONT
	spaced.spacing_space = 2
	var theme := Theme.new()
	theme.default_font = spaced
	theme.default_font_size = font_size
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "Button", button(state))
	theme.set_stylebox("hover_pressed", "Button", button("pressed"))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", TEXT)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_color("font_hover_pressed_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color(TEXT, 0.4))
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_outline_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", panel())
	theme.set_stylebox("panel", "Panel", panel())
	var line := StyleBoxLine.new()
	line.color = Color(GOLD, 0.6)
	line.thickness = 1
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", 3)
	return theme


## A menu's title in gold, with a thin gold line under it.
static func title(text: String, node_name := "Title") -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_title(label)
	return label


static func style_title(label: Label) -> void:
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 3)


static func underline() -> HSeparator:
	var line := HSeparator.new()
	line.name = "Line"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line
