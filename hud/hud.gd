extends CanvasLayer
## Everything drawn on top of the game: hearts, book count, touch stick, end message.

const FULL_HEART := 4           # frames in heart.png, from empty (0) to full (4)
const EMPTY_HEART := 0

@onready var hearts := $Hearts.get_children()


func show_health(health: int) -> void:
	for i in hearts.size():
		hearts[i].frame = FULL_HEART if i < health else EMPTY_HEART


func show_books(found: int, total: int) -> void:
	$BookCount.text = "%d / %d" % [found, total]


func show_message(text: String) -> void:
	$Joystick.hide()
	$Message/Box/Label.text = text
	$Message.show()
	$Message/Box/PlayAgain.grab_focus()    # so Enter works too


func _on_play_again_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
