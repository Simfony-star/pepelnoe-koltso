extends RefCounted

const DIRS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const SPEED := 4.8
const MINE_RATE := 12.0
const UNLOAD_TIME := 1.2
const INVALID := Vector2i(-1,-1)
enum Travel { MOVING, ARRIVED, BLOCKED }

var economy: Node
var grid: Node


func setup(model: Node) -> void:
	economy = model
	grid = model.grid


func _docks(rect: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for x in range(rect.position.x,rect.end.x):
		result.append(Vector2i(x,rect.position.y-1))
		result.append(Vector2i(x,rect.end.y))
	for z in range(rect.position.y,rect.end.y):
		result.append(Vector2i(rect.position.x-1,z))
		result.append(Vector2i(rect.end.x,z))
	return result


func blocks_rect(rect: Rect2i) -> bool:
	for h: Dictionary in economy.harvesters.values():
		if rect.has_point(grid.world_to_cell(h.pos)):
			return true
		var leg: Vector2i = h.leg
		var waypoints: PackedVector3Array = h.path
		if h.index >= waypoints.size() or h.pos.is_equal_approx(grid.cell_center(leg)):
			continue
		var next: Vector2i = grid.world_to_cell(waypoints[h.index])
		# Protect both shoulders of a diagonal until the vehicle reaches its next center.
		if rect.has_point(leg) or rect.has_point(next) or rect.has_point(Vector2i(leg.x,next.y)) or rect.has_point(Vector2i(next.x,leg.y)):
			return true
	return false


func spawn(home: Dictionary, id: int) -> bool:
	var best_dock := best_open_dock(home.rect, int(home.team))
	if best_dock == INVALID:
		return false
	var h := {"id":id,"kind":"harvester","pos":grid.cell_center(best_dock),"yaw":0.0,"cargo":0.0,
		"capacity":economy.HARVESTER_CAPACITY,"job":"wait","home_id":home.id,"target_cell":INVALID,
		"dock_cell":INVALID,"goal":INVALID,"path":PackedVector3Array(),"index":0,"leg":best_dock,
		"retry":0.0,"stuck_time":0.0,"mine_fraction":0.0,"unload_time":0.0,"team":home.team,"faction":home.faction,
		"hp":230,"max_hp":230,"demolish_idx":-1,"demolish_progress":0.0}
	economy.harvesters[id] = h
	return true


func _open_map_anchor(team: int = 0) -> Vector2i:
	# Find a guaranteed walkable reference cell on the main open road / lithium network.
	for ore: Vector2i in economy.ore_left:
		if int(economy.ore_left.get(ore, 0)) <= 0:
			continue
		for offset: Vector2i in DIRS:
			var c := ore + offset
			if grid.is_inside(c) and grid.is_walkable(c):
				return c
	var center := Vector2i(grid.CELLS / 2, grid.CELLS / 2)
	for r in range(0, 12):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := center + Vector2i(dx, dz)
				if grid.is_inside(c) and grid.is_walkable(c):
					return c
	return INVALID


func best_open_dock(rect: Rect2i, team: int = 0, ignore_mobile: bool = false) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for c in _docks(rect):
		if not grid.is_inside(c) or not grid.is_walkable(c):
			continue
		if not ignore_mobile and economy.mobile_blocks(Rect2i(c, Vector2i.ONE)):
			continue
		if _can_exit(c, rect, team):
			candidates.append(c)
	if candidates.is_empty():
		return INVALID
	var anchor := _open_map_anchor(team)
	if anchor != INVALID:
		candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.distance_squared_to(anchor) < b.distance_squared_to(anchor))
	return candidates[0]


func _can_exit(dock: Vector2i, refinery: Rect2i, team: int = 0) -> bool:
	# Verify real map connectivity (not just 1 tile outside refinery.grow(1)),
	# so harvesters/units never spawn inside a sealed corner pocket between buildings and map borders.
	if not grid.is_inside(dock) or not grid.is_walkable(dock):
		return false
	var anchor := _open_map_anchor(team)
	if anchor != INVALID:
		var path: PackedVector3Array = grid.find_path(grid.cell_center(dock), grid.cell_center(anchor))
		if not path.is_empty():
			return true
		return false
	var apron := refinery.grow(1)
	var seen := {dock:true}
	var visit: Array[Vector2i] = [dock]
	var index := 0
	while index < visit.size():
		var current := visit[index]
		index += 1
		for offset: Vector2i in DIRS:
			var next := current+offset
			if seen.has(next) or not grid.is_walkable(next):
				continue
			if not apron.has_point(next):
				return true
			seen[next] = true
			visit.append(next)
	return false


func advance(dt: float) -> void:
	for h: Dictionary in economy.harvesters.values():
		match h.job:
			"wait":
				h.retry -= dt
				if h.retry <= 0.0:
					_plan(h)
			"to_ore","to_refinery","to_demolish":
				if h.job == "to_demolish" and (int(h.demolish_idx) < 0 or grid.demolished_ruins.has(int(h.demolish_idx))):
					_wait(h)
					continue
				var status := _travel(h,dt)
				if status == Travel.BLOCKED:
					_wait(h)
				elif status == Travel.ARRIVED:
					if h.job == "to_ore":
						h.job = "mine"
					elif h.job == "to_demolish":
						h.job = "demolish"
						h.demolish_progress = 0.0
					else:
						h.job = "unload"
						h.unload_time = 0.0
			"mine":
				_mine(h,dt)
			"demolish":
				_demolish(h,dt)
			"unload":
				_unload(h,dt)


func _wait(h: Dictionary, delay := 0.0) -> void:
	h.job = "wait"
	h.retry = delay
	h.path = PackedVector3Array()
	h.index = 0
	h.goal = INVALID
	h.dock_cell = INVALID
	h.target_cell = INVALID
	h.demolish_idx = -1
	h.demolish_progress = 0.0


func command_demolish(harvester_id: int, ruin_idx: int) -> bool:
	var h: Dictionary = economy.harvesters.get(harvester_id, {})
	if h.is_empty() or ruin_idx < 0 or ruin_idx >= grid.ruins.size() or grid.demolished_ruins.has(ruin_idx):
		return false
	var rect: Rect2i = grid.ruins[ruin_idx]
	var endpoints := {}
	for c: Vector2i in _docks(rect):
		if grid.is_inside(c) and grid.is_walkable(c):
			endpoints[c] = c
	if endpoints.is_empty():
		return false
	var route := _shortest(h.pos, endpoints)
	if route.is_empty():
		return false
	var goal: Vector2i = grid.world_to_cell(route[-1])
	h.path = route
	h.index = 1
	h.leg = grid.world_to_cell(h.pos)
	h.goal = goal
	h.dock_cell = INVALID
	h.target_cell = INVALID
	h.demolish_idx = ruin_idx
	h.demolish_progress = 0.0
	h.job = "to_demolish"
	return true


func command_mine(harvester_id: int, ore_cell: Vector2i) -> bool:
	var h: Dictionary = economy.harvesters.get(harvester_id, {})
	if h.is_empty() or int(economy.ore_left.get(ore_cell, 0)) <= 0:
		return false
	var endpoints := {}
	for offset: Vector2i in DIRS:
		var c := ore_cell + offset
		if grid.is_inside(c) and grid.is_walkable(c):
			endpoints[c] = ore_cell
	if endpoints.is_empty():
		return false
	var route := _shortest(h.pos, endpoints)
	if route.is_empty():
		return false
	var goal: Vector2i = grid.world_to_cell(route[-1])
	h.path = route
	h.index = 1
	h.leg = grid.world_to_cell(h.pos)
	h.goal = goal
	h.dock_cell = INVALID
	h.target_cell = ore_cell
	h.demolish_idx = -1
	h.demolish_progress = 0.0
	h.job = "to_ore"
	return true


func _demolish(h: Dictionary, dt: float) -> void:
	var idx: int = int(h.get("demolish_idx", -1))
	if idx < 0 or idx >= grid.ruins.size() or grid.demolished_ruins.has(idx):
		_wait(h)
		return
	var rect: Rect2i = grid.ruins[idx]
	var center: Vector3 = grid.ruin_center(idx)
	var look := center - Vector3(h.pos)
	if look.length_squared() > 0.001:
		h.yaw = lerp_angle(float(h.yaw), atan2(look.x, look.z), clampf(dt * 8.0, 0.0, 1.0))
	var duration := 4.2 + float(rect.get_area()) * 0.45
	var delta_p: float = dt * float(economy.rate_for(int(h.team))) / duration
	h.demolish_progress = minf(1.0, float(h.demolish_progress) + delta_p)
	# Collect construction scrap into the harvester cargo bay as it tears down the ruin
	var scrap_total := minf(float(h.capacity), 38.0 + float(rect.get_area()) * 6.5)
	h.cargo = minf(float(h.capacity), float(h.cargo) + scrap_total * delta_p)
	if float(h.demolish_progress) >= 1.0 - 0.000001:
		var cleared: Rect2i = grid.demolish_ruin(idx)
		if cleared.has_area():
			economy.navigation_revision += 1
			economy.ruin_cleared.emit(idx, cleared, center, int(h.team))
			economy._notify_team(int(h.team), "Постройка снесена · площадка открыта, собран лом")
		_wait(h)


func _mine(h: Dictionary, dt: float) -> void:
	var cell: Vector2i = h.target_cell
	var available := int(economy.ore_left.get(cell,0))
	if h.team==0 and grid.world_to_cell(h.pos).distance_squared_to(cell)==1:
		economy.ore_reports[cell] = available
	if available <= 0 or grid.world_to_cell(h.pos).distance_squared_to(cell) != 1:
		_wait(h)
		return
	h.mine_fraction += dt * MINE_RATE
	var mined := mini(mini(floori(h.mine_fraction + 0.000001),available),roundi(h.capacity - h.cargo))
	h.mine_fraction = maxf(0.0,h.mine_fraction - mined)
	h.cargo += mined
	economy.ore_left[cell] = available-mined
	if h.team==0: economy.ore_reports[cell] = available-mined
	if h.cargo >= h.capacity or mined == available:
		h.mine_fraction = 0.0
		_wait(h)


func _unload(h: Dictionary, dt: float) -> void:
	var home: Dictionary = economy.buildings.get(h.home_id,{})
	var dock: Vector2i = grid.world_to_cell(h.pos)
	if home.is_empty() or home.team != h.team or not home.ready or dock != h.dock_cell or not (dock in _docks(home.rect)):
		_wait(h)
		return
	h.unload_time += dt * economy.rate_for(h.team)
	if h.unload_time + 0.000001 < UNLOAD_TIME:
		return
	var delivered := roundi(h.cargo)
	economy.deliver(h.team,delivered,h.pos)
	h.cargo = 0.0
	_wait(h)


func _plan(h: Dictionary) -> void:
	var endpoints: Dictionary = {}
	var returning: bool = h.cargo > 0.0
	var home: Dictionary = economy.buildings.get(h.home_id,{})
	if home.is_empty() or home.team != h.team:
		home = {}
		for b: Dictionary in economy.buildings.values():
			if b.team == h.team and b.kind == "refinery" and b.ready:
				home = b
				h.home_id = b.id
				break
		if home.is_empty():
			_wait(h,1.0)
			return
	if returning:
		if not home.is_empty() and home.ready:
			for c in _docks(home.rect):
				if grid.is_walkable(c):
					endpoints[c] = c
	else:
		for ore: Vector2i in economy.ore_left:
			if not economy.may_dispatch_to(h.team,ore):
				continue
			for offset: Vector2i in DIRS:
				var c := ore + offset
				if grid.is_walkable(c):
					endpoints[c] = ore
	# Each vehicle gets its own loading bay or mining position while alternatives exist.
	var preferred := endpoints.duplicate()
	for other: Dictionary in economy.harvesters.values():
		if other.id != h.id and other.job != "wait":
			preferred.erase(other.goal)
	var route := _shortest(h.pos,preferred)
	if route.is_empty() and preferred.size() < endpoints.size():
		route = _shortest(h.pos,endpoints)
	if route.is_empty():
		var st_t: float = float(h.get("stuck_time", 0.0)) + 0.9
		h["stuck_time"] = st_t
		if st_t >= 1.8 and not home.is_empty() and home.ready:
			var escape := best_open_dock(home.rect, int(h.team), false)
			if escape == INVALID:
				escape = best_open_dock(home.rect, int(h.team), true)
			if escape != INVALID and escape != grid.world_to_cell(h.pos):
				h.pos = grid.cell_center(escape)
				h.leg = escape
				h["stuck_time"] = 0.0
				economy._notify_team(int(h.team), "Харвестер переведён на свободный выезд переработчика")
				_wait(h, 0.05)
				return
		_wait(h,0.9 + 0.05*float(int(h.id)%4))
		return
	h["stuck_time"] = 0.0
	var goal: Vector2i = grid.world_to_cell(route[-1])
	h.path = route
	h.index = 1
	h.leg = grid.world_to_cell(h.pos)
	h.goal = goal
	h.job = "to_refinery" if returning else "to_ore"
	if returning:
		h.dock_cell = goal
	else:
		h.target_cell = endpoints[goal]


func _shortest(at: Vector3, endpoints: Dictionary) -> PackedVector3Array:
	var cells := endpoints.keys()
	var start: Vector2i = grid.world_to_cell(at)
	cells.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
		return start.distance_squared_to(a) < start.distance_squared_to(b))
	var best := INF
	var selected := PackedVector3Array()
	for c: Vector2i in cells:
		var point: Vector3 = grid.cell_center(c)
		if at.distance_squared_to(point) >= best*best:
			break
		var path: PackedVector3Array = grid.find_path(at,point)
		if path.is_empty():
			continue
		var distance := 0.0
		for i in range(1,path.size()):
			distance += path[i-1].distance_to(path[i])
		if distance < best:
			best = distance
			selected = path
	return selected


func _leg_open(start: Vector2i, next: Vector2i) -> bool:
	return grid.is_walkable(next) and grid.is_walkable(Vector2i(start.x,next.y)) and grid.is_walkable(Vector2i(next.x,start.y))


func _travel(h: Dictionary, dt: float) -> int:
	var on_slab: bool = economy.slabs.has(h.leg)
	var upg_mult: float = float(economy.speed_mult(int(h.team)))
	var budget := SPEED * upg_mult * (1.18 if on_slab else 1.0) * dt
	var points: PackedVector3Array = h.path
	while budget > 0.0 and h.index < points.size():
		var waypoint := points[int(h.index)]
		var next: Vector2i = grid.world_to_cell(waypoint)
		if not _leg_open(h.leg,next):
			return Travel.BLOCKED
		var offset: Vector3 = waypoint - h.pos
		var distance := offset.length()
		if distance > 0.00001:
			h.yaw = atan2(offset.x,offset.z)
			var step := minf(budget,distance)
			h.pos += offset * step/distance
			budget -= step
		if h.pos.distance_squared_to(waypoint) <= 0.0000001:
			h.pos = waypoint
			h.leg = next
			h.index += 1
	return Travel.ARRIVED if h.index >= points.size() else Travel.MOVING
