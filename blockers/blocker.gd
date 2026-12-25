extends StaticBody2D
## Something on a path that one item opens (see LORE.md):
##   Shrub: the sword cuts it down.         Hole: the jump boots jump over it; walking
##                                           in, the hero falls and loses a heart.
##   Deep water: the flippers swim it.       Cracked rock: a bomb breaks it.
## A cut shrub or broken rock is saved in Progress under this node's name, so it stays gone.

enum Kind { SHRUB, HOLE, DEEP_WATER, CRACKED_ROCK }

## Physics layers (see Project Settings > Layer Names). The hero doesn't collide with
## holes (it falls in instead), and turns off the deep water layer once it has the flippers.
const WALLS := 1
const HOLES := 4
const DEEP_WATER := 8

@export var kind := Kind.SHRUB
## A hole off the paths, there only to fall into. The map doesn't mark it as in the way.
@export var pit := false

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	match kind:
		Kind.SHRUB:
			collision_layer = WALLS
			sprite.texture = tile("res://art/tileset_village_abandoned.png", Vector2i(4, 5))
			add_to_group("cuttable")
		Kind.HOLE:
			collision_layer = HOLES
			sprite.texture = load("res://art/world/hole.png")
			add_to_group("holes")
		Kind.DEEP_WATER:
			collision_layer = DEEP_WATER
			sprite.texture = null       # the level's Water layer draws it, shore and all
		Kind.CRACKED_ROCK:
			collision_layer = WALLS
			sprite.texture = load("res://art/world/cracked_rock.png")
			add_to_group("blastable")
	if Progress.is_cleared(name):
		queue_free()


## The sword calls this on anything in the "cuttable" group that it reaches.
func cut() -> void:
	if kind == Kind.SHRUB:
		clear()


## A bomb calls this on anything in the "blastable" group near it.
func blast() -> void:
	if kind == Kind.CRACKED_ROCK:
		clear()


func clear() -> void:
	Progress.clear_blocker(name)
	queue_free()


func tile(sheet: String, cell: Vector2i) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = load(sheet)
	texture.region = Rect2(Vector2(cell * 16), Vector2(16, 16))
	return texture
