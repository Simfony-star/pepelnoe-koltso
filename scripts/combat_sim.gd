extends Node

signal fired(origin: Vector3, target: Vector3, weapon: String, faction: int)
signal exploded(pos: Vector3, heavy: bool)
signal unit_ready(team: int, kind: String)
signal attacked(team: int, pos: Vector3)
signal unit_promoted(unit_id: int, rank: int, pos: Vector3)
signal ability_triggered(kind: String, pos: Vector3, team: int)
signal vehicle_wrecked(pos: Vector3, yaw: float, heavy: bool)
signal building_collapsed(center: Vector3, extent: Vector2)
signal infantry_blasted(pos: Vector3, blast_dir: Vector3, faction: int)
signal artillery_incoming(pos: Vector3)
signal attacker_spotted(pos: Vector3, team: int)
signal damaged(target_type: String, target_id: int, pos: Vector3, amount: float, team: int, is_infantry: bool, killed: bool, hit_dir: Vector3)
signal environment_damaged(ruin_idx: int, rect: Rect2i, center: Vector3, destroyed: bool)
signal boss_pulse(pos: Vector3, radius: float)
signal boss_pulse_warn(pos: Vector3, radius: float, duration: float)

const Motion := preload("res://scripts/combat_motion.gd")
const DATA := {
	"scout":{"title":"Самокатчик-разведчик","faction":0,"facility":"barracks","cost":55,"seconds":4.0,"hp":88,"range":2.6,"damage":11,"speed":6.8,"cooldown":0.72,"weapon":"blade"},
	"drone":{"title":"Дронщик","faction":0,"facility":"barracks","cost":95,"seconds":6.5,"hp":92,"range":11.2,"damage":23,"speed":3.9,"cooldown":1.32,"weapon":"pulse"},
	"streamer":{"title":"Стример","faction":0,"facility":"barracks","cost":72,"seconds":5.0,"hp":90,"range":5.7,"damage":10,"speed":6.2,"cooldown":0.66,"weapon":"rifle"},
	"buggy":{"title":"Кибер-багги","faction":0,"facility":"factory","cost":155,"seconds":8.0,"hp":200,"range":7.4,"damage":17,"speed":6.4,"cooldown":0.82,"weapon":"rifle"},
	"neuro":{"title":"Нейро-танк","faction":0,"facility":"factory","cost":260,"seconds":13.0,"hp":345,"range":10.2,"damage":42,"speed":3.2,"cooldown":1.70,"weapon":"beam"},
	"carrier":{"title":"Дрононосец","faction":0,"facility":"factory","cost":450,"seconds":18.0,"hp":510,"range":11.8,"damage":44,"speed":3.1,"cooldown":1.30,"weapon":"pulse"},
	"eva_mech":{"title":"Меха-Курьер «ЕВА-015»","faction":0,"facility":"factory","cost":850,"seconds":26.0,"hp":1150,"range":13.5,"damage":92,"speed":4.0,"cooldown":1.45,"weapon":"beam","splash":2.4,"uber":true},
	"alisa_hero":{"title":"Алиса «Кибер-Цундэре»","faction":0,"facility":"","cost":0,"seconds":0.0,"hp":360,"range":7.6,"damage":28,"speed":6.4,"cooldown":0.52,"weapon":"beam","hero":true},
	"survivor":{"title":"Выживальщик с перцовкой","faction":1,"facility":"barracks","cost":60,"seconds":4.5,"hp":108,"range":3.0,"damage":12,"speed":4.7,"cooldown":0.78,"weapon":"pulse"},
	"barista":{"title":"Бариста-огнемётчик","faction":1,"facility":"barracks","cost":90,"seconds":6.0,"hp":125,"range":4.4,"damage":10,"speed":4.2,"cooldown":0.57,"weapon":"flame"},
	"engineer":{"title":"Сеньор-инженер","faction":1,"facility":"barracks","cost":105,"seconds":7.0,"hp":100,"range":2.5,"damage":0,"speed":4.3,"cooldown":0.44,"weapon":"repair"},
	"apc":{"title":"Офисный БТР","faction":1,"facility":"factory","cost":175,"seconds":9.0,"hp":240,"range":7.8,"damage":23,"speed":4.5,"cooldown":1.15,"weapon":"shell"},
	"craft":{"title":"Тяжёлый крафт-танк","faction":1,"facility":"factory","cost":290,"seconds":15.0,"hp":410,"range":9.6,"damage":50,"speed":2.8,"cooldown":2.05,"weapon":"shell"},
	"howitzer":{"title":"Осадный ЖЭК","faction":1,"facility":"factory","cost":470,"seconds":19.0,"hp":540,"range":14.5,"damage":84,"speed":2.4,"cooldown":2.65,"weapon":"shell","splash":3.8},
	"mammoth_zhek":{"title":"Сверхтанк «Мамонт-ЖЭК»","faction":1,"facility":"factory","cost":900,"seconds":28.0,"hp":1450,"range":12.2,"damage":108,"speed":2.5,"cooldown":1.85,"weapon":"shell","splash":3.4,"uber":true},
	"rkn_rover":{"title":"Ровер-Коллектор","faction":2,"facility":"barracks","cost":65,"seconds":4.5,"hp":105,"range":4.2,"damage":12,"speed":6.0,"cooldown":0.74,"weapon":"pulse"},
	"rkn_censor":{"title":"Цензор-Дрон","faction":2,"facility":"barracks","cost":100,"seconds":6.5,"hp":95,"range":10.5,"damage":18,"speed":4.2,"cooldown":1.18,"weapon":"beam"},
	"rkn_enforcer":{"title":"Бот-Блокировщик","faction":2,"facility":"barracks","cost":95,"seconds":6.0,"hp":150,"range":5.2,"damage":12,"speed":4.4,"cooldown":0.68,"weapon":"rifle"},
	"rkn_firewall":{"title":"Броневик «Файрвол»","faction":2,"facility":"factory","cost":185,"seconds":9.0,"hp":265,"range":8.2,"damage":25,"speed":5.0,"cooldown":1.05,"weapon":"beam"},
	"rkn_obelisk":{"title":"Танк «Банхаммер»","faction":2,"facility":"factory","cost":330,"seconds":15.0,"hp":470,"range":11.2,"damage":56,"speed":3.0,"cooldown":1.90,"weapon":"beam","splash":2.2},
	"rkn_boss":{"title":"Гигантская Роскомнадзор-тян","faction":2,"facility":"","cost":0,"seconds":0.0,"hp":6500,"range":11.5,"damage":76,"speed":2.65,"cooldown":1.65,"weapon":"beam","splash":3.0,"uber":true,"boss":true},
	"gendo_mech":{"title":"Мех «БТИ-ЕВА-01» (Гендо)","faction":2,"facility":"","cost":0,"seconds":0.0,"hp":2600,"range":11.0,"damage":54,"speed":2.8,"cooldown":1.60,"weapon":"beam","splash":2.4,"uber":true,"boss":true}
}
const CAPTURE_SECONDS := 4.0
const REPAIR_PER_SECOND := 28.0
# A guard abandons targets further than this from its post, and walks back once
# it drifted away from that post.
const GUARD_LEASH := 18.0
const GUARD_RETURN := 1.6
# Spaced reroute attempts before a move order is dropped.
const MOVE_RETRIES := 3
const MAX_QUEUE := 5
const INVALID := Vector2i(-1,-1)
var units: Dictionary = {}
var queues: Dictionary = {}
var rally_points: Dictionary = {}
var ability_cd: Array[float] = [15.0, 45.0]
var pending_strikes: Array[Dictionary] = []
var match_stats := {"kills_0": 0, "losses_0": 0, "kills_1": 0, "losses_1": 0}
var local_team: int = 0
var last_counter_mult: float = 1.0
var pvp_mode: bool = false
var grid: Node
var economy: Node
var player_can_see := Callable()
var allowed_units: Array = []
var restrict_tech: bool = false
var ability_unlocked: bool = true
var custom_start_units: Array = []
var custom_enemy_start_units: Array = []
var _motion := Motion.new()


func is_unit_allowed(kind: String) -> bool:
	return (not restrict_tech) or (kind in allowed_units)


func setup(map: Node, model: Node) -> void:
	if is_instance_valid(economy) and economy.facility_lost.is_connected(_facility_lost):
		economy.facility_lost.disconnect(_facility_lost)
	grid = map
	economy = model
	units.clear()
	queues.clear()
	rally_points.clear()
	pending_strikes.clear()
	match_stats = {"kills_0": 0, "losses_0": 0, "kills_1": 0, "losses_1": 0}
	ability_cd.assign([15.0, 15.0] if pvp_mode else [12.0, 45.0])
	_motion.setup(grid,units,economy.slabs)
	economy.unit_occupancy = _motion.blocks
	economy.facility_lost.connect(_facility_lost)
	if not economy.upgrade_done.is_connected(_on_upgrade_done):
		economy.upgrade_done.connect(_on_upgrade_done)
	var pad := [Vector2i(5,4),Vector2i(7,4),Vector2i(5,7),Vector2i(8,7),Vector2i(4,6),Vector2i(7,6)]
	for team in 2:
		if economy.enemy_no_base and team != local_team and custom_enemy_start_units.is_empty():
			continue
		var team_side: int = economy.faction_for(team)
		var roster: Array = []
		if team == local_team and not custom_start_units.is_empty():
			roster = custom_start_units.duplicate()
		elif team != local_team and not custom_enemy_start_units.is_empty():
			roster = custom_enemy_start_units.duplicate()
		else:
			var base_roster := ["rkn_rover","rkn_censor","rkn_enforcer","rkn_firewall"] if team_side == 2 else (["scout","drone","streamer","buggy"] if team_side == 0 else ["survivor","barista","engineer","apc"])
			for k: String in base_roster:
				if is_unit_allowed(k):
					roster.append(k)
			if roster.is_empty():
				for k: Variant in allowed_units:
					var ks := str(k)
					if DATA.has(ks) and int(DATA[ks].faction) == team_side:
						roster.append(ks)
						break
			while roster.size() > 0 and roster.size() < 3:
				roster.append(roster[0])
		var kr_layout: bool = str(grid.map_id) == "kremlin_finale"
		var kr_anchor: Vector2i = grid.yard_anchor(team, team_side) if kr_layout else Vector2i.ZERO
		var kr_pad_south := [Vector2i(-1, -2), Vector2i(1, -2), Vector2i(3, -2), Vector2i(0, -3), Vector2i(2, -3), Vector2i(-2, -1)]
		var kr_pad_north := [Vector2i(-1, 4), Vector2i(1, 4), Vector2i(3, 4), Vector2i(0, 5), Vector2i(2, 5), Vector2i(-2, 3)]
		for i in roster.size():
			var c: Vector2i
			if kr_layout:
				var kpad: Array = kr_pad_south if team == 0 else kr_pad_north
				c = kr_anchor + kpad[i % kpad.size()]
			else:
				var base_c: Vector2i = pad[i % pad.size()]
				c = base_c if team == 0 else Vector2i(grid.CELLS - 1, grid.CELLS - 1) - base_c
			if not grid.is_walkable(c):
				c = _nearest_free_cell(c)
			_spawn(str(roster[i]), team, c)


func _nearest_free_cell(anchor: Vector2i) -> Vector2i:
	if grid.is_inside(anchor) and grid.is_walkable(anchor):
		return anchor
	for r in range(1, 6):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := anchor + Vector2i(dx, dz)
				if grid.is_inside(c) and grid.is_walkable(c):
					return c
	return anchor


func _on_upgrade_done(team: int, key: String) -> void:
	if key != "armor":
		return
	for u: Dictionary in units.values():
		if int(u.team) == team and not bool(DATA[u.kind].get("boss", false)):
			var bonus := float(DATA[u.kind].hp) * 0.20
			u.max_hp = float(u.max_hp) + bonus
			u.hp = float(u.hp) + bonus


func _spawn(kind: String, team: int, cell: Vector2i) -> Dictionary:
	if not grid.is_walkable(cell):
		return {}
	var id: int = economy.allocate_unit_id()
	var d: Dictionary = DATA[kind]
	var p: Vector3 = grid.cell_center(cell)
	var is_boss_u: bool = bool(d.get("boss", false))
	var scaled_hp: float = float(d.hp) if is_boss_u else float(d.hp) * float(economy.armor_mult(team))
	var u := {"id":id,"kind":kind,"team":team,"faction":d.faction,"hp":scaled_hp,"max_hp":scaled_hp,
		"pos":p,"yaw":1.7 if team==0 else -1.6,"home":p,"order":"guard","job":"idle","progress":0.0,
		"target_type":"","target_id":-1,"dest":cell,"walk_goal":INVALID,"path":PackedVector3Array(),
		"index":0,"leg":cell,"retry":0.0,"scan":0.0,"reload":0.0,"patrol":[],"patrol_index":0,"stuck":0,
		"waypoint":INVALID,"priority":"balanced","retreating":false,"rally_wait":0.0,
		"kills":0,"rank":0,"emp_timer":0.0,"aggro_timer":0.0,"waypoints_q":[]}
	if is_boss_u:
		u["boss_pulse_cd"] = 9.5 if kind == "gendo_mech" else 11.0
		u["boss_summon_cd"] = 24.0 if kind == "gendo_mech" else 22.0
		u["boss_ai_cd"] = 1.8 if kind == "gendo_mech" else 2.0
	units[id] = u
	return u


func train_reason(kind: String, team: int=0) -> String:
	if not DATA.has(kind): return "Неизвестный тип отряда"
	var d: Dictionary = DATA[kind]
	if d.faction != economy.faction_for(team): return "Другая фракция"
	if not is_unit_allowed(kind): return "Откроется в следующих миссиях"
	var have := false
	var free := false
	for b: Dictionary in economy.buildings.values():
		if b.team==team and not bool(b.get("ally", false)) and b.ready and b.kind==d.facility:
			have = true
			var q: Dictionary = queues.get(b.id, {})
			var q_len: int = (q.get("items", []) as Array).size()
			if q_len < MAX_QUEUE:
				free = true
	if not have:
		return TranslationServer.translate("Нужен %s") % str(economy.building_title("barracks", economy.faction_for(team))).to_lower() if d.facility == "barracks" else "Нужен готовый завод"
	if not free: return TranslationServer.translate("Очередь производства заполнена (макс. %d)") % MAX_QUEUE
	if economy.balances[team]<d.cost: return "Недостаточно средств"
	return ""


func can_train(kind: String, team: int = 0) -> bool:
	return train_reason(kind, team).is_empty()


func train(kind: String, team: int=0) -> bool:
	var reason := train_reason(kind,team)
	if not reason.is_empty():
		economy._notify_team(team, reason)
		return false
	var d: Dictionary = DATA[kind]
	var best_id := -1
	var best_len := MAX_QUEUE + 1
	for b: Dictionary in economy.buildings.values():
		if b.team==team and not bool(b.get("ally", false)) and b.ready and b.kind==d.facility:
			var q: Dictionary = queues.get(b.id, {})
			var q_len: int = (q.get("items", []) as Array).size()
			if q_len < best_len:
				best_len = q_len
				best_id = int(b.id)
	if best_id < 0 or best_len >= MAX_QUEUE:
		return false
	if not economy.pay(team,d.cost): return false
	if not queues.has(best_id):
		queues[best_id] = {"kind":kind,"items":[kind],"progress":0.0,"team":team}
	else:
		var items: Array = queues[best_id].items
		items.append(kind)
	economy._notify_team(team, TranslationServer.translate("В очереди (%d/%d) · %s") % [best_len + 1, MAX_QUEUE, String(TranslationServer.translate(str(d.title)))])
	return true


func set_rally(building_id: int, cell: Vector2i, team: int = 0) -> bool:
	var b: Dictionary = economy.buildings.get(building_id, {})
	if b.is_empty() or int(b.team) != team or bool(b.get("ally", false)) or b.kind not in ["barracks", "factory"]:
		return false
	if not grid.is_inside(cell) or not grid.is_walkable(cell):
		return false
	rally_points[building_id] = cell
	return true


func ability_cooldown_max(team: int = 0) -> float:
	var f: int = economy.faction_for(team)
	if is_instance_valid(economy) and economy.player_no_base and team == local_team:
		return 32.0 if f == 0 else 35.0
	return 55.0 if f == 0 else (58.0 if f == 2 else 60.0)


func ability_title(team: int = 0) -> String:
	var f: int = economy.faction_for(team)
	var raw := "EMP-дроны" if f == 0 else ("Блокировка 451" if f == 2 else "Артудар ЖКХ")
	return String(TranslationServer.translate(raw))


func can_use_ability(team: int = 0) -> bool:
	return ability_unlocked and ability_cd[team] <= 0.001


func use_ability(world_pos: Vector3, team: int = 0) -> bool:
	if not ability_unlocked or ability_cd[team] > 0.001:
		return false
	var side: int = economy.faction_for(team)
	ability_cd[team] = ability_cooldown_max(team)
	if side == 0:
		# Zoomers: EMP Drone Pulse — disables enemy turrets (8.5s), stuns vehicles (6.5s), and overloads bosses (4.0s + 360 dmg)
		var radius := 11.5
		for b: Dictionary in economy.buildings.values():
			if b.team != team and b.kind == "turret" and _motion.separation(world_pos, b) <= radius:
				b["emp_timer"] = 8.5
		for uid in units.keys().duplicate():
			if not units.has(uid):
				continue
			var u: Dictionary = units[uid]
			if int(u.team) != team and Vector3(u.pos).distance_to(world_pos) <= radius:
				if bool(DATA[u.kind].get("boss", false)):
					u["boss_pulse_windup"] = 0.0
					u["boss_pulse_cd"] = maxf(float(u.get("boss_pulse_cd", 0.0)), 6.0)
					u["emp_timer"] = maxf(float(u.get("emp_timer", 0.0)), 4.0)
					_damage("unit", u, 360.0, -1)
				elif DATA[u.kind].facility == "factory":
					u["emp_timer"] = 6.5
		ability_triggered.emit("emp", world_pos, team)
	elif side == 2:
		# RKN: Protocol 451 — locks down enemy turrets (7.5s), stuns vehicles (5.5s), and zaps nearby enemies!
		var radius := 11.0
		for b: Dictionary in economy.buildings.values():
			if b.team != team and b.kind == "turret" and _motion.separation(world_pos, b) <= radius:
				b["emp_timer"] = 7.5
		for uid in units.keys().duplicate():
			if not units.has(uid):
				continue
			var u: Dictionary = units[uid]
			if int(u.team) != team:
				var d := Vector3(u.pos).distance_to(world_pos)
				if d <= radius and DATA[u.kind].facility == "factory":
					u["emp_timer"] = 5.5
				if d <= 8.5:
					_damage("unit", u, 95.0, -1)
		ability_triggered.emit("emp", world_pos, team)
	else:
		# Millennials: 3-shell heavy artillery barrage
		var offsets := [Vector3.ZERO, Vector3(2.8, 0.0, -2.2), Vector3(-2.6, 0.0, 2.4)]
		for i in offsets.size():
			pending_strikes.append({"pos": world_pos + offsets[i], "team": team, "delay": 0.45 + i * 0.55})
		ability_triggered.emit("artillery", world_pos, team)
	return true


func _facility_lost(id: int) -> void:
	queues.erase(id)
	rally_points.erase(id)


func _produce(dt: float) -> void:
	for id in queues.keys():
		var b: Dictionary = economy.buildings.get(id,{})
		var q: Dictionary = queues[id]
		var items: Array = q.get("items", [])
		if b.is_empty() or b.team!=q.team or not b.ready or items.is_empty():
			queues.erase(id)
			continue
		var cur_kind: String = str(items[0])
		q.kind = cur_kind
		q.progress = minf(1.0,q.progress+dt*economy.rate_for(q.team)/float(DATA[cur_kind].seconds))
		if q.progress<1.0-0.000001: continue
		q.progress = 1.0
		var exit: Vector2i = economy.free_dock(b.rect)
		if exit==INVALID: continue
		var spawned := _spawn(cur_kind,q.team,exit)
		items.pop_front()
		if items.is_empty():
			queues.erase(id)
		else:
			q.kind = str(items[0])
			q.progress = 0.0
		if not spawned.is_empty() and rally_points.has(id):
			var rcell: Vector2i = rally_points[id]
			if grid.is_walkable(rcell):
				command_attack_move([int(spawned.id)], rcell, false, int(q.team))
		unit_ready.emit(q.team,cur_kind)
		economy._notify_team(int(q.team), String(TranslationServer.translate("Готов · ")) + String(TranslationServer.translate(str(DATA[cur_kind].title))))


func _selected(ids: Array, team: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for id in ids:
		var u: Dictionary = units.get(id,{})
		if not u.is_empty() and u.team==team and not seen.has(id):
			seen[id] = true
			result.append(u)
	return result


func command_move(ids: Array, cell: Vector2i, queue_wp: bool = false, team: int = 0) -> bool:
	return _command_travel(ids, cell, "move", queue_wp, team)


func command_attack_move(ids: Array, cell: Vector2i, queue_wp: bool = false, team: int = 0) -> bool:
	return _command_travel(ids, cell, "intercept", queue_wp, team)


func command_hold(ids: Array, team: int = 0) -> bool:
	var count := 0
	for u in _selected(ids, team):
		_stand(u)
		u.order = "hold"
		count += 1
	return count > 0


func _command_travel(ids: Array, cell: Vector2i, move_order: String, queue_wp: bool = false, team: int = 0) -> bool:
	if not grid.is_walkable(cell): return false
	var group := _selected(ids, team)
	if group.is_empty(): return false
	if queue_wp:
		var queued := 0
		for u in group:
			if u.order in ["move", "intercept"]:
				(u.waypoints_q as Array).append({"cell": cell, "order": move_order})
				queued += 1
		if queued > 0:
			return true
	# Smart formation: heavy armor forms the front rank facing march direction, infantry behind!
	var avg_pos := Vector3.ZERO
	for u in group:
		avg_pos += Vector3(u.pos)
	avg_pos /= float(group.size())
	var target_world: Vector3 = grid.cell_center(cell)
	var march := Vector2(target_world.x - avg_pos.x, target_world.z - avg_pos.z)
	if march.length_squared() > 0.01:
		march = march.normalized()
	else:
		march = Vector2(0.0, 1.0)
	group.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ah := 1 if DATA[a.kind].facility == "factory" else 0
		var bh := 1 if DATA[b.kind].facility == "factory" else 0
		return ah > bh)
	var width := maxi(2,ceili(sqrt(float(group.size())))+1)
	var spots: Array[Vector2i] = []
	var occupied := {}
	for other: Dictionary in units.values():
		if other.id not in ids:
			occupied[grid.world_to_cell(other.pos)] = true
	for h: Dictionary in economy.harvesters.values():
		occupied[grid.world_to_cell(h.pos)] = true
	for z in range(-width,width+1):
		for x in range(-width,width+1):
			var c := cell+Vector2i(x,z)
			if grid.is_walkable(c) and not occupied.has(c): spots.append(c)
	spots.sort_custom(func(a: Vector2i,b: Vector2i)->bool:
		var da := Vector2(a - cell)
		var db := Vector2(b - cell)
		var fa := da.length_squared() - da.dot(march) * 1.4
		var fb := db.length_squared() - db.dot(march) * 1.4
		return fa < fb)
	var count := 0
	for u in group:
		for c in spots:
			if _motion.plan(u,c):
				u.dest = c
				u.job = "move"
				u.order = move_order
				u.target_type = ""
				u.target_id = -1
				u.progress = 0.0
				u.retry = 0.0
				u.stuck = 0
				(u.waypoints_q as Array).clear()
				spots.erase(c)
				count += 1
				break
	return count>0


func _entity(type: String,id: int) -> Dictionary:
	match type:
		"unit": return units.get(id,{})
		"building": return economy.buildings.get(id,{})
		"harvester": return economy.harvesters.get(id,{})
	return {}


func command_target(ids: Array,type: String,id: int, team: int = 0) -> bool:
	var t := _entity(type,id)
	if t.is_empty(): return false
	var at := _motion.target_position(t)
	var count := 0
	for u in _selected(ids, team):
		var action := "attack"
		if t.team==u.team:
			if u.kind!="engineer" or t.id==u.id or t.hp>=t.max_hp: continue
			action = "repair"
		elif u.kind=="engineer":
			if type=="unit": continue
			action = "capture"
		_motion.stop(u)
		(u.waypoints_q as Array).clear()
		u.order = "target"
		u.job = action
		u.target_type = type
		u.target_id = id
		u.progress = 0.0
		u.scan = 0.0
		u["aggro_timer"] = 0.0
		u["last_known_pos"] = at
		u["target_unseen_t"] = 0.0
		u.retry = 0.0
		u.stuck = 0
		var v := at - Vector3(u.pos)
		if v.x * v.x + v.z * v.z > 0.04:
			u.yaw = atan2(v.x, v.z)
		var reach := float(DATA[u.kind].range)
		if not (_motion.separation(u.pos, t) <= reach and _motion.clear_shot(u.pos, t)):
			u.retry = 0.22 if _motion.approach(u, t, reach) else 0.15
		count += 1
	return count>0


func advance(dt: float) -> void:
	if not is_finite(dt) or dt<=0 or not is_instance_valid(grid): return
	while dt>0.000001:
		var step := minf(0.13,dt)
		_step(step)
		dt -= step


func _step(dt: float) -> void:
	for tm in 2:
		ability_cd[tm] = maxf(0.0, ability_cd[tm] - dt)
	for i in range(pending_strikes.size() - 1, -1, -1):
		var st: Dictionary = pending_strikes[i]
		st.delay = float(st.delay) - dt
		if float(st.delay) <= 0.44 and not bool(st.get("launched", false)):
			st["launched"] = true
			artillery_incoming.emit(Vector3(st.pos))
		if float(st.delay) <= 0.0:
			_detonate_artillery(Vector3(st.pos), int(st.team))
			pending_strikes.remove_at(i)
	economy.advance_metro_capture(units, dt)
	economy.advance_crates(units, dt)
	grid.advance_bridges(dt, units)
	_check_mines()
	_produce(dt)
	_motion.rebuild_hash()
	for id in units.keys():
		var u: Dictionary = units.get(id,{})
		if u.is_empty(): continue
		u.reload = maxf(0,u.reload-dt)
		u.retry -= dt
		u.scan -= dt
		u["aggro_timer"] = maxf(0.0, float(u.get("aggro_timer", 0.0)) - dt)
		u["kite_cd"] = maxf(0.0, float(u.get("kite_cd", 0.0)) - dt)
		if bool(DATA[u.kind].get("uber", false)) and not bool(DATA[u.kind].get("boss", false)) and float(u.hp) > 0.0 and float(u.hp) < float(u.max_hp):
			u.hp = minf(float(u.max_hp), float(u.hp) + 10.0 * dt)
		elif bool(DATA[u.kind].get("hero", false)) and float(u.hp) > 0.0 and float(u.hp) < float(u.max_hp):
			if Time.get_ticks_msec() - int(u.get("hit_flash_ms", 0)) >= 4500:
				u.hp = minf(float(u.max_hp), float(u.hp) + 12.0 * dt)
		var emp: float = float(u.get("emp_timer", 0.0))
		if emp > 0.0:
			u.emp_timer = maxf(0.0, emp - dt)
			continue
		if bool(DATA[u.kind].get("boss", false)):
			_advance_boss(u, dt)
		if u.order=="move":
			_go(u,u.dest,dt)
		elif u.order=="intercept":
			_intercept(u,dt)
		elif u.order=="assault":
			_assault(u,dt)
		elif u.order=="target":
			var t := _entity(u.target_type,u.target_id)
			if t.is_empty() or ((u.job=="repair") != (t.team==u.team)):
				_stand(u)
			elif t.team!=u.team and not _detected(u.team,u.target_type,t.id):
				var unseen_t: float = float(u.get("target_unseen_t", 0.0)) + dt
				u["target_unseen_t"] = unseen_t
				var lkp: Vector3 = Vector3(u.get("last_known_pos", _motion.target_position(t)))
				if unseen_t > 6.5 or Vector3(u.pos).distance_to(lkp) <= 3.0:
					_finish_blind_chase(u)
				else:
					_go_chase_blind(u, lkp, dt)
			else:
				u["last_known_pos"] = _motion.target_position(t)
				u["target_unseen_t"] = 0.0
				_act(u,t,dt)
		elif u.order=="hold":
			_hold(u, dt)
		else:
			_passive(u,dt)
	_motion.resolve_overlaps(dt, economy.harvesters)
	for b: Dictionary in economy.buildings.values():
		var b_emp: float = float(b.get("emp_timer", 0.0))
		if b_emp > 0.0:
			b["emp_timer"] = maxf(0.0, b_emp - dt)
			continue
		if b.kind=="turret" and b.ready and b.powered: _turret(b,dt)


func _blast_environment(pos: Vector3, radius: float, amount: float) -> void:
	if not is_instance_valid(grid) or not grid.has_method("damage_ruins_near"):
		return
	var hits: Array[Dictionary] = grid.damage_ruins_near(pos, radius, amount)
	for h: Dictionary in hits:
		environment_damaged.emit(int(h.idx), h.rect as Rect2i, Vector3(h.center), bool(h.destroyed))


func _detonate_artillery(pos: Vector3, team: int) -> void:
	exploded.emit(pos, true)
	_blast_environment(pos, 9.0, 145.0)
	var b_idx: int = grid.bridge_near(pos, 8.5)
	if b_idx >= 0:
		grid.damage_bridge(b_idx, 140.0)
	var radius := 8.5
	for id in units.keys():
		var u: Dictionary = units.get(id, {})
		if u.is_empty() or int(u.team) == team: continue
		var d: float = Vector3(u.pos).distance_to(pos)
		if d <= radius:
			var base_art_dmg := 165.0 if bool(DATA[u.kind].get("boss", false)) else 65.0
			_damage("unit", u, base_art_dmg * lerpf(1.0, 0.45, d / radius))
	for id in economy.buildings.keys():
		var b: Dictionary = economy.buildings.get(id, {})
		if b.is_empty() or int(b.team) == team: continue
		var d: float = _motion.separation(pos, b)
		if d <= radius:
			_damage("building", b, 90.0 * lerpf(1.0, 0.45, d / radius))
	for id in economy.harvesters.keys():
		var h: Dictionary = economy.harvesters.get(id, {})
		if h.is_empty() or int(h.team) == team: continue
		var d: float = Vector3(h.pos).distance_to(pos)
		if d <= radius:
			_damage("harvester", h, 65.0 * lerpf(1.0, 0.45, d / radius))


func _check_mines() -> void:
	if economy.mines.is_empty():
		return
	for mc: Vector2i in economy.mines.keys():
		var m: Dictionary = economy.mines[mc]
		if float(m.arm) > 0.0:
			continue
		var mpos: Vector3 = m.pos
		var mteam: int = int(m.team)
		var tripped := false
		for u: Dictionary in units.values():
			if int(u.team) != mteam and Vector3(u.pos).distance_squared_to(mpos) <= 2.9:
				tripped = true
				break
		if not tripped:
			for h: Dictionary in economy.harvesters.values():
				if int(h.team) != mteam and Vector3(h.pos).distance_squared_to(mpos) <= 3.1:
					tripped = true
					break
		if tripped:
			economy.mines.erase(mc)
			economy.mine_detonated.emit(mpos, mteam)
			exploded.emit(mpos, true)
			_blast_environment(mpos, 5.5, 115.0)
			var b_idx: int = grid.bridge_near(mpos, 5.5)
			if b_idx >= 0:
				grid.damage_bridge(b_idx, 85.0)
			for uid in units.keys():
				var ou: Dictionary = units.get(uid, {})
				if ou.is_empty() or int(ou.team) == mteam: continue
				var d: float = Vector3(ou.pos).distance_to(mpos)
				if d <= 3.4:
					_damage("unit", ou, 165.0 * lerpf(1.0, 0.45, d / 3.4))
			for hid in economy.harvesters.keys():
				var oh: Dictionary = economy.harvesters.get(hid, {})
				if oh.is_empty() or int(oh.team) == mteam: continue
				var d: float = Vector3(oh.pos).distance_to(mpos)
				if d <= 3.4:
					_damage("harvester", oh, 150.0)


func _stand(u: Dictionary) -> void:
	_motion.stop(u)
	if pvp_mode:
		u.home = u.pos
	u.order = "guard"
	u.job = "idle"
	u.target_type = ""
	u.target_id = -1
	u.progress = 0.0
	u.scan = 0.0
	u.stuck = 0
	u.waypoint = INVALID
	u.retreating = false
	u.rally_wait = 0.0
	u["aggro_timer"] = 0.0
	u["avoid_crowd"] = false
	(u.waypoints_q as Array).clear()


func _give_up_move(u: Dictionary) -> void:
	var was_moving: bool = u.order=="move"
	_stand(u)
	# _stand clears the counter, so a squad hears this once per failed order.
	if was_moving and is_instance_valid(economy):
		economy._notify_team(int(u.team), "Отряд остановлен: к цели нет прохода")


func _hold(u: Dictionary, dt: float) -> void:
	var t := _entity(u.target_type, u.target_id)
	var reach: float = float(DATA[u.kind].range)
	if u.scan <= 0.0 or t.is_empty() or t.team == u.team or _motion.separation(u.pos, t) > reach or not _detected(u.team, u.target_type, t.id):
		var found := _scan(u.pos, u.team, reach, Rect2i(), str(u.target_type), int(u.target_id), str(u.kind)) if u.kind != "engineer" else {}
		t = found.get("entity", {})
		u.target_type = "" if t.is_empty() else str(found.type)
		u.target_id = -1 if t.is_empty() else int(t.id)
		u.scan = 0.30
	if not t.is_empty() and _motion.separation(u.pos, t) <= reach and _motion.clear_shot(u.pos, t):
		u.job = "attack"
		_act(u, t, dt)
	else:
		u.job = "idle"
		if str(u.kind) == "engineer" and str(u.order) in ["idle", "guard"] and is_instance_valid(economy):
			for rb: Dictionary in economy.buildings.values():
				if int(rb.team) == int(u.team) and bool(rb.get("repair_target", false)) and float(rb.hp) < float(rb.max_hp) - 0.5:
					if _motion.separation(u.pos, rb) <= 8.5:
						command_target([int(u.id)], "building", int(rb.id), int(u.team))
						return
		var rnk: int = int(u.get("rank", 0))
		if rnk > 0 and float(u.hp) < float(u.max_hp):
			u.hp = minf(float(u.max_hp), float(u.hp) + 3.5 * float(rnk) * dt)


func _go_chase_blind(u: Dictionary, lkp: Vector3, dt: float) -> void:
	var goal_cell: Vector2i = _nearest_free_cell(grid.world_to_cell(lkp))
	if not grid.is_walkable(goal_cell):
		_stand(u)
		return
	if u.walk_goal != goal_cell:
		if u.retry > 0.0:
			return
		u.retry = 0.45
		if not _motion.plan(u, goal_cell):
			u.stuck = int(u.stuck) + 1
			if u.stuck >= MOVE_RETRIES:
				_stand(u)
			return
		u.stuck = 0
	var walk_speed: float = float(DATA[u.kind].speed) * float(economy.speed_mult(int(u.team)))
	var status: int = _motion.walk(u, walk_speed, dt)
	if status == 1:
		_finish_blind_chase(u)
	elif status == -1:
		u.walk_goal = INVALID


func _finish_blind_chase(u: Dictionary) -> void:
	if str(u.kind) != "engineer":
		var found := _scan(u.pos, int(u.team), maxf(float(DATA[u.kind].range) + 4.5, 11.5), Rect2i(), "", -1, str(u.kind))
		var scanned: Dictionary = found.get("entity", {})
		if not scanned.is_empty():
			u.target_type = str(found.type)
			u.target_id = int(scanned.id)
			u["last_known_pos"] = _motion.target_position(scanned)
			u["target_unseen_t"] = 0.0
			u.retry = 0.0
			return
	_stand(u)


func _walk_home(u: Dictionary, dt: float) -> void:
	var home_cell: Vector2i = grid.world_to_cell(u.home)
	if u.walk_goal!=home_cell:
		if u.retry>0: return
		u.retry = 0.55
		if not _motion.plan(u,home_cell): return
	var status := _motion.walk(u,DATA[u.kind].speed * float(economy.speed_mult(int(u.team))),dt)
	if status==-1: u.walk_goal = INVALID


func _go(u: Dictionary, dest: Vector2i, dt: float) -> void:
	if u.order=="move" and not grid.is_walkable(dest):
		if not _replace_move_goal(u,dest):
			_give_up_move(u)
			return
		dest = u.dest
	if u.walk_goal!=dest:
		if u.retry>0: return
		u.retry = 0.55
		var planned_ok: bool = _motion.plan_around_crowd(u, dest, 3.6) if bool(u.get("avoid_crowd", false)) else _motion.plan(u, dest)
		if not planned_ok:
			u.stuck = int(u.stuck)+1
			# A route cut off behind new walls does not reopen by itself, so the
			# squad is stopped with a notice instead of standing frozen forever.
			if u.stuck>=MOVE_RETRIES:
				if u.order=="move" and _replace_move_goal(u,dest): return
				_give_up_move(u)
			return
		u["avoid_crowd"] = false
		u.stuck = 0
	var status := _motion.walk(u,DATA[u.kind].speed * float(economy.speed_mult(int(u.team))),dt)
	if status == -1:
		u.walk_goal = INVALID
		u.retry = minf(float(u.retry), 0.12)
		u["avoid_crowd"] = true
		return
	if status!=1: return
	if u.order=="patrol":
		u.patrol_index = (int(u.patrol_index)+1)%u.patrol.size()
		u.retry = 1.0
		u.stuck = 0
	else:
		var q_arr: Array = u.get("waypoints_q", [])
		if not q_arr.is_empty():
			var nxt: Dictionary = q_arr.pop_front()
			var nc: Vector2i = nxt.cell
			if grid.is_walkable(nc) and _motion.plan(u, nc):
				u.dest = nc
				u.order = str(nxt.order)
				u.job = "move"
				return
		_stand(u)


func _replace_move_goal(u: Dictionary, blocked: Vector2i) -> bool:
	var taken := {}
	for other: Dictionary in units.values():
		if other.id==u.id: continue
		taken[grid.world_to_cell(other.pos)] = true
		taken[other.walk_goal] = true
		if other.order=="move": taken[other.dest] = true
	for h: Dictionary in economy.harvesters.values():
		taken[grid.world_to_cell(h.pos)] = true
		taken[h.goal] = true
	var alternatives: Array[Vector2i] = []
	for z in range(-4,5):
		for x in range(-4,5):
			var c := blocked+Vector2i(x,z)
			if grid.is_walkable(c) and not taken.has(c):
				alternatives.append(c)
	var origin: Vector2i = grid.world_to_cell(u.pos)
	alternatives.sort_custom(func(a: Vector2i,b: Vector2i)->bool:
		var da := blocked.distance_squared_to(a)
		var db := blocked.distance_squared_to(b)
		return da<db if da!=db else origin.distance_squared_to(a)<origin.distance_squared_to(b))
	for c in alternatives:
		if _motion.plan(u,c):
			u.dest = c
			return true
	return false


func _passive(u: Dictionary,dt: float) -> void:
	var t := _entity(u.target_type,u.target_id)
	var aggro_active: bool = float(u.get("aggro_timer", 0.0)) > 0.0 and not t.is_empty() and int(t.team) != int(u.team) and _detected(u.team, u.target_type, t.id) and _motion.separation(u.pos, t) <= 22.0
	if u.scan<=0.0 or (not t.is_empty() and (t.team==u.team or not _detected(u.team,u.target_type,t.id))):
		var previous: int = u.target_id
		var found := _scan(u.pos,u.team,maxf(float(DATA[u.kind].range)+2.8,9.0),Rect2i(),str(u.target_type),int(u.target_id),str(u.kind)) if u.kind!="engineer" else {}
		var scanned: Dictionary = found.get("entity",{})
		if not scanned.is_empty() and u.team==1 and _motion.separation(u.home,scanned)>GUARD_LEASH:
			scanned = {}
		if not scanned.is_empty():
			t = scanned
			u.target_type = str(found.type)
			u.target_id = int(t.id)
		elif not aggro_active:
			t = {}
			u.target_type = ""
			u.target_id = -1
		if previous!=u.target_id:
			_motion.stop(u)
			u.retry = 0.0
		u.scan = 0.22+float(int(u.id)%3)*0.05
	if not t.is_empty():
		u.job = "attack"
		_act(u,t,dt)
	elif u.order=="patrol":
		u.job = "patrol"
		_go(u,u.patrol[u.patrol_index],dt)
	else:
		u.job = "idle"
		if str(u.kind) == "engineer" and str(u.order) in ["idle", "guard"] and is_instance_valid(economy):
			for rb: Dictionary in economy.buildings.values():
				if int(rb.team) == int(u.team) and bool(rb.get("repair_target", false)) and float(rb.hp) < float(rb.max_hp) - 0.5:
					if _motion.separation(u.pos, rb) <= 8.5:
						command_target([int(u.id)], "building", int(rb.id), int(u.team))
						return
		var rnk: int = int(u.get("rank", 0))
		if rnk > 0 and float(u.hp) < float(u.max_hp):
			u.hp = minf(float(u.max_hp), float(u.hp) + 3.5 * float(rnk) * dt)
		if _motion.mid_leg(u):
			_motion.walk(u,DATA[u.kind].speed,dt)
		elif u.team==1 and u.order=="guard" and u.pos.distance_to(u.home)>GUARD_RETURN:
			# Guards pushed off their post walk back instead of idling wherever
			# the last defence order left them.
			_walk_home(u,dt)


func _scan(at: Vector3,team: int,reach: float, shooter_rect := Rect2i(), sticky_type: String = "", sticky_id: int = -1, shooter_kind: String = "") -> Dictionary:
	var best := INF
	var selected := {}
	var ally_targets := {}
	for au: Dictionary in units.values():
		if int(au.team) == team and int(au.target_id) >= 0 and not str(au.target_type).is_empty():
			ally_targets[str(au.target_type) + ":" + str(int(au.target_id))] = true
	var anti_armor := shooter_kind in ["neuro", "craft", "howitzer", "drone", "eva_mech", "mammoth_zhek", "gendo_mech"]
	var anti_inf := shooter_kind in ["barista", "streamer", "buggy", "apc"]
	for type: String in ["unit","building","harvester"]:
		var population: Dictionary = units if type=="unit" else (economy.buildings if type=="building" else economy.harvesters)
		for t: Dictionary in population.values():
			if t.team==team: continue
			if type=="building" and bool(t.get("repair_target", false)): continue
			var dist := _motion.separation(at,t)
			if dist>reach: continue
			var bias := 0.0
			if type == "unit":
				var is_boss_t := bool(DATA[t.kind].get("boss", false))
				bias = -2.5 if is_boss_t else (-1.8 if t.kind == "engineer" else 0.0)
				var t_is_armor := str(DATA[t.kind].facility) == "factory" or is_boss_t
				if anti_armor and t_is_armor:
					bias -= 2.0
				elif anti_inf and not t_is_armor:
					bias -= 1.6
			elif type == "harvester":
				bias = -1.0 if anti_armor else 1.4
			else:
				var powered_turret: bool = str(t.kind) == "turret" and bool(t.get("ready", false)) and bool(t.get("powered", false))
				if powered_turret:
					bias = -1.2 if anti_armor else 1.0
				else:
					bias = 3.6
			var max_hp := maxf(1.0, float(t.get("max_hp", 1.0)))
			var hp_ratio := clampf(float(t.get("hp", max_hp)) / max_hp, 0.0, 1.0)
			# Focus-fire bonus: prioritize wounded targets and coordinate with nearby allies.
			var wound_bonus := (1.0 - hp_ratio) * 3.6
			var squad_focus := -1.4 if ally_targets.has(type + ":" + str(int(t.id))) else 0.0
			var score := dist + bias - wound_bonus + squad_focus
			if type == sticky_type and int(t.id) == sticky_id:
				score -= 1.6
			if score<best and _detected(team,type,t.id) and _motion.clear_shot(at,t,shooter_rect):
				best = score
				selected = {"type":type,"entity":t}
	return selected


func _detected(team: int,type: String,id: int) -> bool:
	return pvp_mode or team!=0 or not player_can_see.is_valid() or bool(player_can_see.call(type,id))


func _intercept(u: Dictionary, dt: float) -> void:
	var t := _entity(u.target_type, u.target_id)
	var aggro_active: bool = float(u.get("aggro_timer", 0.0)) > 0.0 and not t.is_empty() and int(t.team) != int(u.team) and _detected(u.team, u.target_type, t.id) and _motion.separation(u.pos, t) <= 22.0
	if u.scan <= 0.0 or (not t.is_empty() and t.team == u.team):
		var found := _scan(u.pos, u.team, maxf(float(DATA[u.kind].range) + 4.8, 12.5), Rect2i(), str(u.target_type), int(u.target_id), str(u.kind)) if u.kind != "engineer" else {}
		var scanned: Dictionary = found.get("entity", {})
		if not scanned.is_empty():
			t = scanned
			u.target_type = str(found.type)
			u.target_id = int(t.id)
		elif not aggro_active:
			t = {}
			u.target_type = ""
			u.target_id = -1
		u.scan = 0.30 + float(int(u.id) % 3) * 0.06
	if not t.is_empty():
		u.job = "attack"
		_act(u, t, dt)
		return
	u.job = "move"
	_go(u, u.dest, dt)


func launch_assault(ids: Array) -> void:
	launch_wave(ids, INVALID, "balanced")


func launch_wave(ids: Array, waypoint: Vector2i = INVALID, priority: String = "balanced") -> void:
	for id in ids:
		var u: Dictionary = units.get(id,{})
		if u.is_empty() or u.team!=1 or DATA[u.kind].damage<=0: continue
		_motion.stop(u)
		u.order = "assault"
		u.job = "attack"
		u.target_type = ""
		u.target_id = -1
		u.waypoint = waypoint
		u.priority = priority
		u.retreating = false
		u.rally_wait = 0.0
		u.scan = 0.0
		u.retry = 0.0
		u.stuck = 0


func _assault(u: Dictionary,dt: float) -> void:
	var wp: Vector2i = u.get("waypoint", INVALID)
	if wp != INVALID:
		var wp_world: Vector3 = grid.cell_center(wp)
		if u.pos.distance_to(wp_world) <= 5.2:
			# Fast vanguard pauses briefly at the bridge staging point so slower tanks catch up.
			var wait_for_heavy := false
			if float(DATA[u.kind].speed) > 4.8 and float(u.get("rally_wait", 0.0)) < 5.5:
				for ally: Dictionary in units.values():
					if ally.team != u.team or ally.id == u.id or ally.order != "assault": continue
					if ally.get("waypoint", INVALID) == wp and float(DATA[ally.kind].speed) <= 4.6:
						var d_ally: float = ally.pos.distance_to(wp_world)
						if d_ally > 7.5 and d_ally < 24.0:
							wait_for_heavy = true
							break
			if wait_for_heavy:
				u.rally_wait = float(u.get("rally_wait", 0.0)) + dt
				var near := _scan(u.pos, u.team, maxf(float(DATA[u.kind].range) + 3.5, 11.8), Rect2i(), "", -1, str(u.kind))
				if not near.is_empty():
					u.target_type = near.type
					u.target_id = int(near.entity.id)
					u.job = "attack"
					_act(u, near.entity, dt)
				else:
					_motion.stop(u)
					u.job = "idle"
				return
			u.waypoint = INVALID
			u.rally_wait = 0.0
		else:
			var contact := _scan(u.pos, u.team, maxf(float(DATA[u.kind].range) + 3.5, 11.8), Rect2i(), "", -1, str(u.kind))
			if not contact.is_empty():
				u.target_type = contact.type
				u.target_id = int(contact.entity.id)
				u.job = "attack"
				_act(u, contact.entity, dt)
				return
			u.job = "move"
			_go_waypoint(u, wp, dt)
			return
	var t := _entity(u.target_type,u.target_id)
	if (u.scan<=0.0 and float(u.get("aggro_timer", 0.0))<=0.0) or t.is_empty() or t.team==u.team:
		# Contact takes precedence over the strategic objective while crossing the city.
		var found := _scan(u.pos,u.team,maxf(float(DATA[u.kind].range)+3.5,11.8),Rect2i(),str(u.target_type),int(u.target_id),str(u.kind))
		if found.is_empty():
			found = _objective(u)
		if found.is_empty():
			_stand(u)
			return
		t = found.entity
		if u.target_id!=t.id:
			_motion.stop(u)
			u.retry = 0.0
		u.target_type = found.type
		u.target_id = t.id
		u.scan = 0.50 + float(int(u.id)%4)*0.065
	u.job = "attack"
	_act(u,t,dt)


func _go_waypoint(u: Dictionary, wp: Vector2i, dt: float) -> void:
	if u.walk_goal != wp:
		if u.retry > 0.0: return
		u.retry = 0.55
		if not _motion.plan(u, wp):
			u.stuck = int(u.stuck) + 1
			if u.stuck >= MOVE_RETRIES:
				u.waypoint = INVALID
				u.stuck = 0
			return
		u.stuck = 0
	var status := _motion.walk(u, DATA[u.kind].speed, dt)
	if status == 1:
		u.waypoint = INVALID
	elif status == -1:
		u.walk_goal = INVALID


func _objective(u: Dictionary) -> Dictionary:
	var prio: String = str(u.get("priority", "balanced"))
	var best_score := INF
	var found := {}
	for type: String in ["building","harvester","unit"]:
		var candidates: Dictionary = economy.buildings if type=="building" else (units if type=="unit" else economy.harvesters)
		for t: Dictionary in candidates.values():
			if t.team==u.team: continue
			var dist := _motion.separation(u.pos,t)
			var bonus := 0.0
			if prio == "economy":
				if type == "harvester": bonus = -16.0
				elif type == "building" and t.kind == "refinery": bonus = -12.0
				elif type == "building" and t.kind == "generator": bonus = -7.0
			elif prio == "power":
				if type == "building" and t.kind == "generator": bonus = -15.0
				elif type == "building" and t.kind == "turret": bonus = -9.0
			elif prio == "core":
				if type == "building" and t.kind in ["factory","barracks"]: bonus = -11.0
				elif type == "building" and t.kind == "yard": bonus = -8.0
			else:
				if type == "harvester": bonus = -5.0
				elif type == "building" and t.kind in ["refinery","factory","turret"]: bonus = -4.5
				elif type == "unit": bonus = 2.0
			var score := dist + bonus
			if score < best_score:
				best_score = score
				found = {"type":type,"entity":t}
	return found


func _act(u: Dictionary,t: Dictionary,dt: float) -> void:
	var d: Dictionary = DATA[u.kind]
	var reach: float = d.range
	var eff_reach: float = reach + (0.35 if (u.order == "target" and reach <= 3.6) else (0.18 if u.order == "target" else 0.0))
	var at := _motion.target_position(t)
	var sep_now: float = _motion.separation(u.pos, t)
	var in_range := sep_now <= eff_reach and _motion.clear_shot(u.pos,t)
	if not in_range:
		if u.job=="capture": u.progress = 0.0
		if u.retry<=0:
			u.retry = 0.24+float(int(u.id)%4)*0.045
			var dest_valid: bool = grid.is_walkable(u.walk_goal) and _motion.separation(grid.cell_center(u.walk_goal),t)<=reach and _motion.clear_shot(grid.cell_center(u.walk_goal), t)
			if not dest_valid or u.index>=u.path.size():
				_motion.approach(u,t,reach)
		var walk_speed: float = float(d.speed) * float(economy.speed_mult(int(u.team)))
		if u.index<u.path.size():
			var w_status: int = _motion.walk(u,walk_speed,dt)
			if w_status != 0:
				u.retry = minf(float(u.retry), 0.06)
		elif sep_now <= reach + 3.2:
			# Direct sub-cell micro-step so crowded melee or edge-range attackers never stop 0.15m short.
			var to_t: Vector3 = at - Vector3(u.pos)
			to_t.y = 0.0
			var to_len: float = to_t.length()
			if to_len > 0.05:
				var mdir: Vector3 = _motion._steer_around_crowd(u, to_t / to_len, _motion.radius(str(u.kind)))
				var step_v: Vector3 = mdir * minf(walk_speed * dt, to_len)
				var cand: Vector3 = Vector3(u.pos) + step_v
				if grid.is_walkable(grid.world_to_cell(cand)):
					u.pos = cand
				else:
					var sx: Vector3 = Vector3(u.pos) + Vector3(step_v.x, 0.0, 0.0)
					var sz: Vector3 = Vector3(u.pos) + Vector3(0.0, 0.0, step_v.z)
					if absf(step_v.x) > 0.001 and grid.is_walkable(grid.world_to_cell(sx)):
						u.pos = sx
					elif absf(step_v.z) > 0.001 and grid.is_walkable(grid.world_to_cell(sz)):
						u.pos = sz
				u.leg = grid.world_to_cell(Vector3(u.pos))
				u.yaw = _motion._turn_toward(float(u.yaw), atan2(mdir.x, mdir.z), 10.5 * dt)
		return
	var vector: Vector3 = at-u.pos
	if vector.x*vector.x + vector.z*vector.z > 0.04:
		var aim_rate: float = 5.5 if _motion.radius(str(u.kind)) >= 0.85 else 11.5
		var aim_diff: float = angle_difference(float(u.yaw), atan2(vector.x,vector.z))
		u.yaw = float(u.yaw) + clampf(aim_diff, -aim_rate*dt, aim_rate*dt)
	var muzzle: Vector3 = u.pos + Vector3.UP*(1.12 if d.facility=="factory" else 0.87)
	var hit := at+Vector3.UP*(1.35 if t.has("rect") else 0.8)
	if u.job=="repair":
		var rep_rate: float = REPAIR_PER_SECOND * (1.5 if bool(t.get("repair_target", false)) else 1.0)
		t.hp = minf(t.max_hp,t.hp + rep_rate*dt)
		u.progress = t.hp/float(t.max_hp)
		if u.reload<=0:
			fired.emit(muzzle,hit,"repair",economy.color_for(int(u.team)))
			u.reload = d.cooldown
		if t.hp>=t.max_hp: _stand(u)
	elif u.job=="capture":
		u.progress = minf(1.0,u.progress+dt/CAPTURE_SECONDS)
		if u.reload<=0:
			fired.emit(muzzle,hit,"capture",economy.color_for(int(u.team)))
			u.reload = d.cooldown
		if u.progress>=1.0-0.000001:
			if u.target_type=="building":
				economy.transfer_building(t.id,u.team,u.faction)
			else:
				t.team = u.team
				t.faction = u.faction
				t.home_id = -1
				t.job = "wait"
				t.retry = 0.0
			economy._notify("Сеньор переписал здание на себя (без код-ревью!)")
			_stand(u)
	elif u.reload<=0:
		var rnk: int = int(u.get("rank", 0))
		var w_mult: float = 1.0 if bool(d.get("boss", false)) else float(economy.weapon_mult(int(u.team)))
		var dmg := float(d.damage) * (1.0 + 0.12 * float(rnk)) * w_mult
		var cd := float(d.cooldown) * maxf(0.78, 1.0 - 0.06 * float(rnk))
		fired.emit(muzzle,hit,d.weapon,economy.color_for(int(u.team)))
		u.reload = cd
		_damage(u.target_type,t,dmg,int(u.id))
		var splash: float = float(d.get("splash", 0.0))
		if d.weapon in ["shell", "beam", "flame"] or splash > 0.1:
			_blast_environment(at, maxf(4.2, splash + 1.8), dmg * 0.85)
		if splash > 0.1:
			exploded.emit(at, false)
			var b_idx: int = grid.bridge_near(at, 6.0)
			if b_idx >= 0:
				grid.damage_bridge(b_idx, 55.0)
			for oid in units.keys():
				var ou: Dictionary = units.get(oid, {})
				if ou.is_empty() or int(ou.team) == int(u.team) or int(ou.id) == int(t.id): continue
				var sd: float = Vector3(ou.pos).distance_to(at)
				if sd <= splash:
					_damage("unit", ou, dmg * 0.55 * (1.0 - sd / splash * 0.5), int(u.id))
	elif int(u.team) == 1 and str(u.kind) in ["drone", "streamer", "howitzer", "neuro", "carrier"] and str(u.target_type) == "unit":
		if float(DATA[t.kind].range) <= 4.5 and float(u.reload) > 0.25 and sep_now < reach * 0.55 and sep_now < 5.5 and float(u.get("kite_cd", 0.0)) <= 0.0:
			var away: Vector3 = Vector3(u.pos) - at
			away.y = 0.0
			if away.length_squared() > 0.04:
				var k_dest: Vector3 = Vector3(u.pos) + away.normalized() * 2.0
				var k_cell: Vector2i = grid.world_to_cell(k_dest)
				if grid.is_walkable(k_cell) and _motion.separation(grid.cell_center(k_cell), t) <= reach * 0.92 and _motion.clear_shot(grid.cell_center(k_cell), t):
					_motion.plan(u, k_cell)
					u["kite_cd"] = 1.6


func command_stop(ids: Array, team: int = 0) -> void:
	for u in _selected(ids, team):
		_stand(u)


func _advance_boss(u: Dictionary, dt: float) -> void:
	var is_overdrive: bool = float(u.hp) <= float(u.max_hp) * 0.5
	var is_gendo: bool = (str(u.kind) == "gendo_mech")
	var pulse_windup: float = float(u.get("boss_pulse_windup", 0.0))
	if pulse_windup > 0.0:
		pulse_windup -= dt
		if pulse_windup <= 0.0:
			u["boss_pulse_windup"] = 0.0
			var pulse_r: float = float(u.get("boss_pulse_r", (8.6 if is_overdrive else 7.2) if is_gendo else (10.5 if is_overdrive else 9.0)))
			var pulse_dmg := (46.0 if is_overdrive else 34.0) if is_gendo else (65.0 if is_overdrive else 48.0)
			u["boss_pulse_cd"] = (10.5 if is_overdrive else 13.0) if is_gendo else (11.0 if is_overdrive else 14.0)
			for oid in units.keys():
				var ou: Dictionary = units.get(oid, {})
				if ou.is_empty() or int(ou.team) == int(u.team):
					continue
				if Vector3(ou.pos).distance_to(Vector3(u.pos)) <= pulse_r:
					ou["emp_timer"] = maxf(float(ou.get("emp_timer", 0.0)), 1.4 if is_overdrive else 1.1)
					_damage("unit", ou, pulse_dmg, int(u.id))
			boss_pulse.emit(Vector3(u.pos), pulse_r)
			exploded.emit(Vector3(u.pos), true)
		else:
			u["boss_pulse_windup"] = pulse_windup
	else:
		var pulse_cd: float = float(u.get("boss_pulse_cd", 11.0)) - dt
		if pulse_cd <= 0.0:
			var pulse_r := (8.6 if is_overdrive else 7.2) if is_gendo else (10.5 if is_overdrive else 9.0)
			var near_foe := false
			for oe: Dictionary in units.values():
				if int(oe.team) != int(u.team) and Vector3(oe.pos).distance_to(Vector3(u.pos)) <= (10.5 if is_gendo else 12.0):
					near_foe = true
					break
			if near_foe:
				u["boss_pulse_windup"] = 1.45
				u["boss_pulse_r"] = pulse_r
				u["boss_pulse_cd"] = 0.0
				boss_pulse_warn.emit(Vector3(u.pos), pulse_r, 1.45)
			else:
				u["boss_pulse_cd"] = 1.5
		else:
			u["boss_pulse_cd"] = pulse_cd

	var sum_cd: float = float(u.get("boss_summon_cd", 22.0)) - dt
	if sum_cd <= 0.0:
		u["boss_summon_cd"] = (21.0 if is_overdrive else 26.0) if is_gendo else (19.0 if is_overdrive else 25.0)
		var team_cnt := 0
		for tu: Dictionary in units.values():
			if int(tu.team) == int(u.team):
				team_cnt += 1
		var max_sum := (4 if is_overdrive else 3) if is_gendo else (6 if is_overdrive else 5)
		if team_cnt < max_sum:
			var bcell: Vector2i = grid.world_to_cell(Vector3(u.pos))
			var summon_list: Array = ["rkn_rover", "rkn_censor"] if is_gendo else (["rkn_rover", "rkn_enforcer", "rkn_censor"] if is_overdrive else ["rkn_rover", "rkn_censor"])
			var offs := [Vector2i(-2, 2), Vector2i(2, 2), Vector2i(0, 3)]
			for sk_i in summon_list.size():
				var sk: String = str(summon_list[sk_i])
				var sc: Vector2i = _nearest_free_cell(bcell + offs[sk_i % offs.size()])
				if grid.is_walkable(sc):
					var esc: Dictionary = _spawn(sk, int(u.team), sc)
					if not esc.is_empty():
						esc.order = "assault"
	else:
		u["boss_summon_cd"] = sum_cd

	var ai_cd: float = float(u.get("boss_ai_cd", 2.0)) - dt
	if ai_cd <= 0.0:
		u["boss_ai_cd"] = 4.0
		if str(u.order) == "guard" or (str(u.order) == "move" and str(u.job) == "idle"):
			var best_pos := Vector3.ZERO
			var best_d := 1e9
			var home_p := Vector3(u.home)
			var leash_r := 26.0 if is_gendo else 1e9
			for eu: Dictionary in units.values():
				if int(eu.team) == int(u.team):
					continue
				if is_gendo and Vector3(eu.pos).distance_to(home_p) > leash_r:
					continue
				var d: float = Vector3(eu.pos).distance_to(Vector3(u.pos))
				if d < best_d:
					best_d = d
					best_pos = Vector3(eu.pos)
			if best_d >= 1e8 and not is_gendo:
				for eb: Dictionary in economy.buildings.values():
					if int(eb.team) == int(u.team):
						continue
					var bp: Vector3 = _motion.target_position(eb)
					var d: float = bp.distance_to(Vector3(u.pos))
					if d < best_d:
						best_d = d
						best_pos = bp
			if best_d < 1e8:
				var gc: Vector2i = _nearest_free_cell(grid.world_to_cell(best_pos))
				u.dest = gc
				u.order = "assault"
				u.job = "move"
				u.waypoint = INVALID
	else:
		u["boss_ai_cd"] = ai_cd


func defend_area(team: int, target_pos: Vector3, emergency: bool = false, attacker_id: int = -1) -> void:
	var cell: Vector2i = grid.world_to_cell(target_pos)
	var dispatched := 0
	var max_responders := 6 if emergency else 4
	for u: Dictionary in units.values():
		if dispatched >= max_responders:
			break
		if u.team != team or DATA[u.kind].damage <= 0:
			continue
		var can_pull: bool = (u.order == "guard" and (u.job == "idle" or int(u.target_id) < 0)) or (emergency and u.order == "assault" and float(u.pos.z) > 4.0)
		if not can_pull:
			continue
		var d: float = Vector3(u.pos).distance_to(target_pos)
		if d < (48.0 if emergency else 36.0):
			for r in range(0, 3):
				var dest := cell + Vector2i(r if (u.id % 2 == 0) else -r, (u.id % 3) - 1)
				if grid.is_inside(dest) and grid.is_walkable(dest) and _motion.plan(u, dest):
					u.dest = dest
					u.order = "intercept"
					u.job = "move"
					u.waypoint = INVALID
					if attacker_id >= 0 and units.has(attacker_id):
						u.target_type = "unit"
						u.target_id = attacker_id
						u["aggro_timer"] = 7.0
						u.scan = 0.8
					else:
						u.target_type = ""
						u.target_id = -1
						u.scan = 0.0
					dispatched += 1
					break


func _assign_aggro(r: Dictionary, attacker_id: int) -> bool:
	if float(DATA[r.kind].damage) <= 0.0 or not (str(r.order) in ["guard", "intercept", "assault"]):
		return false
	if int(r.target_id) == attacker_id:
		r["aggro_timer"] = 6.5
		return false
	if int(r.target_id) < 0 or str(r.job) == "idle" or (str(r.order) == "assault" and r.get("waypoint", INVALID) != INVALID):
		r.target_type = "unit"
		r.target_id = attacker_id
		r.job = "attack"
		r["aggro_timer"] = 6.5
		r.scan = 0.9
		r.retry = 0.0
		if str(r.order) == "assault":
			r.waypoint = INVALID
		return true
	return false


func _retaliate(victim_type: String, victim: Dictionary, attacker_id: int) -> void:
	if attacker_id < 0 or not units.has(attacker_id):
		return
	var atk: Dictionary = units[attacker_id]
	var v_team: int = int(victim.get("team", 0))
	if int(atk.team) == v_team:
		return
	attacker_spotted.emit(Vector3(atk.pos), v_team)
	if victim_type == "unit" and float(victim.get("hp", 0.0)) > 0.0:
		_assign_aggro(victim, attacker_id)
	var vpos := _motion.target_position(victim)
	var alert_r := 14.5 if victim_type == "unit" else 18.0
	var r2 := alert_r * alert_r
	var pulled := 0
	for ally: Dictionary in units.values():
		if int(ally.team) != v_team or (victim_type == "unit" and int(ally.id) == int(victim.get("id", -1))):
			continue
		if Vector3(ally.pos).distance_squared_to(vpos) <= r2:
			if _assign_aggro(ally, attacker_id):
				pulled += 1
				if pulled >= 4:
					break


func command_ai_repair(unit_id: int, target_type: String, target_id: int) -> bool:
	var u: Dictionary = units.get(unit_id, {})
	if u.is_empty() or u.team != 1 or u.kind != "engineer":
		return false
	var t := _entity(target_type, target_id)
	if t.is_empty() or t.team != u.team or float(t.hp) >= float(t.max_hp):
		return false
	_motion.stop(u)
	u.order = "target"
	u.job = "repair"
	u.target_type = target_type
	u.target_id = target_id
	u.progress = 0.0
	u.retry = 0.0
	u.stuck = 0
	return true


func command_ai_retreat(unit_id: int, safe_cell: Vector2i) -> bool:
	var u: Dictionary = units.get(unit_id, {})
	if u.is_empty() or u.team != 1 or bool(u.get("retreating", false)):
		return false
	for r in range(0, 5):
		var c := safe_cell + Vector2i((unit_id % 3 - 1) * r, ((unit_id / 3) % 3 - 1) * r)
		if grid.is_inside(c) and grid.is_walkable(c) and _motion.plan(u, c):
			u.dest = c
			u.order = "move"
			u.job = "move"
			u.waypoint = INVALID
			u.target_type = ""
			u.target_id = -1
			u.retreating = true
			return true
	return false


func _counter_mult(weapon: String, target_type: String, is_infantry: bool) -> float:
	match weapon:
		"flame", "rifle":
			return 1.35 if is_infantry else (0.82 if target_type == "unit" else 0.90)
		"beam", "shell":
			return 0.85 if is_infantry else 1.30
		"pulse":
			return 1.25 if (target_type == "unit" and not is_infantry) else 1.0
		_:
			return 1.0


func _damage(type: String,t: Dictionary,amount: float,attacker_id: int = -1) -> void:
	if type == "building" and bool(t.get("repair_target", false)):
		return
	var hit_pos := _motion.target_position(t)
	var v_team: int = int(t.get("team", 0))
	var hit_dir := Vector3.ZERO
	var is_infantry := type == "unit" and (str(DATA[t.kind].facility) == "barracks" or bool(DATA[t.kind].get("hero", false)))
	last_counter_mult = 1.0
	if attacker_id >= 0 and units.has(attacker_id):
		var atk_u: Dictionary = units[attacker_id]
		hit_dir = hit_pos - Vector3(atk_u.pos)
		hit_dir.y = 0.0
		var weap := str(DATA[atk_u.kind].get("weapon", ""))
		last_counter_mult = _counter_mult(weap, type, is_infantry)
		amount *= last_counter_mult
	t["hit_flash_ms"] = Time.get_ticks_msec()
	t.hp = maxf(0,t.hp-amount)
	var killed: bool = t.hp <= 0.0
	_retaliate(type, t, attacker_id)
	var alert_pos := hit_pos
	if v_team == 1 and attacker_id >= 0 and units.has(attacker_id):
		alert_pos = Vector3(units[attacker_id].pos)
	attacked.emit(v_team, alert_pos)
	damaged.emit(type, int(t.id), hit_pos, amount, v_team, is_infantry, killed, hit_dir)
	if not killed: return
	if attacker_id >= 0 and units.has(attacker_id):
		var atk: Dictionary = units[attacker_id]
		atk.kills = int(atk.get("kills", 0)) + 1
		var k: int = int(atk.kills)
		var next_rank := 3 if k >= 9 else (2 if k >= 5 else (1 if k >= 2 else 0))
		if not bool(DATA[atk.kind].get("boss", false)) and next_rank > int(atk.get("rank", 0)):
			atk.rank = next_rank
			var bonus_hp := float(DATA[atk.kind].hp) * 0.12
			atk.max_hp = float(atk.max_hp) + bonus_hp
			atk.hp = minf(float(atk.max_hp), float(atk.hp) + bonus_hp)
			unit_promoted.emit(attacker_id, next_rank, Vector3(atk.pos))
	var heavy: bool = type!="unit" or DATA[t.kind].facility=="factory"
	exploded.emit(hit_pos,heavy)
	if heavy:
		_blast_environment(hit_pos, 6.2, 85.0)
	if (type == "unit" and DATA[t.kind].facility == "factory") or type == "harvester":
		vehicle_wrecked.emit(hit_pos, float(t.get("yaw", 0.0)), true)
	elif type == "building":
		var b_rect: Rect2i = t.rect
		building_collapsed.emit(hit_pos, Vector2(b_rect.size) * float(grid.STEP))
	elif is_infantry and not str(t.kind).begins_with("rkn_") and str(t.kind) != "gendo_mech":
		infantry_blasted.emit(hit_pos, hit_dir, economy.color_for(int(t.team)))
	if type == "unit":
		if int(t.team) == 1:
			match_stats["kills_0"] = int(match_stats.kills_0) + 1
			match_stats["losses_1"] = int(match_stats.losses_1) + 1
		else:
			match_stats["losses_0"] = int(match_stats.losses_0) + 1
			match_stats["kills_1"] = int(match_stats.kills_1) + 1
	match type:
		"unit": units.erase(t.id)
		"harvester": economy.harvesters.erase(t.id)
		"building": economy.remove_building(t.id)


func _turret(b: Dictionary,dt: float) -> void:
	b.cooldown = maxf(0.0,float(b.get("cooldown",0.0))-dt)
	var at := _motion.target_position(b)
	var chosen := _scan(at,b.team,11.0,b.rect)
	if chosen.is_empty(): return
	var t: Dictionary = chosen.entity
	var target := _motion.target_position(t)
	var delta := target-at
	var angle := atan2(delta.x,delta.z)
	b.yaw = rotate_toward(float(b.yaw),angle,4.6*dt)
	if absf(angle_difference(b.yaw,angle))<0.24 and b.cooldown<=0:
		b.cooldown = 1.35
		fired.emit(at+Vector3.UP*1.65,target+Vector3.UP*0.9,"shell",economy.color_for(int(b.team)))
		attacker_spotted.emit(at, int(t.get("team", 0)))
		_damage(chosen.type,t,21)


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
