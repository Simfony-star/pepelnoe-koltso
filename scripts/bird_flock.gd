extends Node3D

var birds: Array[Dictionary] = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77319
	var p_scene: PackedScene = load("res://assets/models/moscow_pigeon.glb") as PackedScene if ResourceLoader.exists("res://assets/models/moscow_pigeon.glb") else null
	for f in 2:
		var center := Vector3(rng.randf_range(-16.0, 16.0), rng.randf_range(13.5, 19.5), rng.randf_range(-16.0, 16.0))
		var radius := rng.randf_range(14.0, 24.0)
		var speed := rng.randf_range(0.20, 0.29) * (1.0 if f == 0 else -1.0)
		for i in 5:
			var root := Node3D.new()
			var lw: Node3D = null
			var rw: Node3D = null
			if p_scene != null:
				var mdl := p_scene.instantiate() as Node3D
				mdl.scale = Vector3.ONE * rng.randf_range(1.45, 1.70)
				for ch in mdl.find_children("*", "GeometryInstance3D", true, false):
					(ch as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mdl)
				lw = mdl.find_child("WingL", true, false) as Node3D
				rw = mdl.find_child("WingR", true, false) as Node3D
			add_child(root)
			birds.append({
				"root": root, "lw": lw, "rw": rw,
				"center": center + Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(-0.8, 0.8), rng.randf_range(-2.6, 2.6)),
				"radius": radius + rng.randf_range(-2.0, 2.0),
				"angle": i * 0.20 + f * PI,
				"speed": speed,
				"flap": rng.randf_range(8.0, 10.5),
				"phase": rng.randf() * TAU,
				"glide_off": rng.randf() * TAU
			})

func _process(dt: float) -> void:
	for b in birds:
		b.angle = float(b.angle) + float(b.speed) * dt
		b.phase = float(b.phase) + float(b.flap) * dt
		var a: float = b.angle
		var r: float = b.radius
		var c: Vector3 = b.center
		var p := c + Vector3(cos(a) * r, sin(a * 2.0 + float(b.glide_off)) * 0.65, sin(a) * r)
		var dir_sign := 1.0 if float(b.speed) >= 0.0 else -1.0
		var tangent := Vector3(-sin(a) * dir_sign, 0.0, cos(a) * dir_sign)
		var root: Node3D = b.root
		root.position = p
		root.rotation.y = atan2(tangent.x, tangent.z)
		root.rotation.z = -0.22 * dir_sign
		# Natural flap-and-glide cadence (3 flaps, brief soar glide)
		var glide_env := clampf(sin(a * 3.0 + float(b.glide_off)) * 1.4 + 0.55, 0.0, 1.0)
		var flap := sin(float(b.phase)) * 0.62 * glide_env + 0.08 * (1.0 - glide_env)
		var lw: Node3D = b.lw
		var rw: Node3D = b.rw
		if is_instance_valid(lw):
			lw.rotation.z = flap
		if is_instance_valid(rw):
			rw.rotation.z = -flap
