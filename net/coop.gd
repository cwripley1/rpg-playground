extends Node
## Two-player co-op on the same Wi-Fi. One phone hosts a game, the other finds it
## and joins. This autoload only makes and keeps the connection; what is shared
## over it (heroes, guards, books) lives in the level's co-op code.
##
## How phones find each other: while hosting, this phone says "a game is here"
## on the Wi-Fi about once a second (a small UDP broadcast). A phone on the join
## screen listens for that and lists what it hears. Some Wi-Fi hides phones from
## each other, so joining by the host's typed address always works too.

signal friend_joined            # both phones: the other player is connected and accepted
signal friend_left              # both phones: the other player left or dropped
signal failed(reason: String)   # the joiner: couldn't connect, or the host refused
signal games_changed            # the list of games heard on the Wi-Fi changed
signal level_started            # a level began (it starts fresh on both phones when a friend joins)

enum State { SOLO, HOSTING, JOINING, PLAYING }

const PORT := 24680             # the game itself (ENet, over UDP)
const ANNOUNCE_PORT := 24681    # "a game is here" broadcasts
const GAME_ID := "rpg-playground"
const ANNOUNCE_EVERY := 1.0     # seconds between broadcasts
const FORGET_AFTER := 3.5       # a game not heard from for this long leaves the list
const MAX_NAME := 24
const LEVEL := preload("res://net/coop_level.gd")
const START_SCREEN := "res://start/start_screen.tscn"
const MAIN_LEVEL := "res://main.tscn"
## Things that change once for both phones (books now; chests, gems and blockers can
## join) are in this group, and change only through Coop.shared().
const SHARED_GROUP := &"coop_shared"
## Things that move on the host, and that the joiner's phone follows (guards).
const FOLLOW_GROUP := &"coop_follows_host"

var state := State.SOLO
var friend_id := 0              # the other player's peer id while playing together
var friend_name := ""
## Games heard on the Wi-Fi: address -> {"name", "version", "port", "seen"}.
var games := {}
## Tests set these: more places to announce to, and a pretend version.
var extra_announce_targets: Array[String] = []
var version_override := ""
var refused_count := 0          # joiners the host turned away, for tests
var level: Node                 # the CoopLevel helper in the level being played

var _peer: ENetMultiplayerPeer
var _announcer: PacketPeerUDP
var _listener: PacketPeerUDP
var _announce_wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # keep talking while the game is paused
	# Co-op gets its own connection object for this node, so it never depends on the
	# rest of the game's setup, and the level talks through Coop's functions.
	get_tree().set_multiplayer(SceneMultiplayer.new(), get_path())
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## True once both phones are connected and the host has accepted the joiner.
func in_session() -> bool:
	return state == State.PLAYING


func is_host() -> bool:
	return state == State.HOSTING or (state == State.PLAYING and multiplayer.is_server())


## The joiner, while playing together: shared things follow the host's phone.
func follows_host() -> bool:
	return state == State.PLAYING and not multiplayer.is_server()


func version() -> String:
	if version_override != "":
		return version_override
	return Updates.current_version()


## A short name for this phone, shown in the other phone's list.
func phone_name() -> String:
	var model := OS.get_model_name()
	if model == "" or model == "GenericDevice":
		model = OS.get_name()
	return model.left(MAX_NAME)


## This phone's addresses on the local network, to show on the host screen.
func local_addresses() -> Array[String]:
	var found: Array[String] = []
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			found.append(address)
	found.sort_custom(func(a, b): return _is_private(a) and not _is_private(b))
	return found


# --- Hosting ----------------------------------------------------------------

## Starts a game on this phone and announces it. Returns false if the port is taken.
func host() -> bool:
	leave()
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_server(PORT, 1) != OK:
		_peer = null
		failed.emit("Couldn't start a game on this phone. Is another game already hosting?")
		return false
	multiplayer.multiplayer_peer = _peer
	_announcer = PacketPeerUDP.new()
	_announcer.set_broadcast_enabled(true)
	_announce_wait = 0.0
	state = State.HOSTING
	return true


func _announce() -> void:
	var message := JSON.stringify({"game": GAME_ID, "version": version(), "name": phone_name(),
			"port": PORT, "open": friend_id == 0}).to_utf8_buffer()
	var targets: Array[String] = ["255.255.255.255"]
	# Some phones drop the all-networks broadcast, so also send to each network's own one.
	for address in local_addresses():
		var parts := address.split(".")
		targets.append("%s.%s.%s.255" % [parts[0], parts[1], parts[2]])
	targets.append_array(extra_announce_targets)
	for target in targets:
		_announcer.set_dest_address(target, ANNOUNCE_PORT)
		_announcer.put_packet(message)


func _on_peer_connected(_id: int) -> void:
	pass                        # the joiner says hello first; see _hello


@rpc("any_peer", "reliable")
func _hello(their_version: String, their_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if friend_id != 0:
		_turn_away(id, "That game already has two players.")
	elif their_version != version():
		_turn_away(id, "Both phones need the same version of the game. This one has %s and the host has %s. Update both, then try again." % [their_version, version()])
	else:
		friend_id = id
		friend_name = their_name.left(MAX_NAME)
		state = State.PLAYING
		_welcome.rpc_id(id, phone_name())
		_host_progress.rpc_id(id, Progress.to_data())    # the friend plays this phone's save file
		friend_joined.emit()
		_restart.rpc()          # both phones start the level fresh, together


func _turn_away(id: int, reason: String) -> void:
	refused_count += 1
	_refused.rpc_id(id, reason)
	# Give the message a moment to arrive before hanging up.
	get_tree().create_timer(0.5).timeout.connect(func():
		if _peer and _peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
			_peer.disconnect_peer(id))


# --- Joining ----------------------------------------------------------------

## Starts listening for games announced on the Wi-Fi. They appear in `games`.
func start_browsing() -> void:
	stop_browsing()
	_listener = PacketPeerUDP.new()
	if _listener.bind(ANNOUNCE_PORT) != OK:
		_listener = null        # another app has the port; typing an address still works


func stop_browsing() -> void:
	if _listener:
		_listener.close()
		_listener = null
	if not games.is_empty():
		games.clear()
		games_changed.emit()


func is_browsing() -> bool:
	return _listener != null


## Joins the game at a typed or listed address, like "192.168.1.23".
func join(address: String) -> void:
	address = address.strip_edges()
	leave()
	if not address.is_valid_ip_address():
		failed.emit("That isn't an address. It looks like 192.168.1.23.")
		return
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(address, PORT) != OK:
		_peer = null
		failed.emit("Couldn't try that address.")
		return
	multiplayer.multiplayer_peer = _peer
	state = State.JOINING


func _on_connected_to_server() -> void:
	_hello.rpc_id(1, version(), phone_name())


@rpc("authority", "reliable")
func _welcome(host_name: String) -> void:
	friend_id = 1
	friend_name = host_name.left(MAX_NAME)
	state = State.PLAYING
	stop_browsing()
	friend_joined.emit()


## The joiner plays what the host has found, and writes nothing to its own save files.
@rpc("authority", "reliable")
func _host_progress(data: Dictionary) -> void:
	Progress.play_friends_game(data)


@rpc("authority", "reliable")
func _refused(reason: String) -> void:
	_close()
	failed.emit(reason.left(300))


func _on_connection_failed() -> void:
	_close()
	failed.emit("Couldn't reach that game. Check both phones are on the same Wi-Fi.")


func _on_server_disconnected() -> void:
	var was_playing := state == State.PLAYING
	_close()
	if was_playing:
		friend_left.emit()
		_back_to_start()
	else:
		failed.emit("The host closed the game.")


# --- Leaving ----------------------------------------------------------------

## Ends hosting or playing together, and goes back to playing alone.
func leave() -> void:
	var was_playing := state == State.PLAYING
	_close()
	if was_playing:
		friend_left.emit()
		_back_to_start()


## A joiner played the host's save file, so once co-op ends it goes back to the start
## screen to pick one of its own. The host keeps playing its own save file.
func _back_to_start() -> void:
	if Progress.saving:
		return
	Progress.use_slot(1)        # keep the game's state sensible until a file is picked
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(START_SCREEN)


func _close() -> void:
	if _peer:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null     # back to playing alone
	_announcer = null
	friend_id = 0
	friend_name = ""
	state = State.SOLO


func _on_peer_disconnected(id: int) -> void:
	if id != friend_id:
		return                  # someone the host turned away
	friend_id = 0
	friend_name = ""
	state = State.HOSTING       # keep the game open for them to come back
	friend_left.emit()


# --- The level --------------------------------------------------------------

## The level calls this from its _ready, every time it starts.
func start_level(main: Node) -> void:
	level = LEVEL.new()
	main.add_child(level)
	level.setup(main)
	level_started.emit()


func _level() -> Node:
	return level if is_instance_valid(level) and level.is_inside_tree() else null


## Starts the level again on both phones. Only the host decides this.
@rpc("authority", "call_local", "reliable")
func _restart() -> void:
	get_tree().paused = false
	if get_tree().current_scene and get_tree().current_scene.has_node("Player"):
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(MAIN_LEVEL)    # a friend joined from the start screen


## Changes between the overworld and a dungeon on both phones together (or alone).
func change_scene_together(scene_path: String, spawn_at: StringName = &"") -> void:
	if not in_session():
		Progress.spawn_at = spawn_at
		get_tree().paused = false
		get_tree().change_scene_to_file.call_deferred(scene_path)
		return
	if multiplayer.is_server():
		_change_scene.rpc(scene_path, String(spawn_at))
	else:
		_ask_change_scene.rpc_id(1, scene_path, String(spawn_at))


@rpc("any_peer", "reliable")
func _ask_change_scene(scene_path: String, spawn_at: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == friend_id:
		_change_scene.rpc(scene_path, spawn_at)


@rpc("authority", "call_local", "reliable")
func _change_scene(scene_path: String, spawn_at: String) -> void:
	Progress.spawn_at = StringName(spawn_at)
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(scene_path)


## Opens the Play together screens, from the settings screen.
func open_menu() -> void:
	if _level():
		level.open_menu()


## The level's helper sends this phone's hero about 20 times a second.
func send_hero(at: Vector2, look: Array) -> void:
	if in_session():
		_hero.rpc_id(friend_id, at, look)


@rpc("any_peer", "unreliable_ordered")
func _hero(at: Vector2, look: Array) -> void:
	if multiplayer.get_remote_sender_id() == friend_id and _level():
		level.on_friend_hero(at, look)


# --- Shared things ----------------------------------------------------------

## Runs a one-time change, like picking up, opening, cutting or breaking, on both
## phones, with the host deciding. Without co-op it just calls node.method().
## The node must be in SHARED_GROUP, inside the level, with the same path on both
## phones (anything placed in main.tscn is). Example, in a chest:
##     func _on_body_entered(_body): Coop.shared(self, &"open")
func shared(node: Node, method: StringName) -> void:
	if not in_session() or not _level():
		node.call(method)
		return
	var path := String(level.main.get_path_to(node))
	if multiplayer.is_server():
		node.call(method)
		_shared_done.rpc_id(friend_id, path, method)
	else:
		_shared_ask.rpc_id(1, path, method)       # the host decides, then tells both


@rpc("any_peer", "reliable")
func _shared_ask(path: String, method: StringName) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != friend_id:
		return
	var node := _shared_node(path, method)
	if node:                    # gone already means the host's hero got there first
		node.call(method)
		_shared_done.rpc_id(friend_id, path, method)


@rpc("authority", "reliable")
func _shared_done(path: String, method: StringName) -> void:
	var node := _shared_node(path, method)
	if node:
		node.call(method)


func _shared_node(path: String, method: StringName) -> Node:
	if not _level():
		return null
	var node: Node = level.main.get_node_or_null(NodePath(path))
	if node and not node.is_queued_for_deletion() and node.is_in_group(SHARED_GROUP) and node.has_method(method):
		return node
	return null


## The host sends where its guards are; the joiner's guards follow.
func send_followed(places: Array) -> void:
	if in_session() and multiplayer.is_server():
		_followed.rpc_id(friend_id, places)


@rpc("authority", "unreliable_ordered")
func _followed(places: Array) -> void:
	if _level():
		level.on_followed(places)


# --- Guards' strikes --------------------------------------------------------

## The host's guard started a strike: the joiner hears it growl too.
func enemy_growl(enemy: Node) -> void:
	if in_session() and multiplayer.is_server() and _level():
		_enemy_growl.rpc_id(friend_id, String(level.main.get_path_to(enemy)))


@rpc("authority", "reliable")
func _enemy_growl(path: String) -> void:
	var enemy := _guard(path)
	if enemy:
		enemy.growl()


## The host's guard landed a strike. on_friend means it hit the joiner's hero, so the
## joiner loses the heart; otherwise it hit the host's hero, and the joiner only sees it.
func enemy_hit(enemy: Node, on_friend: bool) -> void:
	if in_session() and multiplayer.is_server() and _level():
		_enemy_hit.rpc_id(friend_id, String(level.main.get_path_to(enemy)), on_friend)


@rpc("authority", "reliable")
func _enemy_hit(path: String, on_you: bool) -> void:
	var enemy := _guard(path)
	if not enemy:
		return
	var hero: Node2D = level.player if on_you else level.friend
	if is_instance_valid(hero):
		enemy.show_strike(hero)
	if on_you:
		level.player.hurt(false, enemy.global_position)


## The joiner's sword reached a guard: the host decides the hit.
func strike_guard(enemy: Node, from: Vector2, damage := 1) -> void:
	if in_session() and not multiplayer.is_server() and _level():
		_strike_guard.rpc_id(1, String(level.main.get_path_to(enemy)), from, damage)


@rpc("any_peer", "reliable")
func _strike_guard(path: String, from: Vector2, damage := 1) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != friend_id:
		return
	var enemy := _guard(path)
	if enemy and level.friend and from.distance_to(level.friend.position) < 48:
		enemy.take_hit(from, damage)


## The host's guard was hit by a sword: the joiner sees it flash, or burst when defeated.
func guard_hurt(enemy: Node, left: int) -> void:
	if in_session() and multiplayer.is_server() and _level():
		_guard_hurt.rpc_id(friend_id, String(level.main.get_path_to(enemy)), left)


@rpc("authority", "reliable")
func _guard_hurt(path: String, left: int) -> void:
	var enemy := _guard(path)
	if enemy:
		enemy.show_hurt(left)


func _guard(path: String) -> Node:
	if not _level():
		return null
	var node: Node = level.main.get_node_or_null(NodePath(path))
	if node and node.is_in_group(FOLLOW_GROUP) and node.has_method("show_strike"):
		return node
	return null


## The level calls this as the game ends. In co-op it tells the other phone too.
## Returns false if the game already ended, so it isn't ended twice.
func end_game(friend_text: String) -> bool:
	if _level():
		if level.ended:
			return false
		level.ended = true
	if in_session():
		_ended.rpc_id(friend_id, friend_text)
	return true


@rpc("any_peer", "reliable")
func _ended(text: String) -> void:
	if multiplayer.get_remote_sender_id() != friend_id or not _level() or level.ended:
		return
	level.ended = true          # so the level's end_game doesn't send it back
	get_tree().paused = true
	var hud: Node = level.main.get_node_or_null("HUD")
	if hud:
		hud.show_message(text.left(80))


## Play again. In co-op the host starts the level again on both phones; returns
## true then, so the caller doesn't also reload it.
func play_again() -> bool:
	if not in_session():
		return false
	if multiplayer.is_server():
		_restart.rpc()
	else:
		_ask_restart.rpc_id(1)
	return true


@rpc("any_peer", "reliable")
func _ask_restart() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == friend_id:
		_restart.rpc()


# --- Every frame ------------------------------------------------------------

func _process(delta: float) -> void:
	if _announcer and state == State.HOSTING:
		_announce_wait -= delta
		if _announce_wait <= 0.0:
			_announce_wait = ANNOUNCE_EVERY
			_announce()
	if _listener:
		_listen()


func _listen() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var changed := false
	while _listener.get_available_packet_count() > 0:
		var packet := _listener.get_packet()
		var address := _listener.get_packet_ip()
		if packet.size() > 512:
			continue
		var info = JSON.parse_string(packet.get_string_from_utf8())
		if not info is Dictionary or info.get("game") != GAME_ID or not info.get("open", true):
			continue
		if not games.has(address):
			changed = true
		games[address] = {"name": str(info.get("name", "A phone")).left(MAX_NAME),
				"version": str(info.get("version", "")).left(MAX_NAME), "seen": now}
	for address in games.keys():
		if now - games[address].seen > FORGET_AFTER:
			games.erase(address)
			changed = true
	if changed:
		games_changed.emit()


static func _is_private(address: String) -> bool:
	return address.begins_with("192.168.") or address.begins_with("10.") \
			or (address.begins_with("172.") and int(address.split(".")[1]) in range(16, 32))
