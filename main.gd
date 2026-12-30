extends Node2D
## The level. Each area has five books; finding all five brings out that area's two
## chests, one with its Spirit Gem and one with the item that opens the next area.
## Bringing all four gems to the inner shrine lights it and wins the game.
## The map itself is drawn from world/map_layout.txt by tools/build_map.gd.

const BEEP := preload("res://art/sfx/book_beep.wav")
## Each area can have its own music; the rest play the field theme. On a path between
## areas the music carries on from the last area. tools/make_music.py makes the shrine's.
const AREA_MUSIC := {"Shrine": preload("res://art/music/castle_theme.ogg")}
const FIELD_MUSIC := preload("res://art/theme_plain.ogg")
const MUSIC_FADE := 0.8         # seconds to fade one tune out and the next one in
const BOOKS_TO_UNLOCK := 2      # 2 Merlin books unlock each area (1 in Stone Grove + 1 down its well)
const GROVE_WELL_POS := Vector2(216, 224)

var books_in := {}              # area name -> how many books it takes to unlock
var shown_area := "-"           # the area whose book count the HUD shows
var beep: AudioStreamPlayer
var rewards_playing := 0        # reward tunes playing now; the music waits for all of them
var music_target: AudioStream   # the tune playing, or fading in
var music_db := 0.0             # the music's volume when it isn't fading
var music_tween: Tween


func _ready() -> void:
	beep = AudioStreamPlayer.new()
	beep.name = "BookBeep"
	beep.stream = BEEP
	add_child(beep)
	# Every book under Books/<Area> is wired up; each area requires BOOKS_TO_UNLOCK (2) pages.
	# Stone Grove's second page is hidden down the Stone Grove Well.
	for group in $Books.get_children():
		books_in[group.name] = BOOKS_TO_UNLOCK
		for book in group.get_children():
			book.collected.connect(_on_book_collected.bind(group.name))
		if Progress.books_found_in(group.name) >= books_in[group.name]:
			if group.name == "StoneGrove" and has_node("Mossgate"):
				$Mossgate.set_open(true, false)
			else:
				show_chests(group.name)
	if has_node("Mossgate"):
		$Mossgate.needs_pages.connect($HUD.show_note)
		if Progress.has_dungeon(&"rsh_mossgate_open"):
			$Mossgate.set_open(true, false)
	if has_node("Areas/StoneGrove"):
		var well: Node2D = load("res://world/well_entrance.gd").new()
		well.name = "GroveWell"
		well.position = GROVE_WELL_POS
		add_child(well)
	for chest in $Chests.get_children():
		chest.opened_now.connect($HUD.show_note)
		chest.opened_now.connect(_on_reward.bind(chest).unbind(1))
	$GemStands.needs_gems.connect($HUD.show_note)
	$GemStands.lit.connect(_on_shrine_lit)
	$HUD.player = $Player
	$HUD.show_health($Player.health, $Player.max_health)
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
	var story := Story.new()    # the statue, Kit, Corvin and the story's moments (story/)
	story.setup(self)
	add_child(story)
	if has_node("GemStands"):
		var caravan := CaravanMerchant.new()
		caravan.setup(self)
		add_child(caravan)
	_apply_spawn_target()
	music_db = $Music.volume_db
	set_music(music_for(area_at($Player.position)), false)
	Coop.start_level(self)      # shares the heroes when two phones play together
	if View3DV2.enabled():
		add_child(View3DV2.new())  # the upgraded HD-2D renderer (view3d_v2/view_3d_v2.gd)
	elif View3D.enabled():
		add_child(View3D.new())  # the game draws the level in 2.5D (view3d/view_3d.gd)
	if has_node("View3D"):
		var lighter := preload("res://view3d/lighter.gd").new()
		lighter.view = $View3D   # turns its heavier effects down for Lighter graphics
		add_child(lighter)


func _apply_spawn_target() -> void:
	var target := Progress.spawn_at
	Progress.spawn_at = &""
	if target == &"mossgate" and has_node("Mossgate"):
		$Player.position = $Mossgate.position + Vector2(0, 22)
		$Player.facing = 2
		$Player.safe_place = $Player.position
	elif target == &"grove_well" and has_node("GroveWell"):
		$Player.position = $GroveWell.position + Vector2(0, 22)
		$Player.facing = 2
		$Player.safe_place = $Player.position
	elif target == &"glade_statue" and has_node("Story") and $Story.keeper:
		$Player.position = $Story.keeper.position + Vector2(22, 16)
		$Player.facing = 2
		$Player.safe_place = $Player.position


## The name of the area the hero is in: Shrine, StoneGrove, GaleCliffs, TideLake or
## EmberCaves, or "" on a path between them.
func current_area() -> String:
	for zone: Area2D in $Areas.get_children():
		if zone.overlaps_body($Player):
			return zone.name
	return ""


## The area a spot is in, from the areas' shapes, so it works before the first physics step.
func area_at(spot: Vector2) -> String:
	for zone: Area2D in $Areas.get_children():
		var shape: CollisionShape2D = zone.get_node("Shape")
		var size: Vector2 = shape.shape.size
		if Rect2(zone.position + shape.position - size / 2, size).has_point(spot):
			return zone.name
	return ""


func _physics_process(_delta: float) -> void:
	var area := current_area()
	if area != shown_area:
		shown_area = area
		update_book_count()
		if area != "":
			set_music(music_for(area))


func music_for(area: String) -> AudioStream:
	return AREA_MUSIC.get(area, FIELD_MUSIC)


## Plays a tune, fading out the one before it. A reward tune that is playing still
## keeps the new music paused until it ends.
func set_music(stream: AudioStream, fade := true) -> void:
	if stream == music_target:
		return
	music_target = stream
	if music_tween:
		music_tween.kill()
	if not fade or not $Music.playing:
		_start_music(stream)
		return
	music_tween = create_tween()
	music_tween.tween_property($Music, "volume_db", -40.0, MUSIC_FADE / 2)
	music_tween.tween_callback(_start_music.bind(stream))
	music_tween.tween_property($Music, "volume_db", music_db, MUSIC_FADE / 2).from(-40.0)


func _start_music(stream: AudioStream) -> void:
	$Music.stream = stream
	$Music.volume_db = music_db
	$Music.play()
	$Music.stream_paused = rewards_playing > 0


## The HUD shows the books of the area the hero is in, and nothing between areas.
func update_book_count() -> void:
	if books_in.has(shown_area):
		$HUD.show_books(Progress.books_found_in(shown_area), books_in[shown_area])
	else:
		$HUD.show_books(-1, -1)


func _on_book_collected(area: String) -> void:
	beep.play()
	update_book_count()
	if Progress.books_found_in(area) == books_in[area]:
		if area == "StoneGrove" and has_node("Mossgate"):
			Progress.set_dungeon(&"rsh_mossgate_open")
			$Mossgate.set_open(true, true)
			$HUD.show_note("The Mossgate opened!")
		else:
			show_chests(area)
			$HUD.show_note("Two chests appeared!")


func show_chests(area: String) -> void:
	for chest in $Chests.get_children():
		if chest.area == area:
			chest.appear()


## All four gems are on their stands and the shrine is lit: the game is won.
## A chest gave an item or a gem: the music pauses while its reward tune plays, then
## carries on from the same spot.
func _on_reward(chest: Node) -> void:
	rewards_playing += 1
	$Music.stream_paused = true
	await get_tree().create_timer(chest.fanfare.stream.get_length()).timeout
	rewards_playing -= 1
	if rewards_playing == 0:
		$Music.stream_paused = false


func _on_shrine_lit() -> void:
	await $Story.play_ending()  # Corvin's grey fades and Kit has the last word
	end_game(StoryLines.END_MESSAGE)


func _on_player_health_changed(health: int) -> void:
	$HUD.show_health(health, $Player.max_health)
	if health <= 0:
		end_game("The guards caught you!", "The guards caught your friend!")


## Ends the game. In co-op it ends on both phones; the other one shows friend_text.
func end_game(text: String, friend_text := "") -> void:
	if not Coop.end_game(friend_text if friend_text != "" else text):
		return                  # it already ended on both phones
	get_tree().paused = true
	$HUD.show_message(text)
