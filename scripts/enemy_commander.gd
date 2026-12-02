extends Node

# Adaptive Moscow RTS Enemy Commander:
# - Non-blocking base economy with concrete slabs, extra refineries/factories, and dynamic power.
# - Threat-aware perimeter turret placement and emergency base recall via combat intercept.
# - Counter-composition dual-line recruitment (Barracks + Factory in parallel) + Engineer auto-repairs.
# - 3-bridge flanking waves with heavy-armor staging cohesion, bridge-heat avoidance, and harvester raids.

const TEAM := 1
const OPENING := ["refinery", "generator", "barracks", "factory"]
const SITES := {
	"refinery": Vector2i(40, 41),
	"refinery_2": Vector2i(36, 44),
	"generator": Vector2i(43, 46),
	"barracks": Vector2i(43, 40),
	"factory": Vector2i(44, 37),
	"factory_2": Vector2i(39, 36),
	"turret": Vector2i(39, 39)
}
const TURRET_SITES := [
	Vector2i(39, 39),
	Vector2i(37, 43),
	Vector2i(43, 36),
	Vector2i(35, 38)
]
const KREMLIN_SITES := {
	"refinery": Vector2i(17, 13),
	"refinery_2": Vector2i(28, 13),
	"generator": Vector2i(18, 10),
	"barracks": Vector2i(17, 16),
	"factory": Vector2i(27, 15),
	"factory_2": Vector2i(22, 16),
	"turret": Vector2i(21, 21)
}
const KREMLIN_TURRET_SITES := [
	Vector2i(7, 21),
	Vector2i(12, 21),
	Vector2i(21, 21),
	Vector2i(26, 21),
	Vector2i(35, 21),
	Vector2i(40, 21)
]
const PROFILES := [
	{
		"title": "Спокойный", "first_wave": 92.0, "wave_gap": 72.0, "min_gap": 54.0,
		"think": 1.65, "turrets": 2, "harvesters": 2, "bonus": 60, "max_wave": 6,
		"generators": 2, "refineries": 1, "factories": 1,
		"slabs": false, "flank": false, "raids": false, "retreat": false
	},
	{
		"title": "Стандарт", "first_wave": 70.0, "wave_gap": 52.0, "min_gap": 36.0,
		"think": 1.05, "turrets": 3, "harvesters": 2, "bonus": 280, "max_wave": 11,
		"generators": 3, "refineries": 2, "factories": 2,
		"slabs": true, "flank": true, "raids": true, "retreat": true
	},
	{
		"title": "Натиск", "first_wave": 48.0, "wave_gap": 38.0, "min_gap": 26.0,
		"think": 0.78, "turrets": 4, "harvesters": 3, "bonus": 560, "max_wave": 15,
		"generators": 4, "refineries": 2, "factories": 2,
		"slabs": true, "flank": true, "raids": true, "retreat": true
	}
]

var difficulty := 1
var survival_mode := false
var defense_mode := false
var commando_mode := false
var garrison_mode := false
var mission_overrides: Dictionary = {}
var _active_profile: Dictionary = {}
var waves_sent := 0
var elapsed := 0.0
var next_wave_at := 70.0
var next_raid_at := 54.0
var wave_history: Array[Dictionary] = []
var grid: Node
var economy: Node
var combat: Node
var _think_at := 0.0
var _recruit_index := 0
var _defend_cd := 0.0
var _last_threat_pos := Vector3.ZERO
var _last_threat_at := -999.0
var _bridge_waypoints: Array[Vector2i] = []
var _bridge_heat: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _last_bridge_idx := 1
var _map_ctrl_at := 10.0
var _garrison_think_at := 2.0


func setup(map: Node, model: Node, battle: Node, level: int = 1, survival: bool = false) -> void:
	if is_instance_valid(combat) and combat.attacked.is_connected(_on_attacked):
		combat.attacked.disconnect(_on_attacked)
	grid = map
	economy = model
	combat = battle
	difficulty = clampi(level, 0, 2)
	survival_mode = survival
	_active_profile = (PROFILES[difficulty] as Dictionary).duplicate()
	for ok: Variant in mission_overrides:
		_active_profile[ok] = mission_overrides[ok]
	waves_sent = 0
	elapsed = 0.0
	if survival_mode:
		next_wave_at = 28.0
	elif mission_overrides.has("first_wave"):
		next_wave_at = float(_active_profile.first_wave)
	elif defense_mode:
		next_wave_at = 46.0
	else:
		next_wave_at = float(_active_profile.first_wave)
	next_raid_at = 44.0 if difficulty == 2 else 58.0
	_think_at = 0.0
	_recruit_index = 0
	_defend_cd = 0.0
	_last_threat_pos = Vector3.ZERO
	_last_threat_at = -999.0
	_bridge_heat = PackedFloat32Array([0.0, 0.0, 0.0])
	_last_bridge_idx = 1
	_map_ctrl_at = 10.0
	_garrison_think_at = 2.0
	wave_history.clear()
	_compute_bridge_waypoints()
	if int(_active_profile.bonus) > 0:
		economy.balances[TEAM] += int(_active_profile.bonus)
	combat.attacked.connect(_on_attacked)


func _compute_bridge_waypoints() -> void:
	_bridge_waypoints.clear()
	if not is_instance_valid(grid):
		return
	if not (grid.corridor_waypoints as Array).is_empty():
		for cw: Vector2i in grid.corridor_waypoints:
			_bridge_waypoints.append(_nearest_walkable(cw))
		_bridge_heat = PackedFloat32Array()
		for _i in _bridge_waypoints.size():
			_bridge_heat.append(0.0)
		return
	if grid.plan == null:
		return
	for bx_v in grid.plan.BRIDGES:
		var bx: float = float(bx_v)
		var south_z: float = float(grid.plan.bank_z(bx, 1)) + 2.2
		var ideal := Vector2i(clampi(roundi(bx), 1, grid.CELLS - 2), clampi(roundi(south_z), 1, grid.CELLS - 2))
		_bridge_waypoints.append(_nearest_walkable(ideal))


func _nearest_walkable(anchor: Vector2i) -> Vector2i:
	if grid.is_inside(anchor) and grid.is_walkable(anchor):
		return anchor
	for r in range(1, 6):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := anchor + Vector2i(dx, dz)
				if grid.is_inside(c) and grid.is_walkable(c):
					return c
	return anchor


func _on_attacked(team: int, pos: Vector3) -> void:
	if team != TEAM or not is_instance_valid(combat):
		return
	_last_threat_pos = pos
	_last_threat_at = elapsed
	if garrison_mode:
		if elapsed >= _defend_cd:
			_defend_cd = elapsed + 3.0
			_rally_garrison(pos)
		return
	# Record heat on whichever bridge sector our forces are taking fire in.
	for i in _bridge_waypoints.size():
		var wp_world: Vector3 = grid.cell_center(_bridge_waypoints[i])
		if absf(pos.x - wp_world.x) < 14.0 and pos.z < 18.0:
			_bridge_heat[i] += 1.0
	var in_base: bool = (absf(pos.x) < 18.0 and pos.z < -8.0) if (is_instance_valid(grid) and str(grid.map_id) == "kremlin_finale") else (pos.x > 16.0 and pos.z > 16.0)
	if not in_base:
		for h: Dictionary in economy.harvesters.values():
			if int(h.team) == TEAM and Vector3(h.pos).distance_to(pos) <= 10.0:
				in_base = true
				break
	if not in_base:
		for b: Dictionary in economy.buildings.values():
			if int(b.team) == TEAM and str(b.kind) == "refinery" and combat._motion.separation(pos, b) <= 10.0:
				in_base = true
				break
	if elapsed < _defend_cd:
		return
	_defend_cd = elapsed + (2.5 if in_base else 5.0)
	combat.defend_area(TEAM, pos, in_base)


func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or not is_instance_valid(economy):
		return
	elapsed += delta
	if garrison_mode:
		if elapsed >= _garrison_think_at:
			_garrison_think_at = elapsed + 2.0
			_run_garrison_tactics()
		return
	for i in _bridge_heat.size():
		_bridge_heat[i] = maxf(0.0, _bridge_heat[i] - delta * 0.035)
	var prof: Dictionary = _active_profile if not _active_profile.is_empty() else PROFILES[difficulty]
	if elapsed >= _think_at:
		_think_at = elapsed + float(prof.think)
		_run_base(prof)
		_run_tactics(prof)
	if not commando_mode and bool(prof.raids) and elapsed >= next_raid_at:
		if _send_raid():
			next_raid_at = elapsed + (48.0 if difficulty == 2 else 64.0)
		else:
			next_raid_at = elapsed + 10.0
	if elapsed >= next_wave_at:
		if survival_mode:
			_spawn_survival_wave()
			next_wave_at = elapsed + maxf(22.0, 40.0 - waves_sent * 1.8 - difficulty * 4.0)
		elif defense_mode:
			_spawn_defense_wave()
			var d_base := float(prof.get("wave_gap", 52.0))
			var d_min := float(prof.get("min_gap", 40.0))
			next_wave_at = elapsed + maxf(d_min, d_base - waves_sent * 1.5)
		elif _send_wave(prof):
			var gap_base := float(prof.get("wave_gap", 50.0))
			var gap_min := float(prof.get("min_gap", 36.0))
			next_wave_at = elapsed + maxf(gap_min, gap_base - waves_sent * 3.0)
		else:
			next_wave_at = elapsed + 4.0


func _promote_unit(u: Dictionary, rnk: int) -> void:
	if u.is_empty() or rnk <= int(u.get("rank", 0)):
		return
	var diff_r := rnk - int(u.get("rank", 0))
	u.rank = rnk
	var bonus_hp := float(combat.DATA[u.kind].hp) * 0.12 * float(diff_r)
	u.max_hp = float(u.max_hp) + bonus_hp
	u.hp = float(u.max_hp)


func _player_held_metros() -> int:
	if not is_instance_valid(economy):
		return 0
	var held := 0
	for mp: Dictionary in economy.metro_points:
		if int(mp.owner) == 0:
			held += 1
	return held


func _spawn_defense_wave() -> void:
	waves_sent += 1
	var side: int = economy.faction_for(TEAM)
	var held := _player_held_metros()
	var use_rkn: bool = (side == 2 and combat.is_unit_allowed("rkn_rover"))
	var light_pool: Array[String]
	var heavy_kind: String
	var siege_kind: String
	var uber_kind: String
	if use_rkn:
		light_pool = ["rkn_rover", "rkn_enforcer", "rkn_censor", "rkn_rover"]
		heavy_kind = "rkn_firewall"
		siege_kind = "rkn_obelisk"
		uber_kind = "rkn_obelisk"
	elif side == 0:
		light_pool = ["scout", "streamer", "drone", "buggy", "streamer", "buggy"]
		heavy_kind = "neuro"
		siege_kind = "carrier"
		uber_kind = "eva_mech"
	else:
		light_pool = ["survivor", "barista", "apc", "survivor", "barista", "apc"]
		heavy_kind = "craft"
		siege_kind = "howitzer"
		uber_kind = "mammoth_zhek"
	var prof: Dictionary = _active_profile if not _active_profile.is_empty() else PROFILES[difficulty]
	var max_w := int(prof.get("max_wave", 8))
	var count := mini(max_w, 4 + (waves_sent + 1) / 2)
	var spawn_kinds: Array[String] = []
	if waves_sent == 1:
		for i in count:
			spawn_kinds.append(light_pool[posmod(i + waves_sent, light_pool.size())])
	else:
		var heavy_n := 1 if waves_sent <= 4 else 2
		for _h in heavy_n:
			if spawn_kinds.size() < count and combat.is_unit_allowed(heavy_kind):
				spawn_kinds.append(heavy_kind)
		if waves_sent >= 4 and spawn_kinds.size() < count and combat.is_unit_allowed(siege_kind):
			spawn_kinds.append(siege_kind)
		if waves_sent >= 7 and spawn_kinds.size() < count and combat.is_unit_allowed(uber_kind):
			spawn_kinds.append(uber_kind)
		var li := 0
		while spawn_kinds.size() < count:
			spawn_kinds.append(light_pool[posmod(li + waves_sent, light_pool.size())])
			li += 1
	var spawn_anchor := Vector2i(42, 41)
	var ids: Array[int] = []
	for i in spawn_kinds.size():
		var kind: String = spawn_kinds[i]
		var cell := _nearest_walkable(spawn_anchor + Vector2i(-(i % 5), -(i / 5)))
		var u: Dictionary = combat._spawn(kind, TEAM, cell)
		if not u.is_empty():
			if waves_sent >= 3 and i < (1 if waves_sent <= 4 else 2):
				_promote_unit(u, 1)
			ids.append(int(u.id))
	# Fold at most 1 excess base-trained unit (> 3 home guards) on Wave 4+, capped at max_wave
	var base_ready: Array[int] = []
	for u: Dictionary in combat.units.values():
		var uid := int(u.id)
		if int(u.team) != TEAM or ids.has(uid) or str(u.order) == "assault" or bool(u.get("retreating", false)):
			continue
		if float(combat.DATA[u.kind].damage) <= 0.0 or float(u.hp) < float(u.max_hp) * 0.5:
			continue
		base_ready.append(uid)
	var max_total := mini(max_w, count + (1 if waves_sent >= 4 else 0))
	for bi in range(3, base_ready.size()):
		if ids.size() >= max_total:
			break
		ids.append(base_ready[bi])
	var total_launched := ids.size()
	if ids.is_empty():
		return
	# Dispatch a single relay-hunter on Wave 4+ when player holds 2+ relays
	if waves_sent >= 4 and held >= 2 and ids.size() >= 7:
		var player_mps: Array[Dictionary] = []
		for mp: Dictionary in economy.metro_points:
			if int(mp.owner) == 0:
				player_mps.append(mp)
		if not player_mps.is_empty():
			var target_mp: Dictionary = player_mps[posmod(waves_sent, player_mps.size())]
			var mcell := _nearest_walkable(grid.world_to_cell(Vector3(target_mp.pos)))
			var hunters := 0
			for idx in range(ids.size() - 1, -1, -1):
				if hunters >= 1:
					break
				var hu: Dictionary = combat.units.get(ids[idx], {})
				if not hu.is_empty() and combat._motion.plan(hu, mcell):
					hu.dest = mcell
					hu.order = "intercept"
					hu.job = "move"
					ids.remove_at(idx)
					hunters += 1
	var wp := _choose_bridge_waypoint(true)
	if waves_sent >= 4 and _bridge_waypoints.size() >= 2 and ids.size() >= 7:
		var split_at := int(ceil(float(ids.size()) * 0.65))
		var main_ids: Array[int] = ids.slice(0, split_at)
		var flank_ids: Array[int] = ids.slice(split_at)
		var alt_wp := _bridge_waypoints[(_last_bridge_idx + 1) % _bridge_waypoints.size()]
		combat.launch_wave(main_ids, wp, "balanced")
		combat.launch_wave(flank_ids, alt_wp, "balanced")
	else:
		combat.launch_wave(ids, wp, "balanced")
	wave_history.append({"time": elapsed, "ids": ids, "bridge": _last_bridge_idx, "defense": true})
	economy._notify(TranslationServer.translate("ТРЕВОГА · Массированный штурм #%d (%d ед.)!") % [waves_sent, total_launched])


func _spawn_survival_wave() -> void:
	waves_sent += 1
	var side: int = economy.faction_for(TEAM)
	var count := mini(16, 5 + waves_sent * 2 + difficulty)
	var pool := ["streamer", "buggy", "drone", "neuro", "carrier"] if side == 0 else ["survivor", "barista", "apc", "craft", "howitzer"]
	var spawn_anchor := Vector2i(42, 41)
	var ids: Array[int] = []
	for i in count:
		var tier_max := 2 if waves_sent <= 1 else (4 if waves_sent <= 3 else 5)
		var kind: String = pool[posmod(i + waves_sent, tier_max)]
		var cell := _nearest_walkable(spawn_anchor + Vector2i(-(i % 5), -(i / 5)))
		var u: Dictionary = combat._spawn(kind, TEAM, cell)
		if not u.is_empty():
			if waves_sent >= 3 and i < mini(3, waves_sent - 1):
				_promote_unit(u, 2 if (waves_sent >= 5 and i == 0) else 1)
			ids.append(int(u.id))
	var wp := _choose_bridge_waypoint(true)
	if not ids.is_empty():
		if waves_sent >= 2 and _bridge_waypoints.size() >= 2 and ids.size() >= 6:
			var split_at := int(ceil(float(ids.size()) * 0.6))
			var alt_wp := _bridge_waypoints[(_last_bridge_idx + 1) % _bridge_waypoints.size()]
			combat.launch_wave(ids.slice(0, split_at), wp, "balanced")
			combat.launch_wave(ids.slice(split_at), alt_wp, "economy")
		else:
			combat.launch_wave(ids, wp, "balanced")
	wave_history.append({"time": elapsed, "ids": ids, "bridge": _last_bridge_idx, "survival": true})
	economy._notify(TranslationServer.translate("ВЫЖИВАНИЕ · Идёт волна #%d (%d врагов)!") % [waves_sent, ids.size()])


func _run_base(prof: Dictionary) -> void:
	var stock := {}
	var has_yard := false
	for b: Dictionary in economy.buildings.values():
		if b.team != TEAM:
			continue
		stock[b.kind] = int(stock.get(b.kind, 0)) + 1
		if b.kind == "yard" and b.ready:
			has_yard = true

	var uses_refinery: bool = economy.is_building_allowed("refinery")
	var built_this_tick := false
	if has_yard:
		# 1. Power emergency always comes first once opening refinery exists (or immediately on no-refinery maps)
		if (stock.has("refinery") or not uses_refinery) and economy.demand_by_team[TEAM] > economy.supply_by_team[TEAM]:
			if int(stock.get("generator", 0)) < int(prof.generators):
				built_this_tick = _build("generator", false)
		# 2. Core opening sequence (non-blocking: if we can't afford factory yet, barracks can still train!)
		if not built_this_tick:
			for kind: String in OPENING:
				if not economy.is_building_allowed(kind):
					continue
				if not stock.has(kind):
					built_this_tick = _build(kind, bool(prof.slabs) and kind != "generator")
					break
		# 3. Threat-aware perimeter turrets
		var wanted_turrets: int = mini(1, int(prof.turrets)) if commando_mode else int(prof.turrets)
		var have_turrets: int = int(stock.get("turret", 0))
		if not built_this_tick and economy.is_building_allowed("turret") and have_turrets < wanted_turrets and (waves_sent >= 1 or difficulty >= 1) and economy.balances[TEAM] >= 185:
			built_this_tick = _build_turret(prof)
		# 4. Mid-game economy expansion (2nd refinery)
		if not commando_mode and not built_this_tick and uses_refinery and int(stock.get("refinery", 0)) < int(prof.refineries) and elapsed >= 70.0 and economy.balances[TEAM] >= 320:
			built_this_tick = _build_at("refinery", base_sites().refinery_2, bool(prof.slabs))
		# 5. Late-game dual factory production
		if not commando_mode and not built_this_tick and economy.is_building_allowed("factory") and int(stock.get("factory", 0)) < int(prof.factories) and elapsed >= 115.0 and economy.balances[TEAM] >= 380:
			built_this_tick = _build_at("factory", base_sites().factory_2, bool(prof.slabs))

	if uses_refinery and not stock.has("refinery"):
		return

	# Keep harvester fleet topped up
	if uses_refinery:
		var harvesters := 0
		for h: Dictionary in economy.harvesters.values():
			if h.team == TEAM:
				harvesters += 1
		var wanted_harv: int = mini(1, int(prof.harvesters)) if commando_mode else int(prof.harvesters)
		if harvesters < wanted_harv and economy.harvest_orders[TEAM] < 0.0:
			if economy.order_harvester(TEAM):
				return

	# Parallel dual-line recruitment: fill both Barracks AND Factory queues!
	_train_adaptive(stock, prof)


func _train_adaptive(stock: Dictionary, prof: Dictionary) -> void:
	if commando_mode or defense_mode:
		var ai_total := 0
		for u: Dictionary in combat.units.values():
			if int(u.team) == TEAM:
				if commando_mode or float(combat.DATA[u.kind].damage) > 0.0:
					ai_total += 1
		var cap := int(prof.get("commando_cap", 6)) if commando_mode else int(prof.get("defense_base_cap", 6))
		if ai_total >= cap:
			return
	var side: int = economy.faction_for(TEAM)
	# Survey player's army composition to pick counter-units
	var player_armor := 0
	var player_inf := 0
	var player_turrets := 0
	for u: Dictionary in combat.units.values():
		if u.team != 0:
			continue
		if combat.DATA[u.kind].facility == "factory":
			player_armor += 1
		else:
			player_inf += 1
	for b: Dictionary in economy.buildings.values():
		if b.team == 0 and b.kind == "turret" and b.ready:
			player_turrets += 1

	var have_engineers := 0
	for u: Dictionary in combat.units.values():
		if u.team == TEAM and u.kind == "engineer":
			have_engineers += 1

	# 1. Factory line (armor, anti-armor, Tier-2 flagships, and Tier-3 Uber-Units)
	if stock.has("factory"):
		var veh_cands: Array[String] = []
		if side == 2:
			if (player_armor + player_turrets >= 3) or (_recruit_index % 3 == 2):
				veh_cands.append("rkn_obelisk")
			veh_cands.append("rkn_firewall")
		elif side == 0:
			if elapsed > 220.0 and difficulty >= 1 and economy.balances[TEAM] >= combat.DATA.eva_mech.cost and _recruit_index % 6 == 5:
				veh_cands.append("eva_mech")
			if elapsed > 180.0 and difficulty >= 1 and economy.balances[TEAM] >= combat.DATA.carrier.cost and _recruit_index % 5 == 4:
				veh_cands.append("carrier")
			if (player_armor + player_turrets >= 3) or (_recruit_index % 3 == 2):
				veh_cands.append("neuro")
			veh_cands.append("buggy")
		else:
			if elapsed > 220.0 and difficulty >= 1 and economy.balances[TEAM] >= combat.DATA.mammoth_zhek.cost and _recruit_index % 6 == 5:
				veh_cands.append("mammoth_zhek")
			if elapsed > 180.0 and difficulty >= 1 and economy.balances[TEAM] >= combat.DATA.howitzer.cost and _recruit_index % 5 == 4:
				veh_cands.append("howitzer")
			if (player_armor + player_turrets >= 3) or (_recruit_index % 3 == 2):
				veh_cands.append("craft")
			veh_cands.append("apc")
		for vc: String in veh_cands:
			if combat.is_unit_allowed(vc) and combat.train(vc, TEAM):
				_recruit_index += 1
				break
	# Occasional AI tech upgrade when rich (disabled by default on defense missions so free waves stay readable)
	if bool(prof.get("allow_upgrades", not defense_mode)) and difficulty >= 1 and elapsed > 85.0 and economy.balances[TEAM] >= 360:
		for upg_key: String in ["armor", "weapon", "speed"]:
			if economy.is_upgrade_allowed(upg_key) and not economy.upgrades[TEAM].has(upg_key):
				economy.buy_upgrade(upg_key, TEAM)
				break

	# 2. Barracks line (infantry, support, and Order repair engineers)
	if stock.has("barracks"):
		var inf_cands: Array[String] = []
		if side == 1 and difficulty >= 1 and have_engineers < 1 and elapsed > 40.0:
			inf_cands.append("engineer")
		if side == 2:
			if player_turrets >= 2 or player_armor >= 3:
				inf_cands.append_array(["rkn_censor", "rkn_enforcer", "rkn_rover"])
			else:
				inf_cands.append_array(["rkn_enforcer" if _recruit_index % 2 == 0 else "rkn_rover", "rkn_censor", "rkn_rover"])
		elif side == 0:
			if player_turrets >= 2 or player_armor >= 3:
				inf_cands.append_array(["drone", "streamer", "scout"])
			elif bool(prof.raids) and _recruit_index % 4 == 0:
				inf_cands.append_array(["scout", "streamer", "drone"])
			else:
				inf_cands.append_array(["streamer" if _recruit_index % 2 == 0 else "drone", "drone", "streamer", "scout"])
		else:
			if player_inf >= 4:
				inf_cands.append_array(["barista" if _recruit_index % 3 != 0 else "survivor", "survivor", "barista"])
			else:
				inf_cands.append_array(["survivor" if _recruit_index % 2 == 0 else "barista", "barista", "survivor"])
		for ic: String in inf_cands:
			if combat.is_unit_allowed(ic) and combat.train(ic, TEAM):
				_recruit_index += 1
				break


func _run_tactics(prof: Dictionary) -> void:
	# 1. Order AI Engineers automatically repair damaged AI buildings, turrets, and heavy vehicles
	for u: Dictionary in combat.units.values():
		if u.team != TEAM or u.kind != "engineer" or u.order != "guard" or u.job != "idle":
			continue
		var best_type := ""
		var best_id := -1
		var best_score := INF
		for b: Dictionary in economy.buildings.values():
			if b.team != TEAM or not b.ready or float(b.hp) >= float(b.max_hp) * 0.94:
				continue
			var ratio := float(b.hp) / maxf(1.0, float(b.max_hp))
			var s := ratio * 10.0 - (2.5 if b.kind in ["yard", "turret", "refinery"] else 0.0)
			if s < best_score:
				best_score = s
				best_type = "building"
				best_id = int(b.id)
		if best_id < 0:
			for v: Dictionary in combat.units.values():
				if v.team != TEAM or v.id == u.id or combat.DATA[v.kind].facility != "factory":
					continue
				if float(v.hp) < float(v.max_hp) * 0.85 and v.pos.distance_to(u.pos) < 18.0:
					var ratio := float(v.hp) / maxf(1.0, float(v.max_hp))
					if ratio < best_score:
						best_score = ratio
						best_type = "unit"
						best_id = int(v.id)
		if best_id >= 0:
			combat.command_ai_repair(int(u.id), best_type, best_id)

	# 2. Tactical retreat for critically wounded expensive vehicles
	if bool(prof.retreat):
		var safe_cell := Vector2i(24, 10) if (is_instance_valid(grid) and str(grid.map_id) == "kremlin_finale") else Vector2i(42, 42)
		for u: Dictionary in combat.units.values():
			if u.team != TEAM or combat.DATA[u.kind].facility != "factory":
				continue
			if bool(u.get("retreating", false)):
				continue
			var hp_ratio := float(u.hp) / maxf(1.0, float(u.max_hp))
			if hp_ratio < 0.28 and u.pos.distance_to(grid.cell_center(safe_cell)) > 12.0:
				combat.command_ai_retreat(int(u.id), safe_cell)

	# 3. AI super-ability on player clusters (Standard / Hard difficulty, disabled on commando/stealth maps)
	if not commando_mode and bool(prof.get("allow_ability", true)) and difficulty >= 1 and elapsed >= 75.0 and combat.can_use_ability(TEAM):
		_try_use_ability()

	# 4. Contested metro/5G points and supply crates map control
	if elapsed >= _map_ctrl_at:
		_map_ctrl_at = elapsed + 8.0
		_run_map_control()


func _jammer_anchors() -> Dictionary:
	var protected := {}
	for b: Dictionary in economy.buildings.values():
		if int(b.team) != TEAM or not (str(b.kind) in ["jammer", "sound_stage"]):
			continue
		var jp: Vector3 = combat._motion.target_position(b)
		var best_id := -1
		var best_d2 := 100.0
		for u: Dictionary in combat.units.values():
			if int(u.team) != TEAM or float(combat.DATA[u.kind].damage) <= 0.0:
				continue
			var d2: float = Vector3(u.pos).distance_squared_to(jp)
			if d2 <= best_d2:
				best_d2 = d2
				best_id = int(u.id)
		if best_id >= 0:
			protected[best_id] = true
	return protected


func _rally_garrison(pos: Vector3) -> void:
	var protected := _jammer_anchors()
	var focus_id := -1
	var focus_ratio := 2.0
	for pu: Dictionary in combat.units.values():
		if int(pu.team) == TEAM:
			continue
		if Vector3(pu.pos).distance_to(pos) <= 18.0:
			var r := float(pu.hp) / maxf(1.0, float(pu.max_hp))
			if r < focus_ratio:
				focus_ratio = r
				focus_id = int(pu.id)
	var dest_cell := _nearest_walkable(grid.world_to_cell(pos))
	var pulled := 0
	var is_under := is_instance_valid(grid) and bool(grid.get("is_underground"))
	var pull_r := 14.0 if is_under else 22.0
	var max_pull := 3 if is_under else 4
	for u: Dictionary in combat.units.values():
		if pulled >= max_pull:
			break
		if int(u.team) != TEAM or float(combat.DATA[u.kind].damage) <= 0.0 or protected.has(int(u.id)):
			continue
		if str(u.order) != "guard" or (str(u.job) != "idle" and int(u.target_id) >= 0):
			continue
		if Vector3(u.pos).distance_to(pos) <= pull_r and combat._motion.plan(u, dest_cell):
			u.dest = dest_cell
			u.order = "intercept"
			u.job = "move"
			u.waypoint = combat.INVALID
			if focus_id >= 0:
				u.target_type = "unit"
				u.target_id = focus_id
				u["aggro_timer"] = 5.5
				u.scan = 0.6
			else:
				u.target_type = ""
				u.target_id = -1
				u.scan = 0.0
			pulled += 1


func _run_garrison_tactics() -> void:
	if not is_instance_valid(combat):
		return
	for u: Dictionary in combat.units.values():
		if int(u.team) != TEAM or str(u.order) != "intercept":
			continue
		if elapsed - _last_threat_at > 6.0 and int(u.target_id) < 0:
			u.order = "guard"
			u.job = "idle"
			u.scan = 0.0
	if elapsed - _last_threat_at <= 5.0 and _last_threat_pos != Vector3.ZERO:
		_rally_garrison(_last_threat_pos)


func _try_use_ability() -> void:
	var side: int = economy.faction_for(TEAM)
	var cands: Array[Vector3] = []
	for u: Dictionary in combat.units.values():
		if int(u.team) != TEAM:
			cands.append(Vector3(u.pos))
	for b: Dictionary in economy.buildings.values():
		if int(b.team) != TEAM and str(b.kind) in ["turret", "factory", "barracks", "refinery"]:
			cands.append(combat._motion.target_position(b))
	if cands.is_empty():
		return
	var rad := 11.5 if side == 0 else 8.5
	var best_pos := Vector3.ZERO
	var best_score := 0.0
	for cand: Vector3 in cands:
		var sc := 0.0
		if side == 0:
			for b: Dictionary in economy.buildings.values():
				if int(b.team) != TEAM and str(b.kind) == "turret" and float(b.get("emp_timer", 0.0)) <= 0.1 and combat._motion.separation(cand, b) <= rad:
					sc += 1.6
			for u: Dictionary in combat.units.values():
				if int(u.team) != TEAM and str(combat.DATA[u.kind].facility) == "factory" and float(u.get("emp_timer", 0.0)) <= 0.1 and Vector3(u.pos).distance_to(cand) <= rad:
					sc += 1.4
		else:
			for u: Dictionary in combat.units.values():
				if int(u.team) != TEAM and Vector3(u.pos).distance_to(cand) <= rad:
					sc += 1.15
			for b: Dictionary in economy.buildings.values():
				if int(b.team) != TEAM and combat._motion.separation(cand, b) <= rad:
					sc += 1.5 if str(b.kind) in ["turret", "factory", "refinery"] else 0.9
		if sc > best_score:
			best_score = sc
			best_pos = cand
	if side == 0:
		var ai_near := false
		for au: Dictionary in combat.units.values():
			if int(au.team) == TEAM and float(combat.DATA[au.kind].damage) > 0.0 and Vector3(au.pos).distance_to(best_pos) <= 28.0:
				ai_near = true
				break
		if best_score >= (3.0 if ai_near else 4.5):
			combat.use_ability(best_pos, TEAM)
	elif best_score >= 3.2:
		combat.use_ability(best_pos, TEAM)


func _run_map_control() -> void:
	if not is_instance_valid(economy) or not is_instance_valid(combat):
		return
	var guards: Array[Dictionary] = []
	for u: Dictionary in combat.units.values():
		if int(u.team) == TEAM and str(u.order) == "guard" and str(u.job) == "idle" and not bool(u.get("static_guard", false)) and float(combat.DATA[u.kind].damage) > 0.0:
			guards.append(u)
	if guards.is_empty():
		return
	# 1. Grab nearby unguarded supply crates
	if not economy.crates.is_empty():
		for c_v: Variant in economy.crates.values():
			var cr := c_v as Dictionary
			var cpos := Vector3(cr.pos)
			if _player_turret_near(cpos, 12.0):
				continue
			var best_u := {}
			var best_d := 28.0
			for g: Dictionary in guards:
				var d: float = Vector3(g.pos).distance_to(cpos)
				if d < best_d:
					best_d = d
					best_u = g
			if not best_u.is_empty():
				var ccell := _nearest_walkable(grid.world_to_cell(cpos))
				if combat._motion.plan(best_u, ccell):
					best_u.dest = ccell
					best_u.order = "intercept"
					best_u.job = "move"
					guards.erase(best_u)
					break
	# 2. Contest neutral/player capture points (early & aggressive on no-refinery Data Center maps!)
	var dc_economy: bool = not economy.is_building_allowed("refinery")
	var want_capture: bool = (dc_economy and elapsed >= 6.0 and guards.size() >= 1) or (difficulty >= 1 and elapsed >= 35.0 and guards.size() >= 3)
	if want_capture and not commando_mode and not economy.metro_points.is_empty():
		var targets: Array[Dictionary] = []
		for mp: Dictionary in economy.metro_points:
			if int(mp.owner) != TEAM:
				targets.append(mp)
		var ai_home: Vector3 = grid.cell_center(grid.spawn_cell_for(TEAM, economy.faction_for(TEAM)) if grid.has_method("spawn_cell_for") else grid.SPAWN_CELLS[TEAM])
		targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return Vector3(a.pos).distance_squared_to(ai_home) < Vector3(b.pos).distance_squared_to(ai_home))
		for mp: Dictionary in targets:
			var mpos := Vector3(mp.pos)
			if _player_turret_near(mpos, 11.0):
				continue
			var mcell := _nearest_walkable(grid.world_to_cell(mpos))
			var squad_n := 1 if (dc_economy and elapsed < 30.0) else mini(3, maxi(1, guards.size() - 1))
			var sent_cap := 0
			for _si in squad_n:
				if guards.is_empty():
					break
				var cap_u: Dictionary = guards.pop_back()
				if combat._motion.plan(cap_u, mcell):
					cap_u.dest = mcell
					cap_u.order = "intercept"
					cap_u.job = "move"
					sent_cap += 1
			if sent_cap > 0:
				break


func _player_turret_near(pos: Vector3, max_d: float) -> bool:
	for b: Dictionary in economy.buildings.values():
		if int(b.team) != TEAM and str(b.kind) == "turret" and bool(b.get("ready", false)) and combat._motion.separation(pos, b) <= max_d:
			return true
	return false


func base_sites(map_node: Node = null) -> Dictionary:
	var g: Node = map_node if is_instance_valid(map_node) else grid
	if is_instance_valid(g) and str(g.map_id) == "kremlin_finale":
		return KREMLIN_SITES
	return SITES


func turret_sites(map_node: Node = null) -> Array:
	var g: Node = map_node if is_instance_valid(map_node) else grid
	if is_instance_valid(g) and str(g.map_id) == "kremlin_finale":
		return KREMLIN_TURRET_SITES
	return TURRET_SITES


func _build_turret(prof: Dictionary) -> bool:
	if economy.balances[TEAM] < economy.DATA.turret.cost:
		return false
	# Prioritize the turret site closest to the most recent player attack
	var ordered: Array[Vector2i] = []
	for s: Vector2i in turret_sites():
		ordered.append(s)
	if elapsed - _last_threat_at < 90.0:
		ordered.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return grid.cell_center(a).distance_squared_to(_last_threat_pos) < grid.cell_center(b).distance_squared_to(_last_threat_pos))
	for anchor: Vector2i in ordered:
		if _build_at("turret", anchor, bool(prof.slabs)):
			return true
	return false


func _build(kind: String, with_slab: bool = false) -> bool:
	if economy.balances[TEAM] < economy.DATA[kind].cost:
		return false
	return _build_at(kind, base_sites()[kind], with_slab)


func _build_at(kind: String, anchor: Vector2i, with_slab: bool = false) -> bool:
	for radius in range(0, 8):
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dz)) != radius:
					continue
				var c := anchor + Vector2i(dx, dz)
				var check: Dictionary = economy.assess(kind, c, TEAM)
				if check.ok:
					if with_slab and float(check.coverage) < 0.5 and economy.balances[TEAM] >= int(check.cost) + 90:
						# Pour a concrete slab under the footprint first so AI structures get full HP
						var sz: Vector2i = economy.DATA[kind].size
						if sz.x >= 2 and sz.y >= 2 and economy.assess("slab", c, TEAM).ok:
							economy.place("slab", c, TEAM)
					return economy.place(kind, c, TEAM)
	return false


func _choose_bridge_waypoint(flank_enabled: bool) -> Vector2i:
	if _bridge_waypoints.is_empty():
		return Vector2i(-1, -1)
	if not flank_enabled:
		return _bridge_waypoints[1] if _bridge_waypoints.size() > 1 else _bridge_waypoints[0]
	# Pick the bridge with lowest recent casualty heat, preferring not to repeat the exact same bridge twice
	var best_idx := 0
	var best_cost := INF
	for i in _bridge_waypoints.size():
		var cost := float(_bridge_heat[i]) * 2.2 + (1.6 if i == _last_bridge_idx else 0.0)
		if cost < best_cost:
			best_cost = cost
			best_idx = i
	_last_bridge_idx = best_idx
	return _bridge_waypoints[best_idx]


func _send_raid() -> bool:
	var fast: Array[int] = []
	for u: Dictionary in combat.units.values():
		if u.team != TEAM or u.order != "guard" or bool(u.get("static_guard", false)) or combat.DATA[u.kind].damage <= 0:
			continue
		if u.kind in ["scout", "buggy", "apc"] and float(u.hp) >= float(u.max_hp) * 0.75:
			fast.append(int(u.id))
	if fast.size() < 2:
		return false
	var raid_ids: Array[int] = [fast[0], fast[1]]
	# Flank via West (0) or East (2) bridge straight at player harvesters/refineries
	var wp := Vector2i(-1, -1)
	if _bridge_waypoints.size() >= 3:
		wp = _bridge_waypoints[0] if (_bridge_heat[0] <= _bridge_heat[2]) else _bridge_waypoints[2]
	combat.launch_wave(raid_ids, wp, "economy")
	return true


func _send_wave(prof: Dictionary) -> bool:
	if bool(prof.get("citadel_waves", false)):
		var c_pool: Array = ["rkn_enforcer", "rkn_censor", "rkn_firewall", "rkn_obelisk"] if waves_sent >= 2 else ["rkn_rover", "rkn_enforcer", "rkn_censor", "rkn_firewall"]
		var c_cnt := mini(4, 2 + waves_sent / 2)
		for ci in c_cnt:
			var c_cell := _nearest_walkable(Vector2i(24, 9) + Vector2i((ci % 3) - 1, ci / 3))
			var cu: Dictionary = combat._spawn(str(c_pool[posmod(ci + waves_sent, c_pool.size())]), TEAM, c_cell)
			if not cu.is_empty() and waves_sent >= 2 and ci < 2:
				_promote_unit(cu, 1)
	var infantry: Array[int] = []
	var vehicles: Array[int] = []
	for u: Dictionary in combat.units.values():
		if u.team != TEAM or u.order == "assault" or bool(u.get("retreating", false)) or bool(u.get("static_guard", false)) or combat.DATA[u.kind].damage <= 0:
			continue
		if float(u.hp) < float(u.max_hp) * 0.45:
			continue
		if combat.DATA[u.kind].facility == "factory":
			vehicles.append(int(u.id))
		else:
			infantry.append(int(u.id))
	var reserve := 1 if waves_sent == 0 else 2
	var min_wave := 3 if (waves_sent == 0 and difficulty == 0) else (4 if waves_sent == 0 else (5 if difficulty <= 1 else 6))
	if int(prof.get("max_wave", 9)) <= 4:
		min_wave = mini(min_wave, 3)
	if infantry.size() + vehicles.size() < min_wave + reserve:
		return false
	# Always leave at least 1–2 garrison guards at home base
	for _r in reserve:
		if infantry.size() > 1:
			infantry.pop_front()
		elif vehicles.size() > 1:
			vehicles.pop_front()

	var max_size := mini(int(prof.max_wave), (4 if difficulty == 0 else 5) + waves_sent * 2 + difficulty)
	var ids: Array[int] = []
	# Combined arms: lead with armor + support infantry
	while ids.size() < max_size and not (vehicles.is_empty() and infantry.is_empty()):
		if not vehicles.is_empty():
			ids.append(vehicles.pop_front())
		if ids.size() < max_size and not infantry.is_empty():
			ids.append(infantry.pop_front())
	if ids.size() < min_wave:
		return false
	if difficulty >= 1 and waves_sent >= 2:
		var lead_rnk := 2 if (difficulty == 2 and waves_sent >= 4) else 1
		for li in mini(2, ids.size()):
			var lu: Dictionary = combat.units.get(ids[li], {})
			if not lu.is_empty():
				_promote_unit(lu, lead_rnk)

	var wp := _choose_bridge_waypoint(bool(prof.flank))
	var priorities := ["economy", "power", "core", "balanced"]
	var prio: String = priorities[waves_sent % priorities.size()]
	var kinds: Array[String] = []
	for id in ids:
		kinds.append(combat.units[id].kind)
	if bool(prof.flank) and waves_sent >= 1 and ids.size() >= 6 and _bridge_waypoints.size() >= 2:
		var flank_cap := 3 if ids.size() >= 9 else 2
		var flank_ids: Array[int] = []
		var main_ids: Array[int] = []
		for id in ids:
			var uk: String = str(combat.units[id].kind)
			if flank_ids.size() < flank_cap and uk in ["scout", "buggy", "streamer", "apc"]:
				flank_ids.append(id)
			else:
				main_ids.append(id)
		if flank_ids.size() >= 2 and main_ids.size() >= 3:
			var alt_wp := _choose_bridge_waypoint(true)
			if alt_wp == wp:
				alt_wp = _bridge_waypoints[(_last_bridge_idx + 1) % _bridge_waypoints.size()]
			combat.launch_wave(main_ids, wp, prio)
			combat.launch_wave(flank_ids, alt_wp, "economy")
		else:
			combat.launch_wave(ids, wp, prio)
	else:
		combat.launch_wave(ids, wp, prio)
	waves_sent += 1
	wave_history.append({"time": elapsed, "ids": ids, "kinds": kinds, "bridge": _last_bridge_idx, "priority": prio})
	return true
