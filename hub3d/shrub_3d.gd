extends StaticBody3D
## The shrub on the north path of the 2.5D hub. The sword cuts it down, with a burst of leaves.


func _ready() -> void:
	collision_layer = 1
	add_to_group("cuttable")
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1, 1.5, 1)
	shape.shape = b
	shape.position.y = 0.75
	add_child(shape)
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color(0.30, 0.55, 0.22)
	for i in 3:
		var ball := SphereMesh.new()
		ball.radius = 0.32 - i * 0.04
		ball.height = ball.radius * 1.7
		ball.radial_segments = 6
		ball.rings = 3
		var m := MeshInstance3D.new()
		m.mesh = ball
		m.material_override = leaves
		m.position = Vector3(-0.15 + i * 0.15, 0.28 + (i % 2) * 0.12, (i - 1) * 0.08)
		add_child(m)


func cut() -> void:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 18
	burst.lifetime = 0.8
	var leaf := BoxMesh.new()
	leaf.size = Vector3(0.08, 0.02, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.38, 0.66, 0.25)
	leaf.material = mat
	burst.mesh = leaf
	burst.direction = Vector3.UP
	burst.spread = 70.0
	burst.initial_velocity_min = 1.5
	burst.initial_velocity_max = 3.0
	burst.angular_velocity_min = -360
	burst.angular_velocity_max = 360
	burst.position = global_position + Vector3(0, 0.4, 0)
	get_parent().add_child(burst)
	burst.emitting = true
	get_tree().create_timer(1.2).timeout.connect(burst.queue_free)
	queue_free()
