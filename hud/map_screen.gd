extends Control
## The map screen: a small drawing of the whole level with a blinking marker where the
## hero is. The HUD opens and closes it, and the game is paused while it shows.
##
## The drawing is made each time it opens from the level's own tile layers (Ground, Water and
## Obstacles), one dot per tile in that tile's own color, so anything painted or added to
## the map shows up by itself. Area names come from the level's Areas, a gem shows next
## to each area whose Spirit Gem is found, and a red mark shows on each blocker that is
## still in the way (see still_blocks). Any node in the "map_marker" group (a co-op friend's hero, later)
## gets a blue marker too, and a small book shows for each book still to find.
##
## Tapping an area opens its own map, drawn with the real tiles, which can be pinched
## (or mouse-wheeled) to zoom in and out and dragged to move around. Back returns to
## the whole map.

const AREA_NAMES := {
	"Shrine": "Shrine", "StoneGrove": "Stone Grove", "GaleCliffs": "Gale Cliffs",
	"TideLake": "Tide Lake", "EmberCaves": "Ember Caves",
}
const AREA_GEMS := {
	"StoneGrove": &"stone", "GaleCliffs": &"gale", "TideLake": &"tide", "EmberCaves": &"ember",
}
const TOP := 20.0               # room above the map for the title
const BOTTOM := 14.0            # room below it for the hint
const HERO_COLOR := Color(0.95, 0.2, 0.2)
const MARKER_COLOR := Color(0.3, 0.6, 1.0)
const BLOCKER_COLOR := Color(0.85, 0.15, 0.15)
const INK := Color(0.08, 0.11, 0.11)
const PAPER := Color(0.91, 0.89, 0.83)
const BOOK := preload("res://art/book.png")
const MAX_ZOOM := 2.0           # screen pixels per world pixel, zoomed all the way in
const WHEEL_STEP := 1.25        # how much one mouse wheel notch zooms

signal closed

var level: Node2D               # the level whose map is drawn; set by the HUD
var map_texture: ImageTexture   # one pixel per tile
var cells := Rect2i()           # the tiles the map covers
var tile := Vector2(16, 16)     # tile size in the world
var map_rect := Rect2()         # where the map is drawn on screen
var _colors := {}               # [layer, source, atlas] -> the tile's color
var _images := {}               # source id -> its texture's image
var _time := 0.0

# The area map: "" while the whole map shows, else the area's name, like "TideLake".
var area := ""
var view_center := Vector2.ZERO # the place in the world at the middle of the area map
var view_scale := 1.0           # screen pixels per world pixel on the area map
var fit_scale := 1.0            # the scale that fits the whole area in view
var _touches := {}              # finger index -> where it is, for dragging and pinching
var _back: Button
var _card := UiStyle.panel()    # the frame the map sits in


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gui_input.connect(_on_gui_input)
	resized.connect(queue_redraw)
	_back = Button.new()
	_back.name = "Back"
	_back.text = "< Whole map"
	_back.position = Vector2(4, 3)
	_back.custom_minimum_size = Vector2(0, 14)
	_back.hide()
	_back.pressed.connect(show_whole_map)
	add_child(_back)


func open(for_level: Node2D) -> void:
	level = for_level
	if is_dungeon_level():
		area = ""
		_touches.clear()
		if _back:
			_back.hide()
		_time = 0.0
		show()
		queue_redraw()
		return
	build()
	layout_whole_map()
	_time = 0.0
	show_whole_map()
	show()
	queue_redraw()


func is_dungeon_level() -> bool:
	return level != null and level.has_method("current_dungeon_room")


## Draws the level's tiles into map_texture.
func build() -> void:
	var layers: Array[TileMapLayer] = []
	for layer_name in ["Ground", "Water", "Obstacles"]:
		var layer := level.get_node_or_null(layer_name) as TileMapLayer
		if layer:
			layers.append(layer)
	if layers.is_empty():
		return
	tile = Vector2(layers[0].tile_set.tile_size)
	cells = layers[0].get_used_rect()
	for layer in layers:
		cells = cells.merge(layer.get_used_rect())
	var image := Image.create(max(cells.size.x, 1), max(cells.size.y, 1), false, Image.FORMAT_RGBA8)
	image.fill(INK)
	for layer in layers:
		var colors := {}
		for cell in layer.get_used_cells():
			var color := tile_color(layer, cell)
			if color.a > 0.0:
				colors[cell] = color
		for cell in colors:
			# Big things like trees are drawn from several tiles, each a different part of
			# the picture, so solid things take the average of their solid neighbors.
			var color: Color = colors[cell]
			if layer.name == "Obstacles":
				var sum := Color(0, 0, 0, 0)
				var count := 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var near: Vector2i = cell + Vector2i(dx, dy)
						if near in colors:
							sum += colors[near]
							count += 1
				color = Color(sum.r / count, sum.g / count, sum.b / count, 1.0)
			image.set_pixelv(cell - cells.position, color)
	map_texture = ImageTexture.create_from_image(image)


## The average color of a tile's picture, skipping see-through pixels.
func tile_color(layer: TileMapLayer, cell: Vector2i) -> Color:
	var source_id := layer.get_cell_source_id(cell)
	var atlas := layer.get_cell_atlas_coords(cell)
	var key := [layer.name, source_id, atlas]
	if key in _colors:
		return _colors[key]
	var color := Color(0, 0, 0, 0)
	var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource
	if source and source.texture:
		var id := "%s/%d" % [layer.name, source_id]
		if id not in _images:
			_images[id] = source.texture.get_image()
		var image: Image = _images[id]
		if image:
			var region := source.get_tile_texture_region(atlas)
			var sum := Color(0, 0, 0, 0)
			var count := 0
			for y in range(region.position.y, region.end.y):
				for x in range(region.position.x, region.end.x):
					var pixel := image.get_pixel(x, y)
					if pixel.a > 0.5:
						sum += pixel
						count += 1
			if count > 0:
				color = Color(sum.r / count, sum.g / count, sum.b / count, 1.0)
				if layer.name == "Obstacles":
					color = color.darkened(0.35)    # so trees and rocks read as solid
	_colors[key] = color
	return color


## Turns a place in the world into a point on the map.
func to_map(world: Vector2) -> Vector2:
	var at := world / tile - Vector2(cells.position)
	return map_rect.position + at * map_rect.size / Vector2(cells.size)


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


## Sets map_rect: the biggest whole number of screen pixels per tile that fits.
func layout_whole_map() -> void:
	var room := size - Vector2(16, TOP + BOTTOM)
	var scale_by: float = max(1.0, floor(min(room.x / cells.size.x, room.y / cells.size.y)))
	var map_size := Vector2(cells.size) * scale_by
	map_rect = Rect2(Vector2((size.x - map_size.x) / 2, TOP + (room.y - map_size.y) / 2), map_size)


# --- The area map -------------------------------------------------------------

## The screen box that the area map is drawn in.
func view_rect() -> Rect2:
	return Rect2(Vector2(8, TOP), size - Vector2(16, TOP + BOTTOM))


## An area's box in the world, from its zone in the level's Areas.
func area_world_rect(area_name: String) -> Rect2:
	var zone := level.get_node_or_null("Areas/" + area_name) as Node2D
	var shape := zone.get_node_or_null("Shape") as CollisionShape2D if zone else null
	if not shape or not shape.shape is RectangleShape2D:
		return Rect2()
	var half: Vector2 = shape.shape.size / 2
	return Rect2(zone.position - half, half * 2)


## The area under a point on the whole map, or "".
func area_at(point: Vector2) -> String:
	var areas := level.get_node_or_null("Areas")
	if areas:
		for zone in areas.get_children():
			var box := area_world_rect(zone.name)
			if box.has_area() and Rect2(to_map(box.position), Vector2.ZERO).expand(to_map(box.end)).has_point(point):
				return zone.name
	return ""


func open_area(area_name: String) -> void:
	var box := area_world_rect(area_name)
	if not box.has_area():
		return
	area = area_name
	_touches.clear()
	var view := view_rect()
	fit_scale = min(view.size.x / box.size.x, view.size.y / box.size.y)
	view_scale = fit_scale
	view_center = box.get_center()
	_keep_in_bounds()
	_back.show()
	queue_redraw()


func show_whole_map() -> void:
	area = ""
	_touches.clear()
	if _back:
		_back.hide()
	queue_redraw()


func min_zoom() -> float:
	return fit_scale * 0.5


## Zooms the area map by factor, keeping the place under the screen point still.
func zoom_at(point: Vector2, factor: float) -> void:
	var world := screen_to_world(point)
	view_scale = clamp(view_scale * factor, min_zoom(), max(MAX_ZOOM, fit_scale))
	view_center = world - (point - view_rect().get_center()) / view_scale
	_keep_in_bounds()
	queue_redraw()


## Moves the area map with a finger or the mouse, by a distance on the screen.
func pan(by: Vector2) -> void:
	view_center -= by / view_scale
	_keep_in_bounds()
	queue_redraw()


## Keeps the area map from showing past the edges of the level where it can.
func _keep_in_bounds() -> void:
	var world := Rect2(Vector2(cells.position) * tile, Vector2(cells.size) * tile)
	var half := view_rect().size / 2 / view_scale
	for axis in 2:
		if world.size[axis] > half[axis] * 2:
			view_center[axis] = clamp(view_center[axis], world.position[axis] + half[axis], world.end[axis] - half[axis])
		else:
			view_center[axis] = world.get_center()[axis]


func screen_to_world(point: Vector2) -> Vector2:
	return view_center + (point - view_rect().get_center()) / view_scale


## Where a place in the world shows on the screen, on whichever map is open.
func to_screen(world: Vector2) -> Vector2:
	if area == "":
		return to_map(world)
	return view_rect().get_center() + (world - view_center) * view_scale


# --- Drawing ------------------------------------------------------------------

func _draw() -> void:
	if not level:
		return
	if is_dungeon_level():
		_draw_dungeon_map()
		return
	if not map_texture:
		return
	# The game stays in view, dimmed, behind a card that holds the map (hud/ui_style.gd).
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.8))
	if area == "":
		layout_whole_map()
	draw_style_box(_card, (map_rect if area == "" else view_rect()).grow(4))
	if area == "":
		_draw_whole_map()
	else:
		_draw_area_map()
	_draw_things()
	if area == "":
		_draw_area_names()
	_draw_hero()
	_draw_titles()


## Draws the Rootstone Hollow room map, showing rooms already visited and the hero's room.
func _draw_dungeon_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.82))
	var box := view_rect()
	draw_style_box(_card, box.grow(4))
	var rooms: Dictionary = level.ROOM_INFO
	var cur: String = level.current_dungeon_room()
	var cell_sz := Vector2(56, 22)
	var gap := Vector2(14, 6)
	var grid_w := 3 * cell_sz.x + 2 * gap.x
	var grid_h := 5 * cell_sz.y + 4 * gap.y
	var origin := box.position + (box.size - Vector2(grid_w, grid_h)) * 0.5

	var room_center := func(id: String) -> Vector2:
		var g: Vector2i = rooms[id].grid
		return origin + Vector2(g.x * (cell_sz.x + gap.x), g.y * (cell_sz.y + gap.y)) + cell_sz * 0.5

	# Draw links between visited rooms
	for id in rooms:
		if not Progress.has_visited_dungeon_room(StringName(id)):
			continue
		var a: Vector2 = room_center.call(id)
		for nb in rooms[id].links:
			if Progress.has_visited_dungeon_room(StringName(nb)):
				var b: Vector2 = room_center.call(nb)
				draw_line(a, b, Color(0.55, 0.65, 0.52), 2.5)

	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size", "Label")
	for id in rooms:
		if not Progress.has_visited_dungeon_room(StringName(id)):
			continue
		var c: Vector2 = room_center.call(id)
		var r := Rect2(c - cell_sz * 0.5, cell_sz)
		var is_cur: bool = (String(id) == cur)
		var fill := Color(0.32, 0.52, 0.34) if is_cur else Color(0.20, 0.28, 0.22)
		var border := UiStyle.GOLD if is_cur else Color(0.52, 0.60, 0.50)
		draw_rect(r, border)
		draw_rect(r.grow(-1.5), fill)
		var label_txt: String = rooms[id].name
		draw_string(font, Vector2(r.position.x + 2, c.y + 3), label_txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4, font_size - 1, PAPER)
		if id == "9" and Progress.has_gem(&"stone"):
			var icon: Texture2D = load("res://art/ui/gem_stone.png")
			draw_texture(icon, Vector2(r.end.x - 12, r.position.y + 4))
		if is_cur:
			var pulse := fposmod(_time, 1.0)
			var dot := Vector2(r.position.x + 7, c.y)
			draw_arc(dot, 2.5 + pulse * 3.5, 0, TAU, 16, Color(HERO_COLOR, 1.0 - pulse), 1.0)
			draw_circle(dot, 2.5, HERO_COLOR if fposmod(_time, 0.8) < 0.6 else PAPER)

	var heading := "Rootstone Hollow: %s" % rooms.get(cur, {}).get("name", cur)
	var hint := "Tap anywhere to close."
	draw_string_outline(font, Vector2(0, 13), heading, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 3, INK)
	draw_string(font, Vector2(0, 13), heading, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, UiStyle.GOLD)
	draw_string(font, Vector2(0, size.y - 4), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, UiStyle.DIM)


func _draw_whole_map() -> void:
	draw_texture_rect(map_texture, map_rect, false)


## Area names, and the gem of each area once it is found, over everything else.
func _draw_area_names() -> void:
	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size", "Label")
	var areas := level.get_node_or_null("Areas")
	if areas:
		for zone in areas.get_children():
			var box := area_world_rect(zone.name)
			if not box.has_area():
				continue
			var top := to_map(box.position)
			var center := Vector2(to_map(box.get_center()).x, top.y + 8)    # near the area's top
			var title: String = AREA_NAMES.get(String(zone.name), String(zone.name).capitalize())
			var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var gem: StringName = AREA_GEMS.get(String(zone.name), &"")
			var gem_width := 11.0 if gem else 0.0
			var left := center.x - (width + gem_width) / 2
			draw_string_outline(font, Vector2(left, center.y + 3), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, INK)
			draw_string(font, Vector2(left, center.y + 3), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)
			if gem:
				var found := Progress.has_gem(gem)
				var icon: Texture2D = load("res://art/ui/gem_%s.png" % (gem if found else &"empty"))
				draw_texture(icon, Vector2(left + width + 2, center.y - 6))


## The area map, drawn tile by tile with the level's own tile pictures, then the chests
## and blockers with their own pictures.
func _draw_area_map() -> void:
	var view := view_rect()
	var top_left := screen_to_world(view.position)
	var bottom_right := screen_to_world(view.end)
	for layer_name in ["Ground", "Water", "Obstacles"]:
		var layer := level.get_node_or_null(layer_name) as TileMapLayer
		if not layer:
			continue
		var from := Vector2i((top_left / tile).floor()) - Vector2i.ONE
		var to := Vector2i((bottom_right / tile).ceil()) + Vector2i.ONE
		for y in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				var cell := Vector2i(x, y)
				var source_id := layer.get_cell_source_id(cell)
				if source_id < 0:
					continue
				var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource
				if not source:
					continue
				var corner := to_screen(Vector2(cell) * tile).floor()
				var far := to_screen(Vector2(cell + Vector2i.ONE) * tile).floor()
				_draw_in_view(source.texture, Rect2(corner, far - corner),
						Rect2(source.get_tile_texture_region(layer.get_cell_atlas_coords(cell))), view)
	for group in ["Chests", "Blockers"]:
		var parent := level.get_node_or_null(group)
		if parent:
			for thing in parent.get_children():
				if thing is Node2D and thing.visible and not thing.is_queued_for_deletion():
					_draw_sprite_of(thing)


## Draws a node's "Sprite" child at its place on the area map.
func _draw_sprite_of(thing: Node2D) -> void:
	var sprite := thing.get_node_or_null("Sprite") as Sprite2D
	if not sprite or not sprite.texture or not sprite.visible:
		return
	var region := Rect2(Vector2.ZERO, sprite.texture.get_size())
	if sprite.region_enabled:
		region = sprite.region_rect
	if sprite.hframes > 1 or sprite.vframes > 1:
		var frame_size := region.size / Vector2(sprite.hframes, sprite.vframes)
		region = Rect2(region.position + frame_size * Vector2(sprite.frame_coords), frame_size)
	var at := to_screen(thing.global_position + sprite.position * thing.scale)
	var draw_size := region.size * sprite.scale.abs() * thing.scale.abs() * view_scale
	var corner := at - draw_size / 2 if sprite.centered else at
	_draw_in_view(sprite.texture, Rect2(corner, draw_size), region, view_rect(), sprite.modulate)


## Draws the part of a picture that falls inside the area map's box, so nothing spills
## over the card's edge when it is zoomed or dragged.
func _draw_in_view(texture: Texture2D, rect: Rect2, region: Rect2, view: Rect2, tint := Color.WHITE) -> void:
	var shown := rect.intersection(view)
	if not shown.has_area():
		return
	var ratio := region.size / rect.size
	var part := Rect2(region.position + (shown.position - rect.position) * ratio, shown.size * ratio)
	draw_texture_rect_region(texture, shown, part, tint)


## Books still to find, blockers still in the way and other heroes.
func _draw_things() -> void:
	var zoomed := area != ""
	var inside := view_rect().grow(-2) if zoomed else Rect2(Vector2.ZERO, size)
	for book in remaining_books():
		var icon_size: Vector2 = Vector2(5, 5) if not zoomed else BOOK.get_size() * max(view_scale, 0.8)
		var spot := Rect2(to_screen(book.global_position) - icon_size / 2, icon_size)
		if zoomed:
			_draw_in_view(BOOK, spot, Rect2(Vector2.ZERO, BOOK.get_size()), view_rect())
		else:
			draw_texture_rect(BOOK, spot, false)

	var blockers := level.get_node_or_null("Blockers")
	if blockers:
		for blocker in blockers.get_children():
			if blocker is Node2D and still_blocks(blocker) and inside.has_point(to_screen(blocker.position)):
				var at := to_screen(blocker.position)
				var arm := 2.0 if not zoomed else 3.0
				draw_line(at + Vector2(-arm, -arm), at + Vector2(arm, arm), BLOCKER_COLOR, 1.5)
				draw_line(at + Vector2(arm, -arm), at + Vector2(-arm, arm), BLOCKER_COLOR, 1.5)

	var gate := level.get_node_or_null("Mossgate") as Node2D
	if gate and inside.has_point(to_screen(gate.position)):
		var gat := to_screen(gate.position)
		var gcol := Color(0.95, 0.78, 0.30) if gate.is_open else Color(0.55, 0.65, 0.50)
		var gsz := 3.5 if not zoomed else 5.0
		draw_rect(Rect2(gat - Vector2(gsz, gsz), Vector2(gsz * 2.0, gsz * 2.0)), INK)
		draw_rect(Rect2(gat - Vector2(gsz - 1.0, gsz - 1.0), Vector2((gsz - 1.0) * 2.0, (gsz - 1.0) * 2.0)), gcol)

	# Other heroes, like a co-op friend, once something puts them in the group.
	for marker in get_tree().get_nodes_in_group("map_marker"):
		if marker is Node2D and marker.is_inside_tree() and inside.has_point(to_screen(marker.global_position)):
			var at := to_screen(marker.global_position)
			draw_circle(at, 3.0, INK)
			draw_circle(at, 2.0, MARKER_COLOR)



## The hero: a dot with a ring that pulses, so it's easy to spot. Drawn last.
func _draw_hero() -> void:
	var zoomed := area != ""
	var player := level.get_node_or_null("Player") as Node2D
	if player and (not zoomed or view_rect().grow(-2).has_point(to_screen(player.position))):
		var at := to_screen(player.position)
		var pulse := fposmod(_time, 1.0)
		var grow := 1.0 if not zoomed else 1.5
		draw_arc(at, (3.0 + pulse * 5.0) * grow, 0, TAU, 20, Color(HERO_COLOR, 1.0 - pulse), 1.0)
		draw_circle(at, 3.5 * grow, INK)
		draw_circle(at, 2.5 * grow, HERO_COLOR if fposmod(_time, 0.8) < 0.6 else PAPER)


func _draw_titles() -> void:
	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size", "Label")
	var heading := "Map"
	var hint := "Tap an area for a closer look. Tap outside to close."
	if area == "":
		var where := ""
		if level.has_method("current_area"):
			where = AREA_NAMES.get(level.current_area(), "")
		if where:
			heading = "Map: you are in %s" % where
	else:
		var left := remaining_books(area).size()
		heading = "%s: %s" % [AREA_NAMES.get(area, area),
				"no books left" if left == 0 else "1 book left" if left == 1 else "%d books left" % left]
		hint = "Pinch to zoom. Drag to move."
	draw_string_outline(font, Vector2(0, 13), heading, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 3, INK)
	draw_string(font, Vector2(0, 13), heading, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, UiStyle.GOLD)
	draw_string(font, Vector2(0, size.y - 4), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			font_size, UiStyle.DIM)


## The books not picked up yet, in one area or in all of them.
func remaining_books(in_area := "") -> Array[Node2D]:
	var out: Array[Node2D] = []
	var books := level.get_node_or_null("Books")
	if not books:
		return out
	var groups: Array = books.get_children()
	for group in groups:
		if in_area and group.name != in_area:
			continue
		for book in group.get_children():
			if book is Node2D and not book.is_queued_for_deletion() \
					and not (book.has_method("id") and Progress.has_book(book.id())):
				out.append(book)
	return out


## A blocker is in the way until it's cut or broken, or for a hole or deep water,
## until the hero has the item that gets past it.
func still_blocks(blocker: Node) -> bool:
	if blocker.is_queued_for_deletion() or Progress.is_cleared(StringName(blocker.name)) or blocker.get("pit"):
		return false                # a pit is off the paths, so it's never in the way
	var kind = blocker.get("kind")
	if kind == 1:                   # a hole: the jump boots jump it
		return not Progress.has_item(&"boots")
	if kind == 2:                   # deep water: the flippers swim it
		return not Progress.has_item(&"flippers")
	return true


## Where the hero is drawn now, for the tests.
func hero_point() -> Vector2:
	return to_screen(level.get_node("Player").position)


# --- Input --------------------------------------------------------------------

func _on_gui_input(event: InputEvent) -> void:
	if is_dungeon_level():
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			closed.emit()
		return
	if area == "":
		# The whole map: a tap on an area opens its map, a tap anywhere else closes.
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			var hit := area_at(event.position)
			if hit:
				open_area(hit)
			else:
				closed.emit()
		return
	# The area map: one finger drags, two fingers pinch.
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		accept_event()
		if event.index not in _touches:
			_touches[event.index] = event.position
		if _touches.size() >= 2:
			var other: Vector2 = _touches[_touches.keys().filter(func(i): return i != event.index)[0]]
			var before: float = (_touches[event.index] as Vector2).distance_to(other)
			var after: float = event.position.distance_to(other)
			_touches[event.index] = event.position
			if before > 1.0:
				zoom_at((event.position + other) / 2, after / before)
		else:
			_touches[event.index] = event.position
			pan(event.relative)
	elif event is InputEventMagnifyGesture:
		accept_event()
		zoom_at(event.position, event.factor)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed:
		# A real mouse on a computer (a finger's own mouse copies are skipped).
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			accept_event()
			zoom_at(event.position, WHEEL_STEP)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			accept_event()
			zoom_at(event.position, 1.0 / WHEEL_STEP)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		accept_event()
		pan(event.relative)
