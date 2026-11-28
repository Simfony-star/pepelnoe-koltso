import sys
sys.path.insert(0, r'C:\Users\Simfony\Desktop\ms\art_src\pvp')
import re

from patch1_lib import load, save, apply, D
import sys
# ------------------------------------------------------------ base_economy.gd
ECO_EXPORT = '''

# ---------------------------------------------------------------- PvP replication
const Codec := preload("res://scripts/pvp_codec.gd")


func guest_extrapolate(delta: float) -> void:
	for h: Dictionary in harvesters.values():
		var t: float = float(h.get("vel_t", 9.0))
		if t < 0.22:
			h.vel_t = t + delta
			h.pos = Vector3(h.pos) + Vector3(h.get("vel", Vector3.ZERO)) * delta


func export_snapshot(include_slow: bool) -> Dictionary:
	var out: Dictionary = {}
	out["bal"] = balances.duplicate()
	out["sup"] = supply_by_team.duplicate()
	out["dem"] = demand_by_team.duplicate()
	out["unl"] = unloaded_by_team.duplicate()
	out["ho"] = harvest_orders.duplicate()
	out["upg"] = [upgrades[0].keys(), upgrades[1].keys()]
	out["sg"] = surge_timer
	var bs: Array = []
	for b: Dictionary in buildings.values():
		bs.append({"i": b.id, "k": b.kind, "t": b.team, "f": b.faction, "r": b.rect, "h": b.hp, "m": b.max_hp,
			"c": b.coverage, "p": b.progress, "rd": b.ready, "pw": b.powered, "y": b.get("yaw", 0.0),
			"e": b.get("emp_timer", 0.0)})
	out["b"] = bs
	out["rep"] = repair_buildings.keys()
	var hs: Array = []
	for h: Dictionary in harvesters.values():
		hs.append({"i": h.id, "t": h.team, "f": h.faction, "p": h.pos, "y": h.yaw, "c": h.cargo, "cp": h.capacity,
			"j": h.job, "h": h.hp, "m": h.max_hp, "g": h.goal, "dp": h.get("demolish_progress", 0.0)})
	out["h"] = hs
	if include_slow:
		var sl: Array = []
		for c: Vector2i in slabs:
			sl.append(c.x)
			sl.append(c.y)
		out["sl"] = sl
		var sj: Array = []
		for c: Vector2i in slab_jobs:
			sj.append([c.x, c.y, slab_jobs[c].progress, slab_jobs[c].team])
		out["sj"] = sj
		var mp: Array = []
		for m: Dictionary in metro_points:
			mp.append([m.owner, m.progress, m.capturing_team])
		out["mp"] = mp
		var cr: Array = []
		for cc: Dictionary in crates.values():
			cr.append({"i": cc.id, "c": cc.cell, "p": cc.pos, "k": cc.kind})
		out["cr"] = cr
		var mn: Array = []
		for mc: Vector2i in mines:
			var m2: Dictionary = mines[mc]
			mn.append([mc, m2.id, m2.team, m2.arm, m2.pos])
		out["mn"] = mn
		var ore: Array = []
		for c: Vector2i in ore_left:
			ore.append([c.x, c.y, ore_left[c]])
		out["ore"] = ore
	return out


func apply_snapshot(s: Dictionary, snap_dt: float) -> void:
	for i in 2:
		balances[i] = int((s.bal as Array)[i])
		supply_by_team[i] = int((s.sup as Array)[i])
		demand_by_team[i] = int((s.dem as Array)[i])
		unloaded_by_team[i] = int((s.unl as Array)[i])
		harvest_orders[i] = float((s.ho as Array)[i])
		var keys: Array = (s.upg as Array)[i]
		var fresh: Dictionary = {}
		for k: Variant in keys:
			fresh[str(k)] = true
		upgrades[i] = fresh
	surge_timer = float(s.sg)
	var seen: Dictionary = {}
	for r: Dictionary in (s.b as Array):
		var id: int = int(r.i)
		seen[id] = true
		var b: Dictionary = buildings.get(id, {})
		if b.is_empty():
			var rect: Rect2i = r.r
			grid.reserve_footprint(rect, id)
			ground_cleared.emit(rect)
			navigation_revision += 1
			b = {"id": id, "kind": str(r.k), "rect": rect, "hp": float(r.h), "max_hp": float(r.m),
				"coverage": float(r.c), "progress": float(r.p), "ready": bool(r.rd), "powered": bool(r.pw),
				"free_harvester_pending": false, "team": int(r.t), "faction": int(r.f), "yaw": 0.0}
			buildings[id] = b
		b.team = int(r.t)
		b.faction = int(r.f)
		b.hp = float(r.h)
		b.max_hp = float(r.m)
		b.progress = float(r.p)
		b.ready = bool(r.rd)
		b.powered = bool(r.pw)
		b.yaw = float(r.y)
		b["emp_timer"] = float(r.e)
	for id: int in buildings.keys():
		if not seen.has(id):
			remove_building(id)
	repair_buildings.clear()
	for rid: Variant in (s.rep as Array):
		repair_buildings[int(rid)] = true
	var hseen: Dictionary = {}
	for r: Dictionary in (s.h as Array):
		var hid: int = int(r.i)
		hseen[hid] = true
		var h: Dictionary = harvesters.get(hid, {})
		var np: Vector3 = r.p
		if h.is_empty():
			h = {"id": hid, "kind": "harvester", "pos": np, "yaw": float(r.y), "cargo": 0.0, "capacity": float(r.cp),
				"job": "wait", "home_id": -1, "target_cell": Vector2i(-1, -1), "dock_cell": Vector2i(-1, -1),
				"goal": Vector2i(-1, -1), "path": PackedVector3Array(), "index": 0, "leg": Vector2i(-1, -1),
				"team": int(r.t), "faction": int(r.f), "hp": float(r.h), "max_hp": float(r.m),
				"demolish_idx": -1, "demolish_progress": 0.0, "snap_pos": np}
			harvesters[hid] = h
		var prev: Vector3 = h.get("snap_pos", np)
		if snap_dt > 0.01:
			h["vel"] = (np - prev) / snap_dt
		h["vel_t"] = 0.0
		h["snap_pos"] = np
		h.pos = np
		h.yaw = float(r.y)
		h.cargo = float(r.c)
		h.capacity = float(r.cp)
		h.job = str(r.j)
		h.hp = float(r.h)
		h.max_hp = float(r.m)
		h.team = int(r.t)
		h.goal = r.g
		h.demolish_progress = float(r.dp)
	for hid: int in harvesters.keys():
		if not hseen.has(hid):
			harvesters.erase(hid)
	if s.has("sl"):
		slabs.clear()
		var sl: Array = s.sl
		var idx: int = 0
		while idx + 1 < sl.size():
			slabs[Vector2i(int(sl[idx]), int(sl[idx + 1]))] = true
			idx += 2
		slab_jobs.clear()
		for j: Array in (s.sj as Array):
			slab_jobs[Vector2i(int(j[0]), int(j[1]))] = {"progress": float(j[2]), "team": int(j[3])}
		for mi in mini(metro_points.size(), (s.mp as Array).size()):
			var mrec: Array = (s.mp as Array)[mi]
			metro_points[mi].owner = int(mrec[0])
			metro_points[mi].progress = float(mrec[1])
			metro_points[mi].capturing_team = int(mrec[2])
		crates.clear()
		for cc: Dictionary in (s.cr as Array):
			crates[int(cc.i)] = {"id": int(cc.i), "cell": cc.c, "pos": cc.p, "kind": str(cc.k)}
		mines.clear()
		for m: Array in (s.mn as Array):
			var mcell: Vector2i = m[0]
			mines[mcell] = {"id": int(m[1]), "cell": mcell, "pos": m[4], "team": int(m[2]), "arm": float(m[3])}
		for o: Array in (s.ore as Array):
			ore_left[Vector2i(int(o[0]), int(o[1]))] = int(o[2])
'''

def eco_post(s):
    s = s.rstrip('\n') + '\n' + ECO_EXPORT
    # notify routing
    s = re.sub(r'if team\s*==\s*0:\s*_notify\((.*)\)\n', lambda m: '_notify_team(team, %s)\n' % m.group(1), s)
    return s

apply('base_economy.gd', [
    ('signal mine_detonated(pos: Vector3, team: int)\n', 'signal mine_detonated(pos: Vector3, team: int)\nsignal team_notice(team: int, text: String)\n'),
    ('var faction := 0\n', 'var faction := 0\nvar local_team: int = 0\nvar team_factions: Array[int] = [0, 1]\n'),
    ('\tget: return balances[0]\n\tset(value): balances[0] = value\n', '\tget: return balances[local_team]\n\tset(value): balances[local_team] = value\n'),
    ('\tget: return supply_by_team[0]\n', '\tget: return supply_by_team[local_team]\n'),
    ('\tget: return demand_by_team[0]\n', '\tget: return demand_by_team[local_team]\n'),
    ('\tget: return rate_for(0)\n', '\tget: return rate_for(local_team)\n'),
    ('\tget: return harvest_orders[0]\n', '\tget: return harvest_orders[local_team]\n'),
    ('\tget: return unloaded_by_team[0]\n', '\tget: return unloaded_by_team[local_team]\n'),
    ('func setup(new_grid: Node, new_faction: int = 0) -> void:', 'func setup(new_grid: Node, new_faction: int = 0, enemy_faction: int = -1, local_tm: int = 0) -> void:'),
    ('\tfaction = new_faction\n\tbuildings.clear()', '\tlocal_team = clampi(local_tm, 0, 1)\n\tvar foe: int = (1 - new_faction) if enemy_faction < 0 else clampi(enemy_faction, 0, 1)\n\tvar mine_f: int = clampi(new_faction, 0, 1)\n\tteam_factions = [mine_f, foe] if local_team == 0 else [foe, mine_f]\n\tfaction = mine_f\n\tbuildings.clear()'),
    ('\treturn faction if team==0 else 1-faction\n', '\treturn team_factions[clampi(team, 0, 1)]\n'),
    ('\tif team!=0 or not player_has_mapped.is_valid(): return int(ore_left[cell])>0', '\tif team!=local_team or not player_has_mapped.is_valid(): return int(ore_left[cell])>0'),
    # metro notices
    ('\t\t\t\t\tmetro_captured.emit(int(m.idx), 0, mpos)\n\t\t\t\t\t_notify("Станция метро захвачена · +5 кр/с и обзор!")',
     '\t\t\t\t\tmetro_captured.emit(int(m.idx), 0, mpos)\n\t\t\t\t\t_notify_team(0, "Станция метро захвачена · +5 кр/с и обзор!")\n\t\t\t\t\tif was_rival:\n\t\t\t\t\t\t_notify_team(1, "Противник захватил станцию метро!")'),
    ('\t\t\t\tif float(m.progress) >= 1.0 - 0.0001:\n\t\t\t\t\tm.owner = 0\n', '\t\t\t\tif float(m.progress) >= 1.0 - 0.0001:\n\t\t\t\t\tvar was_rival: bool = int(m.owner) == 1\n\t\t\t\t\tm.owner = 0\n'),
    ('\t\t\t\t\tvar was_player: bool = int(m.owner) == 0\n\t\t\t\t\tm.owner = 1\n\t\t\t\t\tm.progress = 1.0\n\t\t\t\t\tmetro_captured.emit(int(m.idx), 1, mpos)\n\t\t\t\t\tif was_player:\n\t\t\t\t\t\t_notify("Противник захватил станцию метро!")',
     '\t\t\t\t\tvar was_player: bool = int(m.owner) == 0\n\t\t\t\t\tm.owner = 1\n\t\t\t\t\tm.progress = 1.0\n\t\t\t\t\tmetro_captured.emit(int(m.idx), 1, mpos)\n\t\t\t\t\t_notify_team(1, "Станция метро захвачена · +5 кр/с и обзор!")\n\t\t\t\t\tif was_player:\n\t\t\t\t\t\t_notify_team(0, "Противник захватил станцию метро!")'),
    # other single-line notifies
    ('\t\tif team == 0:\n\t\t\tvar tile_quips', '\t\tif true:\n\t\t\tvar tile_quips'),
    ('\t\t\t_notify(tile_quips[slabs.size() % tile_quips.size()] % float(DATA.slab.seconds))', '\t\t\t_notify_team(team, tile_quips[slabs.size() % tile_quips.size()] % float(DATA.slab.seconds))'),
    ('\t\tif tm == 0: _notify("Недостаточно средств для улучшения")', '\t\t_notify_team(tm, "Недостаточно средств для улучшения")'),
    ('\tif tm == 0: _notify("Исследовано · %s" % str(spec.title))', '\t_notify_team(tm, "Исследовано · %s" % str(spec.title))'),
    ('\t\t\tif b.team==0: _notify("Готово · %s" % DATA[b.kind].title)', '\t\t\t_notify_team(int(b.team), "Готово · %s" % DATA[b.kind].title)'),
    ('\t\t\tif int(b.team) == 0: _notify("Ремонт остановлен: не хватает средств")', '\t\t\t_notify_team(int(b.team), "Ремонт остановлен: не хватает средств")'),
    ('\t\t\t\tif tm == 0: _notify("Ящик снабжения · %s" % txt)', '\t\t\t\t_notify_team(tm, "Ящик снабжения · %s" % txt)'),
    ('\t\t\tif team==0:\n\t\t\t\t_notify("Заказ харвестера отменён, деньги возвращены: нет свободного выезда у переработчика" if lost_dock else "Заказ харвестера отменён, деньги возвращены: переработчик потерян")',
     '\t\t\t_notify_team(team, "Заказ харвестера отменён, деньги возвращены: нет свободного выезда у переработчика" if lost_dock else "Заказ харвестера отменён, деньги возвращены: переработчик потерян")'),
    ('func _notify(message: String) -> void:\n\tnotice = message\n\tnotice_seq += 1', 'func _notify(message: String) -> void:\n\tnotice = message\n\tnotice_seq += 1\n\n\nfunc _notify_team(team: int, message: String) -> void:\n\tif team == local_team:\n\t\t_notify(message)\n\tteam_notice.emit(team, message)'),
], eco_post)

# ------------------------------------------------------------ haul_dispatch.gd
apply('haul_dispatch.gd', [
    ('\t\t\tif int(h.team) == 0:\n\t\t\t\teconomy._notify("Постройка снесена · площадка открыта, собран лом")', '\t\t\teconomy._notify_team(int(h.team), "Постройка снесена · площадка открыта, собран лом")'),
    ('\t\t\t\tif int(h.team) == 0:\n\t\t\t\t\teconomy._notify("Харвестер переведён на свободный выезд переработчика")', '\t\t\t\teconomy._notify_team(int(h.team), "Харвестер переведён на свободный выезд переработчика")'),
])

# ------------------------------------------------------------ fog_of_war.gd
apply('fog_of_war.gd', [
    ('var grid:Node\n', 'var grid:Node\nvar local_team:int=0\n'),
    ('\tif int(record.get("team",0))==0:return true', '\tif int(record.get("team",0))==local_team:return true'),
    ('\t\tif int(b.get("team",0))!=0:continue', '\t\tif int(b.get("team",0))!=local_team:continue'),
    ('\t\tif int(unit.get("team",0))==0:', '\t\tif int(unit.get("team",0))==local_team:'),
    ('\t\tif int(h.get("team",0))==0:', '\t\tif int(h.get("team",0))==local_team:'),
    ('\t\tif int(m.owner)==0:', '\t\tif int(m.owner)==local_team:'),
])

print('part1 ok')
