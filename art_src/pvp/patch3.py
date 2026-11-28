import sys
sys.path.insert(0, r'C:\Users\Simfony\Desktop\ms\art_src\pvp')
from patch1_lib import load, save, apply, D

# ------------------------------------------------------------ combat_sim.gd: PvP guard home follows the player's orders
apply('combat_sim.gd', [
    ('func _stand(u: Dictionary) -> void:\n\t_motion.stop(u)\n', 'func _stand(u: Dictionary) -> void:\n\t_motion.stop(u)\n\tif pvp_mode:\n\t\tu.home = u.pos\n'),
])

MAIN_TAIL = '''

# ================================================================ PvP
func _is_guest() -> bool:
	return pvp_mode and not pvp_is_host


func _send_cmd(d: Dictionary) -> void:
	if is_instance_valid(pvp_client):
		pvp_client.send_cmd({"d": Codec.enc(d)})


func _ev(name_: String, args: Array) -> void:
	if is_instance_valid(pvp_client):
		pvp_client.send_ev({"d": Codec.enc({"s": name_, "a": args})})


func _cmd_move(ids: Array, cell: Vector2i, queue_wp: bool = false) -> bool:
	if _is_guest():
		if ids.is_empty() or not grid.is_walkable(cell):
			return false
		_send_cmd({"a": "move", "ids": ids.duplicate(), "cell": cell, "q": queue_wp})
		return true
	return combat.command_move(ids, cell, queue_wp, local_team)


func _cmd_amove(ids: Array, cell: Vector2i, queue_wp: bool = false) -> bool:
	if _is_guest():
		if ids.is_empty() or not grid.is_walkable(cell):
			return false
		_send_cmd({"a": "amove", "ids": ids.duplicate(), "cell": cell, "q": queue_wp})
		return true
	return combat.command_attack_move(ids, cell, queue_wp, local_team)


func _cmd_target(ids: Array, kind: String, id: int) -> bool:
	if _is_guest():
		if ids.is_empty() or _record(kind, id).is_empty():
			return false
		_send_cmd({"a": "target", "ids": ids.duplicate(), "k": kind, "id": id})
		return true
	return combat.command_target(ids, kind, id, local_team)


func _cmd_stop(ids: Array) -> void:
	if _is_guest():
		_send_cmd({"a": "stop", "ids": ids.duplicate()})
	else:
		combat.command_stop(ids, local_team)


func _cmd_hold(ids: Array) -> void:
	if _is_guest():
		_send_cmd({"a": "hold", "ids": ids.duplicate()})
	else:
		combat.command_hold(ids, local_team)


func _cmd_rally(bid: int, cell: Vector2i) -> bool:
	if _is_guest():
		var b: Dictionary = economy.buildings.get(bid, {})
		if b.is_empty() or int(b.team) != local_team or not grid.is_walkable(cell):
			return false
		_send_cmd({"a": "rally", "b": bid, "cell": cell})
		return true
	return combat.set_rally(bid, cell, local_team)


func _cmd_ability(pos: Vector3) -> bool:
	if _is_guest():
		if not combat.can_use_ability(local_team):
			return false
		combat.ability_cd[local_team] = combat.ability_cooldown_max(local_team)
		_send_cmd({"a": "ability", "pos": pos})
		return true
	return combat.use_ability(pos, local_team)


func _cmd_train(kind: String) -> bool:
	if _is_guest():
		if not combat.train_reason(kind, local_team).is_empty():
			return false
		_send_cmd({"a": "train", "k": kind})
		return true
	return combat.train(kind, local_team)


func _cmd_harvester() -> bool:
	if _is_guest():
		_send_cmd({"a": "harv"})
		return true
	return economy.order_harvester(local_team)


func _cmd_upgrade(key: String) -> bool:
	if _is_guest():
		if int(economy.balances[local_team]) < int(economy.UPGRADES[key].cost) or economy.upgrades[local_team].has(key):
			return false
		_send_cmd({"a": "upgrade", "k": key})
		return true
	return economy.buy_upgrade(key, local_team)


func _cmd_place(kind: String, anchor: Vector2i) -> bool:
	if _is_guest():
		if not bool(economy.assess(kind, anchor, local_team).ok):
			return false
		_send_cmd({"a": "place", "k": kind, "at": anchor})
		return true
	return economy.place(kind, anchor, local_team)


func _do_repair(bid: int) -> void:
	if _is_guest():
		_send_cmd({"a": "repair", "id": bid})
	else:
		economy.toggle_repair(bid, local_team)
	refresh_panel()


func _cmd_sell(bid: int) -> int:
	if _is_guest():
		_send_cmd({"a": "sell", "id": bid})
		return 1
	return economy.sell_building(bid, local_team)


func _cmd_h_mine(hid: int, cell: Vector2i) -> bool:
	if _is_guest():
		_send_cmd({"a": "hmine", "id": hid, "cell": cell})
		return true
	return economy.command_harvester_mine(hid, cell)


func _cmd_h_demo(hid: int, idx: int) -> bool:
	if _is_guest():
		_send_cmd({"a": "hdemo", "id": hid, "idx": idx})
		return true
	return economy.command_harvester_demolish(hid, idx)


func _setup_pvp() -> void:
	status.text = "PvP 1×1 · соперник: %s" % pvp_opponent_name
	if not is_instance_valid(pvp_client):
		return
	pvp_client.cmd_received.connect(_on_pvp_cmd)
	pvp_client.snap_received.connect(_on_pvp_snap)
	pvp_client.ev_received.connect(_on_pvp_ev)
	pvp_client.chat_received.connect(_on_pvp_chat)
	pvp_client.peer_left.connect(_on_pvp_peer_left)
	pvp_client.disconnected.connect(_on_pvp_disconnected)
	if not pvp_is_host:
		base.interpolate_remote = true
		troops.interpolate_remote = true
		_send_cmd({"a": "ready"})
		return
	combat.fired.connect(func(o: Vector3, t: Vector3, w: String, f: int) -> void: _ev("fired", [o, t, w, f]))
	combat.exploded.connect(func(p: Vector3, h: bool) -> void: _ev("exploded", [p, h]))
	combat.unit_ready.connect(func(tm: int, k: String) -> void: if tm != local_team: _ev("unit_ready", [tm, k]))
	combat.unit_promoted.connect(func(uid: int, rk: int, p: Vector3) -> void: _ev("promoted", [uid, rk, p]))
	combat.ability_triggered.connect(func(k: String, p: Vector3, tm: int) -> void: _ev("ability", [k, p, tm]))
	combat.vehicle_wrecked.connect(func(p: Vector3, y: float, h: bool) -> void: _ev("wreck", [p, y, h]))
	combat.building_collapsed.connect(func(c: Vector3, e: Vector2) -> void: _ev("collapse", [c, e]))
	combat.infantry_blasted.connect(func(p: Vector3, d: Vector3, f: int) -> void: _ev("blasted", [p, d, f]))
	combat.artillery_incoming.connect(func(p: Vector3) -> void: _ev("shell", [p]))
	combat.attacked.connect(func(tm: int, p: Vector3) -> void:
		var now_ms: int = Time.get_ticks_msec()
		if tm != local_team and now_ms - _last_attack_ev_ms > 1200:
			_last_attack_ev_ms = now_ms
			_ev("attacked", [tm, p]))
	combat.attacker_spotted.connect(func(p: Vector3, tm: int) -> void: if tm != local_team: _ev("spotted", [p, tm]))
	economy.ruin_cleared.connect(func(i: int, r: Rect2i, c: Vector3, tm: int) -> void: _ev("ruin", [i, r, c, tm]))
	economy.metro_captured.connect(func(i: int, o: int, p: Vector3) -> void: _ev("metro", [i, o, p]))
	economy.crate_picked.connect(func(cid: int, tm: int, txt: String, p: Vector3) -> void: _ev("crate", [cid, tm, txt, p]))
	economy.credits_delivered.connect(func(tm: int, amt: int, p: Vector3) -> void: if tm != local_team: _ev("credits", [tm, amt, p]))
	economy.building_finished.connect(func(tm: int, k: String) -> void: if tm != local_team: _ev("built", [tm, k]))
	economy.mine_detonated.connect(func(p: Vector3, tm: int) -> void: _ev("mine", [p, tm]))
	economy.team_notice.connect(func(tm: int, txt: String) -> void: if tm != local_team: _ev("notice", [txt]))


func _advance_pvp(delta: float) -> void:
	_pvp_elapsed += delta
	commander.elapsed += delta
	if pvp_is_host:
		if not _peer_ready:
			_wait_peer += delta
			status.text = "PvP · ждём загрузку соперника…"
			if _wait_peer > 25.0:
				_peer_ready = true
			base.sync()
			troops.sync(selected)
			return
		economy.advance(delta)
		combat.advance(delta)
	else:
		economy.guest_extrapolate(delta)
		combat.guest_extrapolate(delta)
		if not _got_snap:
			_ready_cd -= delta
			if _ready_cd <= 0.0:
				_ready_cd = 0.5
				_send_cmd({"a": "ready"})
	fog.tick_reveals(delta)
	sight_time -= delta
	if sight_time <= 0.0:
		fog.refresh()
		sight_time = 0.12
	for i in range(selected.size() - 1, -1, -1):
		if not combat.units.has(selected[i]) or combat.units[selected[i]].team != local_team:
			selected.remove_at(i)
	if pick_type != "" and not fog.entity_visible(pick_type, pick_id):
		pick_id = selected[0] if not selected.is_empty() else -1
		pick_type = "unit" if pick_id >= 0 else ""
	base.sync()
	troops.sync(selected)
	if pvp_is_host:
		_check_outcome()
		_snap_accum += delta
		if _snap_accum >= 0.125 and not match_over:
			_snap_accum = 0.0
			_send_snapshot()


func _send_snapshot() -> void:
	_snap_n += 1
	var slow: bool = _snap_n % 4 == 1
	var br: Array = []
	for st: Dictionary in grid.bridge_state:
		br.append([float(st.hp), bool(st.broken), float(st.rebuild_cd)])
	var snap: Dictionary = {"eco": economy.export_snapshot(slow), "cmb": combat.export_snapshot(), "br": br,
		"rn": grid.demolished_ruins.keys(), "dt": 0.125}
	pvp_client.send_snap({"d": Codec.enc(snap)})


func _on_pvp_snap(msg: Dictionary) -> void:
	if pvp_is_host or match_over:
		return
	var s: Dictionary = Codec.dec(msg.get("d", {}))
	if not s.has("eco"):
		return
	_got_snap = true
	var dt: float = float(s.dt)
	economy.apply_snapshot(s.eco, dt)
	combat.apply_snapshot(s.cmb, dt)
	var br: Array = s.br
	for i in mini(br.size(), grid.bridge_state.size()):
		var st: Dictionary = grid.bridge_state[i]
		var want_broken: bool = bool(br[i][1])
		if want_broken and not bool(st.broken):
			st.hp = 1.0
			grid.damage_bridge(i, 1.0)
		elif not want_broken and bool(st.broken):
			grid.repair_bridge(i)
		st.hp = float(br[i][0])
		st.rebuild_cd = float(br[i][2])
	for idx_v: Variant in (s.rn as Array):
		var idx: int = int(idx_v)
		if not grid.demolished_ruins.has(idx):
			grid.demolish_ruin(idx)
			DistrictArt.hide_ruin($Scenery, idx)


func _on_pvp_cmd(msg: Dictionary) -> void:
	if not pvp_is_host or match_over:
		return
	var c: Dictionary = Codec.dec(msg.get("d", {}))
	var tm := 1
	var ids: Array = c.get("ids", [])
	match str(c.get("a", "")):
		"ready":
			_peer_ready = true
		"move":
			combat.command_move(ids, c.cell, bool(c.q), tm)
		"amove":
			combat.command_attack_move(ids, c.cell, bool(c.q), tm)
		"target":
			combat.command_target(ids, str(c.k), int(c.id), tm)
		"stop":
			combat.command_stop(ids, tm)
		"hold":
			combat.command_hold(ids, tm)
		"rally":
			combat.set_rally(int(c.b), c.cell, tm)
		"ability":
			combat.use_ability(c.pos, tm)
		"train":
			combat.train(str(c.k), tm)
		"harv":
			economy.order_harvester(tm)
		"upgrade":
			economy.buy_upgrade(str(c.k), tm)
		"place":
			economy.place(str(c.k), c.at, tm)
			base.sync()
		"repair":
			economy.toggle_repair(int(c.id), tm)
		"sell":
			economy.sell_building(int(c.id), tm)
			base.sync()
		"hmine":
			var h1: Dictionary = economy.harvesters.get(int(c.id), {})
			if not h1.is_empty() and int(h1.team) == tm:
				economy.command_harvester_mine(int(c.id), c.cell)
		"hdemo":
			var h2: Dictionary = economy.harvesters.get(int(c.id), {})
			if not h2.is_empty() and int(h2.team) == tm:
				economy.command_harvester_demolish(int(c.id), int(c.idx))


func _on_pvp_ev(msg: Dictionary) -> void:
	if pvp_is_host:
		return
	var ev: Dictionary = Codec.dec(msg.get("d", {}))
	var a: Array = ev.get("a", [])
	match str(ev.get("s", "")):
		"fired":
			combat.fired.emit(a[0], a[1], str(a[2]), int(a[3]))
		"exploded":
			combat.exploded.emit(a[0], bool(a[1]))
		"unit_ready":
			combat.unit_ready.emit(int(a[0]), str(a[1]))
		"promoted":
			combat.unit_promoted.emit(int(a[0]), int(a[1]), a[2])
		"ability":
			combat.ability_triggered.emit(str(a[0]), a[1], int(a[2]))
		"wreck":
			combat.vehicle_wrecked.emit(a[0], float(a[1]), bool(a[2]))
		"collapse":
			combat.building_collapsed.emit(a[0], a[1])
		"blasted":
			combat.infantry_blasted.emit(a[0], a[1], int(a[2]))
		"shell":
			combat.artillery_incoming.emit(a[0])
		"attacked":
			combat.attacked.emit(int(a[0]), a[1])
		"spotted":
			combat.attacker_spotted.emit(a[0], int(a[1]))
		"ruin":
			economy.ruin_cleared.emit(int(a[0]), a[1], a[2], int(a[3]))
		"metro":
			economy.metro_captured.emit(int(a[0]), int(a[1]), a[2])
		"crate":
			economy.crate_picked.emit(int(a[0]), int(a[1]), str(a[2]), a[3])
		"credits":
			economy.credits_delivered.emit(int(a[0]), int(a[1]), a[2])
		"built":
			economy.building_finished.emit(int(a[0]), str(a[1]))
		"mine":
			economy.mine_detonated.emit(a[0], int(a[1]))
		"notice":
			economy._notify(str(a[0]))
		"end":
			if not match_over:
				_finish_match(int(a[0]) == local_team)


func _on_pvp_peer_left() -> void:
	if match_over:
		return
	panel.show_message("Соперник вышел из матча — техническая победа!")
	_finish_match(true)


func _on_pvp_disconnected(reason: String) -> void:
	if match_over:
		return
	panel.show_message(reason)
	_finish_match(false)


func _build_pvp_chat() -> void:
	var box := Panel.new()
	box.name = "PvpChatPanel"
	box.position = Vector2(24, 24)
	box.size = Vector2(300, 214)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.066, 0.095, 0.106, 0.88)
	st.border_width_left = 3
	st.border_color = Color("#98d5bd")
	box.add_theme_stylebox_override("panel", st)
	$SurveyUI.add_child(box)
	var head := Label.new()
	head.position = Vector2(12, 7)
	head.size = Vector2(276, 18)
	head.text = "PvP 1×1 · против: %s" % pvp_opponent_name
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", Color("#98d5bd"))
	box.add_child(head)
	_chat_box = Label.new()
	_chat_box.position = Vector2(12, 28)
	_chat_box.size = Vector2(276, 104)
	_chat_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_box.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_chat_box.clip_text = true
	_chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_box.add_theme_font_size_override("font_size", 11)
	_chat_box.add_theme_color_override("font_color", Color("#e8e4d3"))
	_chat_box.text = "Enter — написать · кнопки ниже — быстрые фразы"
	box.add_child(_chat_box)
	_chat_input = LineEdit.new()
	_chat_input.position = Vector2(12, 136)
	_chat_input.size = Vector2(276, 24)
	_chat_input.placeholder_text = "Enter — чат"
	_chat_input.max_length = 120
	_chat_input.add_theme_font_size_override("font_size", 12)
	_chat_input.text_submitted.connect(func(txt: String) -> void:
		_send_chat(txt)
		_chat_input.clear()
		_chat_input.release_focus())
	_chat_input.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			_chat_input.release_focus()
			_chat_input.accept_event())
	box.add_child(_chat_input)
	for i in PVP_TAUNTS.size():
		var b := Button.new()
		b.text = PVP_TAUNTS[i]
		b.position = Vector2(12 + (i % 2) * 140, 166 + (i / 2) * 22)
		b.size = Vector2(136, 20)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 10)
		var phrase: String = PVP_TAUNTS[i]
		b.pressed.connect(func() -> void: _send_chat(phrase))
		box.add_child(b)


func _send_chat(txt: String) -> void:
	var t: String = txt.strip_edges()
	if t.is_empty() or not is_instance_valid(pvp_client):
		return
	pvp_client.send_chat(t)


func _on_pvp_chat(from_team: int, text: String) -> void:
	var who: String = "Вы" if from_team == local_team else pvp_opponent_name
	_chat_log.append({"w": who, "x": text})
	while _chat_log.size() > 7:
		_chat_log.pop_front()
	if is_instance_valid(_chat_box):
		var lines := PackedStringArray()
		for e: Dictionary in _chat_log:
			lines.append("%s: %s" % [e.w, e.x])
		_chat_box.text = "\\n".join(lines)
	if from_team != local_team:
		panel.show_message("%s: %s" % [pvp_opponent_name, text])
		if is_instance_valid(sound):
			sound.play("click", -6.0)


func _focus_chat() -> void:
	if is_instance_valid(_chat_input):
		_chat_input.grab_focus()
'''

s, c = load(D + 'main.gd')

def rep(o, n, cnt=1):
    global s
    assert o in s, o[:100]
    s = s.replace(o, n) if cnt == 0 else s.replace(o, n, cnt)

def replace_block(start_marker, end_marker, new_text):
    global s
    a = s.index(start_marker)
    b = s.index(end_marker, a)
    s = s[:a] + new_text + s[b:]

rep('const NO_CELL := Vector2i(-1, -1)\n', 'const NO_CELL := Vector2i(-1, -1)\nconst Codec := preload("res://scripts/pvp_codec.gd")\nconst PVP_TAUNTS := ["Го 1×1 у Кремля!", "Где плитка?!", "Отключаю воду!", "GG WP!"]\n')
rep('@export var survival_mode: bool = false\n', '''@export var survival_mode: bool = false
var pvp_mode := false
var pvp_is_host := true
var local_team := 0
var enemy_faction := -1
var pvp_client: Node
var pvp_opponent_name := "Соперник"
var _snap_accum := 0.0
var _snap_n := 0
var _pvp_elapsed := 0.0
var _peer_ready := false
var _wait_peer := 0.0
var _got_snap := false
var _ready_cd := 0.2
var _last_attack_ev_ms := 0
var _chat_log: Array[Dictionary] = []
var _chat_box: Label
var _chat_input: LineEdit
''')
rep('\teconomy.setup(grid, faction)\n\tcombat.setup(grid,economy)\n', '\teconomy.setup(grid, faction, enemy_faction, local_team)\n\tcombat.pvp_mode = pvp_mode\n\tcombat.local_team = local_team\n\tcombat.setup(grid,economy)\n')
rep('\tcombat.attacker_spotted.connect(func(p: Vector3): fog.add_reveal(p, 2, 2.8))', '\tcombat.attacker_spotted.connect(func(p: Vector3, tm: int): if tm == local_team: fog.add_reveal(p, 2, 2.8))')
rep('\tcommander.setup(grid,economy,combat,difficulty,survival_mode)\n\tfog.setup(grid,economy,combat)\n', '\tif not pvp_mode:\n\t\tcommander.setup(grid,economy,combat,difficulty,survival_mode)\n\tfog.local_team = local_team\n\tfog.setup(grid,economy,combat)\n')
rep('\tpanel.repair_requested.connect(func(bid: int): economy.toggle_repair(bid, 0); refresh_panel())', '\tpanel.repair_requested.connect(_do_repair)')
rep('\t_build_objectives_panel()\n\tvar pause_layer', '\tif pvp_mode:\n\t\t_build_pvp_chat()\n\telse:\n\t\t_build_objectives_panel()\n\tvar pause_layer')
rep('\trefresh_panel()\n\nfunc go_home() -> void:', '\tif pvp_mode:\n\t\t_setup_pvp()\n\trefresh_panel()\n\nfunc go_home() -> void:')
rep('\trig.focus_on(grid.cell_center(DistrictGrid.SPAWN_CELLS[0]) + Vector3(10,0,4))', '\tvar home_off := Vector3(10,0,4) if local_team == 0 else Vector3(-10,0,-4)\n\trig.focus_on(grid.cell_center(DistrictGrid.SPAWN_CELLS[local_team]) + home_off)')
rep('\t\tif b.team == 1 and fog.entity_visible("building",b.id):', '\t\tif b.team != local_team and fog.entity_visible("building",b.id):')
rep('\t\tif u.team == 1 and fog.entity_visible("unit",u.id):', '\t\tif u.team != local_team and fog.entity_visible("unit",u.id):')
rep('\tif team != 0 or amount <= 0:\n\t\treturn\n\ttactics.add_popup(pos, "+%d" % amount', '\tif team != local_team or amount <= 0:\n\t\treturn\n\ttactics.add_popup(pos, "+%d" % amount')
replace_block('func _on_building_finished(team: int, kind: String) -> void:', 'func _on_unit_ready(', '''func _on_building_finished(team: int, kind: String) -> void:
	if team == local_team and kind == "factory" and not pvp_mode and not objectives_done.factory:
		objectives_done.factory = true
		economy.deliver(0, 150, grid.cell_center(DistrictGrid.SPAWN_CELLS[0]))
		panel.show_message("Задача выполнена: Завод построен (+150 кр.)!")
	if team == local_team and is_instance_valid(sound):
		sound.play("ready", -5.0)

''')
rep('func _on_unit_ready(team: int, _kind: String) -> void:\n\tif team == 0 and', 'func _on_unit_ready(team: int, _kind: String) -> void:\n\tif team == local_team and')
rep('func _on_attacked(team: int, pos: Vector3) -> void:\n\tif team != 0:', 'func _on_attacked(team: int, pos: Vector3) -> void:\n\tif team != local_team:')
rep('\tif combat.command_move(selected, cell):\n\t\tvar dest := grid.cell_center(cell)', '\tif _cmd_move(selected, cell):\n\t\tvar dest := grid.cell_center(cell)')
rep('combat.units[uid].team != 0:\n\t\t\t\tids.remove_at(i)', 'combat.units[uid].team != local_team:\n\t\t\t\tids.remove_at(i)')
replace_block('func _train(kind: String) -> void:', 'func _input(event: InputEvent) -> void:', '''func _train(kind: String) -> void:
	if _cmd_train(kind):
		if is_instance_valid(sound): sound.play("click", -6.0)
		panel.show_message("Заказ принят · %s" % combat.DATA[kind].title)
	else:
		panel.show_message(combat.train_reason(kind, local_team))
	refresh_panel()

''')
rep('func _order_harvester() -> void:\n\teconomy.order_harvester()\n', 'func _order_harvester() -> void:\n\t_cmd_harvester()\n')
rep('\t\tif event.keycode == KEY_X and not selected.is_empty():\n\t\t\tcombat.command_stop(selected)', '\t\tif pvp_mode and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):\n\t\t\t_focus_chat()\n\t\t\tget_viewport().set_input_as_handled()\n\t\t\treturn\n\t\tif event.keycode == KEY_X and not selected.is_empty():\n\t\t\t_cmd_stop(selected)')
rep('\t\t\tcombat.command_hold(selected)\n', '\t\t\t_cmd_hold(selected)\n')
rep('var harv_picked := pick_type == "harvester" and economy.harvesters.has(pick_id) and int(economy.harvesters[pick_id].get("team", 0)) == 0', 'var harv_picked := pick_type == "harvester" and economy.harvesters.has(pick_id) and int(economy.harvesters[pick_id].get("team", 0)) == local_team')
rep('int(economy.buildings[pick_id].get("team", 0)) == 0 and str(economy.buildings[pick_id].kind) in', 'int(economy.buildings[pick_id].get("team", 0)) == local_team and str(economy.buildings[pick_id].kind) in')
rep('\t\tif u.team != 0 or rig.camera.is_position_behind(center):', '\t\tif u.team != local_team or rig.camera.is_position_behind(center):')
replace_block('func _physics_process(delta: float) -> void:', 'func _report_contact() -> void:', '''func _physics_process(delta: float) -> void:
	if pvp_mode or not match_paused:
		advance_match(delta * (1.0 if pvp_mode else game_speed))
	if match_over:
		return
	if not queries.is_empty() and (pvp_mode or not match_paused):
		_handle_clicks()
	base.show_pick(pick_type, pick_id)
	if economy.notice_seq != last_notice:
		panel.show_message(economy.notice)
		last_notice = economy.notice_seq
	update_preview()
	ui_time -= delta
	if ui_time <= 0.0:
		refresh_panel()

func advance_match(delta: float) -> void:
	if match_over:
		return
	if pvp_mode:
		_advance_pvp(delta)
		return
	economy.advance(delta)
	commander.advance(delta)
	combat.advance(delta)
	if is_instance_valid(map_events):
		map_events.advance(delta)
	fog.tick_reveals(delta)
	sight_time -= delta
	if sight_time <= 0.0:
		fog.refresh()
		_report_contact()
		sight_time = 0.12
	for i in range(selected.size()-1,-1,-1):
		if not combat.units.has(selected[i]) or combat.units[selected[i]].team != local_team:
			selected.remove_at(i)
	if pick_type != "" and not fog.entity_visible(pick_type,pick_id):
		pick_id = selected[0] if not selected.is_empty() else -1
		pick_type = "unit" if pick_id >= 0 else ""
	base.sync()
	troops.sync(selected)
	_check_outcome()

''')
rep('func _report_contact() -> void:\n', 'func _report_contact() -> void:\n\tif pvp_mode:\n\t\treturn\n')
replace_block('func _check_outcome() -> void:', 'func _handle_clicks() -> void:', '''func _check_outcome() -> void:
	var player := false
	var opponent := false
	for b: Dictionary in economy.buildings.values():
		if b.team == local_team:
			player = true
		else:
			opponent = true
		if player and opponent:
			return
	if pvp_mode:
		_ev("end", [local_team if player else 1 - local_team])
	_finish_match(player)

func _finish_match(won: bool) -> void:
	if match_over:
		return
	match_over = true
	queries.clear()
	_end_gesture()
	# Wind and weapon tails must die with the match: processing is disabled on the
	# next line, so no later fade can stop them.
	if is_instance_valid(sound): sound.silence()
	$SurveyUI.hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	match_ended.emit(won)

''')
rep('\tif kind == "unit" and actor.team == 0:\n\t\tvar now := Time.get_ticks_msec()', '\tif kind == "unit" and actor.team == local_team:\n\t\tvar now := Time.get_ticks_msec()')
rep('\t\t\t\tif u.team == 0 and u.kind == actor.kind:', '\t\t\t\tif u.team == local_team and u.kind == actor.kind:')
rep('\t\t\tif int(h.team) == 0:\n\t\t\t\t_clear_selection()', '\t\t\tif int(h.team) == local_team:\n\t\t\t\t_clear_selection()')
rep('\t\tif int(u.team) != 0: continue\n\t\tif key == KEY_F1:', '\t\tif int(u.team) != local_team: continue\n\t\tif key == KEY_F1:')
replace_block('func _on_metro_captured(', 'func _on_unit_promoted(', '''func _on_metro_captured(_idx: int, owner: int, pos: Vector3) -> void:
	last_event_pos = pos
	var mine: bool = owner == local_team
	panel.add_ping(pos, Color("#89e7c2") if mine else Color("#ff8a65"))
	tactics.add_popup(pos + Vector3.UP * 1.5, "МЕТРО +5/с" if mine else "МЕТРО ПОТЕРЯНО", Color("#89e7c2") if mine else Color("#ff8a65"))
	if is_instance_valid(sound): sound.play("ready" if mine else "alert", -6.0)
	if mine and not pvp_mode and not objectives_done.metro:
		objectives_done.metro = true
		economy.deliver(0, 150, pos)
		panel.show_message("Задача выполнена: Станция метро захвачена (+150 кр.)!")

''')
rep('func _on_crate_picked(_cid: int, team: int, reward_text: String, pos: Vector3) -> void:\n\tif team == 0:', 'func _on_crate_picked(_cid: int, team: int, reward_text: String, pos: Vector3) -> void:\n\tif team == local_team:')
rep('\tif team == 0:\n\t\tsession_ruins += 1\n\t\tStatsStore.add_counter("ruins_cleared", 1)\n\t\tif not objectives_done.ruin:', '\tif team == local_team:\n\t\tsession_ruins += 1\n\t\tStatsStore.add_counter("ruins_cleared", 1)\n\t\tif not pvp_mode and not objectives_done.ruin:')
rep('\tif not combat.can_use_ability(0):\n\t\tpanel.show_message("Способность перезаряжается (%d с)" % ceili(float(combat.ability_cd[0])))', '\tif not combat.can_use_ability(local_team):\n\t\tpanel.show_message("Способность перезаряжается (%d с)" % ceili(float(combat.ability_cd[local_team])))')
rep('(+/-)', '(+/-)') if False else None
rep('% combat.ability_title(0)\n', '% combat.ability_title(local_team)\n', 0)
rep('\tif economy.sell_building(bid, 0) > 0:', '\tif _cmd_sell(bid) > 0:')
rep('\tif economy.buy_upgrade(key, 0):', '\tif _cmd_upgrade(key):')
rep('\t\tif team == 0:\n\t\t\tfog.add_reveal(pos, 6, 10.0)', '\t\tif team == local_team:\n\t\t\tfog.add_reveal(pos, 6, 10.0)')
rep('\t\tif team == 0:\n\t\t\tpanel.show_message("Артудар ЖКХ', '\t\tif team == local_team:\n\t\t\tpanel.show_message("Артудар ЖКХ')
rep('\t\tif combat.use_ability(hit.position, 0):', '\t\tif _cmd_ability(hit.position):')
rep('\t\tif pick_type == "building" and economy.buildings.has(pick_id) and int(economy.buildings[pick_id].get("team", 0)) == 0:', '\t\tif pick_type == "building" and economy.buildings.has(pick_id) and int(economy.buildings[pick_id].get("team", 0)) == local_team:')
rep('\t\t\tif combat.set_rally(pick_id, rcell, 0):', '\t\t\tif _cmd_rally(pick_id, rcell):')
rep('\t\tif pick_type == "harvester" and economy.harvesters.has(pick_id) and int(economy.harvesters[pick_id].get("team", 0)) == 0:', '\t\tif pick_type == "harvester" and economy.harvesters.has(pick_id) and int(economy.harvesters[pick_id].get("team", 0)) == local_team:')
rep('\t\t\t\tif economy.command_harvester_demolish(pick_id, ruin_idx):', '\t\t\t\tif _cmd_h_demo(pick_id, ruin_idx):')
rep('and economy.command_harvester_mine(pick_id, target_cell):', 'and _cmd_h_mine(pick_id, target_cell):')
rep('\t\tvar enemy: bool = actor.get("team",0) == 1\n', '\t\tvar enemy: bool = actor.get("team",0) != local_team\n')
rep('\t\tif combat.command_target(selected,kind,id):', '\t\tif _cmd_target(selected,kind,id):')
rep('var moved: bool = combat.command_attack_move(selected, cell, queue_wp) if is_amove else combat.command_move(selected, cell, queue_wp)', 'var moved: bool = _cmd_amove(selected, cell, queue_wp) if is_amove else _cmd_move(selected, cell, queue_wp)')
rep('\tif not economy.place(kind,anchor):', '\tif not _cmd_place(kind,anchor):')
rep('\treturn economy.assess(tool,anchor)', '\treturn economy.assess(tool,anchor,local_team)')
s = s.rstrip('\n') + '\n' + MAIN_TAIL.replace('\\\\n', '\\n')
save(D + 'main.gd', s, c)
print('main ok')
