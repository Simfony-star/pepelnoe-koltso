extends Control

const ALLY := Color("#5cb8ff")
const ALLY_AI := Color("#4ce8a4")
const RKN_PINK := Color("#ff3d8b")
const FOE := Color("#ff8765")
const LOW := Color("#ffcf72")
const BACK := Color("#142226")

var camera: Camera3D
var combat: Node
var economy: Node
var base: Node3D
var fog: Node3D
var events: Node3D
var selected: Array = []
var unit_groups: Dictionary = {}
var popups: Array[Dictionary] = []
var hp_trails: Dictionary = {}
var pick_type := ""
var pick_id := -1
var boxing := false
var box := Rect2()
var circle_selecting := false
var circle_center := Vector2.ZERO
var circle_radius := 0.0
var circle_count := 0
var _font: Font
var _redraw_cd := 0.0
var damage_vignette := 0.0
var edge_alerts: Array[Dictionary] = []
var boss_telegraphs: Array[Dictionary] = []
var build_range_pos := Vector3.ZERO
var build_range_rad := 0.0
var build_range_ok := true
var command_mode := ""
var pointer_pos := Vector2.ZERO
var _dmg_rng := RandomNumberGenerator.new()
var _ore_clusters: Array[Dictionary] = []
var _ore_cluster_grid: Object = null
var _ore_cluster_count := -1
var spec_op_pow_pos := Vector3.ZERO
var spec_op_pow_active := false
var spec_op_vault_pos := Vector3.ZERO
var spec_op_vault_active := false
var spec_op_terminals_mode := false
var m3_garage_mode := false
var m3_garages_unlocked: Dictionary = {}
var secret_lab_active := false
var secret_lab_pos := Vector3.ZERO
var secret_lab_progress := 0.0
var secret_lab_contested := false

func _ready() -> void:
	_dmg_rng.seed = 918273
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Consolas", "Bahnschrift", "DejaVu Sans"])
	sf.font_weight = 700
	_font = sf
	# Pre-warm Cyrillic glyph cache at sizes 10..17 so combat popups and crit pulses never stall FreeType.
	var sample := "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдежзийклмнопрстуфхцчшщъыьэюя0123456789+-·!%.«»…—?:,()°WiFiGPSIPACBU"
	_font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	_font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	_font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	_font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	_font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	_font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	_font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)

func get_ore_clusters() -> Array[Dictionary]:
	if not is_instance_valid(economy) or not is_instance_valid(economy.grid):
		return []
	var ore_dict: Dictionary = economy.ore_left
	if _ore_cluster_grid == economy.grid and _ore_cluster_count == ore_dict.size():
		return _ore_clusters
	_ore_cluster_grid = economy.grid
	_ore_cluster_count = ore_dict.size()
	_ore_clusters.clear()
	var seen := {}
	for raw_cell: Variant in ore_dict:
		var start := Vector2i(raw_cell)
		if seen.has(start):
			continue
		var queue: Array[Vector2i] = [start]
		var group: Array[Vector2i] = []
		seen[start] = true
		var sum_pos := Vector3.ZERO
		var init_sum := 0
		var q_i := 0
		while q_i < queue.size():
			var c: Vector2i = queue[q_i]
			q_i += 1
			group.append(c)
			sum_pos += Vector3(economy.grid.cell_center(c))
			var est_init: int = 220 + ((c.x * 13 + c.y * 7) % 4) * 35
			init_sum += maxi(int(ore_dict.get(c, 0)), est_init)
			for dz: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dz == 0:
						continue
					var nb := Vector2i(c.x + dx, c.y + dz)
					if ore_dict.has(nb) and not seen.has(nb):
						seen[nb] = true
						queue.append(nb)
		_ore_clusters.append({
			"cells": group,
			"center": sum_pos / float(maxi(1, group.size())),
			"initial": maxi(1, init_sum),
		})
	return _ore_clusters

func cluster_stock(cl: Dictionary) -> Dictionary:
	var explored := false
	var live := false
	var remaining := 0
	var ore_dict: Dictionary = economy.ore_left
	var reports: Dictionary = economy.ore_reports
	for raw_cell: Variant in cl.get("cells", []):
		var c := Vector2i(raw_cell)
		if fog == null:
			explored = true
			live = true
			remaining += int(ore_dict.get(c, 0))
		elif fog.cell_explored(c):
			explored = true
			if fog.cell_visible(c):
				live = true
				var v: int = int(ore_dict.get(c, 0))
				reports[c] = v
				remaining += v
			else:
				var rep: int = int(reports.get(c, -1))
				remaining += rep if rep >= 0 else int(ore_dict.get(c, 0))
	return {"explored": explored, "remaining": remaining, "initial": int(cl.get("initial", 1)), "live": live}

static func crate_badge_info(kind: String) -> Dictionary:
	match kind:
		"heal":
			return {"label": "ЛЕЧЕНИЕ", "color": Color("#4ae08a"), "icon": "cross"}
		"rank":
			return {"label": "РАНГ +1", "color": Color("#58d4ff"), "icon": "rank"}
		_:
			return {"label": "+160", "color": Color("#ffd152"), "icon": "coin"}

func add_boss_telegraph(world_pos: Vector3, radius: float, duration: float = 0.85) -> void:
	boss_telegraphs.append({"pos": world_pos, "radius": radius, "age": 0.0, "life": maxf(0.1, duration)})
	if boss_telegraphs.size() > 4:
		boss_telegraphs.pop_front()

func flash_vignette(strength: float = 0.65) -> void:
	damage_vignette = minf(1.0, maxf(damage_vignette, strength))

func add_edge_alert(world_pos: Vector3, color: Color = FOE, label: String = "!") -> void:
	for a: Dictionary in edge_alerts:
		if Vector3(a.pos).distance_squared_to(world_pos) < 64.0:
			a.age = 0.0
			a.color = color
			return
	edge_alerts.append({"pos": world_pos, "color": color, "label": label, "age": 0.0, "life": 4.5})
	if edge_alerts.size() > 5:
		edge_alerts.pop_front()

func add_popup(world_pos: Vector3, text: String, color: Color = ALLY) -> void:
	var life := 2.25 if text.length() > 10 else 1.45
	popups.append({"pos": world_pos + Vector3.UP * 1.4, "text": text, "color": color, "age": 0.0, "life": life, "size": 14, "rise": 1.45})
	if popups.size() > 30:
		popups.pop_front()

func track_hp_trail(trail_key: String, ratio: float) -> float:
	if trail_key.is_empty():
		return ratio
	var now_ms := Time.get_ticks_msec()
	if not hp_trails.has(trail_key):
		hp_trails[trail_key] = {"ratio": ratio, "target": ratio, "hold": 0.0, "seen_ms": now_ms}
		return ratio
	var e: Dictionary = hp_trails[trail_key]
	e.seen_ms = now_ms
	if ratio < float(e.target) - 0.005:
		e.target = ratio
		e.hold = 0.16
	elif ratio > float(e.ratio):
		e.ratio = ratio
		e.target = ratio
		e.hold = 0.0
	else:
		e.target = ratio
	return maxf(ratio, float(e.ratio))

func _actor_bar_color(actor: Dictionary) -> Color:
	var lt := int(economy.local_team) if is_instance_valid(economy) else 0
	if int(actor.get("team", 0)) != lt:
		return FOE
	return ALLY_AI if bool(actor.get("ally", false)) else ALLY

static func _ability_accent_color(fac: int) -> Color:
	return Color("#4affdf") if fac == 0 else (RKN_PINK if fac == 2 else Color("#ff9852"))

static func _deoverlap_popup_y(px: Vector2, half_w: float, row_h: float, placed: Array) -> float:
	var y: float = px.y
	for _pass_i in 5:
		var moved := false
		for p: Variant in placed:
			var arr: Array = p
			if absf(px.x - float(arr[0])) < (half_w + float(arr[2]) + 4.0) and absf(y - float(arr[1])) < maxf(row_h, float(arr[3])):
				y = minf(y, float(arr[1]) - maxf(row_h, float(arr[3])))
				moved = true
		if not moved:
			break
	return y

func add_damage_popup(world_pos: Vector3, amount: float, is_crit: bool, is_ally_hit: bool) -> void:
	var val := roundi(amount)
	if val < 2:
		return
	for idx in range(popups.size() - 1, -1, -1):
		var p: Dictionary = popups[idx]
		if not bool(p.get("is_dmg", false)):
			continue
		if bool(p.get("ally_hit", false)) != is_ally_hit or float(p.get("age", 9.0)) >= 0.24:
			continue
		if Vector3(p.get("anchor", p.pos)).distance_squared_to(world_pos) < 3.6:
			var merged_val := int(p.get("dmg_val", 0)) + val
			var merged_crit := bool(p.get("is_crit", false)) or is_crit
			p.dmg_val = merged_val
			p.is_crit = merged_crit
			p.text = TranslationServer.translate("КРИТ -%d!") % merged_val if merged_crit else "-%d" % merged_val
			p.color = Color("#ff4d42") if is_ally_hit else (Color("#ffd85e") if merged_crit else Color("#ff9c5a"))
			p.size = 15 if merged_crit else 12
			p.age = minf(float(p.age), 0.06)
			p.life = maxf(float(p.life), 1.0 if merged_crit else 0.95)
			p.pop_boost = 1.0
			return
	var txt := TranslationServer.translate("КРИТ -%d!") % val if is_crit else "-%d" % val
	var col := Color("#ff4d42") if is_ally_hit else (Color("#ffd85e") if is_crit else Color("#ff9c5a"))
	var jitter := Vector3(_dmg_rng.randf_range(-0.55, 0.55), _dmg_rng.randf_range(0.95, 1.45), _dmg_rng.randf_range(-0.55, 0.55))
	popups.append({
		"pos": world_pos + jitter,
		"anchor": world_pos,
		"text": txt,
		"color": col,
		"age": 0.0,
		"life": 1.0 if is_crit else 0.95,
		"size": 15 if is_crit else 12,
		"rise": 1.9,
		"is_dmg": true,
		"dmg_val": val,
		"is_crit": is_crit,
		"ally_hit": is_ally_hit,
		"pop_boost": 1.0 if is_crit else 0.0,
	})
	if popups.size() > 30:
		popups.pop_front()

func setup(cam: Camera3D, sim: Node, resources: Node, world: Node3D, vision: Node3D) -> void:
	camera = cam
	combat = sim
	economy = resources
	base = world
	fog = vision
	hp_trails.clear()

func _process(delta: float) -> void:
	damage_vignette = maxf(0.0, damage_vignette - delta * 1.45)
	var trail_animating := false
	if not hp_trails.is_empty():
		var now_ms := Time.get_ticks_msec()
		var stale_keys: Array[String] = []
		for k: Variant in hp_trails:
			var e: Dictionary = hp_trails[k]
			if now_ms - int(e.get("seen_ms", now_ms)) > 3000:
				stale_keys.append(str(k))
			elif float(e.ratio) > float(e.target) + 0.004:
				trail_animating = true
				var rem_dt := delta
				if float(e.hold) > 0.0:
					var used := minf(float(e.hold), rem_dt)
					e.hold = float(e.hold) - used
					rem_dt -= used
				if rem_dt > 0.0:
					e.ratio = maxf(float(e.target), float(e.ratio) - rem_dt * 0.58)
			else:
				e.ratio = float(e.target)
		for sk: String in stale_keys:
			hp_trails.erase(sk)
	for i in range(edge_alerts.size() - 1, -1, -1):
		edge_alerts[i].age = float(edge_alerts[i].age) + delta
		if float(edge_alerts[i].age) >= float(edge_alerts[i].life):
			edge_alerts.remove_at(i)
	for i in range(boss_telegraphs.size() - 1, -1, -1):
		boss_telegraphs[i].age = float(boss_telegraphs[i].age) + delta
		if float(boss_telegraphs[i].age) >= float(boss_telegraphs[i].life):
			boss_telegraphs.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		popups[i].age = float(popups[i].age) + delta
		if float(popups[i].age) >= float(popups[i].life):
			popups.remove_at(i)
	if boxing or not popups.is_empty() or damage_vignette > 0.01 or trail_animating or not edge_alerts.is_empty() or not boss_telegraphs.is_empty() or not command_mode.is_empty() or not selected.is_empty():
		_redraw_cd = 0.0
		queue_redraw()
	else:
		_redraw_cd -= delta
		if _redraw_cd <= 0.0:
			_redraw_cd = 0.05
			queue_redraw()

func _draw() -> void:
	if not is_instance_valid(camera):
		return
	if build_range_rad > 0.5:
		var br_col := Color(0.32, 0.96, 0.72, 0.58) if build_range_ok else Color(1.0, 0.34, 0.34, 0.54)
		_draw_world_circle(build_range_pos, build_range_rad, br_col, 1.85, false, 40)
	elif not selected.is_empty() and selected.size() <= 4 and is_instance_valid(combat):
		var shown_rings := 0
		for r_uid in selected:
			var ru: Dictionary = combat.units.get(r_uid, {})
			if ru.is_empty() or int(ru.team) != int(economy.local_team):
				continue
			var r_rad: float = float(combat.DATA[ru.kind].range)
			var is_eng: bool = str(ru.kind) == "engineer"
			if is_eng:
				r_rad = 3.2
			elif r_rad < 2.0:
				continue
			var r_alpha := 0.32 if shown_rings == 0 else 0.16
			var r_col := Color(0.95, 0.76, 0.36, r_alpha) if is_eng else Color(0.38, 0.84, 1.0, r_alpha)
			_draw_world_circle(Vector3(ru.pos), r_rad, r_col, 1.45 if shown_rings == 0 else 1.05, false, 32)
			shown_rings += 1
	elif pick_type == "building" and is_instance_valid(economy) and economy.buildings.has(pick_id):
		var tb: Dictionary = economy.buildings[pick_id]
		if str(tb.kind) == "turret" and bool(tb.ready) and int(tb.team) == int(economy.local_team):
			var t_pow := bool(tb.get("powered", true))
			var t_col := Color(0.38, 0.85, 1.0, 0.38) if t_pow else Color(0.98, 0.68, 0.25, 0.42)
			_draw_world_circle(base.footprint_center(tb.rect), 11.0, t_col, 1.65, not t_pow, 36)
	for bt: Dictionary in boss_telegraphs:
		var bt_pos := Vector3(bt.pos)
		var bt_rad: float = float(bt.radius)
		var bt_t := clampf(float(bt.age) / maxf(0.1, float(bt.life)), 0.0, 1.0)
		var bt_pulse := 0.65 + 0.35 * sin(bt_t * TAU * 3.0)
		_draw_world_circle(bt_pos, bt_rad, Color(1.0, 0.22, 0.34, 0.88 * bt_pulse), 2.6, false, 40)
		_draw_world_circle(bt_pos, maxf(1.2, bt_rad * (1.0 - bt_t)), Color(1.0, 0.68, 0.24, 0.84), 1.9, true, 32)
		var bt_top := bt_pos + Vector3.UP * 3.8
		if _font != null and not camera.is_position_behind(bt_top):
			var bp := camera.unproject_position(bt_top).round()
			if Rect2(Vector2.ZERO, size).has_point(bp):
				var bbox := Rect2(bp + Vector2(-46.0, -18.0), Vector2(92.0, 16.0))
				draw_rect(bbox, Color(0.18, 0.03, 0.05, 0.90))
				draw_rect(bbox, Color(1.0, 0.28, 0.38, 0.95), false, 1.4)
				draw_string(_font, bp + Vector2(-43.0, -6.0), String(TranslationServer.translate("БАН-УДАР!")), HORIZONTAL_ALIGNMENT_CENTER, 86.0, 10, Color("#ffd4d8"))
	# Tactical order lines for selected units (real A* path + Shift+RMB waypoints / attack target)
	var focus_targets: Dictionary = {}
	for uid in selected:
		var u: Dictionary = combat.units.get(uid, {})
		if u.is_empty() or int(u.team) != int(economy.local_team): continue
		var u_world := Vector3(u.pos) + Vector3.UP * 0.25
		if camera.is_position_behind(u_world): continue
		var p_prev := camera.unproject_position(u_world)
		if u.order in ["move", "intercept"]:
			var line_col := Color(FOE.r, FOE.g, FOE.b, 0.58) if u.order == "intercept" else Color(ALLY.r, ALLY.g, ALLY.b, 0.56)
			var upath: PackedVector3Array = u.get("path", PackedVector3Array())
			var uidx: int = int(u.get("index", 0))
			if uidx < upath.size():
				for pi in range(uidx, upath.size()):
					var pt_w: Vector3 = upath[pi] + Vector3.UP * 0.15
					if not camera.is_position_behind(pt_w):
						var p_pt := camera.unproject_position(pt_w)
						draw_line(p_prev, p_pt, line_col, 1.55, true)
						p_prev = p_pt
				draw_circle(p_prev, 3.2, line_col)
			else:
				var dest_w: Vector3 = economy.grid.cell_center(u.dest) + Vector3.UP * 0.15
				if not camera.is_position_behind(dest_w):
					var p_dest := camera.unproject_position(dest_w)
					draw_line(p_prev, p_dest, line_col, 1.4, true)
					draw_circle(p_dest, 3.0, line_col)
					p_prev = p_dest
			for wp_d: Dictionary in u.get("waypoints_q", []):
				var wp_w: Vector3 = economy.grid.cell_center(wp_d.cell) + Vector3.UP * 0.15
				if not camera.is_position_behind(wp_w):
					var p_wp := camera.unproject_position(wp_w)
					var wcol := Color(FOE.r, FOE.g, FOE.b, 0.50) if str(wp_d.order) == "intercept" else Color(ALLY.r, ALLY.g, ALLY.b, 0.45)
					draw_dashed_line(p_prev, p_wp, wcol, 1.3, 5.0)
					draw_circle(p_wp, 2.8, wcol)
					p_prev = p_wp
		elif u.order == "target" and int(u.target_id) >= 0:
			var ttype: String = str(u.target_type)
			var tid: int = int(u.target_id)
			var t: Dictionary = combat._entity(ttype, tid)
			if not t.is_empty():
				var tw: Vector3 = combat._motion.target_position(t) + Vector3.UP * 0.7
				if not camera.is_position_behind(tw):
					var is_rep: bool = str(u.job) == "repair"
					var lcol := Color("#6ef0ba", 0.78) if is_rep else Color("#ff4336", 0.85)
					draw_dashed_line(p_prev, camera.unproject_position(tw), lcol, 1.8, 6.0)
					if int(t.get("team", 0)) != int(economy.local_team):
						var fkey := "%s:%d" % [ttype, tid]
						if not focus_targets.has(fkey):
							var r_px := 22.0 if ttype == "building" else 15.0
							focus_targets[fkey] = {"world": tw, "rad": r_px}
		elif str(u.job) == "attack" and int(u.target_id) >= 0:
			var at_type: String = str(u.target_type)
			var at_id: int = int(u.target_id)
			var at_t: Dictionary = combat._entity(at_type, at_id)
			if not at_t.is_empty() and (fog == null or fog.entity_visible(at_type, at_id)):
				var at_w: Vector3 = combat._motion.target_position(at_t) + Vector3.UP * 0.65
				if not camera.is_position_behind(at_w):
					draw_dashed_line(p_prev, camera.unproject_position(at_w), Color("#ff7b54", 0.42), 1.2, 4.0)
	if not focus_targets.is_empty():
		var pulse_t: float = float(Time.get_ticks_msec()) * 0.008
		var pulse_d: float = 2.4 * sin(pulse_t)
		for ft: Dictionary in focus_targets.values():
			var tw: Vector3 = Vector3(ft.world)
			var sp := camera.unproject_position(tw)
			if Rect2(Vector2.ZERO, size).has_point(sp):
				_draw_lock_brackets(sp, float(ft.rad) + pulse_d, Color("#ff4336"), Color("#ffd2c8"))
	for u: Dictionary in combat.units.values():
		if not fog.entity_visible("unit",u.id):
			continue
		var ukind_s: String = str(u.kind)
		var heavy: bool = combat.DATA[u.kind].facility == "factory"
		var height := 1.65 if heavy else 1.85
		var bar_w := 32 if heavy else 23
		match ukind_s:
			"rkn_boss":
				height = 6.55
				bar_w = 48
			"gendo_mech":
				height = 4.15
				bar_w = 44
			"eva_mech":
				height = 3.25
				bar_w = 38
			"mammoth_zhek":
				height = 2.35
				bar_w = 38
			"drone":
				height = 2.45
		var highlight: bool = u.id in selected or (pick_type == "unit" and pick_id == u.id)
		_health(u.pos + Vector3.UP*height, u, bar_w, highlight, int(unit_groups.get(u.id, 0)), "u_%d" % int(u.id))
		if str(u.kind) == "alisa_hero" and _font != null:
			var hp_w: Vector3 = Vector3(u.pos) + Vector3.UP * (height + 0.45)
			if not camera.is_position_behind(hp_w):
				var hpx := camera.unproject_position(hp_w).round()
				if Rect2(Vector2.ZERO, size).has_point(hpx):
					var abox := Rect2(hpx + Vector2(-28, -24), Vector2(56, 14))
					draw_rect(abox, Color(0.05, 0.13, 0.16, 0.90))
					draw_rect(abox, Color("#4ef2e0"), false, 1.2)
					draw_string(_font, hpx + Vector2(-26, -13), String(TranslationServer.translate("АЛИСА")), HORIZONTAL_ALIGNMENT_CENTER, 52, 10, Color("#b8fff6"))
	for h: Dictionary in economy.harvesters.values():
		if h.has("hp") and fog.entity_visible("harvester",h.id):
			_health(h.pos + Vector3.UP*1.6,h,31,pick_type == "harvester" and pick_id == h.id, 0, "h_%d" % int(h.id))
	var has_selected_engineer := false
	for suid in selected:
		var eng_u: Dictionary = combat.units.get(suid, {})
		if not eng_u.is_empty() and int(eng_u.team) == int(economy.local_team) and str(eng_u.kind) == "engineer":
			has_selected_engineer = true
			break
	for b: Dictionary in economy.buildings.values():
		if not fog.entity_visible("building",b.id):
			continue
		var highlight: bool = pick_type == "building" and pick_id == b.id
		var bkind_s: String = str(b.kind)
		var is_jammer: bool = bkind_s in ["jammer", "sound_stage", "metro_feeder", "proxy_core", "gost_breaker"]
		if highlight or is_jammer or b.hp < b.max_hp or b.team != int(economy.local_team) or float(b.get("emp_timer", 0.0)) > 0.05:
			var top: Vector3 = base.footprint_center(b.rect) + Vector3.UP * (float(base.HEIGHT[b.kind])+0.60)
			_health(top,b,44,highlight, 0, "b_%d" % int(b.id))
			if int(b.team) == int(economy.local_team) and not bool(b.get("ally", false)) and bool(b.get("ready", false)) and not is_jammer and float(b.get("emp_timer", 0.0)) <= 0.05:
				var bratio := clampf(float(b.hp) / maxf(1.0, float(b.max_hp)), 0.0, 1.0)
				if bratio < 0.25 and _font != null and not camera.is_position_behind(top):
					var bp_c := camera.unproject_position(top).round()
					if Rect2(Vector2.ZERO, size).has_point(bp_c):
						var cpulse := 0.68 + 0.32 * sin(float(Time.get_ticks_msec()) * 0.011)
						var cbox := Rect2(bp_c + Vector2(-23.0, -21.0), Vector2(46.0, 13.0))
						draw_rect(cbox, Color(0.20, 0.03, 0.04, 0.88))
						draw_rect(cbox, Color(1.0, 0.26, 0.22, cpulse), false, 1.2)
						draw_string(_font, bp_c + Vector2(-21.0, -11.0), String(TranslationServer.translate("КРИТ!")), HORIZONTAL_ALIGNMENT_CENTER, 42.0, 9, Color("#ffd0cc"))
				elif has_selected_engineer and bratio < 0.90 and not camera.is_position_behind(top):
					var bp_r := camera.unproject_position(top).round()
					if Rect2(Vector2.ZERO, size).has_point(bp_r):
						var rpos := bp_r + Vector2(28.0, -2.0)
						draw_rect(Rect2(rpos - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(0.05, 0.11, 0.09, 0.88))
						draw_rect(Rect2(rpos.x - 4.0, rpos.y - 1.5, 8.0, 3.0), ALLY_AI)
						draw_rect(Rect2(rpos.x - 1.5, rpos.y - 4.0, 3.0, 8.0), ALLY_AI)
			if is_jammer and _font != null and not camera.is_position_behind(top):
				var jp := camera.unproject_position(top).round()
				if Rect2(Vector2.ZERO, size).has_point(jp):
					var is_repair_tgt: bool = bool(b.get("repair_target", false))
					var is_core: bool = (bkind_s in ["proxy_core", "gost_breaker"]) or is_repair_tgt
					var mid_b: String = str(economy.grid.map_id) if is_instance_valid(economy.grid) else ""
					var rep_pct: int = roundi(100.0 * clampf(float(b.hp) / maxf(1.0, float(b.max_hp)), 0.0, 1.0))
					var jtxt := (TranslationServer.translate("ЦЕЛЬ · ПОЧИНИТЬ ФИДЕР (%d%%)") % rep_pct) if is_repair_tgt else ("ЦЕЛЬ · ПРОКСИ-ЯДРО Д-6" if bkind_s == "proxy_core" else ("ЦЕЛЬ · РУБИЛЬНИК ГОСТ-74" if bkind_s == "gost_breaker" else ("ЦЕЛЬ · ГЛАВНЫЙ ФИДЕР" if bkind_s == "metro_feeder" else ("ЦЕЛЬ · САУНД-СЦЕНА" if (bkind_s == "sound_stage" or mid_b == "arbat") else ("ЦЕЛЬ · ГЛАВНЫЙ ФИДЕР" if mid_b == "metro_mayakovskaya" else "ЦЕЛЬ · ГЛУШИЛКА")))))
					var bw := 178.0 if is_repair_tgt else (154.0 if bkind_s == "gost_breaker" else (148.0 if bkind_s == "proxy_core" else (136.0 if (bkind_s == "metro_feeder" or mid_b == "metro_mayakovskaya") else (128.0 if (bkind_s == "sound_stage" or mid_b == "arbat") else 110.0))))
					var jbox := Rect2(jp + Vector2(-bw * 0.5, -24.0), Vector2(bw, 16.0))
					draw_rect(jbox, Color(0.07, 0.11, 0.08, 0.90) if is_core else Color(0.11, 0.08, 0.06, 0.90))
					var jpulse := 0.72 + 0.28 * sin(float(Time.get_ticks_msec()) * 0.008)
					var bcol := Color(0.35, 1.0, 0.62, jpulse) if is_core else Color(0.96, 0.81, 0.28, jpulse)
					draw_rect(jbox, bcol, false, 1.3)
					draw_string(_font, jp + Vector2(-bw * 0.5 + 3.0, -12.0), String(jtxt if is_repair_tgt else TranslationServer.translate(jtxt)), HORIZONTAL_ALIGNMENT_CENTER, bw - 6.0, 10, Color("#a8ffd0") if is_core else Color("#ffe066"))
		if highlight and b.team == int(economy.local_team) and combat.rally_points.has(b.id):
			var rcell: Vector2i = combat.rally_points[b.id]
			var from_w: Vector3 = base.footprint_center(b.rect) + Vector3.UP * 0.4
			var to_w: Vector3 = economy.grid.cell_center(rcell) + Vector3.UP * 0.2
			if not camera.is_position_behind(from_w) and not camera.is_position_behind(to_w):
				var p0 := camera.unproject_position(from_w)
				var p1 := camera.unproject_position(to_w)
				draw_dashed_line(p0, p1, ALLY, 1.8, 7.0)
				draw_circle(p1, 5.5, Color(ALLY.r, ALLY.g, ALLY.b, 0.35))
				draw_arc(p1, 5.5, 0.0, TAU, 16, ALLY, 1.8, true)
	for m: Dictionary in economy.metro_points:
		var mpos: Vector3 = Vector3(m.pos) + Vector3.UP * 3.1
		if not fog.cell_explored(m.cell) or camera.is_position_behind(mpos):
			continue
		var mp := camera.unproject_position(mpos).round()
		if not Rect2(Vector2.ZERO, size).has_point(mp):
			continue
		var own: int = int(m.owner)
		var lt_m: int = int(economy.local_team)
		if spec_op_terminals_mode:
			var t_done := own == lt_m
			var t_col := Color("#4ef2e0") if t_done else (Color("#ffd95e") if sin(float(Time.get_ticks_msec()) * 0.0045) > 0.0 else Color("#4ae08a"))
			var t_txt := TranslationServer.translate("ТЕРМИНАЛ #%d · ОТКРЫТ") % (int(m.idx) + 1) if t_done else TranslationServer.translate("ТЕРМИНАЛ #%d · ВЗЛОМ") % (int(m.idx) + 1)
			draw_rect(Rect2(mp - Vector2(77, 12), Vector2(154, 17)), Color(0.06, 0.10, 0.12, 0.90))
			draw_rect(Rect2(mp - Vector2(77, 12), Vector2(154, 17)), t_col, false, 1.3)
			if _font != null:
				draw_string(_font, mp + Vector2(-74, 1), String(TranslationServer.translate(t_txt)), HORIZONTAL_ALIGNMENT_CENTER, 148, 10, t_col)
			var cap_t: float = float(m.progress)
			if not t_done and cap_t > 0.01 and cap_t < 0.999:
				draw_rect(Rect2(mp + Vector2(-77, 7), Vector2(154, 3)), BACK)
				draw_rect(Rect2(mp + Vector2(-77, 7), Vector2(154.0 * cap_t, 3)), Color("#4ef2e0"))
			continue
		var col := Color("#4ae08a") if own < 0 else (ALLY if own == lt_m else FOE)
		var mid_m: String = str(economy.grid.map_id) if (is_instance_valid(economy) and is_instance_valid(economy.grid)) else ""
		var is_5g: bool = mid_m == "patriki"
		var is_dc: bool = mid_m == "moscow_city"
		var is_mkad: bool = mid_m == "mkad_highway"
		var is_ost: bool = mid_m == "ostankino"
		var is_msu: bool = mid_m == "msu_hills"
		var is_d6: bool = mid_m == "metro_d6"
		var is_gost: bool = mid_m == "metro_gost74"
		var is_mayak: bool = mid_m == "metro_mayakovskaya"
		var is_krem: bool = mid_m == "kremlin_finale"
		var is_zil: bool = mid_m == "zil_factory"
		var is_arbat: bool = mid_m == "arbat"
		var is_vdnh: bool = mid_m == "vdnh_park"
		var prefix := "5G" if is_5g else ("ДЦ" if is_dc else ("КПП" if is_mkad else ("ЭФИР" if is_ost else ("МГУ" if is_msu else ("Д-6" if is_d6 else ("ГОСТ" if is_gost else ("ЩИТ" if (is_mayak or is_arbat) else ("МАЯК" if is_krem else ("ДИСП" if is_zil else ("УЗЕЛ" if is_vdnh else "М"))))))))))
		var rate_i: int = roundi(economy.metro_income_rate()) if is_instance_valid(economy) else 5
		var label_txt := "%s  +%d" % [prefix, rate_i] if own == lt_m else (TranslationServer.translate("%s  ВРАГ") % prefix if own >= 0 else TranslationServer.translate("%s  НЕЙТР.") % prefix)
		var badge_w := 80.0 if prefix.length() >= 4 else (72.0 if prefix.length() == 3 else 64.0)
		if is_mayak and is_instance_valid(economy) and bool(economy.metro_engineer_only_team0):
			var cap_r: float = float(m.progress)
			if own == lt_m:
				label_txt = "УЗЕЛ ПОЧИНЕН"
				badge_w = 104.0
				col = Color("#4ae08a")
			elif cap_r > 0.01:
				label_txt = "РЕМОНТ УЗЛА..."
				badge_w = 106.0
				col = Color("#4ef2e0")
			elif bool(m.get("needs_engineer", false)):
				label_txt = "НУЖЕН МЕХАНИК!"
				badge_w = 114.0
				col = Color("#ffd152") if sin(float(Time.get_ticks_msec()) * 0.008) > 0.0 else Color("#ff8a50")
			else:
				label_txt = "ПОЧИНИТЬ УЗЕЛ"
				badge_w = 106.0
				col = Color("#ffb05e")
		elif m3_garage_mode and is_zil:
			var garage_ready: bool = not m3_garages_unlocked.has(int(m.get("idx", -1)))
			if garage_ready:
				label_txt = "ГАРАЖ · +2 БТР"
				badge_w = 104.0
				if own < 0:
					col = Color("#ffd878")
			else:
				label_txt = TranslationServer.translate("ГАРАЖ  +%d") % rate_i if own == lt_m else ("ГАРАЖ  ВРАГ" if own >= 0 else "ГАРАЖ  НЕЙТР.")
				badge_w = 88.0
		var half_bw := badge_w * 0.5
		draw_rect(Rect2(mp - Vector2(half_bw, 12.0), Vector2(badge_w, 16.0)), Color(0.08, 0.13, 0.15, 0.86))
		draw_rect(Rect2(mp - Vector2(half_bw, 12.0), Vector2(badge_w, 16.0)), col, false, 1.2)
		if _font != null:
			draw_string(_font, mp + Vector2(-half_bw + 2.0, 0.0), String(TranslationServer.translate(label_txt)), HORIZONTAL_ALIGNMENT_CENTER, badge_w - 4.0, 10, col)
		var cap_p: float = float(m.progress)
		if cap_p > 0.01 and cap_p < 0.999:
			var cap_c := ALLY if int(m.capturing_team) == int(economy.local_team) else FOE
			draw_rect(Rect2(mp + Vector2(-half_bw, 6.0), Vector2(badge_w, 3.0)), BACK)
			draw_rect(Rect2(mp + Vector2(-half_bw, 6.0), Vector2(badge_w * cap_p, 3.0)), cap_c)
			var g_pos := Vector3(m.pos) + Vector3.UP * 0.25
			if not camera.is_position_behind(g_pos):
				var gp := camera.unproject_position(g_pos)
				draw_arc(gp, 22.0, -PI * 0.5, -PI * 0.5 + TAU, 24, Color(0.05, 0.09, 0.12, 0.55), 3.0, true)
				draw_arc(gp, 22.0, -PI * 0.5, -PI * 0.5 + TAU * cap_p, 24, cap_c, 3.2, true)
	# Floating status badge for locked require_all_terminals bulkhead gates (e.g. Mayakovskaya SE Feeder Gate)
	if is_instance_valid(economy) and is_instance_valid(economy.grid) and _font != null:
		var fixed_m := 0
		var total_m: int = economy.metro_points.size()
		for fm: Dictionary in economy.metro_points:
			if int(fm.owner) == int(economy.local_team):
				fixed_m += 1
		for bd: Dictionary in economy.grid.blast_doors:
			if bool(bd.get("open", false)) or not bool(bd.get("require_all_terminals", false)):
				continue
			var bd_cells: Array = bd.get("cells", [])
			if bd_cells.is_empty() or not fog.cell_explored(bd_cells[0]):
				continue
			var dpos: Vector3 = Vector3(bd.center) + Vector3.UP * 3.1
			if camera.is_position_behind(dpos):
				continue
			var dp := camera.unproject_position(dpos).round()
			if not Rect2(Vector2.ZERO, size).has_point(dp):
				continue
			var dtxt: String = TranslationServer.translate("ЗАТВОР · ПОЧИНИТЬ УЗЛЫ (%d/%d)") % [fixed_m, total_m]
			var dbw := 196.0
			draw_rect(Rect2(dp - Vector2(dbw * 0.5, 12.0), Vector2(dbw, 16.0)), Color(0.14, 0.06, 0.06, 0.90))
			draw_rect(Rect2(dp - Vector2(dbw * 0.5, 12.0), Vector2(dbw, 16.0)), Color("#ff7654"), false, 1.3)
			draw_string(_font, dp + Vector2(-dbw * 0.5 + 3.0, 0.0), dtxt, HORIZONTAL_ALIGNMENT_CENTER, dbw - 6.0, 10, Color("#ffd6b8"))
	# Remaining harvest stock counters above explored resource deposit clusters
	if is_instance_valid(economy) and is_instance_valid(economy.grid):
		for cl: Dictionary in get_ore_clusters():
			var st: Dictionary = cluster_stock(cl)
			if not bool(st.explored) or int(st.remaining) <= 0:
				continue
			var wp := Vector3(cl.center) + Vector3.UP * 1.45
			if camera.is_position_behind(wp):
				continue
			var op := camera.unproject_position(wp).round()
			if not Rect2(Vector2.ZERO, size).has_point(op):
				continue
			var ratio: float = clampf(float(st.remaining) / maxf(1.0, float(st.initial)), 0.0, 1.0)
			var base_col := Color("#b8f752") if ratio > 0.35 else (Color("#ffd152") if ratio > 0.15 else Color("#ff7b54"))
			var alpha_scale := 1.0 if bool(st.live) else 0.72
			var col := Color(base_col.r, base_col.g, base_col.b, alpha_scale)
			var bg := Color(0.06, 0.10, 0.08, 0.84 * alpha_scale)
			var tl := op - Vector2(28, 13)
			draw_rect(Rect2(tl, Vector2(56, 18)), bg)
			draw_rect(Rect2(tl, Vector2(56, 18)), col, false, 1.2)
			# Crisp vector battery-cell icon (terminal nub + body outline + fill scaled by ratio)
			draw_rect(Rect2(tl + Vector2(6, 3), Vector2(4, 2)), col)
			draw_rect(Rect2(tl + Vector2(4, 5), Vector2(8, 10)), col, false, 1.0)
			var fill_h: float = maxf(2.0, 8.0 * ratio)
			draw_rect(Rect2(tl + Vector2(5, 14.0 - fill_h), Vector2(6, fill_h)), col)
			if _font != null:
				var txt := "%d" % int(st.remaining)
				draw_string(_font, tl + Vector2(15, 14), String(TranslationServer.translate(txt)), HORIZONTAL_ALIGNMENT_CENTER, 39, 11, Color(0, 0, 0, 0.85 * alpha_scale))
				draw_string(_font, tl + Vector2(14, 13), String(TranslationServer.translate(txt)), HORIZONTAL_ALIGNMENT_CENTER, 39, 11, col)
			draw_rect(Rect2(tl + Vector2(0, 19), Vector2(56, 2.5)), Color(0.05, 0.08, 0.07, 0.88 * alpha_scale))
			draw_rect(Rect2(tl + Vector2(0, 19), Vector2(56.0 * ratio, 2.5)), col)
	# Floating type indicators above visible supply crates (credits / heal / rank)
	if is_instance_valid(economy) and not economy.crates.is_empty():
		for cr: Dictionary in economy.crates.values():
			var ccell: Vector2i = Vector2i(cr.cell)
			if fog != null and not fog.cell_visible(ccell):
				continue
			var cw := Vector3(cr.pos) + Vector3.UP * 1.25
			if camera.is_position_behind(cw):
				continue
			var cp := camera.unproject_position(cw).round()
			if not Rect2(Vector2.ZERO, size).has_point(cp):
				continue
			var info: Dictionary = crate_badge_info(str(cr.get("kind", "credits")))
			var c_col: Color = info.color
			var lbl_s: String = str(info.label)
			var bw := 66.0 if lbl_s.length() > 4 else 52.0
			var tl_c := cp - Vector2(bw * 0.5, 11.0)
			draw_rect(Rect2(tl_c, Vector2(bw, 17.0)), Color(0.06, 0.09, 0.11, 0.88))
			draw_rect(Rect2(tl_c, Vector2(bw, 17.0)), c_col, false, 1.3)
			var ic_x := tl_c.x + 9.0
			var ic_y := tl_c.y + 8.5
			var ikind: String = str(info.icon)
			if ikind == "cross":
				draw_rect(Rect2(ic_x - 4.0, ic_y - 1.5, 8.0, 3.0), c_col)
				draw_rect(Rect2(ic_x - 1.5, ic_y - 4.0, 3.0, 8.0), c_col)
			elif ikind == "rank":
				draw_polyline(PackedVector2Array([Vector2(ic_x - 4.0, ic_y + 1.0), Vector2(ic_x, ic_y - 3.0), Vector2(ic_x + 4.0, ic_y + 1.0)]), c_col, 1.8, true)
				draw_polyline(PackedVector2Array([Vector2(ic_x - 3.5, ic_y + 4.0), Vector2(ic_x, ic_y + 0.5), Vector2(ic_x + 3.5, ic_y + 4.0)]), c_col, 1.6, true)
			else:
				draw_circle(Vector2(ic_x, ic_y), 4.0, c_col)
				draw_circle(Vector2(ic_x, ic_y), 1.6, Color(0.18, 0.14, 0.04))
			if _font != null:
				draw_string(_font, Vector2(tl_c.x + 15.0, tl_c.y + 12.5), String(TranslationServer.translate(lbl_s)), HORIZONTAL_ALIGNMENT_CENTER, bw - 17.0, 10, c_col)
	# Damaged / broken Moskva bridge indicators
	for st: Dictionary in economy.grid.bridge_state:
		if not bool(st.broken) and float(st.hp) >= float(st.max_hp) - 0.5:
			continue
		var bp := Vector3(st.center) + Vector3.UP * 1.4
		if camera.is_position_behind(bp): continue
		var px := camera.unproject_position(bp).round()
		if not Rect2(Vector2.ZERO, size).has_point(px): continue
		var txt := TranslationServer.translate("МОСТ СЛОМАН · %d с") % ceili(float(st.rebuild_cd)) if bool(st.broken) else TranslationServer.translate("МОСТ %d%%") % roundi(100.0 * float(st.hp) / maxf(1.0, float(st.max_hp)))
		var bc := FOE if bool(st.broken) else LOW
		draw_rect(Rect2(px - Vector2(58, 10), Vector2(116, 17)), Color(0.08, 0.11, 0.13, 0.88))
		draw_rect(Rect2(px - Vector2(58, 10), Vector2(116, 17)), bc, false, 1.2)
		if _font != null:
			draw_string(_font, px + Vector2(-56, 2), String(TranslationServer.translate(txt)), HORIZONTAL_ALIGNMENT_CENTER, 112, 10, bc)
	# Damaged destructible ruins indicators
	if is_instance_valid(economy) and is_instance_valid(economy.grid):
		for r_idx: Variant in economy.grid.ruin_hp:
			var idx_i := int(r_idx)
			if economy.grid.demolished_ruins.has(idx_i):
				continue
			var r_center: Vector3 = economy.grid.ruin_center(idx_i) + Vector3.UP * 2.2
			if not fog.cell_visible(economy.grid.ruins[idx_i].position) or camera.is_position_behind(r_center):
				continue
			var rpx := camera.unproject_position(r_center).round()
			if not Rect2(Vector2.ZERO, size).has_point(rpx):
				continue
			var r_ratio := clampf(float(economy.grid.ruin_hp[idx_i]) / maxf(1.0, float(economy.grid.RUIN_MAX_HP)), 0.0, 1.0)
			draw_rect(Rect2(rpx - Vector2(21, 5), Vector2(42, 6)), BACK)
			draw_rect(Rect2(rpx - Vector2(20, 4), Vector2(40.0 * r_ratio, 4)), LOW if r_ratio > 0.3 else FOE)
	# Patriki planter barricades hint badges
	if is_instance_valid(economy) and is_instance_valid(economy.grid) and str(economy.grid.map_id) == "patriki" and _font != null:
		for bi in mini(3, economy.grid.ruins.size()):
			if economy.grid.demolished_ruins.has(bi):
				continue
			var bcell: Vector2i = economy.grid.ruins[bi].position
			if not fog.cell_explored(bcell):
				continue
			var bpos: Vector3 = economy.grid.ruin_center(bi) + Vector3.UP * 1.75
			if camera.is_position_behind(bpos):
				continue
			var bpx := camera.unproject_position(bpos).round()
			if not Rect2(Vector2.ZERO, size).has_point(bpx):
				continue
			if pick_type == "harvester":
				var hbox := Rect2(bpx + Vector2(-62, -14), Vector2(124, 16))
				draw_rect(hbox, Color(0.10, 0.09, 0.06, 0.90))
				draw_rect(hbox, Color("#ffd95e"), false, 1.2)
				draw_string(_font, bpx + Vector2(-59, -2), String(TranslationServer.translate("ПКМ · СНЕСТИ (+ЛОМ)")), HORIZONTAL_ALIGNMENT_CENTER, 118, 10, Color("#ffd95e"))
			elif fog.cell_visible(bcell):
				var bbox := Rect2(bpx + Vector2(-42, -14), Vector2(84, 15))
				draw_rect(bbox, Color(0.08, 0.09, 0.11, 0.80))
				draw_rect(bbox, Color("#a39475"), false, 1.0)
				draw_string(_font, bpx + Vector2(-40, -3), String(TranslationServer.translate("БАРРИКАДА")), HORIZONTAL_ALIGNMENT_CENTER, 80, 9, Color("#d4c59e"))
	# Z2 Solo Spec-Op objective badges (POW cage + Scientist Flash Drive)
	if is_instance_valid(economy) and is_instance_valid(economy.grid) and _font != null:
		if spec_op_pow_active and fog.cell_explored(economy.grid.world_to_cell(spec_op_pow_pos)):
			var pw := spec_op_pow_pos + Vector3.UP * 2.55
			if not camera.is_position_behind(pw):
				var ppx := camera.unproject_position(pw).round()
				if Rect2(Vector2.ZERO, size).has_point(ppx):
					var pbox := Rect2(ppx + Vector2(-62, -14), Vector2(124, 16))
					draw_rect(pbox, Color(0.05, 0.14, 0.10, 0.90))
					draw_rect(pbox, Color("#4ae08a"), false, 1.2)
					var is_mayak_p := str(economy.grid.map_id) == "metro_mayakovskaya"
					draw_string(_font, ppx + Vector2(-59, -2), String(TranslationServer.translate("СЛЕСАРИ · ГЕРМООТСЕК" if is_mayak_p else "ПЛЕННЫЕ · СИНДИКАТ")), HORIZONTAL_ALIGNMENT_CENTER, 118, 9, Color("#aef5c8"))
		if spec_op_vault_active and fog.cell_explored(economy.grid.world_to_cell(spec_op_vault_pos)):
			var vw := spec_op_vault_pos + Vector3.UP * 2.85
			if not camera.is_position_behind(vw):
				var vpx := camera.unproject_position(vw).round()
				if Rect2(Vector2.ZERO, size).has_point(vpx):
					var vpulse := 0.72 + 0.28 * sin(float(Time.get_ticks_msec()) * 0.008)
					var vbox := Rect2(vpx + Vector2(-78, -15), Vector2(156, 17))
					draw_rect(vbox, Color(0.11, 0.09, 0.05, 0.92))
					draw_rect(vbox, Color(1.0, 0.82, 0.30, vpulse), false, 1.3)
					draw_string(_font, vpx + Vector2(-75, -2), String(TranslationServer.translate("УЧЁНЫЙ · ФЛЕШКА «ЕВА-015»")), HORIZONTAL_ALIGNMENT_CENTER, 150, 9, Color("#ffe68a"))
		if secret_lab_active:
			var lw := secret_lab_pos + Vector3.UP * 5.2
			if not camera.is_position_behind(lw):
				var lpx := camera.unproject_position(lw).round()
				if Rect2(Vector2.ZERO, size).has_point(lpx):
					var lpulse := 0.74 + 0.26 * sin(float(Time.get_ticks_msec()) * 0.007)
					var lcol := Color("#ff7966") if secret_lab_contested else Color(0.32, 1.0, 0.60, lpulse)
					var is_vdnh_l := str(economy.grid.map_id) == "vdnh_park"
					var ltxt := ("БОЙ У «КОСМОСА» · ЗАЧИСТИТЕ!" if secret_lab_contested else (TranslationServer.translate("ОТКЛЮЧЕНИЕ · %d%%") % roundi(secret_lab_progress * 100.0) if secret_lab_progress > 0.01 else "ЦЕЛЬ · ПОДСТАНЦИЯ «КОСМОС-66»")) if is_vdnh_l else ("БОЙ У ЛАБЫ · ЗАЧИСТИТЕ!" if secret_lab_contested else (TranslationServer.translate("ЗАХВАТ ЛАБЫ · %d%%") % roundi(secret_lab_progress * 100.0) if secret_lab_progress > 0.01 else "ЦЕЛЬ · СЕКРЕТНАЯ ЛАБА БД-14"))
					var lw_box := 192.0 if is_vdnh_l else 176.0
					var lbox := Rect2(lpx + Vector2(-lw_box * 0.5, -15), Vector2(lw_box, 17))
					draw_rect(lbox, Color(0.05, 0.11, 0.09, 0.92))
					draw_rect(lbox, lcol, false, 1.3)
					draw_string(_font, lpx + Vector2(-lw_box * 0.5 + 3.0, -2), String(TranslationServer.translate(ltxt)), HORIZONTAL_ALIGNMENT_CENTER, lw_box - 6.0, 9, Color("#b8ffd8") if not secret_lab_contested else Color("#ffd2c8"))
					if secret_lab_progress > 0.01:
						draw_rect(Rect2(lpx + Vector2(-lw_box * 0.5, 5), Vector2(lw_box, 3)), BACK)
						draw_rect(Rect2(lpx + Vector2(-lw_box * 0.5, 5), Vector2(lw_box * clampf(secret_lab_progress, 0.0, 1.0), 3)), Color("#52ff9a"))
	# Active Lithium Convoy badge
	if is_instance_valid(events) and bool(events.convoy_active):
		var cp: Vector3 = Vector3(events.convoy_pos) + Vector3.UP * 2.5
		if not camera.is_position_behind(cp):
			var cpx := camera.unproject_position(cp).round()
			if Rect2(Vector2.ZERO, size).has_point(cpx) and _font != null:
				var is_mkad_c := is_instance_valid(economy) and is_instance_valid(economy.grid) and str(economy.grid.map_id) == "mkad_highway"
				draw_rect(Rect2(cpx - Vector2(50, 10), Vector2(100, 17)), Color(0.10, 0.12, 0.08, 0.90))
				draw_rect(Rect2(cpx - Vector2(50, 10), Vector2(100, 17)), Color("#ffd95e"), false, 1.3)
				draw_string(_font, cpx + Vector2(-48, 2), String(TranslationServer.translate("ФУРА +300" if is_mkad_c else "ЭЛЕКТРОБУС +300")), HORIZONTAL_ALIGNMENT_CENTER, 96, 10, Color("#ffd95e"))
	var placed_pops: Array = []
	for p_idx in range(popups.size() - 1, -1, -1):
		var pop: Dictionary = popups[p_idx]
		var t := clampf(float(pop.age) / maxf(0.05, float(pop.life)), 0.0, 1.0)
		var wp: Vector3 = Vector3(pop.pos) + Vector3.UP * (t * float(pop.get("rise", 1.45)))
		if camera.is_position_behind(wp):
			continue
		var px := camera.unproject_position(wp).round()
		var col := Color(pop.color, 1.0 - t * t)
		var txt := str(pop.text)
		var fsize := int(pop.get("size", 14))
		if float(pop.get("pop_boost", 0.0)) > 0.0 and float(pop.age) < 0.14:
			fsize = mini(17, fsize + 2)
		var w := maxf(48.0, txt.length() * float(fsize) * 0.72)
		var row_h := maxf(15.0, float(fsize) + 3.0)
		px.y = _deoverlap_popup_y(px, w * 0.44, row_h, placed_pops)
		placed_pops.append([px.x, px.y, w * 0.44, row_h])
		if _font != null:
			var sc := Color(0, 0, 0, col.a * 0.85)
			var base_p := px + Vector2(-w * 0.5, 0.0)
			for off_v: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 2)]:
				draw_string(_font, base_p + off_v, String(TranslationServer.translate(txt)), HORIZONTAL_ALIGNMENT_CENTER, w, fsize, sc)
			draw_string(_font, base_p, String(TranslationServer.translate(txt)), HORIZONTAL_ALIGNMENT_CENTER, w, fsize, col)
	if damage_vignette > 0.01:
		var total_edge := 16.0 + damage_vignette * 30.0
		var band_w := total_edge / 3.0
		var alphas: Array[float] = [1.0, 0.50, 0.20]
		for bi in 3:
			var i0 := float(bi) * band_w
			var i1 := i0 + band_w
			var vcol := Color(0.88, 0.07, 0.06, damage_vignette * 0.26 * alphas[bi])
			var top_w := maxf(0.0, size.x - i0 * 2.0)
			var side_h := maxf(0.0, size.y - i1 * 2.0)
			draw_rect(Rect2(Vector2(i0, i0), Vector2(top_w, band_w)), vcol)
			draw_rect(Rect2(Vector2(i0, size.y - i1), Vector2(top_w, band_w)), vcol)
			draw_rect(Rect2(Vector2(i0, i1), Vector2(band_w, side_h)), vcol)
			draw_rect(Rect2(Vector2(size.x - i1, i1), Vector2(band_w, side_h)), vcol)
	# Off-screen combat edge alerts
	var safe_rect := Rect2(Vector2(28.0, 28.0), Vector2(maxf(80.0, size.x - 365.0), maxf(80.0, size.y - 56.0)))
	var sc_center := safe_rect.get_center()
	for al: Dictionary in edge_alerts:
		var awp := Vector3(al.pos) + Vector3.UP * 0.8
		var sp := camera.unproject_position(awp)
		if camera.is_position_behind(awp):
			sp = sc_center + (sc_center - sp)
		if safe_rect.has_point(sp):
			continue
		var dir := (sp - sc_center)
		if dir.length_squared() < 1.0:
			dir = Vector2.RIGHT
		var dnorm := dir.normalized()
		var perp := Vector2(-dnorm.y, dnorm.x)
		var clamped := Vector2(clampf(sp.x, safe_rect.position.x, safe_rect.end.x), clampf(sp.y, safe_rect.position.y, safe_rect.end.y))
		var pulse := 0.55 + 0.45 * sin(float(al.age) * 9.0)
		var acol := Color(al.color, pulse * (1.0 - float(al.age) / float(al.life) * 0.4))
		draw_circle(clamped, 11.0, Color(0.08, 0.04, 0.04, 0.85))
		draw_arc(clamped, 11.0, 0.0, TAU, 16, acol, 2.0, true)
		var tip := clamped + dnorm * 19.0
		var wing_a := clamped + dnorm * 12.0 + perp * 5.0
		var wing_b := clamped + dnorm * 12.0 - perp * 5.0
		draw_colored_polygon(PackedVector2Array([tip, wing_a, wing_b]), acol)
		if _font != null:
			draw_string(_font, clamped + Vector2(-6, 5), String(TranslationServer.translate(str(al.label))), HORIZONTAL_ALIGNMENT_CENTER, 12, 13, acol)
	if command_mode.is_empty() and not selected.is_empty() and is_instance_valid(combat) and is_instance_valid(economy) and is_instance_valid(fog) and pointer_pos.x > 0.0 and pointer_pos.x < size.x - 350.0 and pointer_pos.y < size.y - 74.0:
		var has_armed := false
		for uid in selected:
			var su: Dictionary = combat.units.get(uid, {})
			if not su.is_empty() and int(su.team) == int(economy.local_team) and float(combat.DATA[su.kind].damage) > 0.0:
				has_armed = true
				break
		if has_armed:
			var lt: int = int(economy.local_team)
			var hover_d := INF
			var hover_sp := Vector2.ZERO
			var hover_rad := 16.0
			for u_e: Dictionary in combat.units.values():
				if int(u_e.team) == lt or not fog.entity_visible("unit", int(u_e.id)): continue
				var ew: Vector3 = Vector3(u_e.pos) + Vector3.UP * 0.7
				if camera.is_position_behind(ew): continue
				var esp := camera.unproject_position(ew)
				var d := esp.distance_to(pointer_pos)
				if d <= 28.0 and d < hover_d:
					hover_d = d
					hover_sp = esp
					hover_rad = 15.0
			for h_e: Dictionary in economy.harvesters.values():
				if int(h_e.team) == lt or not fog.entity_visible("harvester", int(h_e.id)): continue
				var hw: Vector3 = Vector3(h_e.pos) + Vector3.UP * 0.8
				if camera.is_position_behind(hw): continue
				var hsp := camera.unproject_position(hw)
				var d := hsp.distance_to(pointer_pos)
				if d <= 32.0 and d < hover_d:
					hover_d = d
					hover_sp = hsp
					hover_rad = 18.0
			for b_e: Dictionary in economy.buildings.values():
				if int(b_e.team) == lt or not fog.entity_visible("building", int(b_e.id)): continue
				var bw: Vector3 = combat._motion.target_position(b_e) + Vector3.UP * 1.1
				if camera.is_position_behind(bw): continue
				var bsp := camera.unproject_position(bw)
				var d := bsp.distance_to(pointer_pos)
				if d <= 42.0 and d + 6.0 < hover_d:
					hover_d = d + 6.0
					hover_sp = bsp
					hover_rad = 22.0
			if hover_d < INF:
				var hpulse := hover_rad + 2.0 * sin(float(Time.get_ticks_msec()) * 0.011)
				_draw_lock_brackets(hover_sp, hpulse, Color("#ff5038"), Color("#fff0cc"))
				if _font != null:
					draw_string(_font, hover_sp + Vector2(-24.0, -hpulse - 5.0), String(TranslationServer.translate("АТАКА")), HORIZONTAL_ALIGNMENT_CENTER, 48.0, 10, Color("#ffd8a8"))
	if command_mode in ["attack_move", "ability"] and pointer_pos.x > 0.0 and pointer_pos.x < size.x - 350.0 and pointer_pos.y < size.y - 74.0:
		if command_mode == "attack_move":
			var cc := Color("#ff6b4a")
			draw_arc(pointer_pos, 11.0, 0.0, TAU, 20, cc, 1.6, true)
			for d_v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(pointer_pos + d_v * 5.0, pointer_pos + d_v * 14.0, cc, 1.6, true)
			draw_circle(pointer_pos, 2.0, cc)
		else:
			var fac := int(economy.faction) if is_instance_valid(economy) else 0
			var ac := _ability_accent_color(fac)
			var r_a := 14.0
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					var corner := pointer_pos + Vector2(sx * r_a, sy * r_a)
					draw_line(corner, corner - Vector2(sx * 6.0, 0.0), ac, 1.8, true)
					draw_line(corner, corner - Vector2(0.0, sy * 6.0), ac, 1.8, true)
			draw_circle(pointer_pos, 2.2, ac)
	if boxing:
		draw_rect(box,Color(0.35,0.93,0.75,0.13))
		draw_rect(box,ALLY,false,1.5)
	if circle_selecting and circle_radius > 4.0:
		draw_circle(circle_center, circle_radius, Color(0.28, 0.82, 1.0, 0.14))
		draw_arc(circle_center, circle_radius, 0.0, TAU, 48, ALLY, 2.4, true)
		if circle_radius > 22.0:
			draw_arc(circle_center, circle_radius * 0.82, 0.0, TAU, 40, Color(ALLY.r, ALLY.g, ALLY.b, 0.32), 1.2, true)
		draw_circle(circle_center, 4.0, ALLY)
		if _font != null and circle_count > 0:
			var badge_y := maxf(24.0, circle_center.y - circle_radius - 10.0)
			draw_string(_font, Vector2(circle_center.x - 60.0, badge_y), TranslationServer.translate("ВЫБРАНО: %d") % circle_count, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, Color("#dff6ff"))

func _health(world_pos: Vector3, actor: Dictionary, width: int, highlighted: bool, group_num: int = 0, trail_key: String = "") -> void:
	if camera.is_position_behind(world_pos):
		return
	var pixel := camera.unproject_position(world_pos).round()
	if not Rect2(Vector2.ZERO,size).has_point(pixel):
		return
	var ratio := clampf(float(actor.hp) / maxf(float(actor.max_hp),1.0),0.0,1.0)
	var trail_ratio := track_hp_trail(trail_key, ratio)
	var height := 5 if highlighted else 3
	var at := pixel - Vector2(floorf(width*0.5), 4.0)
	var hit_age := Time.get_ticks_msec() - int(actor.get("hit_flash_ms", -9999))
	var flashing := hit_age >= 0 and hit_age < 220
	var base_col := _actor_bar_color(actor)
	var color := Color("#ff3b30") if ratio < 0.25 else (LOW if ratio < 0.55 else base_col)
	draw_rect(Rect2(at-Vector2.ONE,Vector2(width+2,height+2)), Color("#ffd7cc") if flashing else BACK)
	if trail_ratio > ratio + 0.008:
		var tw := maxf(1.0, roundf(float(width) * trail_ratio))
		draw_rect(Rect2(at, Vector2(tw, height)), Color(1.0, 0.89, 0.62, 0.92))
	if ratio > 0.0:
		var fw := maxf(1.0, roundf(float(width) * ratio))
		draw_rect(Rect2(at, Vector2(fw, height)), Color.WHITE if flashing else color)
		if highlighted and not flashing:
			draw_rect(Rect2(at, Vector2(fw, 1.0)), Color(1, 1, 1, 0.35))
	if highlighted:
		draw_line(at+Vector2(-2,-2),at+Vector2(-2,height+2),Color.WHITE,1.0)
		draw_line(at+Vector2(width+1,-2),at+Vector2(width+1,height+2),Color.WHITE,1.0)
	if group_num > 0 and _font != null:
		draw_string(_font, at + Vector2(-11, height + 2), str(group_num), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ALLY)
	if int(actor.get("team", 0)) == int(economy.local_team) and str(actor.get("order", "")) == "hold":
		var hc := Vector2(at.x + width + 5.0, at.y + height * 0.5)
		var hd := 3.5
		draw_colored_polygon(PackedVector2Array([hc + Vector2(0, -hd), hc + Vector2(hd, 0), hc + Vector2(0, hd), hc + Vector2(-hd, 0)]), LOW)
	var job_s := str(actor.get("job", ""))
	if job_s in ["repair", "capture"]:
		var j_prog := clampf(float(actor.get("progress", 0.0)), 0.0, 1.0)
		if j_prog > 0.01:
			var jcol := Color("#6ef0ba") if job_s == "repair" else Color("#ffd95e")
			draw_rect(Rect2(at + Vector2(0, height + 2.0), Vector2(width, 2.0)), BACK)
			draw_rect(Rect2(at + Vector2(0, height + 2.0), Vector2(maxf(1.0, float(width) * j_prog), 2.0)), jcol)
	var rnk: int = int(actor.get("rank", 0))
	if rnk > 0:
		var gold := Color("#ffd95e")
		var start_x := at.x + width * 0.5 - float(rnk - 1) * 4.5
		for k in rnk:
			var cx := start_x + float(k) * 9.0
			var cy := at.y - 5.0
			draw_line(Vector2(cx - 3.0, cy + 2.0), Vector2(cx, cy - 2.0), gold, 1.5, true)
			draw_line(Vector2(cx, cy - 2.0), Vector2(cx + 3.0, cy + 2.0), gold, 1.5, true)
	if float(actor.get("emp_timer", 0.0)) > 0.05:
		draw_arc(pixel + Vector2(0, -10), 6.0, 0.0, TAU, 12, Color("#4affdf"), 1.6, true)
		if _font != null:
			var blink := int(Time.get_ticks_msec() / 220) % 2 == 0
			var border_c := Color("#ff6852") if blink else Color("#4affdf")
			var badge := Rect2(pixel + Vector2(-28, -28), Vector2(56, 13))
			draw_rect(badge, Color(0.04, 0.09, 0.14, 0.90))
			draw_rect(badge, border_c, false, 1.1)
			draw_string(_font, pixel + Vector2(-26, -18), String(TranslationServer.translate("NO WI-FI!")), HORIZONTAL_ALIGNMENT_CENTER, 52, 9, Color("#e8fbff"))

func _draw_lock_brackets(center: Vector2, rad: float, outer_col: Color, tick_col: Color) -> void:
	var arm: float = maxf(5.5, rad * 0.42)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner := center + Vector2(sx * rad, sy * rad)
			draw_line(corner, corner - Vector2(sx * arm, 0.0), outer_col, 2.0, true)
			draw_line(corner, corner - Vector2(0.0, sy * arm), outer_col, 2.0, true)
	var tick_in: float = rad + 1.5
	var tick_out: float = rad + 6.0
	for d_v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + d_v * tick_in, center + d_v * tick_out, tick_col, 1.5, true)

func _draw_world_circle(center: Vector3, radius: float, col: Color, width: float = 1.5, dashed: bool = false, segs: int = 32) -> void:
	if radius <= 0.2 or segs < 8:
		return
	var pts := PackedVector2Array()
	for k in (segs + 1):
		var ang := TAU * float(k) / float(segs)
		var wp := center + Vector3(cos(ang) * radius, 0.14, sin(ang) * radius)
		if camera.is_position_behind(wp):
			pts.clear()
			break
		pts.append(camera.unproject_position(wp))
	if pts.size() == segs + 1:
		if dashed:
			for k in range(0, segs, 2):
				draw_line(pts[k], pts[k + 1], col, width, true)
		else:
			draw_polyline(pts, col, width, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()
