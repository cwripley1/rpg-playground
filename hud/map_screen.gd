extends Control
## The map screen: a small drawing of the whole level with a blinking marker where the
## hero is. The HUD opens and closes it, and the game is paused while it shows.
##
## The drawing is made each time it opens from the level's own tile layers (Ground and
## Obstacles), one dot per tile in that tile's own color, so anything painted or added to
## the map shows up by itself. Area names come from the level's Areas, a gem shows next
## to each area whose Spirit Gem is found, and a red mark shows on each blocker that is
## still in the way (see still_blocks). Any node in the "map_marker" group (a co-op friend's hero, later)
## gets a blue marker too.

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

signal closed

var level: Node2D               # the level whose map is drawn; set by the HUD
var map_texture: ImageTexture   # one pixel per tile
var cells := Rect2i()           # the tiles the map covers
var tile := Vector2(16, 16)     # tile size in the world
var map_rect := Rect2()         # where the map is drawn on screen
var _colors := {}               # [layer, source, atlas] -> the tile's color
var _images := {}               # source id -> its texture's image
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gui_input.connect(_on_gui_input)
	resized.connect(queue_redraw)


func open(for_level: Node2D) -> void:
	level = for_level
	build()
	_time = 0.0
	show()
	queue_redraw()


## Draws the level's tiles into map_texture.
func build() -> void:
	var layers: Array[TileMapLayer] = []
	for layer_name in ["Ground", "Obstacles"]:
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


func _draw() -> void:
	if not level or not map_texture:
		return
	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size", "Label")
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	# The biggest whole number of screen pixels per tile that fits.
	var room := size - Vector2(16, TOP + BOTTOM)
	var scale_by: float = max(1.0, floor(min(room.x / cells.size.x, room.y / cells.size.y)))
	var map_size := Vector2(cells.size) * scale_by
	map_rect = Rect2(Vector2((size.x - map_size.x) / 2, TOP + (room.y - map_size.y) / 2), map_size)
	draw_rect(map_rect.grow(1), PAPER, false, 1.0)
	draw_texture_rect(map_texture, map_rect, false)

	# Area names, and the gem of each area once it is found.
	var areas := level.get_node_or_null("Areas")
	if areas:
		for zone in areas.get_children():
			var shape := zone.get_node_or_null("Shape") as CollisionShape2D
			if not shape or not shape.shape is RectangleShape2D:
				continue
			var top := to_map(zone.position - shape.shape.size / 2)
			var center := Vector2(to_map(zone.position).x, top.y + 8)    # near the area's top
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

	# A red mark on each blocker that is still in the way.
	var blockers := level.get_node_or_null("Blockers")
	if blockers:
		for blocker in blockers.get_children():
			if blocker is Node2D and still_blocks(blocker):
				var at := to_map(blocker.position)
				draw_line(at + Vector2(-2, -2), at + Vector2(2, 2), BLOCKER_COLOR, 1.5)
				draw_line(at + Vector2(2, -2), at + Vector2(-2, 2), BLOCKER_COLOR, 1.5)

	# Other heroes, like a co-op friend, once something puts them in the group.
	for marker in get_tree().get_nodes_in_group("map_marker"):
		if marker is Node2D and marker.is_inside_tree():
			var at := to_map(marker.global_position)
			draw_circle(at, 3.0, INK)
			draw_circle(at, 2.0, MARKER_COLOR)

	# The hero: a dot with a ring that pulses, so it's easy to spot.
	var player := level.get_node_or_null("Player") as Node2D
	if player:
		var at := to_map(player.position)
		var pulse := fposmod(_time, 1.0)
		draw_arc(at, 3.0 + pulse * 5.0, 0, TAU, 20, Color(HERO_COLOR, 1.0 - pulse), 1.0)
		draw_circle(at, 3.5, INK)
		draw_circle(at, 2.5, HERO_COLOR if fposmod(_time, 0.8) < 0.6 else PAPER)

	var where := ""
	if level.has_method("current_area"):
		where = AREA_NAMES.get(level.current_area(), "")
	var heading := "Map: you are in %s" % where if where else "Map"
	draw_string(font, Vector2(0, 13), heading, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, PAPER)
	draw_string(font, Vector2(0, size.y - 4), "Tap to close", HORIZONTAL_ALIGNMENT_CENTER, size.x,
			font_size, Color(PAPER, 0.7))


## A blocker is in the way until it's cut or broken, or for a hole or deep water,
## until the hero has the item that gets past it.
func still_blocks(blocker: Node) -> bool:
	if blocker.is_queued_for_deletion() or Progress.is_cleared(StringName(blocker.name)):
		return false
	var kind = blocker.get("kind")
	if kind == 1:                   # a hole: the jump boots jump it
		return not Progress.has_item(&"boots")
	if kind == 2:                   # deep water: the flippers swim it
		return not Progress.has_item(&"flippers")
	return true


## Where the hero is drawn now, for the tests.
func hero_point() -> Vector2:
	return to_map(level.get_node("Player").position)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		closed.emit()
