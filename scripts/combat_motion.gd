extends RefCounted

var grid: Node
var units: Dictionary
var slabs: Dictionary = {}
var _harvesters: Dictionary = {}

func setup(map: Node, actors: Dictionary, slab_map: Dictionary = {}) -> void:
	grid = map
	units = actors
	slabs = slab_map

static func radius(kind: String) -> float:
	if kind == "rkn_boss":
		return 1.65
	if kind in ["eva_mech", "mammoth_zhek"]:
		return 1.18
	if kind in ["buggy", "neuro", "apc", "craft", "carrier", "howitzer", "harvester"]:
		return 0.92
	if kind == "scout":
		return 0.60
	return 0.54

const HASH_CELL := 4.0
var _hash: Dictionary = {}
var _hash_ok := false


func _hkey(cx: int, cz: int) -> int:
	return (cx + 512) * 2048 + (cz + 512)


func rebuild_hash() -> void:
	_hash.clear()
	for u: Dictionary in units.values():
		var p: Vector3 = u.pos
		var k := _hkey(floori(p.x / HASH_CELL), floori(p.z / HASH_CELL))
		if _hash.has(k):
			(_hash[k] as Array).append(u)
		else:
			_hash[k] = [u]
	_hash_ok = true


func _near_other(u: Dictionary, point: Vector3, max_dist_sq: float) -> bool:
	if not _hash_ok:
		rebuild_hash()
	var cx := floori(point.x / HASH_CELL)
	var cz := floori(point.z / HASH_CELL)
	var uid := int(u.id)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var bucket: Array = _hash.get(_hkey(cx + dx, cz + dz), [])
			for other: Dictionary in bucket:
				if int(other.id) != uid:
					var ddx: float = float(other.pos.x) - point.x
					var ddz: float = float(other.pos.z) - point.z
					if ddx * ddx + ddz * ddz < max_dist_sq:
						return true
	for hv: Dictionary in _harvesters.values():
		var hd := Vector3(hv.pos) - point
		hd.y = 0.0
		if hd.length_squared() < max_dist_sq:
			return true
	return false

static func _turn_toward(cur: float, target: float, max_step: float) -> float:
	var diff: float = angle_difference(cur, target)
	return cur + clampf(diff, -max_step, max_step)

func _can_stand(pos: Vector3, r: float) -> bool:
	if not grid.is_walkable(grid.world_to_cell(pos)):
		return false
	var probe := r * 0.48
	for off: Vector3 in [Vector3(probe, 0.0, 0.0), Vector3(-probe, 0.0, 0.0), Vector3(0.0, 0.0, probe), Vector3(0.0, 0.0, -probe)]:
		if not grid.is_walkable(grid.world_to_cell(pos + off)):
			return false
	return true

func resolve_overlaps(dt: float, harvesters: Dictionary) -> void:
	_harvesters = harvesters
	var ulist := units.values()
	var n_units := ulist.size()
	if n_units == 0:
		return
	var max_step := 7.0 * dt
	var radii := PackedFloat32Array()
	radii.resize(n_units)
	for ri in n_units:
		radii[ri] = radius(str((ulist[ri] as Dictionary).kind))
	for _iter in 3:
		var buckets: Dictionary = {}
		for bi in n_units:
			var bp: Vector3 = (ulist[bi] as Dictionary).pos
			var bk := _hkey(floori(bp.x / HASH_CELL), floori(bp.z / HASH_CELL))
			if buckets.has(bk):
				(buckets[bk] as PackedInt32Array).append(bi)
			else:
				buckets[bk] = PackedInt32Array([bi])
		for i in n_units:
			var a: Dictionary = ulist[i]
			var ra: float = radii[i]
			var apos: Vector3 = a.pos
			var acx := floori(apos.x / HASH_CELL)
			var acz := floori(apos.z / HASH_CELL)
			var cand := PackedInt32Array()
			for ox in range(-1, 2):
				for oz in range(-1, 2):
					var bkt: Variant = buckets.get(_hkey(acx + ox, acz + oz))
					if bkt != null:
						for jj in (bkt as PackedInt32Array):
							if jj > i:
								cand.append(jj)
			cand.sort()
			for j in cand:
				var b: Dictionary = ulist[j]
				var rb: float = radii[j]
				var dx: float = float(a.pos.x) - float(b.pos.x)
				var dz: float = float(a.pos.z) - float(b.pos.z)
				var min_d := ra + rb
				var d2 := dx * dx + dz * dz
				if d2 >= min_d * min_d:
					continue
				var nx := 0.0
				var nz := 0.0
				var dist := sqrt(d2)
				if d2 < 0.0001:
					var ang := fmod((float(a.id) * 1.618 + float(b.id) * 2.399), 1.0) * TAU
					nx = cos(ang)
					nz = sin(ang)
					dist = 0.0
				else:
					nx = dx / dist
					nz = dz / dist
				var overlap := min_d - dist
				var push := minf(overlap * 0.78, max_step)
				var a_moving := int(a.index) < (a.path as PackedVector3Array).size()
				var b_moving := int(b.index) < (b.path as PackedVector3Array).size()
				var wa := 0.35 if (a_moving and not b_moving) else (0.65 if (not a_moving and b_moving) else 0.5)
				var wb := 1.0 - wa
				var dir_v := Vector3(nx, 0.0, nz)
				var rad_a: Vector3 = Vector3(a.pos) + dir_v * (push * wa)
				var rad_b: Vector3 = Vector3(b.pos) - dir_v * (push * wb)
				var cand_a: Vector3 = rad_a
				var cand_b: Vector3 = rad_b
				if a_moving and b_moving and overlap > 0.08:
					var side_v := Vector3(-nz, 0.0, nx) * (push * 0.30)
					var side_a: Vector3 = rad_a + side_v * wa
					var side_b: Vector3 = rad_b - side_v * wb
					if _can_stand(side_a, ra):
						cand_a = side_a
					if _can_stand(side_b, rb):
						cand_b = side_b
				var ok_a := _can_stand(cand_a, ra)
				var ok_b := _can_stand(cand_b, rb)
				if ok_a and ok_b:
					a.pos = cand_a
					b.pos = cand_b
				elif ok_a:
					var full_a: Vector3 = Vector3(a.pos) + dir_v * push
					a.pos = full_a if _can_stand(full_a, ra) else cand_a
				elif ok_b:
					var full_b: Vector3 = Vector3(b.pos) - dir_v * push
					b.pos = full_b if _can_stand(full_b, rb) else cand_b
				a.leg = grid.world_to_cell(Vector3(a.pos))
				b.leg = grid.world_to_cell(Vector3(b.pos))
		var h_step := 7.2 * dt
		for a: Dictionary in ulist:
			var ra := radius(str(a.kind))
			var min_h := ra + 0.96
			for h: Dictionary in harvesters.values():
				var dx: float = float(a.pos.x) - float(h.pos.x)
				var dz: float = float(a.pos.z) - float(h.pos.z)
				var d2 := dx * dx + dz * dz
				if d2 >= min_h * min_h:
					continue
				var dist := sqrt(d2)
				var nx := 0.0
				var nz := 0.0
				if d2 < 0.0001:
					var ang := fmod(float(a.id) * 1.618, 1.0) * TAU
					nx = cos(ang)
					nz = sin(ang)
					dist = 0.0
				else:
					nx = dx / dist
					nz = dz / dist
				var push := minf((min_h - dist) * 0.72, h_step)
				var cand: Vector3 = Vector3(a.pos) + Vector3(nx, 0.0, nz) * push
				if _can_stand(cand, ra):
					a.pos = cand
					a.leg = grid.world_to_cell(cand)

func mid_leg(u: Dictionary) -> bool:
	return int(u.index) < (u.path as PackedVector3Array).size()

func blocks(rect: Rect2i) -> bool:
	for u: Dictionary in units.values():
		var cur: Vector2i = grid.world_to_cell(Vector3(u.pos))
		if rect.has_point(cur):
			return true
		if mid_leg(u):
			var b: Vector2i = grid.world_to_cell(u.path[int(u.index)])
			if rect.has_point(b) or rect.has_point(Vector2i(cur.x, b.y)) or rect.has_point(Vector2i(b.x, cur.y)):
				return true
	return false

func plan(u: Dictionary, goal: Vector2i) -> bool:
	if not grid.is_walkable(goal):
		return false
	var cur_cell: Vector2i = grid.world_to_cell(Vector3(u.pos))
	var start: Vector3 = grid.cell_center(cur_cell)
	var path: PackedVector3Array = grid.find_path(start, grid.cell_center(goal))
	if path.is_empty():
		return false
	u.path = path
	u.index = 1 if path.size() > 1 else 0
	u.leg = cur_cell
	u.walk_goal = goal
	u["stall_t"] = 0.0
	return true

func stop(u: Dictionary) -> void:
	u.path = PackedVector3Array()
	u.index = 0
	u.leg = grid.world_to_cell(Vector3(u.pos))
	u.walk_goal = Vector2i(-1, -1)
	u["stall_t"] = 0.0

# 1 is arrival, 0 is in motion and -1 asks the caller to reroute.
func walk(u: Dictionary, speed: float, dt: float) -> int:
	var ra: float = radius(str(u.kind))
	var prev_pos: Vector3 = Vector3(u.pos)
	var status: int = _walk_inner(u, speed, dt)
	var moved: Vector3 = Vector3(u.pos) - prev_pos
	moved.y = 0.0
	if moved.length_squared() > 0.0004:
		var turn_rate: float = 5.2 if ra >= 0.85 else 11.5
		u.yaw = _turn_toward(float(u.yaw), atan2(moved.x, moved.z), turn_rate * dt)
		u["stall_t"] = 0.0
	elif status == 0:
		u["stall_t"] = float(u.get("stall_t", 0.0)) + dt
		var path: PackedVector3Array = u.path
		if path.size() > 0 and int(u.index) == path.size() - 1:
			var last_d: float = Vector3(u.pos).distance_to(path[path.size() - 1])
			if last_d <= maxf(2.6, ra * 2.9) and float(u["stall_t"]) >= 0.45:
				u.leg = grid.world_to_cell(Vector3(u.pos))
				u.index = path.size()
				u["stall_t"] = 0.0
				return 1
	if status == 0:
		# Queue jam: no net progress for a while while pressed against neighbours.
		var here: Vector3 = Vector3(u.pos)
		var ref: Vector3 = u.get("jam_ref", Vector3(INF, 0.0, INF))
		if not ref.is_finite() or here.distance_to(ref) > 0.3:
			u["jam_ref"] = here
			u["jam_t"] = 0.0
		else:
			u["jam_t"] = float(u.get("jam_t", 0.0)) + dt
			var attacking_approach := str(u.get("order", "")) == "target" or str(u.get("job", "")) == "attack"
			var jam_limit := 1.1 if attacking_approach else 0.9
			if float(u["jam_t"]) >= jam_limit and _near_other(u, here, (ra * 2.4) * (ra * 2.4)):
				u["jam_t"] = 0.0
				u["jam_ref"] = Vector3(INF, 0.0, INF)
				if attacking_approach:
					stop(u)
					return -1
				u.leg = grid.world_to_cell(here)
				u.index = (u.path as PackedVector3Array).size()
				return 1
	return status

func _walk_inner(u: Dictionary, speed: float, dt: float) -> int:
	var ra: float = radius(str(u.kind))
	var cur_cell: Vector2i = grid.world_to_cell(Vector3(u.pos))
	var on_slab: bool = slabs.has(cur_cell)
	var budget := speed * (1.18 if on_slab else 1.0) * dt
	var path: PackedVector3Array = u.path
	while budget > 0.0 and int(u.index) < path.size():
		var idx: int = int(u.index)
		var is_last: bool = idx == path.size() - 1
		var point: Vector3 = path[idx]
		var cell: Vector2i = grid.world_to_cell(point)
		cur_cell = grid.world_to_cell(Vector3(u.pos))
		if not grid.is_walkable(cell):
			stop(u)
			return -1
		if absi(cell.x - cur_cell.x) == 1 and absi(cell.y - cur_cell.y) == 1:
			if not grid.is_walkable(Vector2i(cur_cell.x, cell.y)) or not grid.is_walkable(Vector2i(cell.x, cur_cell.y)):
				stop(u)
				return -1
		var delta: Vector3 = point - Vector3(u.pos)
		delta.y = 0.0
		var length: float = delta.length()
		var pass_r: float = 0.0
		if not is_last:
			var crowd_check_sq: float = maxf(1.5625, (ra * 1.9) * (ra * 1.9))
			pass_r = maxf(1.08, ra * 1.45) if _near_other(u, point, crowd_check_sq) else maxf(0.72, ra * 0.95)
			if length <= pass_r:
				u.leg = cell
				u.index = idx + 1
				continue
		else:
			var last_crowd_r: float = maxf(0.90, ra * 2.25)
			var last_crowd_sq: float = maxf(1.96, (ra * 2.35) * (ra * 2.35))
			if length <= 0.16 or (length <= last_crowd_r and _near_other(u, point, last_crowd_sq)):
				u.leg = cur_cell
				u.index = path.size()
				return 1
		var step := minf(budget, length)
		if step > 0.0 and length > 0.00001:
			var move_v := delta * (step / length)
			var next_pos: Vector3 = Vector3(u.pos) + move_v
			if grid.is_walkable(grid.world_to_cell(next_pos)):
				u.pos = next_pos
			else:
				var slide_x: Vector3 = Vector3(u.pos) + Vector3(move_v.x, 0.0, 0.0)
				var slide_z: Vector3 = Vector3(u.pos) + Vector3(0.0, 0.0, move_v.z)
				if absf(move_v.x) > 0.0001 and grid.is_walkable(grid.world_to_cell(slide_x)):
					u.pos = slide_x
				elif absf(move_v.z) > 0.0001 and grid.is_walkable(grid.world_to_cell(slide_z)):
					u.pos = slide_z
				else:
					var recenter: Vector3 = Vector3(grid.cell_center(cur_cell)) - Vector3(u.pos)
					recenter.y = 0.0
					var rlen: float = recenter.length()
					if rlen > 0.001:
						u.pos = Vector3(u.pos) + recenter * minf(1.0, step / rlen)
			u.leg = grid.world_to_cell(Vector3(u.pos))
			budget -= step
		var rem_v := point - Vector3(u.pos)
		rem_v.y = 0.0
		var rem: float = rem_v.length()
		if not is_last:
			if rem <= pass_r:
				u.leg = cell
				u.index = idx + 1
		else:
			var rem_crowd_r: float = maxf(0.90, ra * 2.25)
			var rem_crowd_sq: float = maxf(1.96, (ra * 2.35) * (ra * 2.35))
			if rem <= 0.16 or (rem <= rem_crowd_r and _near_other(u, point, rem_crowd_sq)):
				u.leg = grid.world_to_cell(Vector3(u.pos))
				u.index = path.size()
				return 1
	return 1 if int(u.index) >= path.size() else 0

func target_position(t: Dictionary) -> Vector3:
	if t.has("pos"):
		return t.pos
	var rect: Rect2i = t.rect
	var corner: Vector3 = grid.cell_center(rect.position)
	return corner + Vector3(rect.size.x-1,0,rect.size.y-1)*float(grid.STEP)*0.5

func separation(p: Vector3,t: Dictionary) -> float:
	var delta := p-target_position(t)
	if t.has("rect"):
		var rect: Rect2i = t.rect
		delta.x = maxf(0,absf(delta.x)-rect.size.x*grid.STEP*0.5)
		delta.z = maxf(0,absf(delta.z)-rect.size.y*grid.STEP*0.5)
	return Vector2(delta.x,delta.z).length()

func clear_shot(p: Vector3,t: Dictionary, shooter_rect := Rect2i()) -> bool:
	if separation(p, t) <= 3.6:
		return true
	var end := target_position(t)
	var from: Vector2i = grid.world_to_cell(p)
	var to: Vector2i = grid.world_to_cell(end)
	var footprint: Rect2i = t.get("rect",Rect2i())
	var steps := ceili(p.distance_to(end)/0.70)
	for i in range(1,steps):
		var c: Vector2i = grid.world_to_cell(p.lerp(end,float(i)/steps))
		if c == from or c == to or footprint.has_point(c) or shooter_rect.has_point(c):
			continue
		var kind: int = grid.kind_at(c)
		if kind == grid.Tile.RUBBLE or (kind in [grid.Tile.ROAD,grid.Tile.ASH] and not grid.is_walkable(c)):
			return false
	return true

func approach(u: Dictionary,t: Dictionary, reach: float) -> bool:
	var target_pos := target_position(t)
	var center: Vector2i = grid.world_to_cell(target_pos)
	var footprint: Rect2i = t.get("rect",Rect2i(center,Vector2i.ONE))
	var bounds := footprint.grow(ceili(reach/grid.STEP)+1).intersection(Rect2i(0,0,grid.CELLS,grid.CELLS))
	var occupied_now: Dictionary = {}
	var reserved_goals: Dictionary = {}
	for other: Dictionary in units.values():
		if int(other.id) != int(u.id):
			occupied_now[grid.world_to_cell(other.pos)] = true
			reserved_goals[other.walk_goal] = true
	var start: Vector2i = grid.world_to_cell(u.pos)
	var sort_near_start := func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(start) < b.distance_squared_to(start)
	var pass1: Array[Vector2i] = []
	var pass2: Array[Vector2i] = []
	var pass_crowded: Array[Vector2i] = []
	for z in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var c := Vector2i(x, z)
			if not grid.is_walkable(c):
				continue
			if separation(grid.cell_center(c), t) <= reach:
				if occupied_now.has(c):
					pass_crowded.append(c)
				elif not reserved_goals.has(c):
					pass1.append(c)
				else:
					pass2.append(c)
	pass1.sort_custom(sort_near_start)
	pass2.sort_custom(sort_near_start)
	pass_crowded.sort_custom(sort_near_start)
	for list_idx in 3:
		var cand_list: Array[Vector2i] = pass1 if list_idx == 0 else (pass2 if list_idx == 1 else pass_crowded)
		var tried_los := 0
		var tried_astar := 0
		for c in cand_list:
			tried_los += 1
			if tried_los > 64:
				break
			if not clear_shot(grid.cell_center(c), t):
				continue
			tried_astar += 1
			if plan(u, c):
				return true
			if tried_astar >= 12:
				break
	# Crowded melee fallback: rush to the closest walkable cell around the target (unoccupied first, then occupied).
	var outer_reach: float = reach + float(grid.STEP) * 1.4
	var outer_bounds := footprint.grow(ceili(outer_reach / float(grid.STEP)) + 1).intersection(Rect2i(0, 0, grid.CELLS, grid.CELLS))
	var pass3: Array[Vector2i] = []
	var pass3_occ: Array[Vector2i] = []
	for z in range(outer_bounds.position.y, outer_bounds.end.y):
		for x in range(outer_bounds.position.x, outer_bounds.end.x):
			var c := Vector2i(x, z)
			if not grid.is_walkable(c):
				continue
			if separation(grid.cell_center(c), t) <= outer_reach:
				if occupied_now.has(c):
					pass3_occ.append(c)
				else:
					pass3.append(c)
	var sort_outer := func(a: Vector2i, b: Vector2i) -> bool:
		var sa := separation(grid.cell_center(a), t)
		var sb := separation(grid.cell_center(b), t)
		if absf(sa - sb) > 0.15:
			return sa < sb
		return a.distance_squared_to(start) < b.distance_squared_to(start)
	pass3.sort_custom(sort_outer)
	pass3_occ.sort_custom(sort_outer)
	for occ_idx in 2:
		var plist: Array[Vector2i] = pass3 if occ_idx == 0 else pass3_occ
		var tried3 := 0
		for c in plist:
			tried3 += 1
			if tried3 > 10:
				break
			if plan(u, c):
				return true
	return false
