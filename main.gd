extends Node2D
## The level. It counts books and decides when the game is won or lost.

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


func _on_book_collected() -> void:
	found += 1
	$HUD.show_books(found, total)
	if found == total:
		end_game("You found every book!")


func _on_player_health_changed(health: int) -> void:
	$HUD.show_health(health)
	if health <= 0:
		end_game("The guards caught you!")


func end_game(text: String) -> void:
	get_tree().paused = true
	$HUD.show_message(text)
