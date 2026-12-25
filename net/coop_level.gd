extends Node
## Shares the level between the two phones while playing together. Coop adds one
## of these to the level when it starts (see Coop.start_level).
##
## Each phone moves its own hero and sends where it is and how it looks about 20
## times a second. The other phone shows that as the friend's hero, gliding it
## toward each update so it moves smoothly between them.

const HERO := preload("res://player/player.tscn")
const MENU := preload("res://net/coop_menu.gd")
const SEND_EVERY := 0.05        # seconds between updates: 20 a second
const SMOOTH := 18.0            # how fast the friend's hero catches up
const SNAP_DISTANCE := 48.0     # farther off than this, it jumps straight there
const JOINER_OFFSET := Vector2(16, 0)

var main: Node
var player: Node2D
var friend: Node2D              # the other player's hero, or null
var _target := Vector2.ZERO
var _send_wait := 0.0
var _notice: Label
var _notice_time := 0.0
var menu: ColorRect             # the Play together screens
var _together: Label            # "Playing with ..." at the top while in co-op
var ended := false              # the game is over on this level (see Coop.end_game)
var _followed := {}             # on the joiner: node path -> where the host has it


func setup(level: Node) -> void:
	name = "CoopLevel"
	main = level
	player = level.get_node("Player")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_notice()
	Coop.friend_left.connect(_on_friend_left)
	if Coop.follows_host() and not player.test_move(player.transform, JOINER_OFFSET):
		player.position += JOINER_OFFSET    # start beside the host's hero, not on top of it


func _exit_tree() -> void:
	if Coop.friend_left.is_connected(_on_friend_left):
		Coop.friend_left.disconnect(_on_friend_left)


func _process(delta: float) -> void:
	if Coop.in_session():
		_send_wait -= delta
		if _send_wait <= 0.0:
			_send_wait = SEND_EVERY
			Coop.send_hero(player.position, look_of(player))
			if Coop.is_host():
				Coop.send_followed(_followed_places())
	if friend:
		if friend.position.distance_to(_target) > SNAP_DISTANCE:
			friend.position = _target
		else:
			friend.position = friend.position.lerp(_target, 1.0 - exp(-SMOOTH * delta))
	if _notice.visible:
		_notice_time -= delta
		if _notice_time <= 0.0:
			_notice.hide()


func _physics_process(delta: float) -> void:
	if not Coop.follows_host():
		return
	for path in _followed:
		var node := main.get_node_or_null(NodePath(path))
		if node is Node2D and node.is_in_group(Coop.FOLLOW_GROUP):
			var to: Vector2 = _followed[path]
			if node.position.distance_to(to) > SNAP_DISTANCE:
				node.position = to
			else:
				node.position = node.position.lerp(to, 1.0 - exp(-SMOOTH * delta))


func _followed_places() -> Array:
	var places := []
	for node in get_tree().get_nodes_in_group(Coop.FOLLOW_GROUP):
		if node is Node2D and main.is_ancestor_of(node):
			places.append([String(main.get_path_to(node)), node.position])
	return places


## Coop calls this on the joiner with where the host's guards are.
func on_followed(places: Array) -> void:
	for place in places:
		if place is Array and place.size() == 2 and place[0] is String and place[1] is Vector2:
			_followed[place[0]] = place[1]


## Coop calls this with each update from the other phone.
func on_friend_hero(at: Vector2, look: Array) -> void:
	if not friend:
		_add_friend(at)
	_target = at
	apply_look(friend, look)


func _add_friend(at: Vector2) -> void:
	friend = HERO.instantiate()
	friend.name = "Friend"
	# The friend's hero is only a picture here: their own phone moves it and decides
	# what touches it, so it has no collision and runs none of the hero's code.
	friend.process_mode = Node.PROCESS_MODE_DISABLED
	friend.collision_layer = 0
	friend.collision_mask = 0
	friend.get_node("Camera").enabled = false
	for sound in friend.find_children("*", "AudioStreamPlayer2D", false):
		sound.process_mode = Node.PROCESS_MODE_ALWAYS
	friend.position = at
	_target = at
	friend.add_child(_name_tag())
	main.add_child(friend)
	main.move_child(friend, player.get_index())     # drawn with the heroes, under the HUD


## The friend's phone name, floating over their hero, so the two heroes are easy to tell apart.
func _name_tag() -> Label:
	var tag := Label.new()
	tag.name = "NameTag"
	tag.text = Coop.friend_name if Coop.friend_name != "" else "Friend"
	var hud_notice: Control = main.get_node_or_null("HUD/UpdateNotice")
	if hud_notice:
		tag.theme = hud_notice.theme
	tag.add_theme_color_override("font_outline_color", Color(0.08, 0.11, 0.11))
	tag.add_theme_constant_override("outline_size", 4)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.scale = Vector2(0.5, 0.5)
	tag.size = Vector2(120, 12)
	tag.position = Vector2(-30, -34)
	return tag


func open_menu() -> void:
	menu.open()


func _on_friend_left() -> void:
	_together.hide()
	if friend:
		friend.queue_free()
		friend = null
	show_notice("Your friend left. You're playing alone now.")


func show_notice(text: String, time := 4.0) -> void:
	_notice.text = text
	_notice_time = time
	_notice.show()


func _make_notice() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Notes"
	layer.layer = 5
	add_child(layer)
	_notice = Label.new()
	_notice.name = "Notice"
	var hud_notice: Control = main.get_node_or_null("HUD/UpdateNotice")
	if hud_notice:
		_notice.theme = hud_notice.theme
		_notice.add_theme_stylebox_override("normal", hud_notice.get_theme_stylebox("normal"))
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice.position.y = 26
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.hide()
	layer.add_child(_notice)
	_together = Label.new()
	_together.name = "Together"
	if hud_notice:
		_together.theme = hud_notice.theme
	_together.add_theme_color_override("font_outline_color", Color(0.08, 0.11, 0.11))
	_together.add_theme_constant_override("outline_size", 4)
	_together.position = Vector2(6, 24)
	_together.visible = Coop.in_session()
	_together.text = "Playing with " + (Coop.friend_name if Coop.friend_name != "" else "a friend")
	layer.add_child(_together)
	menu = MENU.new()
	menu.build(main.get_node_or_null("HUD/Settings"))
	layer.add_child(menu)


## How a hero looks right now: for each of its pictures (shadow, walk, sword slash),
## whether it shows, where it sits (it rises in a jump), its frame, and how see-through
## it is (it flashes after a hit). New pictures added to the hero are sent too.
static func look_of(hero: Node) -> Array:
	var look := []
	for child in hero.get_children():
		if child is Sprite2D:
			look.append([child.visible, child.position, child.frame, child.modulate.a])
	return look


static func apply_look(hero: Node, look: Array) -> void:
	var i := 0
	for child in hero.get_children():
		if not child is Sprite2D:
			continue
		if i >= look.size():
			return
		var part = look[i]
		i += 1
		if not part is Array or part.size() != 4 or not part[1] is Vector2:
			continue
		var shows := bool(part[0])
		if child.name == "Slash" and shows and not child.visible and hero.has_node("Swish"):
			hero.get_node("Swish").play()           # hear the friend's sword too
		child.visible = shows
		child.position = part[1]
		child.frame = clampi(int(part[2]), 0, child.hframes * child.vframes - 1)
		child.modulate.a = clampf(float(part[3]), 0.0, 1.0)
