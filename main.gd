extends Node2D
## The level. It counts books and decides when the game is won or lost.
## The map itself is drawn from world/map_layout.txt by tools/build_map.gd.

var found := 0
var total := 0


func _ready() -> void:
	# Every book placed under "Books" is counted, so you can add more in the editor.
	for book in $Books.get_children():
		total += 1
		book.collected.connect(_on_book_collected)
	$HUD.show_books(found, total)
	$HUD.player = $Player
	$Player.items_changed.connect($HUD.show_items)
	$HUD.show_items()
	# The camera stops at the edges of the map, however big it is painted.
	var used: Rect2i = $Ground.get_used_rect()
	var tile: Vector2i = $Ground.tile_set.tile_size
	var camera: Camera2D = $Player/Camera
	camera.limit_left = used.position.x * tile.x
	camera.limit_top = used.position.y * tile.y
	camera.limit_right = used.end.x * tile.x
	camera.limit_bottom = used.end.y * tile.y
	Coop.start_level(self)      # shares the heroes when two phones play together


## The name of the area the hero is in: Shrine, StoneGrove, GaleCliffs, TideLake or
## EmberCaves, or "" on a path between them.
func current_area() -> String:
	for zone: Area2D in $Areas.get_children():
		if zone.overlaps_body($Player):
			return zone.name
	return ""


func _on_book_collected() -> void:
	found += 1
	$HUD.show_books(found, total)
	if found == total:
		end_game("You found every book!")


func _on_player_health_changed(health: int) -> void:
	$HUD.show_health(health)
	if health <= 0:
		end_game("The guards caught you!", "The guards caught your friend!")


## Ends the game. In co-op it ends on both phones; the other one shows friend_text.
func end_game(text: String, friend_text := "") -> void:
	if not Coop.end_game(friend_text if friend_text != "" else text):
		return                  # it already ended on both phones
	get_tree().paused = true
	$HUD.show_message(text)
