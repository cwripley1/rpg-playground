class_name Story
extends Node2D
## The story "The Keeper of Lanternvale", told as you play (lines in story_lines.gd).
## main.gd adds one to the level as "Story". It adds:
## - Maren, the old Keeper, as a solid stone statue beside the shrine door;
## - Kit, the wisp, beside every hero (story/kit.gd), and the Talk button (or T, or a tap
##   on Kit) that asks Kit what to do next;
## - Corvin in the inner shrine, once the hero has the bombs;
## - the dialogue box (story/dialogue.gd), and the moments that use it: the opening on a
##   new save, Maren's journal page in each book, each Spirit Gem, Corvin's lines when you
##   walk into the inner shrine, and the ending once the gems are on their stands.
## Each moment shows once per save (Progress.story). In co-op each phone tells it to its
## own hero, and the box never pauses the friend's game.
## The 2.5D view draws the statue, Kit and Corvin as 3D models (view3d_v2/story_3d_v2.gd).

signal ending_done

## Tiles, from the inner shrine's gem stands (A in world/map_layout.txt) at (29, 17).
const KEEPER_FROM_STANDS := Vector2i(-2, 3)      # beside the shrine door, in the ring of roots, out of the way
const KEEPER_STEP := Vector2(3, 5)               # she leans out of the ring toward the path (level pixels)
const CORVIN_FROM_STANDS := Vector2(2.35, -0.35) # inside, beside the stands, clear above the dialogue box
const TILE := 16
const OPENING_WAIT := 0.8       # seconds after the level starts
const GEM_WAIT := 4.3           # the chest's fanfare plays first
const TALK_RADIUS := 26.0       # a tap this close to Kit (screen pixels) talks to it
const TALK_ICON := preload("res://art/story/talk_button.png")

var main: Node2D
var player: Node2D
var dialogue: Dialogue
var keeper: StaticBody2D
var shape_offset_keeper := Vector2.ZERO   # where the statue is drawn, from its body
var corvin: Node2D
var corvin_freed := false       # the ending: Corvin's grey has faded
var kits := {}                  # hero -> Kit
var talk_button: TextureButton
var _gems_known: Array[StringName] = []


func setup(level: Node2D) -> void:
	name = "Story"
	main = level
	player = level.get_node("Player")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gems_known = Progress.gems.duplicate()


func _ready() -> void:
	dialogue = Dialogue.new()
	dialogue.player = player
	add_child(dialogue)
	var stands: Node = main.get_node_or_null("GemStands")
	if stands:
		_add_keeper()
		_add_corvin()
		if "before_lighting" in stands:
			stands.before_lighting = _before_lighting
	_add_talk_button()
	var books_node: Node = main.get_node_or_null("Books")
	if books_node:
		for group in books_node.get_children():
			for book in group.get_children():
				book.collected.connect(_on_page_found.bind(String(group.name)))
	Progress.changed.connect(_on_progress_changed)
	if stands:
		_start_opening()


func _exit_tree() -> void:
	if Progress.changed.is_connected(_on_progress_changed):
		Progress.changed.disconnect(_on_progress_changed)


func stands_cell() -> Vector2i:
	var stands: Node2D = main.get_node_or_null("GemStands")
	if stands:
		return Vector2i((stands.position / TILE).floor())
	return Vector2i(29, 17)


func _add_keeper() -> void:
	keeper = StaticBody2D.new()
	keeper.name = "Keeper"
	keeper.collision_layer = 1      # solid like a boulder: heroes bump into her
	keeper.collision_mask = 0
	keeper.add_to_group(&"keeper_statue")
	var cell := stands_cell() + KEEPER_FROM_STANDS
	keeper.position = (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
	shape_offset_keeper = KEEPER_STEP
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(14, 12)
	shape.shape = box
	keeper.add_child(shape)
	add_child(keeper)
	keeper.draw.connect(_draw_keeper)
	keeper.queue_redraw()


## Without the 2.5D view: a plain grey stone shape where the statue stands.
func _draw_keeper() -> void:
	var stone := Color(0.62, 0.62, 0.6)
	keeper.draw_rect(Rect2(-7, -4, 14, 8), stone)
	keeper.draw_rect(Rect2(-3, -12, 6, 9), stone.lightened(0.1))
	keeper.draw_rect(Rect2(3, -16, 2, 6), stone.darkened(0.2))
	keeper.draw_circle(Vector2(4, -17), 2.0, Color(0.95, 0.85, 0.5, 0.6))


func _add_corvin() -> void:
	corvin = Node2D.new()
	corvin.name = "Corvin"
	corvin.add_to_group(&"corvin")
	corvin.position = (Vector2(stands_cell()) + CORVIN_FROM_STANDS) * TILE
	add_child(corvin)
	_update_corvin()


## Corvin waits in the inner shrine once the hero has what it takes to reach him.
func corvin_here() -> bool:
	return Progress.has_item(&"bombs") or Progress.has_all_gems()


func _update_corvin() -> void:
	if corvin:
		corvin.visible = corvin_here()


func _add_talk_button() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TalkLayer"
	layer.layer = 5                # with the HUD, under the dialogue box
	add_child(layer)
	talk_button = TextureButton.new()
	talk_button.name = "Talk"
	talk_button.texture_normal = TALK_ICON
	talk_button.ignore_texture_size = true
	talk_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	talk_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	talk_button.tooltip_text = "Talk to Kit"
	talk_button.anchor_left = 1.0
	talk_button.anchor_right = 1.0
	talk_button.offset_left = -24.0
	talk_button.offset_right = -4.0
	talk_button.offset_top = 51.0
	talk_button.offset_bottom = 71.0
	talk_button.pressed.connect(talk)
	layer.add_child(talk_button)


func _hud_menu_open() -> bool:
	var hud := main.get_node_or_null("HUD")
	if hud == null:
		return false
	for node_name in ["Settings", "MapScreen", "ItemWheel", "Message"]:
		var overlay := hud.get_node_or_null(node_name) as CanvasItem
		if overlay and overlay.visible:
			return true
	return false


func _process(_delta: float) -> void:
	# Kit floats beside every hero, the friend's included.
	for hero in get_tree().get_nodes_in_group(&"heroes"):
		if main.is_ancestor_of(hero) and not kits.has(hero):
			var kit := Kit.new()
			kit.name = "Kit" if hero == player else "FriendKit"
			kit.hero = hero
			kits[hero] = kit
			add_child(kit)
	for hero in kits.keys():
		if not is_instance_valid(hero):
			kits.erase(hero)
	talk_button.visible = not get_tree().paused and not dialogue.is_open() and not _hud_menu_open()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or dialogue.is_open() or _hud_menu_open():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		talk()
		get_viewport().set_input_as_handled()


## A tap or click on Kit talks to it. It is read before the HUD's buttons and stick see
## the tap, and only a tap right on Kit is kept from them.
func _input(event: InputEvent) -> void:
	if get_tree().paused or dialogue.is_open() or _hud_menu_open():
		return
	var tap_pos := Vector2(-99999, -99999)
	if event is InputEventScreenTouch and event.pressed:
		tap_pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		tap_pos = event.position
	else:
		return
	if tap_pos.distance_to(kit_on_screen()) < TALK_RADIUS:
		talk()
		get_viewport().set_input_as_handled()


## Where this hero's Kit is on the screen, in the same pixels as a tap.
func kit_on_screen() -> Vector2:
	var kit: Kit = kits.get(player)
	if kit == null:
		return Vector2(-9999, -9999)
	var view := main.get_node_or_null("View3D")
	var model: Node3D = kit.get_meta("model") if kit.has_meta("model") else null
	if view and model and view.get("camera"):
		return view.camera.unproject_position(model.global_position)
	return kit.get_global_transform_with_canvas().origin


## Asks Kit what to do next.
func talk() -> void:
	if dialogue.is_open():
		return
	if main.has_method("current_dungeon_room"):
		dialogue.say([[StoryLines.KIT, StoryLines.dungeon_hint(main.current_dungeon_room(), Progress.items, Progress.gems, Progress.dungeon)]])
		return
	var area := ""
	if main.has_method("current_area"):
		area = main.current_area()
	var left := -1
	if main.get("books_in") is Dictionary and main.books_in.has(area):
		left = main.books_in[area] - Progress.books_found_in(area)
	dialogue.say([[StoryLines.KIT, StoryLines.hint(Progress.items, Progress.gems, area, left)]])


# --- The moments ------------------------------------------------------------------------

func _start_opening() -> void:
	if Progress.has_seen_story(&"opening"):
		return
	await get_tree().create_timer(OPENING_WAIT, false).timeout
	if not is_inside_tree() or Progress.has_seen_story(&"opening"):
		return
	Progress.mark_story(&"opening")
	dialogue.say(StoryLines.OPENING)


## A book was picked up: Kit reads that page of Maren's journal.
func _on_page_found(area: String) -> void:
	var found := Progress.books_found_in(area)
	var pages: Array = StoryLines.PAGES.get(StringName(area), [])
	if pages.is_empty():
		return
	var lines := []
	var first := StringName("first_" + area)
	if not Progress.has_seen_story(first):
		Progress.mark_story(first)
		lines.append(StoryLines.AREA_FIRST[StringName(area)])
	var page := clampi(found - 1, 0, pages.size() - 1)
	lines.append([StoryLines.PAGE, pages[page]])
	if area == "EmberCaves" and page >= 3 and not Progress.has_seen_story(&"secret"):
		Progress.mark_story(&"secret")
		lines.append(StoryLines.SECRET_AFTER)
	dialogue.say(lines)


func _on_progress_changed() -> void:
	_update_corvin()
	for gem in Progress.gems:
		if gem in _gems_known:
			continue
		_gems_known.append(gem)
		_gem_found(gem)


func _gem_found(gem: StringName) -> void:
	var seen := StringName("gem_" + String(gem))
	if Progress.has_seen_story(seen) or not StoryLines.GEMS.has(gem):
		return
	Progress.mark_story(seen)
	await get_tree().create_timer(GEM_WAIT, false).timeout
	if is_inside_tree():
		dialogue.say([StoryLines.GEMS[gem]])


## The inner shrine calls this before it checks the gems (shrine.gd). Corvin speaks to
## this phone's hero when it walks in; it returns once his lines are closed.
func _before_lighting(body: Node) -> void:
	if body != player or not corvin_here() or corvin_freed:
		return
	if Progress.has_all_gems():
		await dialogue.say_and_wait(StoryLines.CORVIN_LAST)
	elif not Progress.has_seen_story(&"corvin"):
		Progress.mark_story(&"corvin")
		await dialogue.say_and_wait(StoryLines.CORVIN_WAITING)


## The gems are on their stands: Corvin's grey fades and Kit has the last word.
## main.gd shows the end message once this returns.
func play_ending() -> void:
	corvin_freed = true
	corvin.visible = true
	await get_tree().create_timer(1.2).timeout
	if is_inside_tree():
		await dialogue.say_and_wait(StoryLines.ENDING)
	ending_done.emit()
