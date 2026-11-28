import re, sys
sys.path.insert(0, r'C:\Users\Simfony\Desktop\ms\art_src\pvp')
from patch1_lib import load, save, apply, D

# ------------------------------------------------------------ combat_sim.gd
SIM_EXPORT = '''

# ---------------------------------------------------------------- PvP replication
func guest_extrapolate(delta: float) -> void:
	for u: Dictionary in units.values():
		var t: float = float(u.get("vel_t", 9.0))
		if t < 0.22:
			u.vel_t = t + delta
			u.pos = Vector3(u.pos) + Vector3(u.get("vel", Vector3.ZERO)) * delta
	for tm in 2:
		ability_cd[tm] = maxf(0.0, ability_cd[tm] - delta)


func _unit_template(id: int, kind: String, team: int, cell: Vector2i) -> Dictionary:
	var d: Dictionary = DATA[kind]
	var p: Vector3 = grid.cell_center(cell)
	return {"id":id,"kind":kind,"team":team,"faction":d.faction,"hp":float(d.hp),"max_hp":float(d.hp),
		"pos":p,"yaw":1.7 if team==0 else -1.6,"home":p,"order":"guard","job":"idle","progress":0.0,
		"target_type":"","target_id":-1,"dest":cell,"walk_goal":INVALID,"path":PackedVector3Array(),
		"index":0,"leg":cell,"retry":0.0,"scan":0.0,"reload":0.0,"patrol":[],"patrol_index":0,"stuck":0,
		"waypoint":INVALID,"priority":"balanced","retreating":false,"rally_wait":0.0,
		"kills":0,"rank":0,"emp_timer":0.0,"aggro_timer":0.0,"waypoints_q":[]}


func export_snapshot() -> Dictionary:
	var us: Array = []
	for u: Dictionary in units.values():
		us.append({"i": u.id, "k": u.kind, "t": u.team, "f": u.faction, "h": u.hp, "m": u.max_hp, "p": u.pos,
			"y": u.yaw, "o": u.order, "j": u.job, "g": u.progress, "d": u.dest, "tt": u.target_type,
			"ti": u.target_id, "r": u.get("rank", 0), "kl": u.get("kills", 0), "e": u.get("emp_timer", 0.0),
			"w": u.get("waypoints_q", [])})
	var qs: Array = []
	for bid: int in queues:
		var q: Dictionary = queues[bid]
		qs.append({"b": bid, "k": q.get("kind", ""), "it": q.get("items", []), "pg": q.get("progress", 0.0), "t": q.get("team", 0)})
	var rp: Array = []
	for bid: int in rally_points:
		rp.append([bid, rally_points[bid]])
	return {"u": us, "q": qs, "rp": rp, "cd": ability_cd.duplicate(), "ms": match_stats.duplicate()}


func apply_snapshot(s: Dictionary, snap_dt: float) -> void:
	var seen: Dictionary = {}
	for r: Dictionary in (s.u as Array):
		var id: int = int(r.i)
		seen[id] = true
		var np: Vector3 = r.p
		var u: Dictionary = units.get(id, {})
		if u.is_empty():
			u = _unit_template(id, str(r.k), int(r.t), grid.world_to_cell(np))
			u.pos = np
			u["snap_pos"] = np
			units[id] = u
		var prev: Vector3 = u.get("snap_pos", np)
		if snap_dt > 0.01:
			u["vel"] = (np - prev) / snap_dt
		u["vel_t"] = 0.0
		u["snap_pos"] = np
		u.pos = np
		u.team = int(r.t)
		u.faction = int(r.f)
		u.hp = float(r.h)
		u.max_hp = float(r.m)
		u.yaw = float(r.y)
		u.order = str(r.o)
		u.job = str(r.j)
		u.progress = float(r.g)
		u.dest = r.d
		u.target_type = str(r.tt)
		u.target_id = int(r.ti)
		u.rank = int(r.r)
		u.kills = int(r.kl)
		u.emp_timer = float(r.e)
		u.waypoints_q = r.w
	for id: int in units.keys():
		if not seen.has(id):
			units.erase(id)
	queues.clear()
	for q: Dictionary in (s.q as Array):
		queues[int(q.b)] = {"kind": str(q.k), "items": q.it, "progress": float(q.pg), "team": int(q.t)}
	rally_points.clear()
	for rp: Array in (s.rp as Array):
		rally_points[int(rp[0])] = rp[1]
	for i in 2:
		ability_cd[i] = float((s.cd as Array)[i])
	for k: String in (s.ms as Dictionary):
		match_stats[k] = int((s.ms as Dictionary)[k])
'''

def sim_post(s):
    s = s.rstrip('\n') + '\n' + SIM_EXPORT
    s = s.replace('\r\n', '\n')
    # team-aware notices
    s = re.sub(r'if team==0: economy\._notify\((.*)\)\n', lambda m: 'economy._notify_team(team, %s)\n' % m.group(1), s)
    return s

apply('combat_sim.gd', [
    ('signal attacker_spotted(pos: Vector3)\n', 'signal attacker_spotted(pos: Vector3, team: int)\n'),
    ('var match_stats := {"kills_0": 0, "losses_0": 0}\n', 'var match_stats := {"kills_0": 0, "losses_0": 0, "kills_1": 0, "losses_1": 0}\nvar local_team: int = 0\nvar pvp_mode: bool = false\n'),
    ('\tmatch_stats = {"kills_0": 0, "losses_0": 0}\n\tability_cd = [12.0, 45.0]\n', '\tmatch_stats = {"kills_0": 0, "losses_0": 0, "kills_1": 0, "losses_1": 0}\n\tability_cd = [15.0, 15.0] if pvp_mode else [12.0, 45.0]\n'),
    ('func can_train(kind: String) -> bool:\n\treturn train_reason(kind).is_empty()', 'func can_train(kind: String, team: int = 0) -> bool:\n\treturn train_reason(kind, team).is_empty()'),
    ('\t\tif not spawned.is_empty() and rally_points.has(id) and q.team == 0:\n\t\t\tvar rcell: Vector2i = rally_points[id]\n\t\t\tif grid.is_walkable(rcell):\n\t\t\t\tcommand_attack_move([int(spawned.id)], rcell)',
     '\t\tif not spawned.is_empty() and rally_points.has(id):\n\t\t\tvar rcell: Vector2i = rally_points[id]\n\t\t\tif grid.is_walkable(rcell):\n\t\t\t\tcommand_attack_move([int(spawned.id)], rcell, false, int(q.team))'),
    ('\t\tif q.team==0: economy._notify("Готов · "+str(DATA[cur_kind].title))', '\t\teconomy._notify_team(int(q.team), "Готов · "+str(DATA[cur_kind].title))'),
    ('func _selected(ids: Array) -> Array[Dictionary]:', 'func _selected(ids: Array, team: int = 0) -> Array[Dictionary]:'),
    ('\t\tif not u.is_empty() and u.team==0 and not seen.has(id):', '\t\tif not u.is_empty() and u.team==team and not seen.has(id):'),
    ('func command_move(ids: Array, cell: Vector2i, queue_wp: bool = false) -> bool:\n\treturn _command_travel(ids, cell, "move", queue_wp)', 'func command_move(ids: Array, cell: Vector2i, queue_wp: bool = false, team: int = 0) -> bool:\n\treturn _command_travel(ids, cell, "move", queue_wp, team)'),
    ('func command_attack_move(ids: Array, cell: Vector2i, queue_wp: bool = false) -> bool:\n\treturn _command_travel(ids, cell, "intercept", queue_wp)', 'func command_attack_move(ids: Array, cell: Vector2i, queue_wp: bool = false, team: int = 0) -> bool:\n\treturn _command_travel(ids, cell, "intercept", queue_wp, team)'),
    ('func command_hold(ids: Array) -> bool:\n\tvar count := 0\n\tfor u in _selected(ids):', 'func command_hold(ids: Array, team: int = 0) -> bool:\n\tvar count := 0\n\tfor u in _selected(ids, team):'),
    ('func _command_travel(ids: Array, cell: Vector2i, move_order: String, queue_wp: bool = false) -> bool:', 'func _command_travel(ids: Array, cell: Vector2i, move_order: String, queue_wp: bool = false, team: int = 0) -> bool:'),
    ('\tvar group := _selected(ids)\n\tif group.is_empty(): return false', '\tvar group := _selected(ids, team)\n\tif group.is_empty(): return false'),
    ('func command_target(ids: Array,type: String,id: int) -> bool:', 'func command_target(ids: Array,type: String,id: int, team: int = 0) -> bool:'),
    ('\tfor u in _selected(ids):\n\t\tvar action := "attack"', '\tfor u in _selected(ids, team):\n\t\tvar action := "attack"'),
    ('func command_stop(ids: Array) -> void:\n\tfor u in _selected(ids):', 'func command_stop(ids: Array, team: int = 0) -> void:\n\tfor u in _selected(ids, team):'),
    ('\tif was_moving and u.team==0 and is_instance_valid(economy):\n\t\teconomy._notify("Отряд остановлен: к цели нет прохода")', '\tif was_moving and is_instance_valid(economy):\n\t\teconomy._notify_team(int(u.team), "Отряд остановлен: к цели нет прохода")'),
    ('\treturn team!=0 or not player_can_see.is_valid() or bool(player_can_see.call(type,id))', '\treturn pvp_mode or team!=0 or not player_can_see.is_valid() or bool(player_can_see.call(type,id))'),
    ('\tif v_team == 0:\n\t\tattacker_spotted.emit(Vector3(atk.pos))', '\tattacker_spotted.emit(Vector3(atk.pos), v_team)'),
    ('\tif type == "unit":\n\t\tif int(t.team) == 1: match_stats["kills_0"] = int(match_stats.kills_0) + 1\n\t\telse: match_stats["losses_0"] = int(match_stats.losses_0) + 1',
     '\tif type == "unit":\n\t\tif int(t.team) == 1:\n\t\t\tmatch_stats["kills_0"] = int(match_stats.kills_0) + 1\n\t\t\tmatch_stats["losses_1"] = int(match_stats.losses_1) + 1\n\t\telse:\n\t\t\tmatch_stats["losses_0"] = int(match_stats.losses_0) + 1\n\t\t\tmatch_stats["kills_1"] = int(match_stats.kills_1) + 1'),
], sim_post)

# ------------------------------------------------------------ minimap.gd
apply('minimap.gd', [
    ('\tif record.team != 0 and not fog.entity_visible(kind,record.id): return\n\tvar tint := FRIEND if record.team == 0 else ENEMY',
     '\tvar lt: int = int(economy.local_team)\n\tif record.team != lt and not fog.entity_visible(kind,record.id): return\n\tvar tint := FRIEND if record.team == lt else ENEMY'),
    ('(FRIEND if int(m.owner) == 0 else ENEMY)', '(FRIEND if int(m.owner) == int(economy.local_team) else ENEMY)'),
])

# ------------------------------------------------------------ tactical_overlay.gd
apply('tactical_overlay.gd', [
    ('\t\tif u.is_empty() or int(u.team) != 0: continue', '\t\tif u.is_empty() or int(u.team) != int(economy.local_team): continue'),
    ('b.hp < b.max_hp or b.team == 1 or float', 'b.hp < b.max_hp or b.team != int(economy.local_team) or float'),
    ('\t\tif highlight and b.team == 0 and combat.rally_points.has(b.id):', '\t\tif highlight and b.team == int(economy.local_team) and combat.rally_points.has(b.id):'),
    ('\t\tvar col := Color("#ffd97a") if own < 0 else (ALLY if own == 0 else FOE)\n\t\tvar label_txt := "M  +5" if own == 0 else ("M  ВРАГ" if own == 1 else "M  НЕЙТР.")',
     '\t\tvar lt_m: int = int(economy.local_team)\n\t\tvar col := Color("#ffd97a") if own < 0 else (ALLY if own == lt_m else FOE)\n\t\tvar label_txt := "M  +5" if own == lt_m else ("M  ВРАГ" if own >= 0 else "M  НЕЙТР.")'),
    ('\t\t\tvar cap_c := ALLY if int(m.capturing_team) == 0 else FOE', '\t\t\tvar cap_c := ALLY if int(m.capturing_team) == int(economy.local_team) else FOE'),
    ('\tvar color := ALLY if int(actor.get("team",0)) == 0 else FOE', '\tvar color := ALLY if int(actor.get("team",0)) == int(economy.local_team) else FOE'),
])

# ------------------------------------------------------------ construction_panel.gd
apply('construction_panel.gd', [
    ('var owned: bool = economy.upgrades[0].has(uk)', 'var owned: bool = economy.upgrades[economy.local_team].has(uk)'),
    ('var cd := float(combat.ability_cd[0])\n\t\tvar title_ab: String = combat.ability_title(0)', 'var cd := float(combat.ability_cd[economy.local_team])\n\t\tvar title_ab: String = combat.ability_title(economy.local_team)'),
    ('\tif combat != null and combat.can_train(kind):\n\t\tunit_ordered.emit(kind)', '\tif combat != null and combat.can_train(kind, economy.local_team):\n\t\tunit_ordered.emit(kind)'),
    ('var reason: String = combat.train_reason(kind)', 'var reason: String = combat.train_reason(kind, economy.local_team)'),
    ('b.get("team", 0) == 0 and b.kind == "refinery"' , 'b.get("team", 0) == 0 and b.kind == "refinery"') if False else ('\t\tif b.kind == "refinery" and b.ready and b.get("team",0) == 0:', '\t\tif b.kind == "refinery" and b.ready and b.get("team",0) == economy.local_team:'),
    ('(combat.units[id].team == 1 or selected_units.size() <= 1)', '(combat.units[id].team != economy.local_team or selected_units.size() <= 1)'),
    ('\t\t\tif unit.team == 0: count += 1', '\t\t\tif unit.team == economy.local_team: count += 1'),
    ('"ПРОТИВНИК" if unit.team == 1 else', '"ПРОТИВНИК" if unit.team != economy.local_team else'),
    ('\tif unit.team == 1:\n', '\tif unit.team != economy.local_team:\n'),
    ('if unit.team == 1 else "ПКМ по земле', 'if unit.team != economy.local_team else "ПКМ по земле'),
    ('\tif unit.team == 0 and unit.kind == "engineer":', '\tif unit.team == economy.local_team and unit.kind == "engineer":'),
    ('\t\tif unit.is_empty() or unit.team != 0: continue', '\t\tif unit.is_empty() or unit.team != economy.local_team: continue'),
])

# ------------------------------------------------------------ combat_world.gd
apply('combat_world.gd', [
    ('var on_turret_fire:=Callable()\n', 'var on_turret_fire:=Callable()\nvar interpolate_remote:=false\n'),
    ('\t\tbody.position=unit.pos\n\t\tbody.rotation.y=unit.yaw\n\t\tview.team=unit.team', '\t\tif interpolate_remote and distance<4.0:\n\t\t\tbody.position=old_pos.lerp(unit.pos,0.55)\n\t\t\tbody.rotation.y=lerp_angle(body.rotation.y,float(unit.yaw),0.45)\n\t\telse:\n\t\t\tbody.position=unit.pos\n\t\t\tbody.rotation.y=unit.yaw\n\t\tview.team=unit.team'),
    ('\t\tview.ring.visible=unit.team==0 and chosen.has(id)', '\t\tview.ring.visible=int(unit.team)==int(sim.local_team) and chosen.has(id)'),
])

# ------------------------------------------------------------ base_world.gd
apply('base_world.gd', [
    ('var fog:Node\n', 'var fog:Node\nvar interpolate_remote:=false\n'),
    ('\t\tmine_nodes[mc].visible = int(m.team) == 0', '\t\tmine_nodes[mc].visible = int(m.team) == economy.local_team'),
    ('\t\tview.body.position = h.pos\n\t\tview.body.rotation.y = h.yaw\n', '\t\tif interpolate_remote and view.body.position.distance_to(h.pos) < 4.0:\n\t\t\tview.body.position = view.body.position.lerp(h.pos, 0.55)\n\t\t\tview.body.rotation.y = lerp_angle(view.body.rotation.y, float(h.yaw), 0.45)\n\t\telse:\n\t\t\tview.body.position = h.pos\n\t\t\tview.body.rotation.y = h.yaw\n'),
])
print('part2 ok')
