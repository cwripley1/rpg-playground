extends Area2D
## A book to pick up. Books sit in groups named after their area (Books/StoneGrove/Book1).
## A picked-up book is saved in Progress, so it stays gone after a reload.

signal collected


func id() -> StringName:
	return StringName("%s/%s" % [get_parent().name, name])


func _ready() -> void:
	if Progress.has_book(id()):
		queue_free()


func _on_body_entered(_body: Node2D) -> void:
	Progress.collect_book(id())
	collected.emit()
	queue_free()
