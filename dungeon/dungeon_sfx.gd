class_name DungeonSfx
extends RefCounted
## One-shot helper for playing Rootstone Hollow's synthesized sound effects.

const STREAMS := {
	&"stone_grind": preload("res://art/sfx/stone_grind.wav"),
	&"puzzle_chime": preload("res://art/sfx/puzzle_chime.wav"),
	&"door_reveal": preload("res://art/sfx/door_reveal.wav"),
	&"pillar_thud": preload("res://art/sfx/pillar_thud.wav"),
	&"crystal_ping": preload("res://art/sfx/crystal_ping.wav"),
	&"clang": preload("res://art/sfx/clang.wav"),
	&"warden_stomp": preload("res://art/sfx/warden_stomp.wav"),
	&"warp_chime": preload("res://art/sfx/warp_chime.wav"),
	&"chest_fanfare": preload("res://art/sfx/chest_fanfare.wav"),
	&"sword_crunch": preload("res://art/sfx/sword_crunch.wav"),
	&"growl": preload("res://art/sfx/growl.wav"),
}


static func play(host: Node, id: StringName, volume_db := 0.0, pitch_jitter := 0.05) -> AudioStreamPlayer:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var stream: AudioStream = STREAMS.get(id)
	if stream == null:
		return null
	var parent: Node = host.get_tree().current_scene if host.get_tree().current_scene != null else host
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	if pitch_jitter > 0.0:
		player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(player)
	player.finished.connect(player.queue_free, CONNECT_ONE_SHOT)
	player.play()
	return player
