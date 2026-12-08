extends Node

signal ground_cleared(rect: Rect2i)
signal facility_lost(id: int)
signal credits_delivered(team: int, amount: int, pos: Vector3)
signal building_finished(team: int, kind: String)
signal ruin_cleared(ruin_idx: int, rect: Rect2i, center: Vector3, team: int)
signal metro_captured(idx: int, owner: int, pos: Vector3)
signal upgrade_done(team: int, key: String)
signal crate_picked(crate_id: int, team: int, reward_text: String, pos: Vector3)
signal mine_detonated(pos: Vector3, team: int)
signal team_notice(team: int, text: String)

const UPGRADES := {
	"armor": {"title":"Броня +20%", "cost":220},
	"speed": {"title":"Двигатели +15%", "cost":190},
	"weapon": {"title":"Орудия +20%", "cost":240}
}
const CRATE_SPOTS := [
	Vector2i(23, 19), Vector2i(31, 21), Vector2i(14, 19),
	Vector2i(28, 30), Vector2i(9, 25), Vector2i(40, 22)
]

const Dispatch := preload("res://scripts/haul_dispatch.gd")
const DATA := {
	"slab":{"title":"Тротуарная плитка","size":Vector2i(2,2),"cost":40,"seconds":0.0,"hp":0,"power":0},
	"yard":{"title":"Строительный двор","size":Vector2i(3,3),"cost":460,"seconds":22.0,"hp":1050,"power":8},
	"generator":{"title":"Генератор","size":Vector2i(2,2),"cost":140,"seconds":7.0,"hp":420,"power":40},
	"refinery":{"title":"Переработчик","size":Vector2i(3,2),"cost":300,"seconds":12.0,"hp":720,"power":-12},
	"barracks":{"title":"Казармы","size":Vector2i(2,2),"cost":155,"seconds":8.0,"hp":460,"power":-8},
	"factory":{"title":"Завод","size":Vector2i(3,3),"cost":350,"seconds":16.0,"hp":850,"power":-20},
	"turret":{"title":"Турель","size":Vector2i(1,1),"cost":130,"seconds":7.0,"hp":340,"power":-8},
	"wall":{"title":"Баррикада","size":Vector2i(1,1),"cost":25,"seconds":2.0,"hp":280,"power":0},
	"mine":{"title":"ПТ-мина","size":Vector2i(1,1),"cost":35,"seconds":1.5,"hp":0,"power":0},
	"jammer":{"title":"Глушилка связи","size":Vector2i(2,2),"cost":0,"seconds":1.0,"hp":320,"power":0},
	"sound_stage":{"title":"Концертная саунд-сцена","size":Vector2i(2,2),"cost":0,"seconds":1.0,"hp":320,"power":0},
	"metro_feeder":{"title":"Главный фидер метро","size":Vector2i(2,2),"cost":0,"seconds":1.0,"hp":720,"power":0},
	"proxy_core":{"title":"Прокси-ядро Д-6","size":Vector2i(3,3),"cost":0,"seconds":1.0,"hp":1850,"power":120},
	"gost_breaker":{"title":"Рубильник ГОСТ-74","size":Vector2i(3,3),"cost":0,"seconds":1.0,"hp":1850,"power":120}
}
const BUILD_REACH := 7
const MAX_CRATES := 2
const HARVESTER_COST := 180
const HARVESTER_SECONDS := 12.0
const HARVESTER_RETRY := 1.0
# A paid order that cannot reach a dock must not hang forever behind the "уже
# заказан" guard, so it is cancelled and refunded after this many seconds.
const HARVESTER_GIVE_UP := 20.0
const HARVESTER_CAPACITY := 80.0
const ORDER_FACTION := 1
const RKN_FACTION := 2

var buildings: Dictionary = {}
var harvesters: Dictionary = {}
var slabs: Dictionary = {}
var slab_jobs: Dictionary = {}
var repair_buildings: Dictionary = {}
var metro_points: Array[Dictionary] = []
var upgrades: Array[Dictionary] = [{}, {}]
var crates: Dictionary = {}
var mines: Dictionary = {}
var surge_timer := 0.0
var _crate_timer := 75.0
var _crate_seq := 1
var _mine_seq := 1
var ore_left: Dictionary = {}
var ore_reports: Dictionary = {}
var player_has_mapped := Callable()
var player_sees_cell := Callable()
var _intel_clock := 0.0
var balances: Array[int] = [1100,1100]
var unloaded_by_team: Array[int] = [0,0]
var spent_by_team: Array[int] = [0,0]
var supply_by_team: Array[int] = [0,0]
var demand_by_team: Array[int] = [0,0]
var harvest_orders: Array[float] = [-1.0,-1.0]
var credits: int:
	get: return balances[local_team]
	set(value): balances[local_team] = value
var power_supply: int:
	get: return supply_by_team[local_team]
var power_demand: int:
	get: return demand_by_team[local_team]
var production_rate: float:
	get: return rate_for(local_team)
var harvest_progress: float:
	get: return harvest_orders[local_team]
var faction := 0
var local_team: int = 0
var team_factions: Array[int] = [0, 1]
var unloaded_total: int:
	get: return unloaded_by_team[local_team]
var notice := ""
var notice_seq := 0
var grid: Node
var unit_occupancy := Callable()
var navigation_revision := 0
var allowed_buildings: Array = []
var allowed_upgrades: Array = []
var restrict_tech: bool = false
var player_no_base: bool = false
var enemy_no_base: bool = false
var metro_manual_hack_team0: bool = false
var metro_engineer_only_team0: bool = false
var _dispatch := Dispatch.new()
var _next_id := 1
var _order_homes: Array[int] = [-1,-1]
var _harvest_retry: Array[float] = [0.0,0.0]
var _harvest_stall: Array[float] = [0.0,0.0]


func setup(new_grid: Node, new_faction: int = 0, enemy_faction: int = -1, local_tm: int = 0) -> void:
	if is_instance_valid(grid):
		for id in buildings:
			grid.release_footprint(id)
	grid = new_grid
	unit_occupancy = Callable()
	navigation_revision += 1
	local_team = clampi(local_tm, 0, 1)
	var mine_f: int = clampi(new_faction, 0, 2)
	var foe: int = (0 if mine_f == 2 else 1 - mine_f) if enemy_faction < 0 else clampi(enemy_faction, 0, 2)
	team_factions.assign([mine_f, foe] if local_team == 0 else [foe, mine_f])
	faction = mine_f
	buildings.clear()
	harvesters.clear()
	slabs.clear()
	slab_jobs.clear()
	repair_buildings.clear()
	metro_points.clear()
	metro_manual_hack_team0 = false
	metro_engineer_only_team0 = false
	upgrades = [{}, {}]
	crates.clear()
	mines.clear()
	surge_timer = 0.0
	_crate_timer = 75.0
	_crate_seq = 1
	_mine_seq = 1
	for i in grid.metro_cells.size():
		var mc: Vector2i = grid.metro_cells[i]
		metro_points.append({"idx": i, "cell": mc, "pos": grid.cell_center(mc), "owner": -1, "progress": 0.0, "capturing_team": -1, "income_acc": 0.0})
	ore_left.clear()
	ore_reports.clear()
	_intel_clock = 0.0
	balances.fill(1100)
	unloaded_by_team.fill(0)
	spent_by_team.fill(0)
	harvest_orders.fill(-1.0)
	_order_homes.fill(-1)
	_harvest_retry.fill(0.0)
	_harvest_stall.fill(0.0)
	_next_id = 1
	notice = ""
	notice_seq = 0
	_dispatch.setup(self)
	for z in grid.CELLS:
		for x in grid.CELLS:
			var cell := Vector2i(x,z)
			if grid.kind_at(cell) == grid.Tile.LITHIUM:
				ore_left[cell] = 220 + ((x*13 + z*7) % 4) * 35
	for team in 2:
		if player_no_base and team == local_team:
			continue
		if enemy_no_base and team != local_team:
			continue
		var anchor: Vector2i = grid.yard_anchor(team, faction_for(team)) if grid.has_method("yard_anchor") else (Vector2i(2,2) if team==0 else Vector2i(43,43))
		var yard := Rect2i(anchor,DATA.yard.size)
		if grid.reserve_footprint(yard,_next_id):
			for z in range(yard.position.y,yard.end.y):
				for x in range(yard.position.x,yard.end.x):
					slabs[Vector2i(x,z)] = true
			_make_building("yard",yard,1.0,true,team)
		else:
			_notify("Площадка стартового двора занята")
	_refresh_power()


static func building_title(kind: String, side: int = 0) -> String:
	var raw := kind
	if side == RKN_FACTION:
		match kind:
			"yard": raw = "Цитадель РКН"
			"generator": raw = "Сервер-реактор РКН"
			"refinery": raw = "Коллектор-узел РКН"
			"barracks": raw = "Депо Роверов РКН"
			"factory": raw = "Сборочный Цех РКН"
			"turret": raw = "Лазер-Цензор РКН"
			"wall": raw = "Файрвол-барьер"
	if raw == kind:
		if kind == "barracks":
			raw = "Хаб курьеров" if side == 0 else "Штаб дружины"
		elif DATA.has(kind):
			raw = str(DATA[kind].title)
	return String(TranslationServer.translate(raw))

func is_building_allowed(kind: String) -> bool:
	return (not restrict_tech) or (kind in allowed_buildings)


func is_upgrade_allowed(key: String) -> bool:
	return (not restrict_tech) or (key in allowed_upgrades)


func faction_for(team: int) -> int:
	return team_factions[clampi(team, 0, 1)]


func color_for(team: int) -> int:
	var f: int = faction_for(team)
	if team == 1 and team_factions[0] == team_factions[1]:
		return 1 - f
	return f


func rate_for(team: int) -> float:
	var base_r := 0.5 if demand_by_team[team]>supply_by_team[team] else 1.0
	return base_r * (1.45 if surge_timer > 0.0 else 1.0)


func pay(team: int, amount: int) -> bool:
	if amount<0 or balances[team]<amount: return false
	balances[team] -= amount
	spent_by_team[team] += amount
	return true


func refund(team: int, amount: int) -> void:
	if amount<=0: return
	balances[team] += amount
	spent_by_team[team] = maxi(0,spent_by_team[team]-amount)


func deliver(team: int, amount: int, pos: Vector3 = Vector3.ZERO) -> void:
	balances[team] += amount
	unloaded_by_team[team] += amount
	if amount > 0:
		credits_delivered.emit(team, amount, pos)


func player_known_stock(cell: Vector2i) -> int:
	if not ore_left.has(cell): return -1
	if not player_has_mapped.is_valid(): return int(ore_left[cell])
	if not player_has_mapped.call(cell): return -1
	if player_sees_cell.is_valid() and player_sees_cell.call(cell):
		ore_reports[cell] = int(ore_left[cell])
	return int(ore_reports.get(cell,-1))


func may_dispatch_to(team: int, cell: Vector2i) -> bool:
	if team!=local_team or not player_has_mapped.is_valid(): return int(ore_left[cell])>0
	# A surveyed seam with an unknown quantity is worth visiting. A known dry one is not.
	return bool(player_has_mapped.call(cell)) and player_known_stock(cell)!=0


func _update_reports(dt: float) -> void:
	if not player_sees_cell.is_valid(): return
	_intel_clock -= dt
	if _intel_clock>0.0: return
	_intel_clock = 0.15
	for c: Vector2i in ore_left:
		if player_sees_cell.call(c): ore_reports[c] = int(ore_left[c])


func _max_health(kind: String, team: int) -> int:
	var bonus := 1.2 if faction_for(team) == ORDER_FACTION else 1.0
	return roundi(float(DATA[kind].hp) * bonus)


func _health(kind: String, coverage: float, team: int) -> int:
	return roundi(float(_max_health(kind, team)) * lerpf(0.6, 1.0, coverage))


func _within_reach(rect: Rect2i, team: int) -> bool:
	for b: Dictionary in buildings.values():
		if not b.ready or b.team != team:
			continue
		var source: Rect2i = b.rect
		var dx := maxi(0,maxi(rect.position.x-source.end.x+1,source.position.x-rect.end.x+1))
		var dz := maxi(0,maxi(rect.position.y-source.end.y+1,source.position.y-rect.end.y+1))
		if dx*dx + dz*dz <= BUILD_REACH*BUILD_REACH:
			return true
	return false


func assess(kind: String, anchor: Vector2i, team: int = 0) -> Dictionary:
	var info := {"ok":false,"reason":"","cost":0,"hp":0,"max_hp":0,"coverage":0.0}
	if not DATA.has(kind):
		info.reason = "Неизвестный объект"
		return info
	if player_no_base and team == local_team:
		info.reason = "Тактический рейд без строительства базы"
		return info
	if not is_building_allowed(kind):
		info.reason = "Откроется в следующих миссиях"
		return info
	var data: Dictionary = DATA[kind]
	var rect := Rect2i(anchor,data.size)
	info.cost = data.cost
	if not is_instance_valid(grid) or not grid.is_inside(anchor) or not grid.is_inside(rect.end-Vector2i.ONE):
		info.reason = "За границей района"
		return info
	var covered := 0
	var obstructed := false
	for z in range(anchor.y,rect.end.y):
		for x in range(anchor.x,rect.end.x):
			var c := Vector2i(x,z)
			if slabs.has(c) or (kind == "slab" and slab_jobs.has(c)):
				covered += 1
			if not grid.is_walkable(c) or (kind != "mine" and grid.bridge_at(c)):
				obstructed = true
	var area := rect.get_area()
	info.coverage = float(covered)/float(area)
	info.hp = _health(kind,info.coverage,team)
	info.max_hp = _max_health(kind,team)
	if kind == "slab":
		info.cost = roundi(float(data.cost)*(area-covered)/float(area))
	if obstructed:
		info.reason = "Площадка занята или непроходима"
	elif kind == "mine" and mines.has(anchor):
		info.reason = "Здесь уже установлена мина"
	elif kind != "mine" and not _within_reach(rect,team):
		info.reason = "Дальше семи клеток от готового здания"
	elif kind == "slab" and covered == area:
		info.reason = "Здесь плитка уже лежит (переложим осенью)"
	elif mobile_blocks(rect):
		info.reason = "На площадке движется техника"
	elif balances[team] < info.cost:
		info.reason = "Недостаточно средств"
	else:
		info.ok = true
	return info


func place(kind: String, anchor: Vector2i, team: int = 0) -> bool:
	var info := assess(kind,anchor,team)
	if not info.ok:
		_notify_team(team, info.reason)
		return false
	var rect := Rect2i(anchor,DATA[kind].size)
	if kind == "mine":
		pay(team, info.cost)
		var mid := _mine_seq
		_mine_seq += 1
		mines[anchor] = {"id": mid, "cell": anchor, "pos": grid.cell_center(anchor), "team": team, "arm": 1.5}
		_notify_team(team, "ПТ-мина заложена (взвод 1.5 с)")
		return true
	if kind == "slab":
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var c := Vector2i(x,z)
				slab_jobs.erase(c)
				slabs[c] = true
		pay(team,info.cost)
		ground_cleared.emit(rect)
		building_finished.emit(team, "slab")
		var tile_quips := [
			"Плитка уложена мгновенно (весной переложим!)",
			"Плитка уложена · программа «Моя улица»",
			"Плитка уложена · бордюр свежий!"
		]
		_notify_team(team, tile_quips[slabs.size() % tile_quips.size()])
		return true
	if not grid.reserve_footprint(rect,_next_id):
		_notify_team(team, "Площадка занята")
		return false
	pay(team,info.cost)
	_make_building(kind,rect,info.coverage,false,team)
	navigation_revision += 1
	_notify_team(team, TranslationServer.translate("Начато строительство · %s") % String(TranslationServer.translate(str(DATA[kind].title))))
	return true


func _make_building(kind: String, rect: Rect2i, coverage: float, ready: bool, team: int) -> void:
	ground_cleared.emit(rect)
	var max_hp := _max_health(kind, team)
	var start_hp := _health(kind, coverage, team)
	buildings[_next_id] = {"id":_next_id,"kind":kind,"rect":rect,"hp":start_hp,"max_hp":max_hp,
		"coverage":coverage,"progress":1.0 if ready else 0.0,"ready":ready,"powered":ready,
		"free_harvester_pending":false,"team":team,"faction":faction_for(team),"yaw":0.0}
	_next_id += 1


func _refresh_power() -> void:
	supply_by_team.fill(0)
	demand_by_team.fill(0)
	for b: Dictionary in buildings.values():
		if not b.ready:
			continue
		var power: int = DATA[b.kind].power
		supply_by_team[b.team] += maxi(0,power)
		demand_by_team[b.team] += maxi(0,-power)
	for b: Dictionary in buildings.values():
		b.powered = b.ready and (b.kind != "turret" or bool(b.get("autonomous_power", false)) or (enemy_no_base and int(b.team) == 1) or demand_by_team[b.team] <= supply_by_team[b.team])


func allocate_unit_id() -> int:
	var id := _next_id
	_next_id += 1
	return id


func mobile_blocks(rect: Rect2i) -> bool:
	return _dispatch.blocks_rect(rect) or (unit_occupancy.is_valid() and unit_occupancy.call(rect))


func free_dock(rect: Rect2i) -> Vector2i:
	return _dispatch.best_open_dock(rect, 0, false)


func remove_building(id: int) -> void:
	if not buildings.has(id):
		return
	repair_buildings.erase(id)
	buildings.erase(id)
	grid.release_footprint(id)
	navigation_revision += 1
	_lost_facility(id)


func toggle_repair(id: int, team: int = 0) -> bool:
	var b: Dictionary = buildings.get(id, {})
	if b.is_empty() or int(b.team) != team or not b.ready or bool(b.get("repair_target", false)):
		return false
	if repair_buildings.has(id):
		repair_buildings.erase(id)
		_notify_team(team, "Ремонт приостановлен")
		return false
	if float(b.hp) >= float(b.max_hp) - 0.5:
		_notify_team(team, "Здоровье здания уже полное")
		return false
	if balances[team] < 5:
		_notify_team(team, "Недостаточно средств для ремонта")
		return false
	repair_buildings[id] = true
	_notify_team(team, TranslationServer.translate("Ремонт запущен · %s") % building_title(str(b.kind), int(b.get("faction", faction_for(team)))))
	return true


func sell_building(id: int, team: int = 0) -> int:
	var b: Dictionary = buildings.get(id, {})
	if b.is_empty() or int(b.team) != team or bool(b.get("ally", false)) or bool(b.get("repair_target", false)):
		return 0
	var own_count := 0
	for other: Dictionary in buildings.values():
		if int(other.team) == team and not bool(other.get("ally", false)):
			own_count += 1
	if own_count <= 1:
		_notify_team(team, "Нельзя продать последнее здание на базе")
		return 0
	var refund_amt := roundi(float(DATA[b.kind].cost) * 0.5)
	remove_building(id)
	refund(team, refund_amt)
	_notify_team(team, TranslationServer.translate("Здание продано · возвращено +%d кр.") % refund_amt)
	return refund_amt


func metro_income_rate() -> float:
	if is_instance_valid(grid) and str(grid.map_id) == "moscow_city":
		return 12.0
	return 5.0


func advance_metro_capture(units_dict: Dictionary, dt: float) -> void:
	var mid: String = str(grid.map_id) if is_instance_valid(grid) else ""
	var is_5g: bool = mid == "patriki"
	var is_dc: bool = mid == "moscow_city"
	var is_mkad: bool = mid == "mkad_highway"
	var is_ost: bool = mid == "ostankino"
	var is_d6: bool = mid == "metro_d6"
	var is_mayak: bool = mid == "metro_mayakovskaya"
	var is_zil: bool = mid == "zil_factory"
	var cap_gain_txt := "Вышка 5G захвачена · +5 кр/с и обзор!" if is_5g else ("Дата-центр захвачен · +12 кр/с и обзор!" if is_dc else ("КПП МКАД захвачен · +5 кр/с и обзор!" if is_mkad else ("Ретранслятор захвачен · +5 кр/с и ускорение взлома!" if is_ost else ("Узел Д-6 захвачен · шлюз открыт и подкрепление!" if is_d6 else ("Аварийный узел починен · прорыв перекрыт!" if is_mayak else ("Диспетчерская захвачена · +5 кр/с и обзор!" if is_zil else "Станция метро захвачена · +5 кр/с и обзор!"))))))
	var cap_lost_txt := "Противник захватил вышку 5G!" if is_5g else ("Противник захватил дата-центр!" if is_dc else ("Противник захватил КПП МКАД!" if is_mkad else ("Противник захватил ретранслятор!" if is_ost else ("Противник захватил узел Д-6!" if is_d6 else ("Противник захватил диспетчерскую!" if is_zil else "Противник захватил станцию метро!")))))
	for m: Dictionary in metro_points:
		var c0 := 0
		var eng0 := 0
		var c1 := 0
		var mpos: Vector3 = m.pos
		for u: Dictionary in units_dict.values():
			if Vector3(u.pos).distance_squared_to(mpos) <= 27.0:
				if int(u.team) == 0:
					c0 += 1
					if str(u.get("kind", "")) == "engineer":
						eng0 += 1
				else:
					c1 += 1
		var can_cap0: bool = (eng0 > 0) if metro_engineer_only_team0 else (c0 > 0)
		m["needs_engineer"] = metro_engineer_only_team0 and c0 > 0 and eng0 == 0 and c1 == 0 and int(m.owner) != 0
		if can_cap0 and c1 == 0:
			if not metro_manual_hack_team0:
				if int(m.owner) != 0:
					if int(m.capturing_team) != 0:
						m.capturing_team = 0
						m.progress = 0.0
					var cap_rate: float = (dt / 4.5 * minf(1.8, 1.0 + 0.7 * float(eng0 - 1))) if metro_engineer_only_team0 else (dt / 5.5)
					m.progress = minf(1.0, float(m.progress) + cap_rate)
					if float(m.progress) >= 1.0 - 0.0001:
						var was_rival: bool = int(m.owner) == 1
						m.owner = 0
						m.progress = 0.0
						m.capturing_team = -1
						m["needs_engineer"] = false
						metro_captured.emit(int(m.idx), 0, mpos)
						_notify_team(0, cap_gain_txt)
						if was_rival:
							_notify_team(1, cap_lost_txt)
				elif float(m.progress) > 0.0 and int(m.capturing_team) != 0:
					m.progress = maxf(0.0, float(m.progress) - dt * 0.45)
					if float(m.progress) <= 0.001:
						m.progress = 0.0
						m.capturing_team = -1
		elif c1 > 0 and c0 == 0 and not metro_engineer_only_team0:
			if int(m.owner) != 1:
				if int(m.capturing_team) != 1:
					m.capturing_team = 1
					m.progress = 0.0
				m.progress = minf(1.0, float(m.progress) + dt / 5.5)
				if float(m.progress) >= 1.0 - 0.0001:
					var was_player: bool = int(m.owner) == 0
					m.owner = 1
					m.progress = 0.0
					m.capturing_team = -1
					metro_captured.emit(int(m.idx), 1, mpos)
					_notify_team(1, cap_gain_txt)
					if was_player:
						_notify_team(0, cap_lost_txt)
			elif float(m.progress) > 0.0 and int(m.capturing_team) != 1 and not metro_manual_hack_team0:
				m.progress = maxf(0.0, float(m.progress) - dt * 0.45)
				if float(m.progress) <= 0.001:
					m.progress = 0.0
					m.capturing_team = -1
		elif c0 == 0 and c1 == 0 and not metro_manual_hack_team0:
			if float(m.progress) > 0.0 and int(m.capturing_team) != int(m.owner):
				m.progress = maxf(0.0, float(m.progress) - dt * 0.22)
				if float(m.progress) <= 0.001:
					m.progress = 0.0
					m.capturing_team = -1


func complete_metro_hack(idx: int, team: int = 0) -> bool:
	if idx < 0 or idx >= metro_points.size():
		return false
	var m: Dictionary = metro_points[idx]
	m.owner = team
	m.progress = 0.0
	m.capturing_team = -1
	metro_captured.emit(int(m.idx), team, Vector3(m.pos))
	return true


func transfer_building(id: int, team: int, side: int) -> void:
	var b: Dictionary = buildings[id]
	if b.team == team:
		return
	b.team = team
	b.faction = side
	b.free_harvester_pending = false
	_lost_facility(id)


func _lost_facility(id: int) -> void:
	for team in 2:
		if _order_homes[team] == id:
			harvest_orders[team] = -1.0
			_order_homes[team] = -1
			_harvest_retry[team] = 0.0
			_harvest_stall[team] = 0.0
	facility_lost.emit(id)
	_refresh_power()


func order_harvester(team: int = 0) -> bool:
	if not is_building_allowed("refinery"):
		_notify_team(team, "Сбор лития отключён · доход приносят дата-центры")
		return false
	if harvest_orders[team] >= 0.0:
		_notify_team(team, "Харвестер уже заказан")
		return false
	for b: Dictionary in buildings.values():
		if b.kind == "refinery" and b.ready and b.team == team:
			_order_homes[team] = b.id
			break
	if _order_homes[team] < 0:
		_notify_team(team, "Для заказа нужен готовый переработчик")
		return false
	if not pay(team,HARVESTER_COST):
		_notify_team(team, "Недостаточно средств")
		_order_homes[team] = -1
		return false
	harvest_orders[team] = 0.0
	_notify_team(team, "Харвестер вызван · уже ищет курьерский маршрут")
	return true


func advance(dt: float) -> void:
	if not is_instance_valid(grid) or not is_finite(dt) or dt <= 0.0:
		return
	var remaining := dt
	while remaining > 0.000001:
		var step := minf(remaining,0.2)
		_step(step)
		remaining -= step


func _step(dt: float) -> void:
	_update_reports(dt)
	surge_timer = maxf(0.0, surge_timer - dt)
	for mc: Vector2i in mines:
		var m: Dictionary = mines[mc]
		if float(m.arm) > 0.0:
			m.arm = maxf(0.0, float(m.arm) - dt)
	var slab_secs := maxf(0.1, float(DATA.slab.seconds))
	for c: Vector2i in slab_jobs.keys():
		var job: Dictionary = slab_jobs[c]
		job.progress = minf(1.0, float(job.progress) + dt * rate_for(int(job.team)) / slab_secs)
		if float(job.progress) >= 1.0 - 0.000001:
			slabs[c] = true
			slab_jobs.erase(c)
	for bid: int in repair_buildings.keys():
		var b: Dictionary = buildings.get(bid, {})
		if b.is_empty() or not b.ready or float(b.hp) >= float(b.max_hp) - 0.01:
			repair_buildings.erase(bid)
			continue
		var heal := minf(float(b.max_hp) - float(b.hp), 26.0 * dt)
		var cost_f := heal * 0.35
		var cost_i := ceili(cost_f)
		if balances[int(b.team)] < cost_i:
			repair_buildings.erase(bid)
			_notify_team(int(b.team), "Ремонт остановлен: не хватает средств")
			continue
		if randf() < cost_f or float(b.hp) + heal >= float(b.max_hp) - 0.01:
			pay(int(b.team), maxi(1, roundi(cost_f)))
		b.hp = minf(float(b.max_hp), float(b.hp) + heal)
	var m_rate: float = metro_income_rate()
	var m_chunk: int = 12 if m_rate >= 10.0 else 10
	for m: Dictionary in metro_points:
		var own: int = int(m.owner)
		if own == 0 or own == 1:
			m.income_acc = float(m.income_acc) + m_rate * dt
			if float(m.income_acc) >= float(m_chunk):
				m.income_acc = float(m.income_acc) - float(m_chunk)
				deliver(own, m_chunk, Vector3(m.pos))
	var finished := false
	for b: Dictionary in buildings.values():
		if b.ready:
			continue
		b.progress = minf(1.0,b.progress + dt*rate_for(b.team)/float(DATA[b.kind].seconds))
		if b.progress >= 1.0 - 0.000001:
			b.progress = 1.0
			b.ready = true
			b.free_harvester_pending = b.kind == "refinery"
			finished = true
			building_finished.emit(b.team, b.kind)
			_notify_team(int(b.team), TranslationServer.translate("Готово · %s") % building_title(str(b.kind), int(b.faction)))
	if finished:
		_refresh_power()
	for b: Dictionary in buildings.values():
		if b.free_harvester_pending and _dispatch.spawn(b,_next_id):
			_next_id += 1
			b.free_harvester_pending = false
	for team in 2:
		if harvest_orders[team]<0.0: continue
		harvest_orders[team] = minf(1.0,harvest_orders[team] + dt*rate_for(team)/HARVESTER_SECONDS)
		if harvest_orders[team] < 1.0 - 0.000001: continue
		harvest_orders[team] = 1.0
		# The order is paid and ready, but every dock may be occupied. Polling the
		# dock pathing each frame is wasted work, so attempts are spaced out and a
		# hopeless order is cancelled instead of blocking the queue forever.
		_harvest_retry[team] -= dt
		if _harvest_retry[team] > 0.0: continue
		_harvest_retry[team] = HARVESTER_RETRY
		_harvest_stall[team] += HARVESTER_RETRY
		var home: Dictionary = buildings.get(_order_homes[team],{})
		if not home.is_empty() and _dispatch.spawn(home,_next_id):
			_next_id += 1
			harvest_orders[team] = -1.0
			_order_homes[team] = -1
			_harvest_retry[team] = 0.0
			_harvest_stall[team] = 0.0
			_notify_team(team, "Дополнительный харвестер готов")
			continue
		if home.is_empty() or _harvest_stall[team] >= HARVESTER_GIVE_UP:
			var lost_dock: bool = not home.is_empty()
			harvest_orders[team] = -1.0
			_order_homes[team] = -1
			_harvest_retry[team] = 0.0
			_harvest_stall[team] = 0.0
			refund(team,HARVESTER_COST)
			_notify_team(team, "Заказ харвестера отменён, деньги возвращены: нет свободного выезда у переработчика" if lost_dock else "Заказ харвестера отменён, деньги возвращены: переработчик потерян")
	_dispatch.advance(dt)


func speed_mult(team: int) -> float:
	return 1.15 if upgrades[clampi(team, 0, 1)].has("speed") else 1.0


func weapon_mult(team: int) -> float:
	return 1.20 if upgrades[clampi(team, 0, 1)].has("weapon") else 1.0


func armor_mult(team: int) -> float:
	return 1.20 if upgrades[clampi(team, 0, 1)].has("armor") else 1.0


func buy_upgrade(key: String, team: int = 0) -> bool:
	var tm := clampi(team, 0, 1)
	if not UPGRADES.has(key) or upgrades[tm].has(key):
		return false
	if not is_upgrade_allowed(key):
		_notify_team(tm, "Технология откроется в следующих миссиях")
		return false
	var spec: Dictionary = UPGRADES[key]
	if not pay(tm, int(spec.cost)):
		_notify_team(tm, "Недостаточно средств для улучшения")
		return false
	upgrades[tm][key] = true
	upgrade_done.emit(tm, key)
	_notify_team(tm, TranslationServer.translate("Исследовано · %s") % String(TranslationServer.translate(str(spec.title))))
	return true


func advance_crates(units_dict: Dictionary, dt: float) -> void:
	_crate_timer -= dt
	if _crate_timer <= 0.0 and crates.size() < 1 and is_instance_valid(grid):
		_crate_timer = 110.0
		var spots: Array = grid.crate_spots if not (grid.crate_spots as Array).is_empty() else CRATE_SPOTS
		var spot: Vector2i = spots[(_crate_seq - 1) % spots.size()]
		var cell := _find_open_crate_cell(spot)
		if cell != Vector2i(-1, -1):
			var cid := _crate_seq
			_crate_seq += 1
			var rewards := ["credits", "heal", "rank"]
			crates[cid] = {"id": cid, "cell": cell, "pos": grid.cell_center(cell), "kind": rewards[cid % rewards.size()]}
	for cid: int in crates.keys():
		var c: Dictionary = crates[cid]
		var cpos: Vector3 = c.pos
		for u: Dictionary in units_dict.values():
			if Vector3(u.pos).distance_squared_to(cpos) <= 7.2:
				var tm: int = int(u.team)
				var txt := ""
				if c.kind == "credits":
					deliver(tm, 160, cpos)
					var credit_quips := [
						"+160 кр. (кэшбэк от банка)",
						"+160 кр. (заначка в хрущёвке)",
						"+160 кр. (донат от чата)"
					]
					txt = credit_quips[cid % credit_quips.size()]
				elif c.kind == "heal":
					for ally: Dictionary in units_dict.values():
						if int(ally.team) == tm and Vector3(ally.pos).distance_to(cpos) <= 10.0:
							ally.hp = float(ally.max_hp)
					txt = "Шаурма у метро: отряд полностью здоров!"
				else:
					var next_r := mini(3, int(u.get("rank", 0)) + 1)
					if next_r > int(u.get("rank", 0)):
						u.rank = next_r
						var bonus := float(u.max_hp) * 0.15
						u.max_hp = float(u.max_hp) + bonus
						u.hp = float(u.max_hp)
					else:
						deliver(tm, 120, cpos)
					txt = "Повышение без индексации зарплаты!"
				crates.erase(cid)
				crate_picked.emit(cid, tm, txt, cpos)
				_notify_team(tm, TranslationServer.translate("Ящик снабжения · %s") % String(TranslationServer.translate(txt)))
				break


func spawn_crate_at(anchor: Vector2i, reward_kind: String = "", force: bool = false) -> bool:
	if not force and crates.size() >= MAX_CRATES:
		return false
	var cell := _find_open_crate_cell(anchor)
	if cell == Vector2i(-1, -1):
		return false
	var cid := _crate_seq
	_crate_seq += 1
	var rewards := ["credits", "heal", "rank"]
	var rk: String = reward_kind if not reward_kind.is_empty() else rewards[cid % rewards.size()]
	crates[cid] = {"id": cid, "cell": cell, "pos": grid.cell_center(cell), "kind": rk}
	return true


func _find_open_crate_cell(anchor: Vector2i) -> Vector2i:
	for r in range(0, 5):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := anchor + Vector2i(dx, dz)
				if grid.is_inside(c) and grid.is_walkable(c):
					var busy := false
					for existing: Dictionary in crates.values():
						if existing.cell == c:
							busy = true
							break
					if not busy:
						return c
	return Vector2i(-1, -1)


func command_harvester_demolish(harvester_id: int, ruin_idx: int) -> bool:
	return _dispatch.command_demolish(harvester_id, ruin_idx)


func command_harvester_mine(harvester_id: int, ore_cell: Vector2i) -> bool:
	return _dispatch.command_mine(harvester_id, ore_cell)


func _notify(message: String) -> void:
	notice = message
	notice_seq += 1


func _notify_team(team: int, message: String) -> void:
	if team == local_team:
		_notify(message)
	team_notice.emit(team, message)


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
