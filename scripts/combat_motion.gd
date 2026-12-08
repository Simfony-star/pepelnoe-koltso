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
	if kind in ["eva_mech", "mammoth_zhek", "gendo_mech"]:
		return 1.24 if kind == "gendo_mech" else 1.18
	if kind in ["buggy", "neuro", "apc", "craft", "carrier", "howitzer", "harvester", "rkn_firewall", "rkn_obelisk"]:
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

func _can_stand_margin(pos: Vector3, probe: float) -> bool:
	if not grid.is_walkable(grid.world_to_cell(pos)):
		return false
	for off: Vector3 in [Vector3(probe, 0.0, 0.0), Vector3(-probe, 0.0, 0.0), Vector3(0.0, 0.0, probe), Vector3(0.0, 0.0, -probe)]:
		if not grid.is_walkable(grid.world_to_cell(pos + off)):
			return false
	return true


func _can_stand(pos: Vector3, r: float) -> bool:
	return _can_stand_margin(pos, r * 0.48)


func _resolve_pos(from: Vector3, target: Vector3, r: float) -> Vector3:
	if _can_stand(target, r):
		return target
	var sx := Vector3(target.x, from.y, from.z)
	var sz := Vector3(from.x, from.y, target.z)
	var ok_sx := _can_stand(sx, r)
	var ok_sz := _can_stand(sz, r)
	if ok_sx and ok_sz:
		return sx if sx.distance_squared_to(from) >= sz.distance_squared_to(from) else sz
	if ok_sx:
		return sx
	if ok_sz:
		return sz
	var loose := r * 0.22
	if _can_stand_margin(target, loose):
		return target
	if _can_stand_margin(sx, loose):
		return sx
	if _can_stand_margin(sz, loose):
		return sz
	return from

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
				var a_moving := int(a.index) < (a.path as PackedVector3Array).size()
				var b_moving := int(b.index) < (b.path as PackedVector3Array).size()
				var same_team := int(a.team) == int(b.team)
				var push := minf(overlap * 0.62, 5.2 * dt) if (same_team and a_moving and b_moving) else minf(overlap * 0.78, max_step)
				var wa := 0.26 if (same_team and a_moving and not b_moving) else (0.35 if (a_moving and not b_moving) else (0.74 if (same_team and not a_moving and b_moving) else (0.65 if (not a_moving and b_moving) else 0.5)))
				var wb := 1.0 - wa
				var dir_v := Vector3(nx, 0.0, nz)
				var rad_a: Vector3 = Vector3(a.pos) + dir_v * (push * wa)
				var rad_b: Vector3 = Vector3(b.pos) - dir_v * (push * wb)
				var cand_a: Vector3 = rad_a
				var cand_b: Vector3 = rad_b
				var side_v := Vector3.ZERO
				if (a_moving or b_moving) and overlap > 0.04:
					var perp := Vector3(-nz, 0.0, nx)
					var side_sign := 1.0 if ((int(a.id) + int(b.id)) % 2 == 0) else -1.0
					if a_moving and not _can_stand(rad_a + perp * (side_sign * push * 0.55), ra) and _can_stand(rad_a - perp * (side_sign * push * 0.55), ra):
						side_sign = -side_sign
					side_v = perp * (side_sign * push * 0.55)
					cand_a = rad_a + side_v * (1.0 if a_moving else 0.65)
					cand_b = rad_b - side_v * (1.0 if b_moving else 0.65)
				var cur_a := Vector3(a.pos)
				var cur_b := Vector3(b.pos)
				var res_a: Vector3 = _resolve_pos(cur_a, cand_a, ra)
				var res_b: Vector3 = _resolve_pos(cur_b, cand_b, rb)
				var moved_a := res_a.distance_squared_to(cur_a) > 0.00001
				var moved_b := res_b.distance_squared_to(cur_b) > 0.00001
				if not moved_a and moved_b:
					res_b = _resolve_pos(cur_b, cur_b - dir_v * push - side_v * 0.5, rb)
				elif not moved_b and moved_a:
					res_a = _resolve_pos(cur_a, cur_a + dir_v * push + side_v * 0.5, ra)
				a.pos = res_a
				b.pos = res_b
				a.leg = grid.world_to_cell(res_a)
				b.leg = grid.world_to_cell(res_b)
		var h_step := 7.2 * dt
		for a: Dictionary in ulist:
			var ra := radius(str(a.kind))
			var wall_probe := ra * 0.44
			var wall_nudge := Vector3.ZERO
			var apos_n: Vector3 = Vector3(a.pos)
			for off_dir: Vector3 in [Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0)]:
				if not grid.is_walkable(grid.world_to_cell(apos_n + off_dir * wall_probe)):
					wall_nudge -= off_dir
			if wall_nudge.length_squared() > 0.01:
				var wcand := apos_n + wall_nudge.normalized() * minf(ra * 0.24, 2.8 * dt)
				if _can_stand_margin(wcand, ra * 0.24):
					a.pos = wcand
					a.leg = grid.world_to_cell(wcand)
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
				var resc := _resolve_pos(Vector3(a.pos), cand, ra)
				a.pos = resc
				a.leg = grid.world_to_cell(resc)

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
	u["jam_t"] = 0.0
	u["jam_ref"] = Vector3(INF, 0.0, INF)
	return true


func plan_around_crowd(u: Dictionary, goal: Vector2i, penalty: float = 3.6) -> bool:
	if not grid.is_walkable(goal):
		return false
	var cur_cell: Vector2i = grid.world_to_cell(Vector3(u.pos))
	var start: Vector3 = grid.cell_center(cur_cell)
	var crowded: Dictionary = {}
	var uid := int(u.id)
	for other: Dictionary in units.values():
		if int(other.id) == uid:
			continue
		var oc: Vector2i = grid.world_to_cell(Vector3(other.pos))
		var stationary := int(other.index) >= (other.path as PackedVector3Array).size()
		var w := penalty * (1.45 if stationary else 1.0)
		crowded[oc] = maxf(float(crowded.get(oc, 0.0)), w)
		var og: Vector2i = other.walk_goal
		if og != Vector2i(-1, -1):
			crowded[og] = maxf(float(crowded.get(og, 0.0)), penalty)
	for hv: Dictionary in _harvesters.values():
		var hc: Vector2i = grid.world_to_cell(Vector3(hv.pos))
		crowded[hc] = maxf(float(crowded.get(hc, 0.0)), penalty * 1.5)
	var path: PackedVector3Array
	if grid.has_method("find_path_weighted") and not crowded.is_empty():
		path = grid.find_path_weighted(start, grid.cell_center(goal), crowded, penalty)
	else:
		path = grid.find_path(start, grid.cell_center(goal))
	if path.is_empty():
		path = grid.find_path(start, grid.cell_center(goal))
	if path.is_empty():
		return false
	u.path = path
	u.index = 1 if path.size() > 1 else 0
	u.leg = cur_cell
	u.walk_goal = goal
	u["stall_t"] = 0.0
	u["jam_t"] = 0.0
	u["jam_ref"] = Vector3(INF, 0.0, INF)
	return true


func _steer_around_crowd(u: Dictionary, forward: Vector3, ra: float) -> Vector3:
	if not _hash_ok:
		rebuild_hash()
	var pos := Vector3(u.pos)
	var cx := floori(pos.x / HASH_CELL)
	var cz := floori(pos.z / HASH_CELL)
	var uid := int(u.id)
	var right := Vector3(-forward.z, 0.0, forward.x)
	var steer := Vector3.ZERO
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var bucket: Array = _hash.get(_hkey(cx + dx, cz + dz), [])
			for other: Dictionary in bucket:
				if int(other.id) == uid:
					continue
				var to_other := Vector3(other.pos) - pos
				to_other.y = 0.0
				var reach_c := ra + radius(str(other.kind)) + 0.65
				var d2 := to_other.length_squared()
				if d2 >= reach_c * reach_c or d2 < 0.0001:
					continue
				var d := sqrt(d2)
				var proj := to_other.dot(forward)
				if proj <= 0.12 * d:
					continue
				var lat := to_other.dot(right)
				var side_dir: Vector3
				if absf(lat) < 0.18:
					var s := 1.0 if ((uid % 2) == 0) else -1.0
					if not grid.is_walkable(grid.world_to_cell(pos + right * (s * (ra + 0.85)))) and grid.is_walkable(grid.world_to_cell(pos - right * (s * (ra + 0.85)))):
						s = -s
					side_dir = right * s
				else:
					side_dir = right * (-signf(lat))
				steer += side_dir * ((1.0 - d / reach_c) * 1.15)
	if steer.length_squared() <= 0.0004:
		return forward
	return (forward + steer.limit_length(0.65)).normalized()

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
			var jam_limit := 0.95 if attacking_approach else 0.75
			if float(u["jam_t"]) >= jam_limit and _near_other(u, here, (ra * 2.5) * (ra * 2.5)):
				u["jam_t"] = 0.0
				u["jam_ref"] = Vector3(INF, 0.0, INF)
				var path_arr: PackedVector3Array = u.path
				var dist_to_goal := INF
				if path_arr.size() > 0:
					var gp: Vector3 = path_arr[path_arr.size() - 1]
					dist_to_goal = Vector2(here.x - gp.x, here.z - gp.z).length()
				if not attacking_approach and dist_to_goal <= maxf(3.2, ra * 4.0):
					u.leg = grid.world_to_cell(here)
					u.index = path_arr.size()
					return 1
				stop(u)
				return -1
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
			var c1 := Vector2i(cur_cell.x, cell.y)
			var c2 := Vector2i(cell.x, cur_cell.y)
			var ok1: bool = grid.is_walkable(c1)
			var ok2: bool = grid.is_walkable(c2)
			if not ok1 or not ok2:
				if ok1 or ok2:
					point = grid.cell_center(c1 if ok1 else c2)
					cell = c1 if ok1 else c2
					is_last = false
				else:
					stop(u)
					return -1
		var delta: Vector3 = point - Vector3(u.pos)
		delta.y = 0.0
		var length: float = delta.length()
		if not is_last and idx + 1 < path.size():
			var next_pt: Vector3 = path[idx + 1]
			if Vector3(u.pos).distance_to(next_pt) < length + 0.35 and grid.is_walkable(grid.world_to_cell(next_pt)) and grid.is_walkable(grid.world_to_cell(Vector3(u.pos).lerp(next_pt, 0.5))):
				u.index = idx + 1
				continue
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
			var fdir: Vector3 = delta * (1.0 / length)
			if not is_last or length > 1.8:
				fdir = _steer_around_crowd(u, fdir, ra)
			var move_v := fdir * step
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
	var uid_i := int(u.id)
	var sort_near_start := func(a: Vector2i, b: Vector2i) -> bool:
		var occ_a := 0
		var occ_b := 0
		for n_off: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if occupied_now.has(a + n_off): occ_a += 1
			if occupied_now.has(b + n_off): occ_b += 1
		var sa: float = float(a.distance_squared_to(start)) + float(occ_a) * 3.0 + float(posmod(a.x * 7 + a.y * 13 + uid_i * 5, 11)) * 0.25
		var sb: float = float(b.distance_squared_to(start)) + float(occ_b) * 3.0 + float(posmod(b.x * 7 + b.y * 13 + uid_i * 5, 11)) * 0.25
		return sa < sb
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
			if plan_around_crowd(u, c, 3.2):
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
