extends Node3D

var birds: Array[Dictionary] = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77319
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.42, 0.03, 0.16)
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.11, 0.08, 0.34)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2b3332")
	mat.roughness = 0.9
	wing_mesh.material = mat
	body_mesh.material = mat
	for f in 2:
		var center := Vector3(rng.randf_range(-16.0, 16.0), rng.randf_range(13.5, 19.5), rng.randf_range(-16.0, 16.0))
		var radius := rng.randf_range(14.0, 24.0)
		var speed := rng.randf_range(0.18, 0.27) * (1.0 if f == 0 else -1.0)
		for i in 5:
			var root := Node3D.new()
			var body := MeshInstance3D.new()
			body.mesh = body_mesh
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(body)
			var lw := Node3D.new()
			var rw := Node3D.new()
			var lmesh := MeshInstance3D.new()
			lmesh.mesh = wing_mesh
			lmesh.position.x = -0.21
			lmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lw.add_child(lmesh)
			var rmesh := MeshInstance3D.new()
			rmesh.mesh = wing_mesh
			rmesh.position.x = 0.21
			rmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rw.add_child(rmesh)
			root.add_child(lw)
			root.add_child(rw)
			add_child(root)
			birds.append({
				"root": root, "lw": lw, "rw": rw,
				"center": center + Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-3.0, 3.0)),
				"radius": radius + rng.randf_range(-2.2, 2.2),
				"angle": i * 0.22 + f * PI,
				"speed": speed,
				"flap": rng.randf_range(6.5, 8.8),
				"phase": rng.randf() * TAU
			})

func _process(dt: float) -> void:
	for b in birds:
		b.angle = float(b.angle) + float(b.speed) * dt
		b.phase = float(b.phase) + float(b.flap) * dt
		var a: float = b.angle
		var r: float = b.radius
		var c: Vector3 = b.center
		var p := c + Vector3(cos(a) * r, sin(a * 2.0 + float(b.phase) * 0.05) * 0.6, sin(a) * r)
		var dir_sign := 1.0 if float(b.speed) >= 0.0 else -1.0
		var tangent := Vector3(-sin(a) * dir_sign, 0.0, cos(a) * dir_sign)
		var root: Node3D = b.root
		root.position = p
		root.rotation.y = atan2(tangent.x, tangent.z)
		root.rotation.z = -0.18 * dir_sign
		var flap := sin(float(b.phase)) * 0.58
		(b.lw as Node3D).rotation.z = flap
		(b.rw as Node3D).rotation.z = -flap
