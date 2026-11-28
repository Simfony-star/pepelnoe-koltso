p = r'C:\Users\Simfony\Desktop\ms\scripts\combat_motion.gd'
s = open(p, encoding='utf-8', newline='').read()
crlf = '\r\n' in s
s = s.replace('\r\n','\n')
o = '''		# Queue jam: pressed against idle neighbours for a while, so stand here.
		if float(u["stall_t"]) >= 0.9 and _near_other(u, Vector3(u.pos), (ra * 2.4) * (ra * 2.4)):
			u.leg = grid.world_to_cell(Vector3(u.pos))
			u.index = path.size()
			u["stall_t"] = 0.0
			return 1
	return status
'''
n = '''	if status == 0:
		# Queue jam: no net progress for a while while pressed against neighbours.
		var here: Vector3 = Vector3(u.pos)
		var ref: Vector3 = u.get("jam_ref", Vector3(INF, 0.0, INF))
		if not ref.is_finite() or here.distance_to(ref) > 0.3:
			u["jam_ref"] = here
			u["jam_t"] = 0.0
		else:
			u["jam_t"] = float(u.get("jam_t", 0.0)) + dt
			if float(u["jam_t"]) >= 0.9 and _near_other(u, here, (ra * 2.4) * (ra * 2.4)):
				u.leg = grid.world_to_cell(here)
				u.index = (u.path as PackedVector3Array).size()
				u["jam_t"] = 0.0
				u["jam_ref"] = Vector3(INF, 0.0, INF)
				return 1
	return status
'''
assert o in s
s = s.replace(o, n, 1)
if crlf: s = s.replace('\n','\r\n')
open(p,'w',encoding='utf-8',newline='').write(s)
print('ok')
