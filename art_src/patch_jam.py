p = r'C:\Users\Simfony\Desktop\ms\scripts\combat_motion.gd'
s = open(p, encoding='utf-8', newline='').read()
crlf = '\r\n' in s
s = s.replace('\r\n','\n')
o = '''				u["stall_t"] = 0.0
				return 1
	return status
'''
n = '''				u["stall_t"] = 0.0
				return 1
		# Queue jam: pressed against idle neighbours for a while, so stand here.
		if float(u["stall_t"]) >= 0.9 and _near_other(u, Vector3(u.pos), (ra * 2.4) * (ra * 2.4)):
			u.leg = grid.world_to_cell(Vector3(u.pos))
			u.index = path.size()
			u["stall_t"] = 0.0
			return 1
	return status
'''
assert o in s
s = s.replace(o, n, 1)
if crlf: s = s.replace('\n','\r\n')
open(p,'w',encoding='utf-8',newline='').write(s)
print('ok')
