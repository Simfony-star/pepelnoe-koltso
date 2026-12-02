extends Node3D

# Dynamic Moscow Map Events cycling every ~82 seconds:
#  0. "Сброс у Кремля" — 3 golden supply crates drop around Red Square & Zaryadye.
#  1. "Конвой с литием" — neutral armored electrobus drives across the north quay;
#     first team whose units stay within 5.5m (or shoot it down) intercepts +300 credits!
#  2. "ЭМ-буря в центре" — 15s power surge boosting production speed by +45%!

signal event_started(title: String, pos: Vector3, color: Color)
signal convoy_captured(team: int, pos: Vector3)

var grid: Node
var economy: Node
var combat: Node
var next_event_at := 95.0
var event_seq := 0
var elapsed := 0.0

var convoy_active := false
var convoy_pos := Vector3.ZERO
var convoy_yaw := 0.0
var convoy_path: PackedVector3Array = PackedVector3Array()
var convoy_idx := 0
var convoy_node: Node3D
var convoy_scene: PackedScene


func setup(map: Node, econ: Node, sim: Node) -> void:
	grid = map
	economy = econ
	combat = sim
	elapsed = 0.0
	next_event_at = 95.0
	event_seq = 0
	_clear_convoy()
	var is_mkad := is_instance_valid(grid) and str(grid.get("map_id")) == "mkad_highway"
	convoy_scene = load("res://assets/models/mkad_semi_truck.glb" if is_mkad else "res://assets/models/moscow_electrobus.glb") as PackedScene


func advance(dt: float) -> void:
	if not is_instance_valid(grid) or not is_instance_valid(economy):
		return
	elapsed += dt
	if elapsed >= next_event_at:
		_trigger_next_event()
		next_event_at = elapsed + 115.0
	if convoy_active:
		_advance_convoy(dt)


func _trigger_next_event() -> void:
	var kind := event_seq % 3
	event_seq += 1
	var drop_kinds: Array = ["credits", "heal"] if (event_seq % 2 == 1) else ["heal", "rank"]
	var under: bool = is_instance_valid(grid) and bool(grid.get("is_underground"))
	if under:
		if kind != 2:
			var spots: Array = grid.crate_spots if not (grid.crate_spots as Array).is_empty() else [Vector2i(24, 21)]
			for i in mini(2, spots.size()):
				economy.spawn_crate_at(spots[i], drop_kinds[i % drop_kinds.size()])
			var center: Vector3 = grid.cell_center(spots[0])
			event_started.emit("ЗАБЫТЫЙ БАГАЖ НА ПЛАТФОРМЕ · 2 ящика снабжения!", center, Color("#ffd95e"))
		else:
			economy.surge_timer = 15.0
			event_started.emit("СКАЧОК ТЯГОВОЙ ПОДСТАНЦИИ · +45% к скорости стройки (15 с)!", Vector3.ZERO, Color("#4affdf"))
		return
	elif str(grid.get("map_id")) == "patriki" or str(grid.get("map_id")) in grid.BIOME_MAPS:
		if kind == 0:
			var spots: Array = grid.crate_spots if not (grid.crate_spots as Array).is_empty() else [Vector2i(23, 14)]
			for i in mini(2, spots.size()):
				economy.spawn_crate_at(spots[i], drop_kinds[i % drop_kinds.size()])
			var center: Vector3 = grid.cell_center(spots[0])
			var drop_msg := "ДОСТАВКА НА МАЛУЮ БРОННУЮ · 2 ящика у пруда!" if str(grid.get("map_id")) == "patriki" else "СБРОС СНАБЖЕНИЯ В СЕКТОРЕ · 2 ящика!"
			event_started.emit(drop_msg, center, Color("#ffd95e"))
		elif kind == 1:
			_spawn_convoy()
		else:
			economy.surge_timer = 15.0
			event_started.emit("СКАЧОК ЭНЕРГОСЕТИ · +45% к скорости стройки и найма (15 с)!", Vector3.ZERO, Color("#4affdf"))
		return
	if kind == 0:
		# Kremlin Drop: 2 supply crates at Red Square & Zaryadye
		var spots := [Vector2i(23, 18), Vector2i(31, 20)]
		for i in spots.size():
			economy.spawn_crate_at(spots[i], drop_kinds[i % drop_kinds.size()])
		var center: Vector3 = grid.cell_center(Vector2i(24, 19))
		event_started.emit("РАСПРОДАЖА У ГУМа · 2 ящика снабжения!", center, Color("#ffd95e"))
	elif kind == 1:
		# Lithium Convoy driving across Moscow's north quay road!
		_spawn_convoy()
	else:
		# EM Surge: 15s +45% production & construction speed!
		economy.surge_timer = 15.0
		event_started.emit("ПЯТНИЦА 18:00 · +45% к скорости стройки и найма (15 с)!", Vector3.ZERO, Color("#4affdf"))


func _spawn_convoy() -> void:
	_clear_convoy()
	var is_patriki := is_instance_valid(grid) and str(grid.get("map_id")) == "patriki"
	var is_mkad := is_instance_valid(grid) and str(grid.get("map_id")) == "mkad_highway"
	var start_c := _open_near(Vector2i(43, 12) if is_patriki else (Vector2i(43, 16) if is_mkad else Vector2i(44, 14)))
	var end_c := _open_near(Vector2i(4, 12) if is_patriki else (Vector2i(4, 16) if is_mkad else Vector2i(4, 15)))
	convoy_path = grid.find_path(grid.cell_center(start_c), grid.cell_center(end_c))
	if convoy_path.size() < 2:
		var fb_spot: Vector2i = (grid.crate_spots[0] if is_instance_valid(grid) and not (grid.crate_spots as Array).is_empty() else Vector2i(14, 14))
		economy.spawn_crate_at(_open_near(fb_spot), "credits")
		return
	convoy_active = true
	convoy_pos = convoy_path[0]
	convoy_idx = 1
	convoy_node = Node3D.new()
	convoy_node.name = "LithiumConvoy"
	if convoy_scene != null:
		var m := convoy_scene.instantiate() as Node3D
		m.position.y = 0.0 if is_mkad else 0.36
		convoy_node.add_child(m)
	var beacon := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.34
	sphere.height = 0.68
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffd95e")
	sphere.material = mat
	beacon.mesh = sphere
	beacon.position.y = 3.05 if is_mkad else 2.05
	convoy_node.add_child(beacon)
	convoy_node.position = convoy_pos
	add_child(convoy_node)
	var title := "КУРЬЕРСКИЙ ФУРГОН ПРОРВАЛСЯ НА БРОННУЮ · Перехватите (+300 кр.)!" if is_patriki else ("ФУРА С ЛИТИЕМ ПРОРВАЛАСЬ НА МКАД · Перехватите (+300 кр.)!" if is_mkad else "ЭЛЕКТРОБУС М1 СБИЛСЯ С МАРШРУТА · Перехватите груз лития (+300 кр.)!")
	event_started.emit(title, convoy_pos, Color("#ffd95e"))


func _advance_convoy(dt: float) -> void:
	if convoy_idx >= convoy_path.size():
		_clear_convoy()
		return
	var target := convoy_path[convoy_idx]
	var d := target - convoy_pos
	var dist := d.length()
	var step := 3.4 * dt
	if dist <= step:
		convoy_pos = target
		convoy_idx += 1
	else:
		convoy_pos += d * (step / dist)
		convoy_yaw = atan2(d.x, d.z)
	if is_instance_valid(convoy_node):
		convoy_node.position = convoy_pos
		convoy_node.rotation.y = convoy_yaw
	# Check if any combat squad intercepted the convoy (within 5.0m)
	for u: Dictionary in combat.units.values():
		if Vector3(u.pos).distance_squared_to(convoy_pos) <= 25.0:
			var tm: int = int(u.team)
			var pos := convoy_pos
			economy.deliver(tm, 300, pos)
			_clear_convoy()
			convoy_captured.emit(tm, pos)
			return


func _open_near(c: Vector2i) -> Vector2i:
	for r in range(0, 6):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dz)
				if grid.is_inside(p) and grid.is_walkable(p):
					return p
	return Vector2i(24, 15)


func _clear_convoy() -> void:
	convoy_active = false
	convoy_path = PackedVector3Array()
	convoy_idx = 0
	if is_instance_valid(convoy_node):
		convoy_node.queue_free()
	convoy_node = null
