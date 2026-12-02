extends Node3D

signal ruin_demolished(ruin_idx: int, rect: Rect2i)
signal bridge_changed(idx: int, broken: bool, center: Vector3)
signal blast_door_opened(idx: int, center: Vector3, title: String)

const CELLS: int = 48
const STEP: float = 2.0
const HALF_WORLD := CELLS * STEP * 0.5
const BIOME_MAPS := ["arbat", "moscow_city", "zil_factory", "mkad_highway", "vdnh_park", "ostankino", "msu_hills", "kremlin_finale"]
const SPAWN_CELLS := [Vector2i(3,3), Vector2i(44,44)]
const INVALID_CELL := Vector2i(-1,-1)
const TRANSIT_STOPS := [
	{"station": Vector2i(9,4), "shelter": Vector2i(8,4), "taxi": Vector2i(10,4), "bus": Rect2i(8,5,2,1)},
	{"station": Vector2i(22,12), "shelter": Vector2i(21,11), "taxi": Vector2i(20,11), "bus": Rect2i()},
	{"station": Vector2i(30,37), "shelter": Vector2i(31,37), "taxi": Vector2i(32,37), "bus": Rect2i(31,36,2,1)}
]
enum Tile { ASH, ROAD, RUBBLE, CRATER, LITHIUM, WATER }

const RUIN_MAX_HP := 180.0

var ruins: Array[Rect2i] = []
var demolished_ruins: Dictionary = {}
var ruin_hp: Dictionary = {}
var metro_cells: Array[Vector2i] = []
var bridge_cells: Array = []
var bridge_state: Array[Dictionary] = []
var map_id: String = "center"
var is_underground: bool = false
var blast_doors: Array[Dictionary] = []
var corridor_waypoints: Array[Vector2i] = []
var crate_spots: Array[Vector2i] = []
var park_rect: Rect2i = Rect2i()
var prop_cells: Dictionary = {}
var led_facade_ruins: Dictionary = {}
const MoscowPlan := preload("res://scripts/moscow_plan.gd")
var plan := MoscowPlan.new()
var landmark_plots: Dictionary = MoscowPlan.PLOTS

var _tiles := PackedByteArray()
var _paths := AStarGrid2D.new()
var _claimed_cells: Dictionary = {}
var _lots: Dictionary = {}
var _body: StaticBody3D
var _rows: Array[Array] = []


func setup(new_map_id: String = "center") -> void:
	map_id = new_map_id
	is_underground = map_id.begins_with("metro_")
	_tiles.resize(CELLS * CELLS)
	_tiles.fill(Tile.ASH)
	ruins.clear()
	demolished_ruins.clear()
	ruin_hp.clear()
	metro_cells.clear()
	bridge_cells.clear()
	bridge_state.clear()
	blast_doors.clear()
	corridor_waypoints.clear()
	crate_spots.clear()
	park_rect = Rect2i()
	_claimed_cells.clear()
	_lots.clear()
	prop_cells.clear()
	led_facade_ruins.clear()
	if is_underground:
		landmark_plots = {}
		preload("res://scripts/metro_map.gd").build_grid(self, map_id)
	elif map_id == "patriki":
		preload("res://scripts/patriki_map.gd").build_grid(self)
	elif map_id in BIOME_MAPS:
		preload("res://scripts/biome_maps.gd").build_grid(self, map_id)
	else:
		landmark_plots = MoscowPlan.PLOTS.duplicate()
		for i in plan.BRIDGES.size():
			bridge_cells.append([])
			var bx: float = float(plan.BRIDGES[i])
			var bz: float = float(plan.river_z(bx))
			var b_world := Vector3(bx * STEP - HALF_WORLD, 0.0, bz * STEP - HALF_WORLD)
			bridge_state.append({"idx": i, "hp": 320.0, "max_hp": 320.0, "broken": false, "rebuild_cd": 0.0, "center": b_world})
		_draw_streets()
		_place_landmarks()
		_place_apartments()

	_paths.region = Rect2i(0,0,CELLS,CELLS)
	_paths.cell_size = Vector2(STEP,STEP)
	_paths.offset = Vector2.ONE * (STEP * 0.5 - HALF_WORLD)
	_paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_paths.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_paths.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_paths.update()
	for z in CELLS:
		for x in CELLS:
			var cell := Vector2i(x,z)
			var kind := kind_at(cell)
			_paths.set_point_solid(cell,kind != Tile.ROAD and kind != Tile.ASH)
			_paths.set_point_weight_scale(cell,1.0 if kind == Tile.ROAD else 1.12)

	if not is_instance_valid(_body):
		_body = StaticBody3D.new()
		_body.name = "Obstacles"
		_body.collision_layer = 2
		_body.collision_mask = 0
		add_child(_body)
		for z in CELLS:
			_rows.append([])
	for z in CELLS:
		_rebuild_row(z)


func _draw_streets() -> void:
	plan.draw_road_mask(_tiles,CELLS,Tile.ROAD)
	for z in CELLS:
		for x in CELLS:
			var p := Vector2(x+0.5,z+0.5)
			if p.y > plan.bank_z(p.x,-1) and p.y < plan.bank_z(p.x,1):
				var b_idx: int = plan.bridge_index(p)
				_tiles[z*CELLS+x] = Tile.ROAD if b_idx >= 0 else Tile.WATER
				if b_idx >= 0 and b_idx < bridge_cells.size():
					(bridge_cells[b_idx] as Array).append(Vector2i(x, z))
			elif plan.SQUARE.has_point(p):
				_tiles[z*CELLS+x] = Tile.ROAD


func bridge_at(cell: Vector2i) -> bool:
	if map_id != "center":
		return false
	return plan.bridge_index(Vector2(cell)+Vector2(0.5,0.5)) >= 0


func yard_anchor(team: int, team_faction: int = 0) -> Vector2i:
	if map_id == "kremlin_finale":
		if team == 1:
			return Vector2i(22, 11)
		return Vector2i(38, 40) if team_faction == 0 else Vector2i(7, 40)
	return Vector2i(2, 2) if team == 0 else Vector2i(43, 43)


func spawn_cell_for(team: int, team_faction: int = 0) -> Vector2i:
	if map_id == "kremlin_finale":
		return yard_anchor(team, team_faction) + Vector2i(1, 1)
	return SPAWN_CELLS[clampi(team, 0, SPAWN_CELLS.size() - 1)]


func is_park(cell: Vector2i) -> bool:
	if is_underground:
		return false
	if map_id == "patriki" or (map_id in BIOME_MAPS):
		return park_rect.has_point(cell) and kind_at(cell) == Tile.ASH
	return plan.park(Vector2(cell)+Vector2(0.5,0.5))


func is_square(cell: Vector2i) -> bool:
	if map_id != "center":
		return false
	return plan.SQUARE.has_point(Vector2(cell)+Vector2(0.5,0.5))


func is_grass_pos(world_pos: Vector3) -> bool:
	if is_underground:
		return false
	var cell := world_to_cell(world_pos)
	if not is_inside(cell) or kind_at(cell) != Tile.ASH or is_square(cell):
		return false
	var p := Vector2((world_pos.x + HALF_WORLD) / STEP, (world_pos.z + HALF_WORLD) / STEP)
	if map_id == "patriki":
		# SE courtyard green lawn square around fountain plaza & gate walkway
		if p.x >= 37.55 and p.x <= 43.05 and p.y >= 36.55 and p.y <= 43.05:
			if p.x >= 38.9 and p.x <= 41.1 and p.y <= 37.8:
				return false
			return p.distance_to(Vector2(40.0, 39.0)) > 2.52
		# Outer Patriki park lawn belt strictly outside chamfered stone pond promenade
		if p.x >= 14.15 and p.x <= 33.85 and p.y >= 15.15 and p.y <= 32.85:
			var in_promenade := (p.x >= 15.85 and p.x <= 32.15 and p.y >= 16.85 and p.y <= 31.15 and (absf(p.x - 24.0) + absf(p.y - 24.0) <= 13.95))
			return not in_promenade
		return false
	if map_id in BIOME_MAPS:
		if map_id in ["arbat", "vdnh_park", "ostankino", "msu_hills", "moscow_city"]:
			if Rect2(38.6, 4.6, 4.3, 3.0).has_point(p) or Rect2(4.6, 38.1, 3.3, 3.3).has_point(p):
				return true
		elif map_id == "kremlin_finale":
			if Rect2(38.6, 4.6, 4.3, 3.0).has_point(p) or Rect2(4.6, 4.6, 3.8, 2.8).has_point(p):
				return true
		if park_rect.size.x <= 0 or not park_rect.has_point(cell):
			return false
		if map_id == "vdnh_park" and Rect2(16.8, 20.8, 14.4, 5.4).has_point(p):
			return false
		if map_id == "msu_hills" and (Rect2(19.8, 18.8, 7.4, 3.4).has_point(p) or Rect2(13.8, 21.8, 18.4, 4.4).has_point(p) or Rect2(20.8, 25.8, 5.4, 6.4).has_point(p)):
			return false
		if map_id == "kremlin_finale" and Rect2(15.8, 23.8, 16.4, 8.4).has_point(p):
			return false
		return true
	# Center Moscow map: only actual park turf (off earthen walks) + formal planted flower beds
	if plan.park(p) and not plan.by_garden_walk(p):
		return true
	var v: Rect2i = plan.PLOTS["vysotka"]
	if p.x >= float(v.position.x) - 0.85 and p.x <= float(v.end.x) + 0.85 and p.y >= float(v.position.y) - 0.85 and p.y <= float(v.end.y) + 0.85:
		return true
	for stop: Dictionary in TRANSIT_STOPS:
		var st: Vector2i = stop.station
		if p.distance_to(Vector2(float(st.x) + 0.5, float(st.y) - 0.35)) <= 0.92:
			return true
	return false


func open_blast_door(idx: int) -> bool:
	if idx < 0 or idx >= blast_doors.size():
		return false
	var door: Dictionary = blast_doors[idx]
	if bool(door.open):
		return false
	door.open = true
	var rows := {}
	for c_v in door.cells:
		var c: Vector2i = c_v
		_tiles[c.y * CELLS + c.x] = Tile.ROAD
		_paths.set_point_solid(c, false)
		rows[c.y] = true
	for rz: int in rows:
		_rebuild_row(rz)
	blast_door_opened.emit(idx, Vector3(door.center), str(door.name))
	return true


func unlock_doors_for_terminal(metro_idx: int) -> Array[int]:
	var opened: Array[int] = []
	for door: Dictionary in blast_doors:
		if int(door.terminal_idx) == metro_idx and not bool(door.open):
			if open_blast_door(int(door.idx)):
				opened.append(int(door.idx))
	return opened


func _place_landmarks() -> void:
	for plot: Rect2i in landmark_plots.values():
		for z in range(plot.position.y,plot.end.y):
			for x in range(plot.position.x,plot.end.x):
				_tiles[z*CELLS+x] = Tile.RUBBLE
	for stop: Dictionary in TRANSIT_STOPS:
		metro_cells.append(stop.station)
		for cell: Vector2i in [stop.station, stop.shelter, stop.taxi]:
			_tiles[cell.y*CELLS+cell.x] = Tile.RUBBLE
		var parking: Rect2i = stop.bus
		for z in range(parking.position.y, parking.end.y):
			for x in range(parking.position.x, parking.end.x):
				_tiles[z*CELLS+x] = Tile.RUBBLE
	var ore := [Vector2i(14,4),Vector2i(4,16),Vector2i(18,9),Vector2i(34,3),Vector2i(43,10),Vector2i(6,33),Vector2i(22,39),Vector2i(38,28)]
	for center: Vector2i in ore:
		_ore_field(center)
	for center: Vector2i in [Vector2i(15,2),Vector2i(33,14),Vector2i(4,27),Vector2i(24,46)]:
		_patch(center,[Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN],Tile.CRATER)


func _ore_field(preferred: Vector2i) -> void:
	var shape := [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i(-1,1)]
	for radius in 4:
		for dy in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				if maxi(absi(dx),absi(dy)) != radius:
					continue
				var center := preferred + Vector2i(dx,dy)
				var fits := true
				for offset: Vector2i in shape:
					var cell := center+offset
					if kind_at(cell) != Tile.ASH or is_park(cell):
						fits = false
						break
				if fits:
					_patch(center,shape,Tile.LITHIUM)
					return

func _patch(center: Vector2i, offsets: Array, kind: int) -> void:
	for offset: Vector2i in offsets:
		var cell := center + offset
		if kind_at(cell) == Tile.ASH:
			_tiles[cell.y*CELLS+cell.x] = kind


func _place_apartments() -> void:
	# Hand-set street fronts, then fit smaller wings into the remaining parcels.
	var sites := [
		Rect2i(0,11,2,3),Rect2i(6,0,4,2),Rect2i(9,2,2,2),Rect2i(11,10,3,2),
		Rect2i(17,0,4,3),Rect2i(24,0,3,3),Rect2i(28,1,3,2),Rect2i(17,6,3,2),
		Rect2i(24,7,3,3),Rect2i(30,3,2,3),Rect2i(35,7,3,2),Rect2i(39,1,3,4),
		Rect2i(44,0,3,3),Rect2i(42,6,4,2),Rect2i(43,15,4,3),Rect2i(32,13,3,2),
		Rect2i(1,29,2,4),Rect2i(5,27,2,4),Rect2i(11,30,4,2),Rect2i(12,32,4,2),
		Rect2i(0,39,4,2),Rect2i(4,38,4,3),Rect2i(9,38,3,2),Rect2i(16,44,2,4),
		Rect2i(20,33,4,2),Rect2i(25,36,2,3),Rect2i(21,43,3,2),Rect2i(30,43,3,3),
		Rect2i(36,31,2,3),Rect2i(43,26,4,2),Rect2i(42,34,4,2),Rect2i(1,46,5,2)
	]
	for site: Rect2i in sites:
		_ruin(site.position,site.size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	# Leave shared courts, both construction zones and the park walks open.
	for i in 550:
		if ruins.size() >= 58:
			break
		var cell := Vector2i(rng.randi_range(0,45), rng.randi_range(0,45))
		if Rect2i(0,0,9,10).has_point(cell) or Rect2i(38,36,10,12).has_point(cell):
			continue
		var size_ := Vector2i(rng.randi_range(2,4),2)
		if i % 2 == 0:
			size_ = Vector2i(size_.y,size_.x)
		var site := Rect2i(cell,size_)
		var crowded := false
		for other in ruins:
			if other.grow(1).intersects(site):
				crowded = true
				break
		if not crowded:
			_ruin(cell,size_)


func _ruin(at: Vector2i, dimensions: Vector2i) -> void:
	var rect := Rect2i(at,dimensions)
	if rect.intersects(Rect2i(0,2,8,7)) or rect.intersects(Rect2i(38,36,10,12)):
		return
	for z in range(at.y,rect.end.y):
		for x in range(at.x,rect.end.x):
			var cell := Vector2i(x,z)
			if kind_at(cell) != Tile.ASH or is_park(cell):
				return
	ruins.append(rect)
	for z in range(at.y,rect.end.y):
		for x in range(at.x,rect.end.x):
			_tiles[z*CELLS+x] = Tile.RUBBLE

func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < CELLS and cell.y < CELLS


func ruin_at(cell: Vector2i) -> int:
	if not is_inside(cell):
		return -1
	for i in ruins.size():
		if not demolished_ruins.has(i) and ruins[i].has_point(cell):
			return i
	return -1


func ruin_center(ruin_idx: int) -> Vector3:
	var plot: Rect2i = ruins[ruin_idx]
	return cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * (STEP * 0.5)


func demolish_ruin(ruin_idx: int) -> Rect2i:
	if ruin_idx < 0 or ruin_idx >= ruins.size() or demolished_ruins.has(ruin_idx):
		return Rect2i()
	demolished_ruins[ruin_idx] = true
	ruin_hp.erase(ruin_idx)
	var rect: Rect2i = ruins[ruin_idx]
	for z in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var cell := Vector2i(x, z)
			_tiles[z * CELLS + x] = Tile.ASH
			_paths.set_point_solid(cell, false)
		_rebuild_row(z)
	ruin_demolished.emit(ruin_idx, rect)
	return rect


func damage_ruins_near(pos: Vector3, radius: float, amount: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	if amount <= 0.0:
		return hits
	for i in ruins.size():
		if demolished_ruins.has(i):
			continue
		var center := ruin_center(i)
		var ext := maxf(float(ruins[i].size.x), float(ruins[i].size.y)) * STEP * 0.5
		var dist := Vector2(pos.x - center.x, pos.z - center.z).length()
		if dist <= radius + ext:
			var cur := float(ruin_hp.get(i, RUIN_MAX_HP))
			var falloff := clampf(1.0 - maxf(0.0, dist - ext) / maxf(0.1, radius) * 0.45, 0.45, 1.0)
			cur -= amount * falloff
			if cur <= 0.0:
				var rect := demolish_ruin(i)
				hits.append({"idx": i, "rect": rect, "center": center, "hp": 0.0, "destroyed": true})
			else:
				ruin_hp[i] = cur
				hits.append({"idx": i, "rect": ruins[i], "center": center, "hp": cur, "destroyed": false})
	return hits


func bridge_near(pos: Vector3, radius: float = 7.0) -> int:
	for i in bridge_state.size():
		var st: Dictionary = bridge_state[i]
		if Vector3(st.center).distance_to(Vector3(pos.x, 0.0, pos.z)) <= radius:
			return i
	return -1


func damage_bridge(idx: int, amount: float) -> bool:
	if idx < 0 or idx >= bridge_state.size():
		return false
	var st: Dictionary = bridge_state[idx]
	if bool(st.broken):
		return false
	st.hp = maxf(0.0, float(st.hp) - amount)
	if float(st.hp) > 0.0:
		return false
	st.broken = true
	st.rebuild_cd = 45.0
	var rows := {}
	for c_v in bridge_cells[idx]:
		var c: Vector2i = c_v
		_tiles[c.y * CELLS + c.x] = Tile.WATER
		_paths.set_point_solid(c, true)
		rows[c.y] = true
	for rz: int in rows:
		_rebuild_row(rz)
	bridge_changed.emit(idx, true, Vector3(st.center))
	return true


func repair_bridge(idx: int) -> void:
	if idx < 0 or idx >= bridge_state.size():
		return
	var st: Dictionary = bridge_state[idx]
	if not bool(st.broken):
		st.hp = float(st.max_hp)
		return
	st.broken = false
	st.hp = float(st.max_hp)
	st.rebuild_cd = 0.0
	var rows := {}
	for c_v in bridge_cells[idx]:
		var c: Vector2i = c_v
		_tiles[c.y * CELLS + c.x] = Tile.ROAD
		_paths.set_point_solid(c, false)
		rows[c.y] = true
	for rz: int in rows:
		_rebuild_row(rz)
	bridge_changed.emit(idx, false, Vector3(st.center))


func advance_bridges(dt: float, units_dict: Dictionary) -> void:
	for i in bridge_state.size():
		var st: Dictionary = bridge_state[i]
		if not bool(st.broken):
			continue
		var rate := 1.0
		var bpos: Vector3 = st.center
		for u: Dictionary in units_dict.values():
			if str(u.kind) == "engineer" and Vector3(u.pos).distance_to(bpos) <= 9.0:
				rate = 5.0
				break
		st.rebuild_cd = maxf(0.0, float(st.rebuild_cd) - dt * rate)
		if float(st.rebuild_cd) <= 0.0:
			repair_bridge(i)


func kind_at(cell: Vector2i) -> int:
	if not is_inside(cell) or _tiles.is_empty():
		return -1
	return _tiles[cell.y*CELLS+cell.x]


func cell_center(cell: Vector2i) -> Vector3:
	return Vector3((cell.x+0.5)*STEP-HALF_WORLD,0,(cell.y+0.5)*STEP-HALF_WORLD)


func world_to_cell(p: Vector3) -> Vector2i:
	if not p.is_finite() or p.x < -HALF_WORLD or p.z < -HALF_WORLD or p.x >= HALF_WORLD or p.z >= HALF_WORLD:
		return INVALID_CELL
	return Vector2i(floori((p.x+HALF_WORLD)/STEP),floori((p.z+HALF_WORLD)/STEP))


func is_walkable(cell: Vector2i) -> bool:
	var kind := kind_at(cell)
	return (kind == Tile.ASH or kind == Tile.ROAD) and not _claimed_cells.has(cell)


func find_path(start_world: Vector3, goal_world: Vector3) -> PackedVector3Array:
	var start := world_to_cell(start_world)
	var goal := world_to_cell(goal_world)
	var points := PackedVector3Array()
	if not is_walkable(start) or not is_walkable(goal):
		return points
	for cell in _paths.get_id_path(start,goal):
		points.append(cell_center(cell))
	return points


func find_path_weighted(start_world: Vector3, goal_world: Vector3, crowded: Dictionary, penalty: float = 3.5) -> PackedVector3Array:
	var start := world_to_cell(start_world)
	var goal := world_to_cell(goal_world)
	var points := PackedVector3Array()
	if not is_walkable(start) or not is_walkable(goal):
		return points
	var touched: Array[Vector2i] = []
	for key: Variant in crowded.keys():
		var c: Vector2i = key
		if c == start or c == goal or not is_inside(c) or _paths.is_point_solid(c):
			continue
		var v: Variant = crowded[c]
		var w: float = float(v) if (v is float or v is int) else penalty
		_paths.set_point_weight_scale(c, w)
		touched.append(c)
	for cell in _paths.get_id_path(start, goal):
		points.append(cell_center(cell))
	for tc: Vector2i in touched:
		_paths.set_point_weight_scale(tc, 1.0)
	return points


func reserve_footprint(rect: Rect2i, owner_id: int) -> bool:
	if _lots.has(owner_id) or rect.size.x <= 0 or rect.size.y <= 0:
		return false
	if not is_inside(rect.position) or not is_inside(rect.end-Vector2i.ONE):
		return false
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if not is_walkable(Vector2i(x,z)) or bridge_at(Vector2i(x,z)):
				return false
	_lots[owner_id] = rect
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var cell := Vector2i(x,z)
			_claimed_cells[cell] = owner_id
			_paths.set_point_solid(cell)
		_rebuild_row(z)
	return true


func release_footprint(owner_id: int) -> bool:
	if not _lots.has(owner_id):
		return false
	var rect: Rect2i = _lots[owner_id]
	_lots.erase(owner_id)
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var cell := Vector2i(x,z)
			_claimed_cells.erase(cell)
			_paths.set_point_solid(cell,false)
		_rebuild_row(z)
	return true


func _rebuild_row(z: int) -> void:
	for shape: CollisionShape3D in _rows[z]:
		shape.free()
	_rows[z].clear()
	var x := 0
	while x < CELLS:
		if is_walkable(Vector2i(x,z)):
			x += 1
			continue
		var first := x
		while x < CELLS and not is_walkable(Vector2i(x,z)):
			x += 1
		var box := BoxShape3D.new()
		box.size = Vector3((x-first)*STEP,1.0,STEP)
		var collider := CollisionShape3D.new()
		collider.name = "Row_%02d_X%02d_to_%02d" % [z,first,x-1]
		collider.shape = box
		collider.position = Vector3((first+x)*0.5*STEP-HALF_WORLD,0.5,(z+0.5)*STEP-HALF_WORLD)
		_body.add_child(collider)
		_rows[z].append(collider)
