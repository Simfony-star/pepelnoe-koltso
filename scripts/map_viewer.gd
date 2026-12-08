extends Node

const DistrictScene := preload("res://scenes/district.tscn")
const StatsStore := preload("res://scripts/stats_store.gd")
const CelStyle := preload("res://scripts/cel_style.gd")

const MAPS: Array[Dictionary] = [
	{"id": "center", "mission": "", "label": "01 · Центр · Зарядье"},
	{"id": "patriki", "mission": "z1", "label": "02 · Патриаршие пруды (Z1)"},
	{"id": "arbat", "mission": "m1", "label": "03 · Старый Арбат (M1)"},
	{"id": "metro_komsomolskaya", "mission": "z2", "label": "04 · Метро «Комсомольская» (Z2)"},
	{"id": "metro_mayakovskaya", "mission": "m2", "label": "05 · Метро «Маяковская» (M2)"},
	{"id": "moscow_city", "mission": "z3", "label": "06 · Москва-Сити · Ночь (Z3)"},
	{"id": "zil_factory", "mission": "m3", "label": "07 · Промзона ЗИЛ (M3)"},
	{"id": "mkad_highway", "mission": "z4", "label": "08 · Развязка МКАД (Z4)"},
	{"id": "vdnh_park", "mission": "m4", "label": "09 · ВДНХ · Космос (M4)"},
	{"id": "ostankino", "mission": "z5", "label": "10 · Останкино · Ночь (Z5)"},
	{"id": "msu_hills", "mission": "m5", "label": "11 · МГУ · Воробьёвы горы (M5)"},
	{"id": "metro_d6", "mission": "z6", "label": "12 · Метро-2 · Бункер Д-6 (Z6)"},
	{"id": "metro_gost74", "mission": "m6", "label": "13 · Метро-2 · Архив ГОСТ-74 (M6)"},
	{"id": "kremlin_finale", "mission": "f7", "label": "14 · Красная площадь · Шторм (F7)"}
]

const TIME_SLOTS := [
	{"h": 7.5, "label": "Утро"},
	{"h": 14.5, "label": "День"},
	{"h": 19.2, "label": "Закат"},
	{"h": 23.0, "label": "Ночь"}
]
const GFX_LABELS := ["Низк.", "Средн.", "Ультра"]
const CEL_LABELS := ["PBR", "Toon", "Toon+Конт."]

var _cur_idx := 0
var _district: Node = null
var _loading := false
var _show_actors := true
var _quality := 1
var _cel_mode := 2
var _time_idx := 1
var _rain_on := false
var _pan_drag := false
var _drag_moved := false
var _drag_anchor := Vector3.ZERO
var _ui_visible := true
var _sound_on := true
var _orbit_on := false
var _orbit_t := 0.0

var _ui_layer: CanvasLayer
var _top_bar: PanelContainer
var _hint_bar: PanelContainer
var _map_select: OptionButton
var _actors_btn: Button
var _cel_btn: Button
var _time_btn: Button
var _rain_btn: Button
var _gfx_btn: Button
var _sound_btn: Button
var _orbit_btn: Button


func _ready() -> void:
	TranslationServer.set_locale("ru")
	var mv_cfg := StatsStore.load_settings()
	_quality = clampi(int(mv_cfg.get("graphics_quality", 1)), 0, 2)
	_cel_mode = clampi(int(mv_cfg.get("cel_mode", 2)), 0, 2)
	_build_ui()
	var user_args := OS.get_cmdline_user_args()
	var capture_dir := ""
	var bench_path := ""
	for arg in user_args:
		var a := str(arg)
		if a.begins_with("--capture="):
			capture_dir = a.substr(10)
		elif a.begins_with("--bench="):
			bench_path = a.substr(8)
	if not bench_path.is_empty():
		_run_bench(bench_path)
	elif not capture_dir.is_empty():
		_run_capture(capture_dir)
	elif user_args.has("--smoke"):
		_run_smoke()
	else:
		_load_map(0)


func _find_actor_focus(prefer_building: bool) -> Vector3:
	if not is_instance_valid(_district):
		return Vector3.ZERO
	var bldgs: Array[Vector3] = []
	var base_node := _district.get("base") as Node
	if is_instance_valid(base_node):
		for ch in base_node.get_children():
			if str(ch.name).begins_with("Building_") and ch is Node3D:
				bldgs.append((ch as Node3D).global_position)
	var units: Array[Vector3] = []
	var troops := _district.get("troops") as Node
	if is_instance_valid(troops):
		for ch in troops.get_children():
			if str(ch.name).begins_with("Unit_") and ch is Node3D:
				units.append((ch as Node3D).global_position)
	if prefer_building and not bldgs.is_empty():
		var best_b := bldgs[0]
		var best_score := best_b.x + best_b.z
		for p in bldgs:
			if p.x + p.z < best_score:
				best_score = p.x + p.z
				best_b = p
		var nearby: Array[Vector3] = []
		for p in units:
			if p.distance_to(best_b) <= 16.0:
				nearby.append(p)
		for p in bldgs:
			if p != best_b and p.distance_to(best_b) <= 16.0:
				nearby.append(p)
		if nearby.is_empty():
			return best_b
		var sum := best_b * 2.0
		var cnt := mini(nearby.size(), 6)
		for i in cnt:
			sum += nearby[i]
		return sum / float(cnt + 2)
	if not units.is_empty():
		var best_u := units[0]
		var best_n := -1
		for u in units:
			var n := 0
			for o in units:
				if u.distance_to(o) <= 12.0:
					n += 1
			if n > best_n:
				best_n = n
				best_u = u
		var sum := Vector3.ZERO
		var cnt := 0
		for o in units:
			if best_u.distance_to(o) <= 12.0:
				sum += o
				cnt += 1
		if cnt > 0:
			return sum / float(cnt)
	return Vector3.ZERO


func _run_capture(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_ui_visible = false
	if is_instance_valid(_top_bar):
		_top_bar.visible = false
	if is_instance_valid(_hint_bar):
		_hint_bar.visible = false
	_quality = 2
	var shots: Array[Dictionary] = [
		{"idx": 1, "tag": "patriki", "size": 24.0, "prefer_bldg": true},
		{"idx": 3, "tag": "metro", "size": 21.0, "prefer_bldg": false},
		{"idx": 13, "tag": "kremlin", "size": 26.0, "prefer_bldg": false}
	]
	var styles: Array[Array] = [
		[CelStyle.MODE_PBR, "pbr"],
		[CelStyle.MODE_TOON, "toon"],
		[CelStyle.MODE_TOON_OUTLINE, "outline"]
	]
	for sc: Dictionary in shots:
		await _load_map(int(sc.idx))
		var target := _find_actor_focus(bool(sc.prefer_bldg))
		if is_instance_valid(_district) and is_instance_valid(_district.rig):
			var cam_sz := float(sc.size)
			if is_instance_valid(_district.rig.camera):
				_district.rig.camera.size = cam_sz
				_district.rig._target_size = cam_sz
				_district.rig._zooming = false
			_district.rig.focus_on(target)
			_district._update_shadow_frustum(true)
		for st: Array in styles:
			CelStyle.apply_to_district(_district, int(st[0]))
			for _f in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := out_dir.path_join("%s_%s.png" % [str(sc.tag), str(st[1])])
			img.save_png(path)
	print("MAP_VIEWER_CAPTURE_OK")
	get_tree().quit(0)


func _pct(sorted_arr: Array[float], q: float) -> float:
	if sorted_arr.is_empty():
		return 0.0
	var idx := clampi(int(floor(q * float(sorted_arr.size() - 1))), 0, sorted_arr.size() - 1)
	return sorted_arr[idx]


func _bench_case(idx: int, tag: String, q: int, rain_on: bool, night: bool, live_combat: bool, frames: int) -> Dictionary:
	_quality = q
	var t0 := Time.get_ticks_usec()
	await _load_map(idx)
	if is_instance_valid(_district):
		_district.apply_graphics_quality(q)
		var is_ug := is_instance_valid(_district.grid) and bool(_district.grid.is_underground)
		if not is_ug:
			if night and is_instance_valid(_district.day_night):
				_district.day_night.hour = 23.0
				_district.day_night._apply(23.0, true)
			var target_r := 0.85 if rain_on else 0.0
			if is_instance_valid(_district.weather_rain):
				_district.weather_rain.forced_rain = target_r
				_district.weather_rain.rain_amount = target_r
			if is_instance_valid(_district.day_night):
				_district.day_night.set_weather_rain(target_r)
		if live_combat:
			_district.match_paused = false
			_district.set_physics_process(true)
			if is_instance_valid(_district.fog):
				_district.fog.visible = true
				_district.fog.paused = false
				_district.fog.set_process(true)
				if is_instance_valid(_district.fog._screen):
					_district.fog._screen.visible = true
			if is_instance_valid(_district.combat):
				var ally_ids: Array[int] = []
				for uid: int in _district.combat.units:
					var u: Dictionary = _district.combat.units[uid]
					if int(u.team) == 0:
						ally_ids.append(uid)
				if not ally_ids.is_empty():
					_district.combat.command_attack_move(ally_ids, Vector2i(24, 15), false, 0)
					_district.combat.use_ability(_district.grid.cell_center(Vector2i(24, 16)), 0)
		if is_instance_valid(_district.rig) and is_instance_valid(_district.rig.camera):
			_district.rig.camera.size = 44.0
			_district.rig._target_size = 44.0
			_district.rig.focus_on(Vector3.ZERO)
		_district._update_shadow_frustum(true)
	await get_tree().process_frame
	var load_ms := float(Time.get_ticks_usec() - t0) / 1000.0

	var first_frame_ms := 0.0
	var prev_us := Time.get_ticks_usec()
	for _w in 10:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		first_frame_ms = maxf(first_frame_ms, float(now_us - prev_us) / 1000.0)
		prev_us = now_us

	var frame_ms: Array[float] = []
	var spk20 := 0
	var spk33 := 0
	var sum_ms := 0.0
	for fi in frames:
		if is_instance_valid(_district) and is_instance_valid(_district.rig):
			var t := float(fi) / float(maxi(1, frames - 1))
			var ang := t * TAU
			var rad := 16.0 if live_combat else 26.0
			_district.rig._glide_active = false
			_district.rig._apply_focus(Vector3(cos(ang) * rad, 0.0, sin(ang) * rad))
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us
		frame_ms.append(dt_ms)
		sum_ms += dt_ms
		if dt_ms > 20.0:
			spk20 += 1
		if dt_ms > 33.3:
			spk33 += 1

	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mb := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
	var static_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var sorted := frame_ms.duplicate()
	sorted.sort()
	var avg_ms := sum_ms / float(maxi(1, frame_ms.size()))
	return {
		"tag": tag,
		"map_id": str(MAPS[idx].id),
		"quality": q,
		"rain": rain_on,
		"night": night,
		"live_combat": live_combat,
		"load_ms": snappedf(load_ms, 0.1),
		"warmup_peak_ms": snappedf(first_frame_ms, 0.1),
		"avg_ms": snappedf(avg_ms, 0.01),
		"avg_fps": snappedf(1000.0 / maxf(0.1, avg_ms), 0.1),
		"p95_ms": snappedf(_pct(sorted, 0.95), 0.01),
		"p99_ms": snappedf(_pct(sorted, 0.99), 0.01),
		"max_ms": snappedf(sorted[sorted.size() - 1], 0.01),
		"stutters_20ms": spk20,
		"stutters_33ms": spk33,
		"draw_calls": dc,
		"primitives": prims,
		"vram_mb": snappedf(vram_mb, 0.1),
		"static_mb": snappedf(static_mb, 0.1),
		"orphans": orphans
	}


func _run_bench(out_path: String) -> void:
	_ui_visible = false
	if is_instance_valid(_top_bar):
		_top_bar.visible = false
	if is_instance_valid(_hint_bar):
		_hint_bar.visible = false

	var results: Array[Dictionary] = []
	for i in MAPS.size():
		results.append(await _bench_case(i, "med_%s" % str(MAPS[i].id), 1, false, false, false, 90))
	for i: int in [0, 1, 5, 8, 13]:
		results.append(await _bench_case(i, "ultra_night_rain_%s" % str(MAPS[i].id), 2, true, true, false, 90))
	results.append(await _bench_case(13, "live_combat_f7_ultra", 2, true, false, true, 180))

	var dir_path := out_path.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(dir_path)
	var fa := FileAccess.open(out_path, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify({"results": results}, "\t"))
		fa.close()
	print("MAP_VIEWER_BENCH_OK cases=%d" % results.size())
	get_tree().quit(0)


func _run_smoke() -> void:
	for i in MAPS.size():
		await _load_map(i)
		assert(is_instance_valid(_district), "Map %d failed to instantiate" % i)
		assert(not _district.fog.visible, "Fog must be hidden in MapViewer on map %d" % i)
		if i == 1:
			var c1 := CelStyle.apply_to_district(_district, CelStyle.MODE_TOON)
			var c2 := CelStyle.apply_to_district(_district, CelStyle.MODE_TOON_OUTLINE)
			var c0 := CelStyle.apply_to_district(_district, CelStyle.MODE_PBR)
			assert(c1 > 0 and c2 > 0 and c0 > 0, "CelStyle must affect actor meshes on patriki (%d/%d/%d)" % [c1, c2, c0])
	print("MAP_VIEWER_SMOKE_OK (maps=%d)" % MAPS.size())
	get_tree().quit(0)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "ViewerUI"
	_ui_layer.layer = 20
	add_child(_ui_layer)

	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = 12.0
	_top_bar.offset_right = -12.0
	_top_bar.offset_top = 10.0
	_top_bar.offset_bottom = 54.0
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = Color(0.055, 0.082, 0.105, 0.88)
	bar_sb.border_color = Color(0.32, 0.56, 0.68, 0.65)
	bar_sb.set_border_width_all(1)
	bar_sb.set_corner_radius_all(6)
	bar_sb.content_margin_left = 8.0
	bar_sb.content_margin_right = 8.0
	bar_sb.content_margin_top = 4.0
	bar_sb.content_margin_bottom = 4.0
	_top_bar.add_theme_stylebox_override("panel", bar_sb)
	_ui_layer.add_child(_top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	_top_bar.add_child(hbox)

	var prev_btn := Button.new()
	prev_btn.text = "<"
	prev_btn.custom_minimum_size = Vector2(28, 30)
	prev_btn.add_theme_font_size_override("font_size", 12)
	prev_btn.pressed.connect(func() -> void: _switch_map(_cur_idx - 1))
	hbox.add_child(prev_btn)

	_map_select = OptionButton.new()
	_map_select.custom_minimum_size = Vector2(210, 30)
	_map_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_select.add_theme_font_size_override("font_size", 12)
	for spec: Dictionary in MAPS:
		_map_select.add_item(str(spec.label))
	_map_select.item_selected.connect(func(idx: int) -> void: _switch_map(idx))
	hbox.add_child(_map_select)

	var next_btn := Button.new()
	next_btn.text = ">"
	next_btn.custom_minimum_size = Vector2(28, 30)
	next_btn.add_theme_font_size_override("font_size", 12)
	next_btn.pressed.connect(func() -> void: _switch_map(_cur_idx + 1))
	hbox.add_child(next_btn)

	_actors_btn = Button.new()
	_actors_btn.text = "Юниты: ВКЛ"
	_actors_btn.custom_minimum_size = Vector2(96, 30)
	_actors_btn.add_theme_font_size_override("font_size", 12)
	_actors_btn.pressed.connect(_toggle_actors)
	hbox.add_child(_actors_btn)

	_cel_btn = Button.new()
	_cel_btn.text = CEL_LABELS[_cel_mode]
	_cel_btn.custom_minimum_size = Vector2(96, 30)
	_cel_btn.add_theme_font_size_override("font_size", 12)
	_cel_btn.pressed.connect(_cycle_cel_style)
	hbox.add_child(_cel_btn)

	_time_btn = Button.new()
	_time_btn.text = TIME_SLOTS[_time_idx].label
	_time_btn.custom_minimum_size = Vector2(82, 30)
	_time_btn.add_theme_font_size_override("font_size", 12)
	_time_btn.pressed.connect(_cycle_time)
	hbox.add_child(_time_btn)

	_rain_btn = Button.new()
	_rain_btn.text = "Дождь: ВЫКЛ"
	_rain_btn.custom_minimum_size = Vector2(98, 30)
	_rain_btn.add_theme_font_size_override("font_size", 12)
	_rain_btn.pressed.connect(_toggle_rain)
	hbox.add_child(_rain_btn)

	_gfx_btn = Button.new()
	_gfx_btn.text = GFX_LABELS[_quality]
	_gfx_btn.custom_minimum_size = Vector2(68, 30)
	_gfx_btn.add_theme_font_size_override("font_size", 12)
	_gfx_btn.pressed.connect(_cycle_quality)
	hbox.add_child(_gfx_btn)

	_sound_btn = Button.new()
	_sound_btn.text = "Звук: ВКЛ"
	_sound_btn.custom_minimum_size = Vector2(84, 30)
	_sound_btn.add_theme_font_size_override("font_size", 12)
	_sound_btn.pressed.connect(_toggle_sound)
	hbox.add_child(_sound_btn)

	_orbit_btn = Button.new()
	_orbit_btn.text = "Облёт: ВЫКЛ"
	_orbit_btn.custom_minimum_size = Vector2(94, 30)
	_orbit_btn.add_theme_font_size_override("font_size", 12)
	_orbit_btn.pressed.connect(_toggle_orbit)
	hbox.add_child(_orbit_btn)

	var center_btn := Button.new()
	center_btn.text = "Центр"
	center_btn.custom_minimum_size = Vector2(58, 30)
	center_btn.add_theme_font_size_override("font_size", 12)
	center_btn.pressed.connect(_center_camera)
	hbox.add_child(center_btn)

	var hide_btn := Button.new()
	hide_btn.text = "Скрыть (H)"
	hide_btn.custom_minimum_size = Vector2(82, 30)
	hide_btn.add_theme_font_size_override("font_size", 12)
	hide_btn.pressed.connect(_toggle_ui)
	hbox.add_child(hide_btn)

	_hint_bar = PanelContainer.new()
	_hint_bar.anchor_left = 0.0
	_hint_bar.anchor_top = 1.0
	_hint_bar.anchor_bottom = 1.0
	_hint_bar.offset_left = 12.0
	_hint_bar.offset_top = -38.0
	_hint_bar.offset_bottom = -10.0
	_hint_bar.offset_right = 880.0
	_hint_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_bar.add_theme_stylebox_override("panel", bar_sb)
	_ui_layer.add_child(_hint_bar)

	var hint := Label.new()
	hint.text = "ЛКМ/ПКМ или WASD — камера · Колесо — зум · [ / ] — карты · U — юниты · T — время · R — дождь/гроза · M — звук · O — облёт · H — панель"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#d8e6e2"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_bar.add_child(hint)


func _switch_map(idx: int) -> void:
	if _loading:
		return
	var wrapped := posmod(idx, MAPS.size())
	if wrapped == _cur_idx and is_instance_valid(_district):
		return
	_load_map(wrapped)


func _load_map(idx: int) -> void:
	_loading = true
	_cur_idx = posmod(idx, MAPS.size())
	_pan_drag = false
	if is_instance_valid(_map_select) and _map_select.selected != _cur_idx:
		_map_select.select(_cur_idx)

	if is_instance_valid(_district):
		if is_instance_valid(_district.sound):
			_district.sound.silence()
		_district.queue_free()
		_district = null
		await get_tree().process_frame

	var spec: Dictionary = MAPS[_cur_idx]
	var d := DistrictScene.instantiate()
	d.map_id = str(spec.id)
	d.campaign_mission_id = str(spec.mission)
	d.faction = 0
	d.difficulty = 0
	d.initial_music_muted = true
	d.initial_graphics_quality = _quality
	_district = d
	add_child(d)
	d.match_paused = true
	d.set_physics_process(false)
	var pre_survey := d.get_node_or_null("SurveyUI") as CanvasLayer
	if is_instance_valid(pre_survey):
		pre_survey.visible = false
	if is_instance_valid(d.pause_menu):
		d.pause_menu.visible = false
	if is_instance_valid(d.campaign_radio):
		d.campaign_radio.visible = false
	if is_instance_valid(d.fog):
		d.fog.visible = false
		if is_instance_valid(d.fog._screen):
			d.fog._screen.visible = false
	await get_tree().process_frame
	if not is_instance_valid(d) or d != _district:
		_loading = false
		return

	d.match_paused = true
	d.set_physics_process(false)
	d.set_process_input(false)
	d.set_process_unhandled_input(false)
	if is_instance_valid(d.sound):
		d.sound.silence()

	var survey := d.get_node_or_null("SurveyUI") as CanvasLayer
	if is_instance_valid(survey):
		survey.visible = false
	if is_instance_valid(d.pause_menu):
		d.pause_menu.visible = false
	if is_instance_valid(d.campaign_radio):
		d.campaign_radio.visible = false

	if is_instance_valid(d.fog):
		d.fog.visible = false
		d.fog.paused = true
		d.fog.set_process(false)
		if is_instance_valid(d.fog._screen):
			d.fog._screen.visible = false
	if is_instance_valid(d.troops):
		d.troops.fog = null
		d.troops.sync([])
		d.troops.visible = _show_actors
	if is_instance_valid(d.base):
		d.base.fog = null
		d.base.sync()
		d.base.visible = _show_actors
	if is_instance_valid(d.ambient_life):
		d.ambient_life.fog = null
	if is_instance_valid(d.weather_rain) and is_instance_valid(d.day_night) and not (is_instance_valid(d.grid) and bool(d.grid.is_underground)):
		d.day_night.set_weather_rain(d.weather_rain.rain_amount)
	_apply_viewer_audio()

	if is_instance_valid(d.rig):
		d.rig.input_locked = false
		d.rig.minimum_size = 8.0
		d.rig.maximum_size = 118.0
		if is_instance_valid(d.rig.camera):
			d.rig.camera.size = 54.0
			d.rig._target_size = 54.0
		d.rig.focus_on(Vector3.ZERO)

	if is_instance_valid(d.day_night):
		d.day_night.paused = true
	d.apply_graphics_quality(_quality)
	d._update_shadow_frustum(true)

	_apply_cel_style()
	_sync_controls_from_district()
	_loading = false


func _sync_controls_from_district() -> void:
	if not is_instance_valid(_district):
		return
	var is_ug := is_instance_valid(_district.grid) and bool(_district.grid.is_underground)
	if is_instance_valid(_time_btn):
		_time_btn.disabled = is_ug
		if is_ug:
			_time_btn.text = "Подземка"
		else:
			var h_now := float(_district.day_night.hour) if is_instance_valid(_district.day_night) else 15.0
			_time_idx = _nearest_time_idx(h_now)
			_time_btn.text = str(TIME_SLOTS[_time_idx].label)
	if is_instance_valid(_rain_btn):
		_rain_btn.disabled = is_ug
		var is_ost := is_instance_valid(_district.grid) and str(_district.grid.map_id) == "ostankino"
		_rain_on = (not is_ug) and is_instance_valid(_district.weather_rain) and float(_district.weather_rain.rain_amount) > 0.15
		var r_lbl := "Гроза" if is_ost else "Дождь"
		_rain_btn.text = "%s: %s" % [r_lbl, "ВКЛ" if _rain_on else "ВЫКЛ"]
	if is_instance_valid(_sound_btn):
		_sound_btn.text = "Звук: ВКЛ" if _sound_on else "Звук: ВЫКЛ"
	if is_instance_valid(_orbit_btn):
		_orbit_btn.text = "Облёт: ВКЛ" if _orbit_on else "Облёт: ВЫКЛ"
	if is_instance_valid(_actors_btn):
		_actors_btn.text = "Юниты: ВКЛ" if _show_actors else "Юниты: ВЫКЛ"
	if is_instance_valid(_cel_btn):
		_cel_btn.text = CEL_LABELS[_cel_mode]
	if is_instance_valid(_gfx_btn):
		_gfx_btn.text = GFX_LABELS[_quality]


func _nearest_time_idx(h: float) -> int:
	var best_i := 1
	var best_diff := 999.0
	for i in TIME_SLOTS.size():
		var diff := absf(float(TIME_SLOTS[i].h) - h)
		diff = minf(diff, 24.0 - diff)
		if diff < best_diff:
			best_diff = diff
			best_i = i
	return best_i


func _toggle_actors() -> void:
	_show_actors = not _show_actors
	if is_instance_valid(_district):
		if is_instance_valid(_district.troops):
			_district.troops.visible = _show_actors
		if is_instance_valid(_district.base):
			_district.base.visible = _show_actors
	if is_instance_valid(_actors_btn):
		_actors_btn.text = "Юниты: ВКЛ" if _show_actors else "Юниты: ВЫКЛ"


func _cycle_cel_style() -> void:
	_cel_mode = (_cel_mode + 1) % CEL_LABELS.size()
	_apply_cel_style()


func _apply_cel_style() -> void:
	if is_instance_valid(_district):
		CelStyle.apply_to_district(_district, _cel_mode)
	if is_instance_valid(_cel_btn):
		_cel_btn.text = CEL_LABELS[_cel_mode]


func _cycle_time() -> void:
	if not is_instance_valid(_district) or (is_instance_valid(_district.grid) and bool(_district.grid.is_underground)):
		return
	_time_idx = (_time_idx + 1) % TIME_SLOTS.size()
	if is_instance_valid(_district.day_night):
		_district.day_night.hour = float(TIME_SLOTS[_time_idx].h)
		_district.day_night._apply(_district.day_night.hour, true)
	if is_instance_valid(_time_btn):
		_time_btn.text = str(TIME_SLOTS[_time_idx].label)


func _toggle_rain() -> void:
	if not is_instance_valid(_district) or (is_instance_valid(_district.grid) and bool(_district.grid.is_underground)):
		return
	_rain_on = not _rain_on
	var is_ost := is_instance_valid(_district.grid) and str(_district.grid.map_id) == "ostankino"
	var target := (1.0 if is_ost else 0.85) if _rain_on else 0.0
	if is_instance_valid(_district.weather_rain):
		_district.weather_rain.forced_rain = target
		_district.weather_rain.rain_amount = target
		if is_ost:
			_district.weather_rain.purple_storm = _rain_on
	if is_instance_valid(_district.day_night):
		_district.day_night.set_weather_rain(target)
	_apply_viewer_audio()
	if is_instance_valid(_rain_btn):
		var r_lbl := "Гроза" if is_ost else "Дождь"
		_rain_btn.text = "%s: %s" % [r_lbl, "ВКЛ" if _rain_on else "ВЫКЛ"]


func _apply_viewer_audio() -> void:
	if not is_instance_valid(_district) or not is_instance_valid(_district.sound):
		return
	var snd: Node = _district.sound
	var is_headless := DisplayServer.get_name() == "headless"
	snd.muted = (not _sound_on) or is_headless
	if snd.muted:
		snd.silence()
		return
	var r_amt := float(_district.weather_rain.rain_amount) if is_instance_valid(_district.weather_rain) else 0.0
	var n_amt := float(_district.day_night.current_night) if is_instance_valid(_district.day_night) else 0.2
	snd.set_environment(r_amt, n_amt)
	if r_amt > 0.05 and is_instance_valid(snd.ambient_rain) and not snd.ambient_rain.playing:
		snd.ambient_rain.play()


func _toggle_sound() -> void:
	_sound_on = not _sound_on
	_apply_viewer_audio()
	if is_instance_valid(_sound_btn):
		_sound_btn.text = "Звук: ВКЛ" if _sound_on else "Звук: ВЫКЛ"


func _toggle_orbit() -> void:
	_orbit_on = not _orbit_on
	if is_instance_valid(_orbit_btn):
		_orbit_btn.text = "Облёт: ВКЛ" if _orbit_on else "Облёт: ВЫКЛ"


func _cycle_quality() -> void:
	_quality = (_quality + 1) % 3
	if is_instance_valid(_district):
		_district.apply_graphics_quality(_quality)
	if is_instance_valid(_gfx_btn):
		_gfx_btn.text = GFX_LABELS[_quality]


func _center_camera() -> void:
	if not is_instance_valid(_district) or not is_instance_valid(_district.rig):
		return
	if is_instance_valid(_district.rig.camera):
		_district.rig.camera.size = 54.0
		_district.rig._target_size = 54.0
		_district.rig._zooming = false
	_district.rig.focus_on(Vector3.ZERO)
	_district._update_shadow_frustum(true)


func _toggle_ui() -> void:
	_ui_visible = not _ui_visible
	if is_instance_valid(_top_bar):
		_top_bar.visible = _ui_visible
	if is_instance_valid(_hint_bar):
		_hint_bar.visible = _ui_visible


func _process(delta: float) -> void:
	if _loading or not is_instance_valid(_district):
		return
	if _orbit_on and is_instance_valid(_district.rig):
		_orbit_t += delta * 0.24
		var ox := sin(_orbit_t) * 14.0
		var oz := cos(_orbit_t * 0.85) * 11.0
		_district.rig._glide_active = false
		_district.rig._apply_focus(Vector3(ox, 0.0, oz))
	_district._update_shadow_frustum(false)
	if is_instance_valid(_district.ambient_life):
		_district.ambient_life.advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _loading:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				if get_viewport().gui_get_hovered_control() == null and is_instance_valid(_district) and is_instance_valid(_district.rig):
					_drag_anchor = _district.rig.ground_at(mb.position)
					_pan_drag = true
					_drag_moved = false
					get_viewport().set_input_as_handled()
			elif _pan_drag:
				_pan_drag = false
				if not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(_district) and is_instance_valid(_district.ambient_life) and is_instance_valid(_district.rig):
					_district.ambient_life.try_click(_district.rig.ground_at(mb.position))
				get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and _pan_drag:
		var mm := event as InputEventMouseMotion
		if not (mm.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
			_pan_drag = false
			return
		if is_instance_valid(_district) and is_instance_valid(_district.rig):
			var cur: Vector3 = _district.rig.ground_at(mm.position)
			var delta_v: Vector3 = _drag_anchor - cur
			if delta_v.length_squared() > 0.02:
				_drag_moved = true
				if _orbit_on:
					_toggle_orbit()
			_district.rig._glide_active = false
			_district.rig._apply_focus(Vector3(_district.rig.focus.x, 0.0, _district.rig.focus.y) + delta_v)
			_drag_anchor = _district.rig.ground_at(mm.position)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_BRACKETLEFT:
				_switch_map(_cur_idx - 1)
				get_viewport().set_input_as_handled()
			KEY_BRACKETRIGHT:
				_switch_map(_cur_idx + 1)
				get_viewport().set_input_as_handled()
			KEY_U:
				_toggle_actors()
				get_viewport().set_input_as_handled()
			KEY_C:
				_cycle_cel_style()
				get_viewport().set_input_as_handled()
			KEY_T:
				_cycle_time()
				get_viewport().set_input_as_handled()
			KEY_R:
				_toggle_rain()
				get_viewport().set_input_as_handled()
			KEY_M:
				_toggle_sound()
				get_viewport().set_input_as_handled()
			KEY_O:
				_toggle_orbit()
				get_viewport().set_input_as_handled()
			KEY_SPACE, KEY_HOME:
				_center_camera()
				get_viewport().set_input_as_handled()
			KEY_H:
				_toggle_ui()
				get_viewport().set_input_as_handled()
			KEY_F11:
				var win := get_window()
				var fs := win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
				win.mode = Window.MODE_WINDOWED if fs else Window.MODE_FULLSCREEN
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if not _ui_visible:
					_toggle_ui()
				else:
					get_tree().quit(0)
				get_viewport().set_input_as_handled()
