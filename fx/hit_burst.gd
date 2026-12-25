extends Sprite2D
## A small explosion where a guard's hit lands, with the hit sound. It plays once and
## removes itself.

const FPS := 18.0

var time := 0.0


func _ready() -> void:
	add_to_group(&"hit_bursts")
	$Hit.pitch_scale = randf_range(0.92, 1.08)
	$Hit.play()


func _process(delta: float) -> void:
	time += delta
	var shown := int(time * FPS)
	if shown >= hframes:
		hide()
		if not $Hit.playing:
			queue_free()
	else:
		frame = shown
