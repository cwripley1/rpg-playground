extends SceneTree
## Rebuilds the map in main.tscn from the text picture in world/map_layout.txt.
## Run it with: godot --headless --path . --script tools/build_map.gd
## Then open main.tscn in Godot to check it. You can still paint by hand afterwards,
## but running this again replaces the Ground and Obstacles layers.
##
## One character is one 16-pixel tile:
##   .  grass            :  dark grass        =  dirt path        s  sand
##   c  cave floor       f  shrine floor      w  deep water (solid; drawn on the Water layer)
##   #  trees (solid): a whole 2x2 tree where four # fill one, a small bush elsewhere
##   o  boulder (solid)  F  a wooden fence (solid; its top half is drawn on the tile above)
##   P  where the hero starts                 A  the inner shrine with its gem stands
##   S G T E  item chests: Stone Grove, Gale Cliffs, Tide Lake, Ember Caves
##   Q R U V  gem chests, in the same order. Each sits in a nook behind a blocker that the
##            area's own item opens. Both chests stay hidden until the area's books are found.
##   1 2 3 4  blockers on the paths: shrub, hole, deep water, cracked rock (the shrine wall)
##   5 6 7 8  the blockers in front of the gem nooks: shrub, hole, deep water, cracked rock
##   p  a pit: a hole off the paths that the hero falls into, named Pit1, Pit2... in reading order
##   k  a book (it belongs to the area it's in)          x  a guard walking sideways     y  a guard walking up and down

const LAYOUT := "res://world/map_layout.txt"
const TILE := 16

const GROUND := {
	".": Vector2i(0, 12), ":": Vector2i(11, 12), "=": Vector2i(1, 8), "s": Vector2i(0, 5),
	"c": Vector2i(12, 15), "f": Vector2i(0, 19),
}
## Deep water is drawn on its own Water layer, with its shore shaped by which neighbors are
## water too (art/world/water.png, from tools/make_water_art.py and tools/build_water_tiles.gd).
## Under it lies the nearby ground's solid copy (alternative tile SOLID), which stops the hero.
const WATER_SOURCE := 3
const SOLID := 1
const WATER_SPOTS := "w37"          # deep water, and the deep water blockers the flippers swim
const BOULDER := Vector2i(7, 4)
const TREE := Vector2i(4, 6)        # top-left quarter of the 2x2 tree
const BUSH_SOURCE := 2              # art/world/bush.png, one tile
const FENCE := Vector2i(9, 10)      # bottom row of the palisade; the left end, then 10, then 11 for the right end
const CHESTS := {"G": "GaleCliffs", "T": "TideLake", "E": "EmberCaves"}
## Each area's chests: the item that opens the next area, and the area's gem (LORE.md).
## Stone Grove's sword and Stone gem now live inside Dungeon 1: Rootstone Hollow.
const CHEST_ITEMS := {"GaleCliffs": [&"boots", &"gale"],
	"TideLake": [&"flippers", &"tide"], "EmberCaves": [&"bombs", &"ember"]}
const GEM_CHESTS := {"R": "GaleCliffs", "U": "TideLake", "V": "EmberCaves"}
## Blocker spot -> [its name, its kind in blockers/blocker.gd]
const BLOCKERS := {"1": ["Shrub", 0], "2": ["Hole", 1], "3": ["DeepWater", 2], "4": ["ShrineWall", 3],
	"6": ["GaleCliffsHole", 1], "7": ["TideLakeWater", 2], "8": ["EmberCavesRock", 3]}
## Each area as a rectangle of tiles: [left, top, right, bottom].
const AREAS := {
	"Shrine": [20, 13, 39, 28], "StoneGrove": [3, 10, 16, 30], "GaleCliffs": [18, 2, 41, 8],
	"TideLake": [44, 10, 57, 30], "EmberCaves": [18, 31, 41, 37],
}


func _initialize() -> void:
	var rows := FileAccess.get_file_as_string(LAYOUT).strip_edges().split("\n")
	var scene: Node2D = load("res://main.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var ground: TileMapLayer = scene.get_node("Ground")
	var obstacles: TileMapLayer = scene.get_node("Obstacles")
	var decor: TileMapLayer = scene.get_node_or_null("Decor")
	var water: TileMapLayer = scene.get_node_or_null("Water")
	if water == null:
		# Over the ground, under everything else, and never solid: the ground under it is.
		water = TileMapLayer.new()
		water.name = "Water"
		water.tile_set = ground.tile_set
		water.collision_enabled = false
		scene.add_child(water)
		scene.move_child(water, ground.get_index() + 1)
		water.owner = scene
	if decor == null:
		# Drawn over the walls but under the hero, and never solid: the tops of fences.
		decor = TileMapLayer.new()
		decor.name = "Decor"
		decor.tile_set = obstacles.tile_set
		decor.collision_enabled = false
		scene.add_child(decor)
		scene.move_child(decor, obstacles.get_index() + 1)
		decor.owner = scene
	ground.clear()
	water.clear()
	obstacles.clear()
	decor.clear()
	for group in ["Chests", "Blockers", "Areas", "GemStands", "Mossgate"]:
		var old := scene.get_node_or_null(group)
		if old:
			scene.remove_child(old)
			old.free()
	var chests := add_group(scene, "Chests", scene.get_node("Books").get_index())
	var blockers := add_group(scene, "Blockers", chests.get_index() + 1)
	var areas := add_group(scene, "Areas", blockers.get_index() + 1)

	var books := {}                 # area name -> book spots
	var pits := 0
	var guards: Array = []
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			var center := Vector2(cell * TILE) + Vector2(TILE, TILE) / 2
			if ch == "w":
				ground.set_cell(cell, 0, ground_near(rows, x, y), SOLID)
			else:
				ground.set_cell(cell, 0, GROUND.get(ch, ground_near(rows, x, y)))
			if ch in WATER_SPOTS:
				water.set_cell(cell, WATER_SOURCE, water_tile(rows, x, y))
			match ch:
				"#":
					if whole_tree(rows, x, y):
						obstacles.set_cell(cell, 1, TREE + Vector2i(x % 2, y % 2))
					else:
						obstacles.set_cell(cell, BUSH_SOURCE, Vector2i.ZERO)
				"F":
					var left := x > 0 and row[x - 1] == "F"
					var right := x + 1 < row.length() and row[x + 1] == "F"
					var column := FENCE.x + (1 if left and right else (2 if left else 0))
					obstacles.set_cell(cell, 1, Vector2i(column, FENCE.y))
					decor.set_cell(cell + Vector2i.UP, 1, Vector2i(column, FENCE.y - 1))
				"o":
					obstacles.set_cell(cell, 1, BOULDER)
				"P":
					scene.get_node("Player").position = center
				"A":
					var shrine: Node2D = load("res://shrine/shrine.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
					shrine.name = "GemStands"
					shrine.position = center
					scene.add_child(shrine)
					shrine.owner = scene
				"M":
					var gate: Node2D = load("res://dungeon/mossgate.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
					gate.name = "Mossgate"
					gate.position = center
					scene.add_child(gate)
					gate.owner = scene
				"k":
					var area_name := area_at(cell)
					if not books.has(area_name):
						books[area_name] = []
					books[area_name].append(center)
				"x", "y":
					guards.append([center, Vector2(96, 0) if ch == "x" else Vector2(0, 64)])
			if ch in CHESTS:
				var area_name: String = CHESTS[ch]
				var contents: Array = CHEST_ITEMS[area_name]
				add_chest(chests, area_name + "Item", area_name, contents[0], &"", center)
			if ch in GEM_CHESTS:
				var area_name: String = GEM_CHESTS[ch]
				add_chest(chests, area_name + "Gem", area_name, &"", CHEST_ITEMS[area_name][1], center)
			if ch == "p":
				pits += 1
				var pit: Node2D = load("res://blockers/blocker.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
				pit.name = "Pit%d" % pits
				pit.kind = 1        # a hole
				pit.pit = true
				pit.position = center
				blockers.add_child(pit)
				pit.owner = scene
			if ch in BLOCKERS:
				var blocker: Node2D = load("res://blockers/blocker.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
				blocker.name = BLOCKERS[ch][0]
				blocker.kind = BLOCKERS[ch][1]
				blocker.position = center
				blockers.add_child(blocker)
				blocker.owner = scene

	var book_root := scene.get_node("Books")
	for child in book_root.get_children():
		book_root.remove_child(child)
		child.free()
	for area_name in books:
		var group := Node2D.new()
		group.name = area_name
		book_root.add_child(group)
		group.owner = scene
		for i in books[area_name].size():
			var book: Node2D = load("res://book/book.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			book.name = "Book%d" % (i + 1)
			book.position = books[area_name][i]
			group.add_child(book)
			book.owner = scene
	var enemies := scene.get_node("Enemies")
	for i in enemies.get_child_count():
		var guard := enemies.get_child(i)
		if i < guards.size():
			guard.position = guards[i][0]
			guard.patrol = guards[i][1]
	for area_name in AREAS:
		var r: Array = AREAS[area_name]
		var zone := Area2D.new()
		zone.name = area_name
		zone.collision_layer = 0
		zone.collision_mask = 2         # only the hero
		zone.monitorable = false
		var shape := CollisionShape2D.new()
		shape.name = "Shape"
		var rect := RectangleShape2D.new()
		rect.size = Vector2((r[2] - r[0] + 1) * TILE, (r[3] - r[1] + 1) * TILE)
		shape.shape = rect
		zone.position = Vector2(r[0] * TILE, r[1] * TILE) + rect.size / 2
		areas.add_child(zone)
		zone.add_child(shape)
		zone.owner = scene
		shape.owner = scene

	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, "res://main.tscn")
	print("Map built: %d x %d tiles" % [rows[0].length(), rows.size()])
	scene.free()
	quit()


## The water tile for a spot: its shore shape, from which of its 8 neighbors are water too,
## and its place in a 2x2 block, since the ripples repeat every 2 tiles. Matches the rows of
## art/world/water.png (see tools/make_water_art.py).
func water_tile(rows: PackedStringArray, x: int, y: int) -> Vector2i:
	# Neighbor bits, clockwise from north: N, NE, E, SE, S, SW, W, NW.
	var offsets := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
		Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	var mask := 0
	for i in offsets.size():
		var yy: int = y + offsets[i].y
		var xx: int = x + offsets[i].x
		if yy >= 0 and yy < rows.size() and xx >= 0 and xx < rows[yy].length() and rows[yy][xx] in WATER_SPOTS:
			mask |= 1 << i
	var shapes := water_shapes()
	var phase := (x % 2) + 2 * (y % 2)
	return Vector2i(0, phase * shapes.size() + shapes.find(reduce_corners(mask)))


## A corner neighbor only changes the look when both sides next to it are water too.
func reduce_corners(mask: int) -> int:
	for corner in [1, 3, 5, 7]:     # NE, SE, SW, NW
		var a: int = corner - 1
		var b: int = (corner + 1) % 8
		if mask & (1 << corner) and not (mask & (1 << a) and mask & (1 << b)):
			mask &= ~(1 << corner)
	return mask


## The 47 shore shapes in the order of art/world/water.png's rows.
func water_shapes() -> Array:
	var found := {}
	for mask in 256:
		found[reduce_corners(mask)] = true
	var shapes := found.keys()
	shapes.sort()
	return shapes


## Which area a tile is in, from AREAS, or "" on a path.
func area_at(cell: Vector2i) -> String:
	for area_name in AREAS:
		var r: Array = AREAS[area_name]
		if cell.x >= r[0] and cell.x <= r[2] and cell.y >= r[1] and cell.y <= r[3]:
			return area_name
	return ""


func add_chest(parent: Node, chest_name: String, area_name: String, item: StringName,
		gem: StringName, at: Vector2) -> void:
	var chest: Node2D = load("res://chests/chest.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	chest.name = chest_name
	chest.area = area_name
	chest.item = item
	chest.gem = gem
	chest.position = at
	parent.add_child(chest)
	chest.owner = parent.owner


## True when this # is part of a 2x2 block of # that lines up with the tree grid.
func whole_tree(rows: PackedStringArray, x: int, y: int) -> bool:
	var left := x - x % 2
	var top := y - y % 2
	for yy in [top, top + 1]:
		for xx in [left, left + 1]:
			if yy >= rows.size() or xx >= rows[yy].length() or rows[yy][xx] != "#":
				return false
	return true


## Tiles under walls, markers and guards take the most common ground around them.
func ground_near(rows: PackedStringArray, x: int, y: int) -> Vector2i:
	var counts := {}
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var yy := y + dy
			var xx := x + dx
			if yy < 0 or yy >= rows.size() or xx < 0 or xx >= rows[yy].length():
				continue
			var ch := rows[yy][xx]
			if ch in GROUND:
				counts[ch] = counts.get(ch, 0) + 1
	var best := "."
	for ch in counts:
		if counts[ch] > counts.get(best, 0):
			best = ch
	return GROUND[best]


func add_group(scene: Node, group_name: String, at: int) -> Node2D:
	var group := Node2D.new()
	group.name = group_name
	scene.add_child(group)
	scene.move_child(group, at)
	group.owner = scene
	return group


func add_marker(parent: Node, marker_name: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.name = marker_name
	marker.position = at
	parent.add_child(marker)
	marker.owner = parent if parent.owner == null else parent.owner
