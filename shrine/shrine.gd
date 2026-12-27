extends Node2D
## The inner shrine, at the middle of the map. It stays dark until the hero walks in with
## all four Spirit Gems: then the gems go onto their stands, the shrine lights up again,
## and the game is won (LORE.md). In co-op the host decides, so it lights once for both.

signal lit                      # main.gd ends the game, as a win
signal needs_gems(text: String) # the HUD shows this as a short note

@onready var dark: ColorRect = $Dark
@onready var stands := $Stands.get_children()

var is_lit := false
var _checking := false
## The story (story/story.gd) sets this: it is awaited with the hero who walked in, so
## Corvin can speak before the gems go on their stands.
var before_lighting: Callable


func _ready() -> void:
	add_to_group(Coop.SHARED_GROUP)
	for stand in stands:
		stand.get_node("Gem").hide()


func _on_room_body_entered(body: Node2D) -> void:
	if is_lit or _checking:
		return
	_checking = true
	if before_lighting.is_valid():
		await before_lighting.call(body)
		if is_lit or not is_inside_tree():
			_checking = false
			return
	_checking = false
	if Progress.has_all_gems():
		Coop.shared(self, &"light")
	else:
		needs_gems.emit("Bring all four Spirit Gems here (%d of 4)." % Progress.gems.size())


func light() -> void:
	if is_lit:
		return
	is_lit = true
	for i in stands.size():
		stands[i].get_node("Gem").show()
	var tween := create_tween()
	tween.tween_property(dark, "color:a", 0.0, 0.8)
	tween.tween_callback(lit.emit)
