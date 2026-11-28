extends SceneTree

# Инструмент съёмки «Пепельного кольца». Игровые скрипты и сцены не меняет:
# запускает главную сцену в окне, сам нажимает «начать матч» за каждую фракцию,
# переставляет камеру и сохраняет PNG + capture_report.json с числами.
#
# Запуск из корня проекта (PowerShell):
#   .\Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/capture_shots.gd -- --out=art_src/shots/after_01
# Параметры после «--»:
#   --out=<папка>      куда писать (относительно проекта или абсолютный путь)
#   --probe            A/B-замер: какие настройки света/окружения реально меняют кадр
#   --no-lineup        не снимать стенд моделей
#   --no-match         не снимать матч (только меню и стенд)
#   --no-perf          не мерить время кадра
#   --settle=<сек>     пауза после старта матча (по умолчанию 2.5)

const VIEW_OFFSET := Vector3(30.0, 52.0, 42.0)   # как в scripts/rts_camera.gd
const MAIN_SCENE := "res://scenes/command.tscn"
const DISTRICT_SCENE := "res://scenes/district.tscn"
const MODELS_DIR := "res://assets/models"
const BUILDINGS := ["yard", "factory", "refinery", "generator", "barracks", "turret"]
const UNITS := [["scout", "drone", "streamer", "buggy", "neuro"], ["survivor", "barista", "engineer", "apc", "craft"]]

var opts := {"out": "art_src/shots/capture", "probe": false, "lineup": true, "match": true, "perf": true, "settle": 2.5}
var out_dir := ""
var report := {"tool": "tools/capture_shots.gd", "shots": {}, "probe": [], "models": {}, "lineup": {}, "errors": []}
var shell: Node


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): opts.out = arg.trim_prefix("--out=")
		elif arg == "--probe": opts.probe = true
		elif arg == "--no-lineup": opts.lineup = false
		elif arg == "--no-match": opts.match = false
		elif arg == "--no-perf": opts.perf = false
		elif arg.begins_with("--settle="): opts.settle = float(arg.trim_prefix("--settle="))
		else: _fail("неизвестный параметр: " + arg)
	out_dir = String(opts.out)
	if out_dir.is_relative_path():
		out_dir = ProjectSettings.globalize_path("res://").path_join(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _fail(message: String) -> void:
	report.errors.append(message)
	printerr("[capture] ОШИБКА: ", message)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	root.title = "Пепельное кольцо — съёмка"
	report["engine"] = Engine.get_version_info().string
	report["renderer"] = RenderingServer.get_current_rendering_method()
	report["video_adapter"] = RenderingServer.get_video_adapter_name()
	report["started"] = Time.get_datetime_string_from_system()
	report["options"] = opts.duplicate()
	print("[capture] ", report.engine, " / ", report.renderer, " / ", report.video_adapter)
	print("[capture] папка: ", out_dir)

	shell = (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(shell)
	current_scene = shell
	await _wait(1.6)
	await _shot("menu", "главное меню")

	if opts.match:
		for faction in 2:
			await _match(faction)
	if opts.lineup:
		await _lineup()
	_measure_models()

	report["finished"] = Time.get_datetime_string_from_system()
	var file := FileAccess.open(out_dir.path_join("capture_report.json"), FileAccess.WRITE)
	if file == null:
		_fail("не удалось записать capture_report.json")
	else:
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	print("[capture] кадров: %d, ошибок: %d" % [report.shots.size(), report.errors.size()])
	print("[capture] ГОТОВО" if report.errors.is_empty() else "[capture] ЗАВЕРШЕНО С ОШИБКАМИ")
	quit(0 if report.errors.is_empty() else 1)


# ---------------------------------------------------------------- кадры

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _shot(id: String, note: String) -> void:
	await _frames(3)
	var image := await _grab()
	if image == null or image.is_empty():
		_fail("пустой кадр: " + id)
		return
	var path := out_dir.path_join(id + ".png")
	var code := image.save_png(path)
	if code != OK:
		_fail("не сохранён %s (код %d)" % [path, code])
		return
	var info := _stats(image)
	info["note"] = note
	info["file"] = id + ".png"
	info["size"] = [image.get_width(), image.get_height()]
	info["render"] = _render_info()
	report.shots[id] = info
	print("[capture] %-30s luma=%.3f±%.3f sat=%.3f тёмн=%.1f%% светл=%.1f%% вызовов=%d примитивов=%d (в тенях %d)  — %s" % [
		id + ".png", info.luma_mean, info.luma_std, info.sat_mean, info.dark_share * 100.0, info.bright_share * 100.0,
		info.render.draw_calls_total, info.render.primitives_total, info.render.primitives_shadow, note])


func _small(image: Image) -> PackedByteArray:
	var copy := image.duplicate() as Image
	copy.convert(Image.FORMAT_RGB8)
	while copy.get_width() > 400:
		copy.shrink_x2()
	return copy.get_data()


# Числа по кадру в кодировке экрана (sRGB 0..1): яркость, контраст, насыщенность.
func _stats(image: Image) -> Dictionary:
	var data := _small(image)
	var count := data.size() / 3
	var histogram := PackedInt32Array()
	histogram.resize(256)
	var sum := 0.0
	var sum_sq := 0.0
	var sat := 0.0
	var dark := 0
	var bright := 0
	var mean_rgb := Vector3.ZERO
	for i in count:
		var r := data[i * 3] / 255.0
		var g := data[i * 3 + 1] / 255.0
		var b := data[i * 3 + 2] / 255.0
		var luma := 0.2126 * r + 0.7152 * g + 0.0722 * b
		sum += luma
		sum_sq += luma * luma
		histogram[clampi(roundi(luma * 255.0), 0, 255)] += 1
		var high := maxf(r, maxf(g, b))
		var low := minf(r, minf(g, b))
		if high > 0.0001: sat += (high - low) / high
		if luma < 0.10: dark += 1
		if luma > 0.90: bright += 1
		mean_rgb += Vector3(r, g, b)
	var mean := sum / count
	var p := [0.0, 0.0, 0.0]
	var marks := [0.05, 0.50, 0.95]
	var running := 0
	var k := 0
	for level in 256:
		running += histogram[level]
		while k < 3 and running >= count * marks[k]:
			p[k] = level / 255.0
			k += 1
	mean_rgb /= count
	return {"luma_mean": snappedf(mean, 0.0001), "luma_std": snappedf(sqrt(maxf(0.0, sum_sq / count - mean * mean)), 0.0001),
		"luma_p05": snappedf(p[0], 0.001), "luma_p50": snappedf(p[1], 0.001), "luma_p95": snappedf(p[2], 0.001),
		"sat_mean": snappedf(sat / count, 0.0001), "dark_share": snappedf(float(dark) / count, 0.0001),
		"bright_share": snappedf(float(bright) / count, 0.0001),
		"mean_rgb": [snappedf(mean_rgb.x, 0.001), snappedf(mean_rgb.y, 0.001), snappedf(mean_rgb.z, 0.001)]}


func _render_info() -> Dictionary:
	var rid := root.get_viewport_rid()
	var visible := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var shadow := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	return {
		"draw_calls_total": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives_total": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objects_total": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"draw_calls_visible": RenderingServer.viewport_get_render_info(rid, visible, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_shadow": RenderingServer.viewport_get_render_info(rid, shadow, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives_visible": RenderingServer.viewport_get_render_info(rid, visible, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"primitives_shadow": RenderingServer.viewport_get_render_info(rid, shadow, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.01),
		"texture_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.01),
		"buffer_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, 0.01),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
	}


func _frame_ms(samples: int) -> float:
	var old_mode := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var old_cap := Engine.max_fps
	Engine.max_fps = 0
	await _frames(30)
	var begin := Time.get_ticks_usec()
	await _frames(samples)
	var elapsed := Time.get_ticks_usec() - begin
	Engine.max_fps = old_cap
	DisplayServer.window_set_vsync_mode(old_mode)
	return snappedf(elapsed / 1000.0 / samples, 0.001)


# ---------------------------------------------------------------- матч

func _view(game: Node, target: Vector3, ortho_size: float) -> void:
	var rig: Node3D = game.get_node("CameraRig")
	rig.call("focus_on", target)
	var camera: Camera3D = rig.get_node("Camera3D")
	camera.size = ortho_size
	rig.call("apply_pose")
	await _wait(0.4)


func _cell(cell: Vector2) -> Vector3:
	return Vector3(cell.x * 2.0 - 48.0, 0.0, cell.y * 2.0 - 48.0)   # 48 клеток по 2 м, центр карты в нуле


func _match(faction: int) -> void:
	var tag := "match_f%d" % faction
	var side: String = ["Синдикат Самоката", "Орден Ипотеки"][faction]
	var other: String = ["Синдикат Самоката", "Орден Ипотеки"][1 - faction]
	print("[capture] матч за фракцию %d (%s)…" % [faction, side])
	shell.call("start_match", faction, 1)
	var game: Node = shell.get("game")
	if not is_instance_valid(game):
		_fail("матч не стартовал: фракция %d" % faction)
		return
	await _wait(float(opts.settle))
	await _shot(tag + "_hud_start", "%s: стартовый кадр как у игрока (интерфейс, туман войны, камера 32)" % side)
	if opts.perf:
		var ms := await _frame_ms(120)
		report.shots[tag + "_hud_start"]["frame_ms_avg_novsync"] = ms
		print("[capture] %s: среднее время кадра без vsync %.3f мс" % [tag, ms])
	if opts.probe and faction == 0:
		game.get_node("SurveyUI").hide()
		await _frames(3)
		await _probe(game)
		game.get_node("SurveyUI").show()

	# Дальше — чистые кадры для разбора графики: без интерфейса и без тумана войны.
	game.get_node("SurveyUI").hide()
	var cover := game.get_node_or_null("FogOfWar/ScoutingCover")
	if cover != null: cover.hide()
	game.get_node("BaseWorld").set("fog", null)
	game.get_node("Troops").set("fog", null)
	await _view(game, _cell(Vector2(3.5, 3.5)) + Vector3(4, 0, 3), 20.0)
	await _shot(tag + "_base_close", "%s: своя база и стартовый отряд, камера 20" % side)
	await _view(game, _cell(Vector2(44.5, 44.5)) + Vector3(-4, 0, -3), 20.0)
	await _shot(tag + "_enemy_base", "база противника (%s) в матче за «%s», камера 20" % [other, side])
	if faction == 0:
		await _view(game, _cell(Vector2(24.1, 19.2)), 40.0)
		await _shot("city_red_square", "Красная площадь и памятники center_*, камера 40")
		var plan = load("res://scripts/moscow_plan.gd")
		await _view(game, _cell(Vector2(28.5, plan.river_z(28.5))), 32.0)
		await _shot("city_river_bridge", "Москва-река, набережные и средний мост, камера 32")
		await _view(game, _cell(Vector2(8.5, 11.5)), 24.0)
		await _shot("city_vysotka_metro", "высотка у Арбата, кварталы, камера 24")
		await _view(game, Vector3.ZERO, 70.0)
		await _shot("city_overview", "вся карта, максимальное отдаление (камера 70)")
	shell.call("open_menu")
	await _wait(0.5)


# ---------------------------------------------------------------- A/B-замер настроек

func _probe(game: Node) -> void:
	var env: Environment = (game.get_node("Environment") as WorldEnvironment).environment
	var sun: DirectionalLight3D = game.get_node("Sun")
	var shadow_size := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096))
	var soft := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2))
	var tests: Array = [
		{"name": "повтор без изменений (уровень шума)", "on": func() -> void: pass, "off": func() -> void: pass},
		_flip(env, "ssao_enabled"), _flip(env, "ssil_enabled"), _flip(env, "ssr_enabled"),
		_flip(env, "sdfgi_enabled"), _flip(env, "volumetric_fog_enabled"),
		_flip(env, "glow_enabled"), _put(env, "glow_intensity", 2.0), _put(env, "glow_bloom", 0.5),
		_put(env, "glow_hdr_threshold", 0.2), _put(env, "glow_blend_mode", 0),
		_flip(env, "fog_enabled"), _put(env, "fog_density", 0.01),
		{"name": "Environment.fog_height=3 + fog_height_density=0.6",
			"on": func() -> void:
				env.fog_height = 3.0
				env.fog_height_density = 0.6,
			"off": func() -> void:
				env.fog_height = 0.0
				env.fog_height_density = 0.0},
		_flip(env, "adjustment_enabled"), _put(env, "adjustment_saturation", 2.0),
		_put(env, "tonemap_mode", 0), _put(env, "tonemap_exposure", 1.5), _put(env, "tonemap_white", 1.0),
		_put(env, "ambient_light_sky_contribution", 1.0), _put(env, "ambient_light_energy", 1.0),
		_put(env, "reflected_light_source", 1),
		_flip(sun, "shadow_enabled"), _put(sun, "shadow_blur", 3.0), _put(sun, "light_angular_distance", 3.0),
		_put(sun, "directional_shadow_mode", 0), _put(sun, "light_specular", 0.0), _put(sun, "light_energy", 1.2),
		_put(root, "msaa_3d", 0), _put(root, "screen_space_aa", 1), _flip(root, "use_debanding"),
		_put(root, "mesh_lod_threshold", 0.0), _put(root, "mesh_lod_threshold", 8.0), _put(root, "scaling_3d_scale", 0.5),
		{"name": "RenderingServer: карта теней солнца %d -> 1024" % shadow_size,
			"on": func() -> void: RenderingServer.directional_shadow_atlas_set_size(1024, true),
			"off": func() -> void: RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)},
		{"name": "RenderingServer: фильтр теней %d -> 0 (жёсткие)" % soft,
			"on": func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD),
			"off": func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(soft)},
		{"name": "RenderingServer: фильтр теней %d -> 5 (ультра)" % soft,
			"on": func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA),
			"off": func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(soft)},
	]
	print("[capture] A/B-замер настроек (кадр заморожен: пауза + time_scale=0)…")
	paused = true
	Engine.time_scale = 0.0
	await _frames(8)
	var noise := 0.0
	for test: Dictionary in tests:
		var before := _small(await _grab())
		(test.on as Callable).call()
		await _frames(5)
		var after := _small(await _grab())
		var info := _render_info()
		(test.off as Callable).call()
		await _frames(5)
		var diff := _diff(before, after)
		if report.probe.is_empty():
			noise = diff.mean
		var verdict := "нет эффекта" if diff.mean <= noise + 0.02 and diff.changed_share <= 0.001 else "действует"
		if report.probe.is_empty(): verdict = "шум"
		report.probe.append({"test": test.name, "mean_abs_diff": diff.mean, "max_diff": diff.peak,
			"changed_share": diff.changed_share, "verdict": verdict,
			"draw_calls_total": info.draw_calls_total, "primitives_visible": info.primitives_visible,
			"primitives_shadow": info.primitives_shadow})
		print("[probe] %-62s Δсредн=%7.3f Δмакс=%3d изменено=%5.1f%% вызовов=%d примитивов=%d+%d(тени)  → %s" % [
			test.name, diff.mean, diff.peak, diff.changed_share * 100.0, info.draw_calls_total, info.primitives_visible,
			info.primitives_shadow, verdict])
	Engine.time_scale = 1.0
	paused = false
	await _frames(4)


func _label(target: Object) -> String:
	return "Viewport" if target == root else target.get_class()


func _flip(target: Object, property: String) -> Dictionary:
	var old: bool = target.get(property)
	return {"name": "%s.%s %s -> %s" % [_label(target), property, old, not old],
		"on": func() -> void: target.set(property, not old), "off": func() -> void: target.set(property, old)}


func _put(target: Object, property: String, value: Variant) -> Dictionary:
	var old: Variant = target.get(property)
	return {"name": "%s.%s %s -> %s" % [_label(target), property, old, value],
		"on": func() -> void: target.set(property, value), "off": func() -> void: target.set(property, old)}


func _diff(a: PackedByteArray, b: PackedByteArray) -> Dictionary:
	if a.size() != b.size() or a.is_empty():
		return {"mean": -1.0, "peak": -1, "changed_share": -1.0}
	var total := 0
	var peak := 0
	var changed := 0
	for i in range(0, a.size(), 3):
		var d := absi(a[i] - b[i]) + absi(a[i + 1] - b[i + 1]) + absi(a[i + 2] - b[i + 2])
		total += d
		peak = maxi(peak, maxi(absi(a[i] - b[i]), maxi(absi(a[i + 1] - b[i + 1]), absi(a[i + 2] - b[i + 2]))))
		if d > 6: changed += 1
	return {"mean": snappedf(total / float(a.size()), 0.001), "peak": peak, "changed_share": snappedf(changed / float(a.size() / 3), 0.0001)}


# ---------------------------------------------------------------- стенд моделей

# Свет и окружение берутся из district.tscn без запуска игровых скриптов,
# поэтому стенд освещён так же, как матч.
func _district_look() -> Dictionary:
	var state := (load(DISTRICT_SCENE) as PackedScene).get_state()
	var env: Environment = null
	var sun := DirectionalLight3D.new()
	for i in state.get_node_count():
		var node_name := String(state.get_node_name(i))
		if node_name != "Environment" and node_name != "Sun":
			continue
		for j in state.get_node_property_count(i):
			var property := String(state.get_node_property_name(i, j))
			var value: Variant = state.get_node_property_value(i, j)
			if node_name == "Environment" and property == "environment":
				env = value
			elif node_name == "Sun" and property != "script":
				sun.set(property, value)
	return {"env": env, "sun": sun}


func _lineup() -> void:
	print("[capture] стенд моделей…")
	if is_instance_valid(shell):
		shell.queue_free()
		shell = null
		current_scene = null
	await _frames(3)
	var stage := Node3D.new()
	stage.name = "ModelLineup"
	root.add_child(stage)
	var look := _district_look()
	if look.env == null:
		_fail("в district.tscn не найдено окружение (узел Environment)")
	else:
		var world := WorldEnvironment.new()
		world.environment = look.env
		stage.add_child(world)
	stage.add_child(look.sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(160, 160)
	var paving := StandardMaterial3D.new()
	paving.albedo_color = Color("#9d8e80")   # базовый цвет мостовой из moscow_ground.gd
	paving.roughness = 0.89
	floor_mesh.material = paving
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(ground)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.25
	camera.far = 320.0
	stage.add_child(camera)
	camera.current = true

	var base_models = load("res://scripts/base_models.gd")
	var unit_models = load("res://scripts/unit_models.gd")
	var economy = load("res://scripts/base_economy.gd")
	var facing := atan2(VIEW_OFFSET.x, VIEW_OFFSET.z) + 0.6   # три четверти к камере

	var yard_rows := Node3D.new()
	stage.add_child(yard_rows)
	for faction in 2:
		var x := -19.0
		for kind: String in BUILDINGS:
			var size: Vector2i = economy.DATA[kind].size
			var model: Node3D = base_models.building(kind, faction, size)
			model.position = Vector3(x + size.x, 0.0, -7.5 if faction == 0 else 7.5)
			yard_rows.add_child(model)
			report.lineup["building:%s_%d" % [kind, faction]] = _measure(model)
			x += size.x * 2.0 + 2.0
	await _aim(camera, Vector3(0, 0, 0), 36.0)
	await _shot("lineup_buildings", "стенд: здания, дальний ряд — Синдикат (0), ближний — Орден (1); слева направо двор, завод, переработчик, генератор, казармы, турель; камера 36")
	await _aim(camera, Vector3(-9, 0, -7.5), 17.0)
	await _shot("lineup_buildings_f0_close", "стенд: двор, завод, переработчик Синдиката, камера 17 (макс. приближение игры)")
	await _aim(camera, Vector3(-9, 0, 7.5), 17.0)
	await _shot("lineup_buildings_f1_close", "стенд: двор, завод, переработчик Ордена, камера 17")
	yard_rows.queue_free()

	var squad := Node3D.new()
	stage.add_child(squad)
	for faction in 2:
		var kinds: Array = UNITS[faction].duplicate()
		kinds.append("harvester")
		for i in kinds.size():
			var kind: String = kinds[i]
			var model: Node3D = base_models.harvester(faction) if kind == "harvester" else unit_models.make(kind, faction)
			model.position = Vector3((i - 2.5) * 3.2, 0.0, -2.6 if faction == 0 else 2.6)
			model.rotation.y = facing
			squad.add_child(model)
			report.lineup[("harvester_%d" % faction) if kind == "harvester" else "unit:" + kind] = _measure(model)
	await _aim(camera, Vector3.ZERO, 17.0)
	await _shot("lineup_units_close", "стенд: юниты, дальний ряд — Синдикат (самокатчик, дронщик, стример, багги, нейро-танк, харвестер), ближний — Орден (выживальщик, бариста, инженер, БТР, крафт-танк, харвестер); камера 17")
	await _aim(camera, Vector3.ZERO, 32.0)
	await _shot("lineup_units_game_zoom", "те же юниты при стартовом масштабе матча (камера 32)")
	stage.queue_free()
	await _frames(3)


func _aim(camera: Camera3D, target: Vector3, ortho_size: float) -> void:
	camera.size = ortho_size
	camera.look_at_from_position(target + VIEW_OFFSET, target, Vector3.UP)
	await _wait(0.35)


# ---------------------------------------------------------------- числа по моделям в Godot

func _measure_models() -> void:
	var names: Array[String] = []
	for file: String in DirAccess.get_files_at(MODELS_DIR):
		if file.ends_with(".glb"): names.append(file)
	names.sort()
	var totals := {"files": 0, "mesh_instances": 0, "surfaces": 0, "triangles": 0, "vertices": 0}
	for file: String in names:
		var packed := load(MODELS_DIR.path_join(file)) as PackedScene
		if packed == null:
			_fail("не загружается модель: " + file)
			continue
		var model := packed.instantiate() as Node3D
		var info := _measure(model)
		info["root"] = String(model.name)
		model.free()
		report.models[file] = info
		totals.files += 1
		for key: String in ["mesh_instances", "surfaces", "triangles", "vertices"]:
			totals[key] += info[key]
	report["models_total"] = totals
	print("[capture] модели в Godot: файлов %d, MeshInstance3D %d, поверхностей %d, треугольников %d, вершин %d" % [
		totals.files, totals.mesh_instances, totals.surfaces, totals.triangles, totals.vertices])


func _local(node: Node3D, model: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != model:
		if current is Node3D:
			xf = (current as Node3D).transform * xf
		current = current.get_parent()
	return xf


# Границы — в осях модели Godot: Y вверх, нос техники смотрит в +Z.
func _measure(model: Node3D) -> Dictionary:
	var info := {"nodes": 0, "mesh_instances": 0, "surfaces": 0, "triangles": 0, "vertices": 0, "materials": 0,
		"has_uv": false, "has_vertex_color": false, "named_nodes": []}
	var materials := {}
	var bounds := AABB()
	var empty := true
	var pending: Array[Node] = [model]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		info.nodes += 1
		for child in node.get_children():
			pending.append(child)
		if not (node is MeshInstance3D):
			if node != model: info.named_nodes.append(String(node.name))
			continue
		var instance := node as MeshInstance3D
		if instance.mesh == null:
			continue
		info.mesh_instances += 1
		for s in instance.mesh.get_surface_count():
			info.surfaces += 1
			var arrays := instance.mesh.surface_get_arrays(s)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			info.vertices += vertices.size()
			info.triangles += (indices.size() if indices != null and indices.size() > 0 else vertices.size()) / 3
			if arrays[Mesh.ARRAY_TEX_UV] != null: info.has_uv = true
			if arrays[Mesh.ARRAY_COLOR] != null: info.has_vertex_color = true
			var material := instance.get_active_material(s)
			if material != null: materials[material.get_instance_id()] = true
		var box := _local(instance, model) * instance.mesh.get_aabb()
		bounds = box if empty else bounds.merge(box)
		empty = false
	info.materials = materials.size()
	info["aabb_min"] = [snappedf(bounds.position.x, 0.001), snappedf(bounds.position.y, 0.001), snappedf(bounds.position.z, 0.001)]
	info["aabb_max"] = [snappedf(bounds.end.x, 0.001), snappedf(bounds.end.y, 0.001), snappedf(bounds.end.z, 0.001)]
	return info
