extends Area2D
## A book to pick up. It tells the main scene, then removes itself.

signal collected


func _on_body_entered(_body: Node2D) -> void:
	collected.emit()
	queue_free()
