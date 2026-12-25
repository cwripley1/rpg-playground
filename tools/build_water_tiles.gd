extends SceneTree
## Puts the animated water from art/world/water.png into world/tileset.tres, and gives each
## ground tile a solid copy to lie under deep water. Run it after tools/make_water_art.py:
##   godot --headless --path . --script tools/build_water_tiles.gd
## then run tools/build_map.gd, which paints the water.
##
## The water is only a picture, on its own layer (Water in main.tscn) with no collision. What
## stops the hero is the ground under it: tools/build_map.gd lays the nearby ground there as
## its solid copy (alternative tile 1), so the water's soft shore shows real grass or sand.

const TILESET := "res://world/tileset.tres"
const WATER_PNG := "res://art/world/water.png"
const WATER_SOURCE := 3
const SHAPES := 47                  # shore shapes, see tools/make_water_art.py
const PHASES := 4                   # the ripples repeat every 2x2 tiles
const FRAMES := 8
const FRAMES_PER_SECOND := 4.0
const SOLID := 1                    # the solid copy of a ground tile
const BuildMap := preload("res://tools/build_map.gd")


func _initialize() -> void:
	var tile_set: TileSet = load(TILESET)
	if tile_set.has_source(WATER_SOURCE):
		tile_set.remove_source(WATER_SOURCE)
	var water := TileSetAtlasSource.new()
	water.resource_name = "Water"
	water.texture = load(WATER_PNG)
	water.texture_region_size = Vector2i(16, 16)
	for row in SHAPES * PHASES:
		var at := Vector2i(0, row)
		water.create_tile(at)
		water.set_tile_animation_columns(at, FRAMES)
		water.set_tile_animation_frames_count(at, FRAMES)
		water.set_tile_animation_speed(at, FRAMES_PER_SECOND)
	tile_set.add_source(water, WATER_SOURCE)

	var ground := tile_set.get_source(0) as TileSetAtlasSource
	var square := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	for ch in BuildMap.GROUND:
		var at: Vector2i = BuildMap.GROUND[ch]
		if ch == "w":
			continue
		if not ground.has_alternative_tile(at, SOLID):
			ground.create_alternative_tile(at, SOLID)
		var data := ground.get_tile_data(at, SOLID)
		data.set_collision_polygons_count(0, 1)
		data.set_collision_polygon_points(0, 0, square)
	var error := ResourceSaver.save(tile_set, TILESET)
	print("Saved %s (%s)" % [TILESET, error_string(error)])
	quit(error)
