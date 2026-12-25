extends Area2D
## A book to pick up. It tells the main scene, then removes itself.
## In co-op the host decides, so a book is picked up once, for both phones.

signal collected


func _ready() -> void:
	add_to_group(Coop.SHARED_GROUP)


func _on_body_entered(_body: Node2D) -> void:
	Coop.shared(self, &"collect")


func collect() -> void:
	collected.emit()
	queue_free()
