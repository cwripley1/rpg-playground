extends Area2D
## A book to pick up. Books sit in groups named after their area (Books/StoneGrove/Book1).
## A picked-up book is saved in Progress, so it stays gone after a reload.
## In co-op the host decides, so a book is picked up once, for both phones.

signal collected


func id() -> StringName:
	return StringName("%s/%s" % [get_parent().name, name])


func _ready() -> void:
	add_to_group(Coop.SHARED_GROUP)
	if Progress.has_book(id()):
		queue_free()


func _on_body_entered(_body: Node2D) -> void:
	Coop.shared(self, &"collect")


func collect() -> void:
	Progress.collect_book(id())
	collected.emit()
	queue_free()
