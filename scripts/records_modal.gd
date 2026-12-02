extends Control

# Unified Online Global Leaderboard + 12 Achievements modal overlay inside MatchMenu.content (1280x720).

signal closed()

const StatsStore := preload("res://scripts/stats_store.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")
const Achievements := preload("res://scripts/achievements.gd")
const DailyOps := preload("res://scripts/daily_ops.gd")

const PAPER := Color("#f6eed9")
const MUTED := Color("#c6d1cb")
const MINT := Color("#5cb8ff")
const COPPER := Color("#ecad7e")
const GOLD := Color("#ffd166")
const RKN_PINK := Color("#ff3578")
const GREEN := Color("#58e0b0")
const SIDES := ["Синдикат Самоката", "Орден Ипотеки", "Роскомнадзор-тян"]
const SIDE_COLORS := [Color("#5cb8ff"), Color("#ecad7e"), Color("#ff3578")]
const DIFFS := ["Чилл", "Нормис", "Душнила"]

var fonts := {}
var leaderboard_client: Node
var active_section := "leaderboard" # "leaderboard" | "achievements"
var active_board := "survival" # "survival" | "campaign" | "skirmish"
var status_text := ""
var status_color := MUTED
var is_loading := false
var board_data: Dictionary = {}

var _root: Control
var _name_input: LineEdit
var _status_label: Label
var _body_box: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(1280, 720)
	position = Vector2.ZERO
	_init_fonts()
	_rebuild()


func _init_fonts() -> void:
	if not fonts.is_empty():
		return
	for family in ["headline", "body", "mono"]:
		var font := SystemFont.new()
		match family:
			"headline":
				font.font_names = PackedStringArray(["Bahnschrift", "Arial", "DejaVu Sans"])
				font.font_weight = 700
			"body":
				font.font_names = PackedStringArray(["Segoe UI", "Helvetica Neue", "DejaVu Sans"])
			"mono":
				font.font_names = PackedStringArray(["Consolas", "Menlo", "DejaVu Sans Mono"])
		fonts[family] = font


func setup(client: Node, start_section: String = "leaderboard") -> void:
	if leaderboard_client != client:
		if is_instance_valid(leaderboard_client):
			if leaderboard_client.boards_loaded.is_connected(_on_boards_loaded):
				leaderboard_client.boards_loaded.disconnect(_on_boards_loaded)
			if leaderboard_client.score_submitted.is_connected(_on_score_submitted):
				leaderboard_client.score_submitted.disconnect(_on_score_submitted)
			if leaderboard_client.request_failed.is_connected(_on_request_failed):
				leaderboard_client.request_failed.disconnect(_on_request_failed)
		leaderboard_client = client
		if is_instance_valid(leaderboard_client):
			leaderboard_client.boards_loaded.connect(_on_boards_loaded)
			leaderboard_client.score_submitted.connect(_on_score_submitted)
			leaderboard_client.request_failed.connect(_on_request_failed)
			if not leaderboard_client.last_data.is_empty():
				board_data = leaderboard_client.last_data.duplicate(true)
	active_section = start_section
	Achievements.evaluate_all()
	_rebuild()
	if is_instance_valid(leaderboard_client):
		_refresh_online()


func open_modal(start_section: String = "leaderboard") -> void:
	active_section = start_section
	Achievements.evaluate_all()
	visible = true
	_rebuild()
	if is_instance_valid(leaderboard_client):
		_refresh_online()


func close_modal() -> void:
	visible = false
	closed.emit()


func refresh_locale() -> void:
	if visible:
		_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			close_modal()
			get_viewport().set_input_as_handled()


func _refresh_online() -> void:
	if not is_instance_valid(leaderboard_client):
		return
	is_loading = true
	status_text = "Загружаем глобальный рейтинг с amvfeed.com…"
	status_color = MINT
	_update_status()
	var pid := str(StatsStore.load_settings().get("player_id", ""))
	leaderboard_client.fetch_boards(pid)


func _on_boards_loaded(data: Dictionary) -> void:
	is_loading = false
	board_data = data.duplicate(true)
	status_text = "Данные обновлены с amvfeed.com"
	status_color = GREEN
	if visible:
		_rebuild_body()
		_update_status()


func _on_score_submitted(_board: String, rank: int, data: Dictionary) -> void:
	is_loading = false
	board_data = data.duplicate(true)
	if rank > 0:
		status_text = tr("Рекорд отправлен! Ваше место: #%d") % rank
	else:
		status_text = "Рекорд сохранён на сервере"
	status_color = GOLD
	if visible:
		_rebuild_body()
		_update_status()


func _on_request_failed(msg: String) -> void:
	is_loading = false
	status_text = msg
	status_color = COPPER
	if visible:
		_rebuild_body()
		_update_status()


func _update_status() -> void:
	if is_instance_valid(_status_label):
		_status_label.text = status_text
		_status_label.add_theme_color_override("font_color", status_color)


func _save_callsign() -> void:
	if not is_instance_valid(_name_input):
		return
	var cfg := StatsStore.load_settings()
	var clean := StatsStore.sanitize_player_name(_name_input.text, str(cfg.get("locale", "ru")))
	StatsStore.update_settings({"player_name": clean})
	_name_input.text = clean
	status_text = tr("Позывной сохранён: %s") % clean
	status_color = GREEN
	_update_status()
	if is_instance_valid(leaderboard_client):
		var sent: int = leaderboard_client.sync_local_best()
		if sent > 0:
			is_loading = true
			status_text = "Позывной и рекорды синхронизированы с сервером…"
			status_color = MINT
			_update_status()


func _sync_records() -> void:
	if not is_instance_valid(leaderboard_client):
		return
	if is_instance_valid(_name_input):
		var cfg := StatsStore.load_settings()
		var clean := StatsStore.sanitize_player_name(_name_input.text, str(cfg.get("locale", "ru")))
		StatsStore.update_settings({"player_name": clean})
		_name_input.text = clean
	var queued: int = leaderboard_client.sync_local_best()
	if queued == 0:
		status_text = "Пока нет локальных рекордов — сыграйте в Кампанию, Схватку или Выживание"
		status_color = COPPER
		_update_status()
		return
	is_loading = true
	status_text = "Отправляем ваши лучшие рекорды на amvfeed.com…"
	status_color = MINT
	_update_status()


func _label(parent: Control, value: String, at: Vector2, width: float, height: float, pts: int, tint: Color, face: String) -> Label:
	var node := Label.new()
	node.add_theme_font_override("font", fonts[face])
	node.add_theme_font_size_override("font_size", pts)
	node.add_theme_color_override("font_color", tint)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = at
	node.size = Vector2(width, height)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.text = value
	parent.add_child(node)
	return node


func _btn(parent: Control, name_: String, at: Vector2, width: float, height: float, accent: Color, active: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = name_
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		var st := StyleBoxFlat.new()
		var base_bg := Color("#23343b") if active else Color("#182328")
		st.bg_color = {"normal": base_bg, "hover": Color("#2d4048"), "pressed": Color("#3b5058"), "focus": Color.TRANSPARENT}[state]
		st.border_width_left = 3
		st.border_color = accent
		if state == "focus":
			st.set_border_width_all(2)
			st.draw_center = false
		st.set_content_margin_all(0)
		b.add_theme_stylebox_override(state, st)
	b.position = at
	b.size = Vector2(width, height)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

	var dim := Button.new()
	dim.name = "Backdrop"
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	var dst := StyleBoxFlat.new()
	dst.bg_color = Color(0.03, 0.05, 0.07, 0.80)
	for s in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(s, dst)
	dim.pressed.connect(close_modal)
	add_child(dim)

	var card := Panel.new()
	card.name = "RecordsCard"
	card.position = Vector2(76, 36)
	card.size = Vector2(1128, 648)
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color("#0d161af7")
	cst.set_corner_radius_all(4)
	cst.set_border_width_all(1)
	cst.border_width_left = 4
	cst.border_color = COPPER
	cst.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	cst.shadow_size = 14
	card.add_theme_stylebox_override("panel", cst)
	add_child(card)
	_root = card

	# Header
	_label(card, "ПЕПЕЛЬНОЕ КОЛЬЦО   /   ГЛОБАЛЬНЫЙ РЕЙТИНГ И ДОСТИЖЕНИЯ", Vector2(26, 14), 560, 20, 12, COPPER, "mono")
	_label(card, "РЕКОРДЫ И ДОСТИЖЕНИЯ", Vector2(26, 34), 420, 34, 28, PAPER, "headline")

	# Callsign bar (top-right)
	var cfg := StatsStore.load_settings()
	_label(card, "Позывной:", Vector2(490, 28), 88, 36, 13, MUTED, "mono").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_name_input = LineEdit.new()
	_name_input.name = "CallsignInput"
	_name_input.position = Vector2(586, 28)
	_name_input.size = Vector2(216, 36)
	_name_input.max_length = 18
	_name_input.placeholder_text = "Ваш позывной"
	_name_input.text = str(cfg.get("player_name", ""))
	_name_input.add_theme_font_override("font", fonts["body"])
	_name_input.add_theme_font_size_override("font_size", 15)
	_name_input.text_submitted.connect(func(_t: String) -> void: _save_callsign())
	card.add_child(_name_input)

	var save_b := _btn(card, "SaveCallsign", Vector2(810, 28), 116, 36, GREEN, false, _save_callsign)
	_label(save_b, "Сохранить", Vector2(0, 0), 116, 34, 14, PAPER, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var close_b := _btn(card, "CloseRecords", Vector2(986, 28), 116, 36, COPPER, false, close_modal)
	_label(close_b, "Закрыть", Vector2(0, 0), 116, 34, 14, PAPER, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Primary tabs: Leaderboard vs Achievements
	var lb_on := active_section == "leaderboard"
	var lb_tab := _btn(card, "TabLeaderboard", Vector2(26, 80), 248, 38, MINT if lb_on else Color("#4a5c58"), lb_on, func() -> void:
		active_section = "leaderboard"
		_rebuild())
	_label(lb_tab, "ОНЛАЙН-ЛИДЕРБОРД", Vector2(0, 0), 248, 36, 15, PAPER if lb_on else MUTED, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var ach_on := active_section == "achievements"
	var ach_cnt := Achievements.unlocked_count()
	var ach_tab := _btn(card, "TabAchievements", Vector2(284, 80), 248, 38, GOLD if ach_on else Color("#4a5c58"), ach_on, func() -> void:
		active_section = "achievements"
		_rebuild())
	var ach_lbl := _label(ach_tab, tr("ДОСТИЖЕНИЯ (%d / %d)") % [ach_cnt, Achievements.DEFS.size()], Vector2(0, 0), 248, 36, 15, PAPER if ach_on else MUTED, "headline")
	ach_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if lb_on:
		var sync_b := _btn(card, "SyncScores", Vector2(746, 80), 218, 38, GOLD, false, _sync_records)
		_label(sync_b, "Отправить мои рекорды", Vector2(0, 0), 218, 36, 13, PAPER, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ref_b := _btn(card, "RefreshBoards", Vector2(974, 80), 128, 38, MINT, false, _refresh_online)
		_label(ref_b, "Обновить", Vector2(0, 0), 128, 36, 14, PAPER, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var rule := ColorRect.new()
	rule.color = Color("#394b50")
	rule.position = Vector2(26, 128)
	rule.size = Vector2(1076, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rule)

	_body_box = Control.new()
	_body_box.name = "ModalBody"
	_body_box.position = Vector2(26, 138)
	_body_box.size = Vector2(1076, 468)
	_body_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_body_box)

	_status_label = _label(card, status_text, Vector2(26, 612), 1076, 24, 13, status_color, "mono")
	_status_label.clip_text = true

	_rebuild_body()


func _rebuild_body() -> void:
	if not is_instance_valid(_body_box):
		return
	for c in _body_box.get_children():
		_body_box.remove_child(c)
		c.queue_free()
	if active_section == "achievements":
		_build_achievements_grid()
	else:
		_build_leaderboard_view()


func _build_leaderboard_view() -> void:
	var sub_defs := [
		["daily", "Сводка дня"],
		["survival", "Выживание · волны"],
		["campaign", "Кампания · звёзды"],
		["skirmish", "Схватка · скорость"]
	]
	for i in sub_defs.size():
		var bid := str(sub_defs[i][0])
		var on := active_board == bid
		var sb := _btn(_body_box, "SubBoard_%s" % bid, Vector2(i * 164, 0), 156, 34, (GOLD if bid == "daily" else COPPER) if on else Color("#4a5c58"), on, func() -> void:
			active_board = bid
			_rebuild_body())
		_label(sb, str(sub_defs[i][1]), Vector2(0, 0), 156, 32, 13, PAPER if on else MUTED, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Local personal summary right of sub-tabs
	var st := StatsStore.load_stats()
	var prog := CampaignStore.load_progress()
	var my_summary := ""
	if active_board == "daily":
		var dkey := str(board_data.get("daily_date", DailyOps.today_utc_key()))
		var dbest := StatsStore.get_daily_best(DailyOps.today_utc_key())
		var dbtxt := "—" if dbest <= 0 else ("%d:%02d" % [dbest / 60, dbest % 60])
		my_summary = tr("Сводка %s · Ваш рекорд: %s") % [dkey, dbtxt]
	elif active_board == "survival":
		my_summary = tr("Ваш лучший результат: волна %d") % int(st.get("best_survival_wave", 0))
	elif active_board == "campaign":
		my_summary = tr("Ваш прогресс: %d / 39 звёзд · %d / 13 миссий") % [Achievements.total_campaign_stars(prog), CampaignStore.completed_count(prog)]
	else:
		var bt := int(st.get("best_time_s", 0))
		var btxt := "—" if bt <= 0 else ("%d:%02d" % [bt / 60, bt % 60])
		my_summary = tr("Ваша быстрейшая победа: %s") % btxt
	var ranks_dict: Dictionary = board_data.get("ranks", {})
	var my_rank := int(ranks_dict.get(active_board, 0))
	if my_rank > 0:
		my_summary += "   ·   " + (tr("Место в мире: #%d") % my_rank)
	var sum_lbl := _label(_body_box, my_summary, Vector2(660, 2), 416, 30, 12, GOLD if my_rank > 0 else MUTED, "mono")
	sum_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sum_lbl.clip_text = true

	# Table header
	var hdr := ColorRect.new()
	hdr.color = Color("#152228")
	hdr.position = Vector2(0, 44)
	hdr.size = Vector2(1076, 30)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_box.add_child(hdr)
	_label(_body_box, "№", Vector2(14, 44), 56, 30, 12, MUTED, "mono")
	_label(_body_box, "ПОЗЫВНОЙ", Vector2(78, 44), 290, 30, 12, MUTED, "mono")
	_label(_body_box, "ФРАКЦИЯ", Vector2(380, 44), 240, 30, 12, MUTED, "mono")
	var score_hdr := "ВОЛНЫ" if active_board == "survival" else ("ЗВЁЗДЫ / МИССИИ" if active_board == "campaign" else "ВРЕМЯ ПОБЕДЫ")
	_label(_body_box, score_hdr, Vector2(636, 44), 210, 30, 12, MUTED, "mono")
	var det_hdr := "ВРЕМЯ / ФРАГИ" if active_board == "survival" else ("ОБЩЕЕ ВРЕМЯ" if active_board == "campaign" else "СЛОЖНОСТЬ / ФРАГИ")
	_label(_body_box, det_hdr, Vector2(856, 44), 210, 30, 12, MUTED, "mono")

	var rows_v: Variant = board_data.get(active_board, [])
	var rows: Array = rows_v if rows_v is Array else []
	if rows.is_empty():
		var empty_msg := "Загрузка данных с amvfeed.com…" if is_loading else "Пока нет записей — станьте первым в глобальном рейтинге Москвы!"
		var elbl := _label(_body_box, empty_msg, Vector2(0, 130), 1076, 44, 18, MUTED, "headline")
		elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var hint := _label(_body_box, "Сыграйте матч или нажмите «Отправить мои рекорды», чтобы занять 1-е место.", Vector2(0, 174), 1076, 28, 14, MUTED.darkened(0.15), "body")
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return

	var my_pid := str(StatsStore.load_settings().get("player_id", ""))
	var rkn_ok := CampaignStore.is_rkn_unlocked()
	var shown := mini(rows.size(), 12)
	for ri in shown:
		var r: Dictionary = rows[ri]
		var ry := 78.0 + float(ri) * 32.0
		var is_me := str(r.get("player_id", "")) == my_pid and not my_pid.is_empty()
		var bg := ColorRect.new()
		bg.position = Vector2(0, ry)
		bg.size = Vector2(1076, 30)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_me:
			bg.color = Color(0.24, 0.19, 0.10, 0.85)
		else:
			bg.color = Color(0.09, 0.14, 0.17, 0.72) if (ri % 2 == 0) else Color(0.07, 0.11, 0.14, 0.55)
		_body_box.add_child(bg)

		if ri < 3:
			var medal := Control.new()
			medal.position = Vector2(12, ry + 5)
			medal.size = Vector2(20, 20)
			medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mcol := GOLD if ri == 0 else (Color("#d2dce3") if ri == 1 else COPPER)
			medal.draw.connect(func() -> void:
				medal.draw_circle(Vector2(10, 10), 8.0, mcol)
				medal.draw_arc(Vector2(10, 10), 8.0, 0.0, TAU, 16, PAPER, 1.2, true))
			_body_box.add_child(medal)
			_label(_body_box, "#%d" % (ri + 1), Vector2(36, ry), 36, 30, 13, mcol, "mono")
		else:
			_label(_body_box, "#%d" % (ri + 1), Vector2(14, ry), 56, 30, 13, MUTED, "mono")

		var pname := str(r.get("name", "Игрок"))
		if is_me:
			pname += "  (" + tr("Вы") + ")"
		var nl := _label(_body_box, pname, Vector2(78, ry), 290, 30, 15, GOLD if is_me else PAPER, "headline")
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nl.clip_text = true

		var fac := clampi(int(r.get("faction", 0)), 0, 2)
		var fac_hidden := (fac == 2 and not rkn_ok)
		var fl := _label(_body_box, "??? · ЗАСЕКРЕЧЕНО" if fac_hidden else SIDES[fac], Vector2(380, ry), 240, 30, 13, MUTED if fac_hidden else SIDE_COLORS[fac], "body")
		fl.clip_text = true

		var tsec := maxi(0, int(r.get("time_s", 0)))
		var tstr := "%d:%02d" % [tsec / 60, tsec % 60]
		var diff := clampi(int(r.get("difficulty", 1)), 0, 2)
		var kills := maxi(0, int(r.get("kills", 0)))
		var main_val := ""
		var det_val := ""
		if active_board == "survival":
			main_val = tr("Волна %d") % int(r.get("waves", 0))
			det_val = "%s  ·  %d" % [tstr, kills]
		elif active_board == "campaign":
			main_val = tr("%d / 39 зв. · %d / 13") % [int(r.get("stars", 0)), int(r.get("completed", 0))]
			det_val = tstr
		else:
			main_val = tstr
			det_val = "%s  ·  %d" % [tr(DIFFS[diff]), kills]
		_label(_body_box, main_val, Vector2(636, ry), 210, 30, 15, GREEN if (active_board == "skirmish" or active_board == "daily") else GOLD, "headline")
		_label(_body_box, det_val, Vector2(856, ry), 210, 30, 13, MUTED, "mono")


func _build_achievements_grid() -> void:
	var unlocked := Achievements.load_unlocked()
	var rkn_ok := CampaignStore.is_rkn_unlocked()
	for idx in Achievements.DEFS.size():
		var d: Dictionary = Achievements.DEFS[idx]
		var aid := str(d.id)
		var done := unlocked.has(aid)
		var secret_hide := (aid == "protocol_451" and not done and not rkn_ok)
		var col := idx % 2
		var row := idx / 2
		var cx := float(col) * 546.0
		var cy := float(row) * 76.0
		var accent: Color = d.accent if done else Color("#3c4b52")

		var tile := Panel.new()
		tile.position = Vector2(cx, cy)
		tile.size = Vector2(530, 68)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tst := StyleBoxFlat.new()
		tst.bg_color = Color("#142126f2") if done else Color("#0f171bd8")
		tst.set_corner_radius_all(3)
		tst.set_border_width_all(1)
		tst.border_width_left = 4
		tst.border_color = accent
		tile.add_theme_stylebox_override("panel", tst)
		_body_box.add_child(tile)

		var badge := Control.new()
		badge.position = Vector2(14, 14)
		badge.size = Vector2(40, 40)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_kind := str(d.icon)
		badge.draw.connect(func() -> void:
			_draw_achievement_badge(badge, icon_kind, done, accent))
		tile.add_child(badge)

		var tl := _label(tile, "??? · Секретное достижение" if secret_hide else str(d.title), Vector2(64, 8), 356, 24, 16, PAPER if done else MUTED.darkened(0.15), "headline")
		tl.clip_text = true
		var dl := _label(tile, "Пройдите финал сюжетной кампании" if secret_hide else str(d.desc), Vector2(64, 34), 454, 24, 12, MUTED if done else MUTED.darkened(0.32), "body")
		dl.clip_text = true

		var st_lbl := _label(tile, "ОТКРЫТО" if done else "ЗАКРЫТО", Vector2(424, 10), 94, 20, 11, GOLD if done else Color("#5e7076"), "mono")
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _draw_achievement_badge(ctrl: Control, icon_kind: String, done: bool, accent: Color) -> void:
	var c := Vector2(20, 20)
	var fill := Color(accent.r, accent.g, accent.b, 0.24) if done else Color(0.12, 0.16, 0.19, 0.85)
	var stroke := accent if done else Color("#4a5c64")
	var hex := PackedVector2Array()
	for i in 6:
		var ang := -PI * 0.5 + float(i) * (TAU / 6.0)
		hex.append(c + Vector2(cos(ang), sin(ang)) * 18.0)
	ctrl.draw_colored_polygon(hex, fill)
	var ring := PackedVector2Array()
	for p: Vector2 in hex:
		ring.append(p)
	ring.append(hex[0])
	ctrl.draw_polyline(ring, stroke, 1.8, true)
	if not done:
		# Minimal padlock vector
		ctrl.draw_arc(Vector2(20, 16), 4.5, PI, TAU, 10, stroke, 1.8, true)
		ctrl.draw_rect(Rect2(14, 17, 12, 9), stroke, false, 1.8)
		return
	match icon_kind:
		"crown", "stars", "wave_gold":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + float(i) * (TAU / 10.0)
				var r := 10.5 if (i % 2) == 0 else 4.8
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			ctrl.draw_colored_polygon(pts, accent)
		"speed":
			var bolt := PackedVector2Array([Vector2(22, 9), Vector2(14, 21), Vector2(20, 21), Vector2(18, 31), Vector2(26, 19), Vector2(20, 19)])
			ctrl.draw_colored_polygon(bolt, accent)
		_:
			# Crisp vector check inside medallion
			ctrl.draw_polyline(PackedVector2Array([Vector2(12, 20.5), Vector2(17.5, 26.0), Vector2(28, 14.0)]), accent.lightened(0.22), 2.8, true)
