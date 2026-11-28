extends SceneTree

func _init() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn") if ResourceLoader.exists("res://scenes/main.tscn") else null
	var grid: Node = preload("res://scripts/district_grid.gd").new()
	root.add_child(grid)
	grid.setup()
	var Motion: GDScript = preload("res://scripts/combat_motion.gd")
	var motion: RefCounted = Motion.new()
	var units: Dictionary = {}
	motion.setup(grid, units)
	var harv: Dictionary = {}
	var base := Vector2i(-1, -1)
	for z in range(30, 47):
		for x in range(2, 40):
			var run_ok := true
			for k in 9:
				if not grid.is_walkable(Vector2i(x + k, z)):
					run_ok = false
					break
			if run_ok and base.x < 0:
				base = Vector2i(x, z)
	print("base=", base)
	var dest := base + Vector2i(8, 0)
	for i in 4:
		var c := base + Vector2i(i, 0)
		var p: Vector3 = grid.cell_center(c)
		units[i] = {"id": i, "kind": "apc", "pos": p, "yaw": 0.0, "path": PackedVector3Array(), "index": 0, "leg": c, "walk_goal": Vector2i(-1, -1)}
	harv[99] = {"id": 99, "pos": grid.cell_center(base + Vector2i(9, 0))}
	var ok := true
	for i in 4:
		if not motion.plan(units[i], dest):
			print("plan failed ", i)
			ok = false
	var dt := 1.0 / 60.0
	var max_step := 0.0
	var prev: Dictionary = {}
	for i in 4:
		prev[i] = float(units[i].yaw)
	var settled: Dictionary = {}
	var yaw_after: Dictionary = {}
	for tick in 600:
		for i in 4:
			var u: Dictionary = units[i]
			if int(u.index) < (u.path as PackedVector3Array).size():
				motion.walk(u, 4.0, dt)
			elif not settled.has(i):
				settled[i] = tick
				yaw_after[i] = float(u.yaw)
		motion.resolve_overlaps(dt, harv)
		for i in 4:
			var d: float = absf(angle_difference(prev[i], float(units[i].yaw)))
			max_step = maxf(max_step, d)
			prev[i] = float(units[i].yaw)
	for i in 4:
		var uu: Dictionary = units[i]
		print("u", i, " idx=", uu.index, "/", (uu.path as PackedVector3Array).size(), " pos=", uu.pos, " goal=", grid.cell_center(dest), " settled=", settled.get(i, -1))
	print("settled=", settled.size(), " max_step_dyaw=", snappedf(max_step, 0.001))
	var drift := 0.0
	for i in settled:
		drift = maxf(drift, absf(angle_difference(float(yaw_after[i]), float(units[i].yaw))))
	print("post_settle_drift=", snappedf(drift, 0.001))
	if settled.size() < 4 or max_step > 0.14 or drift > 0.15:
		ok = false
	print("SMOKE_TANKSPIN_OK" if ok else "SMOKE_TANKSPIN_FAIL")
	quit(0 if ok else 1)