import re
def load(p):
    s = open(p, encoding='utf-8', newline='').read()
    return s.replace('\r\n','\n'), ('\r\n' in s)
def save(p, s, crlf):
    if crlf: s = s.replace('\n','\r\n')
    open(p,'w',encoding='utf-8',newline='').write(s)

# ---- combat_motion.gd
p = r'C:\Users\Simfony\Desktop\ms\scripts\combat_motion.gd'
s, c = load(p)
def rep(o, n):
    global s
    assert o in s, o
    s = s.replace(o, n, 1)
rep('var slabs: Dictionary = {}\n', 'var slabs: Dictionary = {}\nvar _harvesters: Dictionary = {}\n')
rep('''func _near_other(u: Dictionary, point: Vector3, max_dist_sq: float) -> bool:
	for other: Dictionary in units.values():
		if int(other.id) != int(u.id):
			var delta := Vector3(other.pos) - point
			delta.y = 0.0
			if delta.length_squared() < max_dist_sq:
				return true
	return false
''', '''func _near_other(u: Dictionary, point: Vector3, max_dist_sq: float) -> bool:
	for other: Dictionary in units.values():
		if int(other.id) != int(u.id):
			var delta := Vector3(other.pos) - point
			delta.y = 0.0
			if delta.length_squared() < max_dist_sq:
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
''')
rep('func resolve_overlaps(dt: float, harvesters: Dictionary) -> void:\n', 'func resolve_overlaps(dt: float, harvesters: Dictionary) -> void:\n\t_harvesters = harvesters\n')
rep('if a_moving and b_moving:\n\t\t\t\t\tvar side_v', 'if a_moving and b_moving and overlap > 0.08:\n\t\t\t\t\tvar side_v')
rep('\tu.leg = cur_cell\n\tu.walk_goal = goal\n\treturn true\n', '\tu.leg = cur_cell\n\tu.walk_goal = goal\n\tu["stall_t"] = 0.0\n\treturn true\n')
rep('\tu.walk_goal = Vector2i(-1, -1)\n\n# 1 is arrival', '\tu.walk_goal = Vector2i(-1, -1)\n\tu["stall_t"] = 0.0\n\n# 1 is arrival')
# split walk into wrapper + inner
rep('''func walk(u: Dictionary, speed: float, dt: float) -> int:
	var cur_cell: Vector2i = grid.world_to_cell(Vector3(u.pos))''', '''func walk(u: Dictionary, speed: float, dt: float) -> int:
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
	return status

func _walk_inner(u: Dictionary, speed: float, dt: float) -> int:
	var ra: float = radius(str(u.kind))
	var cur_cell: Vector2i = grid.world_to_cell(Vector3(u.pos))''')
rep('\t\t\tpass_r = 1.08 if _near_other(u, point, 1.5625) else 0.72\n',
    '\t\t\tvar crowd_check_sq: float = maxf(1.5625, (ra * 1.9) * (ra * 1.9))\n\t\t\tpass_r = maxf(1.08, ra * 1.45) if _near_other(u, point, crowd_check_sq) else maxf(0.72, ra * 0.95)\n')
rep('\t\t\tif length <= 0.16 or (length <= 0.90 and _near_other(u, point, 1.96)):\n',
    '\t\t\tvar last_crowd_r: float = maxf(0.90, ra * 2.25)\n\t\t\tvar last_crowd_sq: float = maxf(1.96, (ra * 2.35) * (ra * 2.35))\n\t\t\tif length <= 0.16 or (length <= last_crowd_r and _near_other(u, point, last_crowd_sq)):\n')
rep('\t\t\tif rem <= 0.16 or (rem <= 0.90 and _near_other(u, point, 1.96)):\n',
    '\t\t\tvar rem_crowd_r: float = maxf(0.90, ra * 2.25)\n\t\t\tvar rem_crowd_sq: float = maxf(1.96, (ra * 2.35) * (ra * 2.35))\n\t\t\tif rem <= 0.16 or (rem <= rem_crowd_r and _near_other(u, point, rem_crowd_sq)):\n')
rep('\t\tif length > 0.01:\n\t\t\tu.yaw = lerp_angle(float(u.yaw), atan2(delta.x, delta.z), clampf(16.0 * dt, 0.0, 1.0))\n', '')
save(p, s, c)

# ---- combat_sim.gd
p = r'C:\Users\Simfony\Desktop\ms\scripts\combat_sim.gd'
s, c = load(p)
rep('\tvar vector: Vector3 = at-u.pos\n\tu.yaw = lerp_angle(u.yaw,atan2(vector.x,vector.z),1.0-exp(-12.0*dt))\n',
'''\tvar vector: Vector3 = at-u.pos
\tif vector.x*vector.x + vector.z*vector.z > 0.04:
\t\tvar aim_rate: float = 5.5 if _motion.radius(str(u.kind)) >= 0.85 else 11.5
\t\tvar aim_diff: float = angle_difference(float(u.yaw), atan2(vector.x,vector.z))
\t\tu.yaw = float(u.yaw) + clampf(aim_diff, -aim_rate*dt, aim_rate*dt)
''')
rep('func _scan(at: Vector3,team: int,reach: float, shooter_rect := Rect2i()) -> Dictionary:',
    'func _scan(at: Vector3,team: int,reach: float, shooter_rect := Rect2i(), sticky_type: String = "", sticky_id: int = -1) -> Dictionary:')
rep('\t\t\tvar score := dist + bias - wound_bonus\n', '\t\t\tvar score := dist + bias - wound_bonus\n\t\t\tif type == sticky_type and int(t.id) == sticky_id:\n\t\t\t\tscore -= 1.6\n')
rep('var found := _scan(u.pos,u.team,maxf(float(DATA[u.kind].range)+2.8,9.0)) if u.kind!="engineer" else {}',
    'var found := _scan(u.pos,u.team,maxf(float(DATA[u.kind].range)+2.8,9.0),Rect2i(),str(u.target_type),int(u.target_id)) if u.kind!="engineer" else {}') if 'var found := _scan(u.pos,u.team,maxf(float(DATA[u.kind].range)+2.8,9.0)) if u.kind!="engineer" else {}' in s else None
save(p, s, c)
print('ok')
