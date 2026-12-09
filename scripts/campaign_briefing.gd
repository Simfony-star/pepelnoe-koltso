extends Control

# Animated Advance Wars CO briefing & epilogue comic-theatre screen
# with 4-layer classic game horizontal camera parallax (zero mouse wobble),
# weather/biome FX, foreground depth silhouettes, and live voice waves.

signal finished(launch_battle: bool, mission_id: String)
signal cancelled()

const CampaignData := preload("res://scripts/campaign_data.gd")
const RadioSfx := preload("res://scripts/radio_sfx.gd")
const ART_SHADER := preload("res://scripts/briefing_art.gdshader")

const PAPER := Color("#f6eed9")
const MUTED := Color("#b7c7c2")

var bg_video_player: VideoStreamPlayer
var bg_prev_rect: TextureRect
var bg_prev_mat: ShaderMaterial
var bg_rect: TextureRect
var bg_mat: ShaderMaterial
var _vid_http: HTTPRequest
var _cur_bg_stem := ""
var _vid_active := false
var _vid_req_stem := ""
var _vid_req_tmp := ""
var _vid_req_dst := ""
var _web_vid_base := ""
var _vid_logged_stem := ""
var _vid_old_cache_purged := false
var _vid_play_elapsed := 0.0
var _vid_health_checked := false
var _vid_bound := false
var _vid_prefetch_http: HTTPRequest
var _vid_prefetch_queue: Array[String] = []
var _vid_prefetch_stem := ""
var _vid_prefetch_dst := ""
var mid_fx_layer: Control
var fg_sil_layer: Control
var fg_fx_layer: Control
var content: Control
var mission_lbl: Label
var mode_lbl: Label
var dots_ctrl: Control
var back_btn: Button
var skip_btn: Button

var portrait_card: Panel
var portrait_stripe: ColorRect
var portrait_rect: TextureRect
var portrait_anon_ctrl: Control
var portrait_wave: Control
var other_portrait_card: Panel
var other_portrait_stripe: ColorRect
var other_portrait_rect: TextureRect
var other_portrait_anon_ctrl: Control
var _anon_speaker := false
var _other_anon_speaker := false
var _other_portrait_base_pos := Vector2(1036.0, 466.0)
var _other_accent := Color("#5cb8ff")
var dialog_panel: Panel
var speaker_lbl: Label
var channel_lbl: Label
var text_lbl: Label
var step_lbl: Label
var prev_btn: Button
var log_btn: Button
var auto_btn: Button
var next_btn: Button
var choice_btn_a: Button
var choice_btn_b: Button
var log_overlay: Panel
var log_scroll: ScrollContainer
var log_vbox: VBoxContainer
var sfx: RadioSfx

var _mission_id := ""
var _mode := "briefing"
var _launch_after := false
var _frames: Array = []
var _frame_idx := 0
var _beat_idx := 0
var _choice_replies: Dictionary = {}
var _active_choices: Array = []
var _current_choice_key := ""
var _auto_mode := false
var _auto_wait := 0.0
var _history_entries: Array[Dictionary] = []
var _frame_time := 0.0
var _shown_chars := 0.0
var _full_text := ""
var _flash := 0.0
var _shake := 0.0
var _pop := 0.0
var _fade := 1.0
var _cur_bg_path := ""
var _anim_t := 0.0
var _pan_start := Vector2.ZERO
var _pan_end := Vector2.ZERO
var _pan_dir_x := 1.0
var _parallax_offset := Vector2.ZERO
var _mouse_norm := Vector2.ZERO
var _mouse_smooth := Vector2.ZERO
var _fx_mode := "dusk"
var _water_shimmer := 0.3
var _speedlines := 0.0
var _action_hold := false
var _lightning := 0.0
var _lightning_cd := 3.4
var _accent := Color("#5cb8ff")
var _dialog_base_pos := Vector2(36.0, 486.0)
var _portrait_base_pos := Vector2(48.0, 466.0)
var _slide_in_dir := -1.0
var _mid_particles: Array[Dictionary] = []
var _fg_particles: Array[Dictionary] = []
var _tex_cache: Dictionary = {}
var _fonts := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit_content)
	_build_fonts()
	sfx = RadioSfx.new()
	sfx.name = "BriefingSfx"
	add_child(sfx)
	_setup_particles()
	_build_ui()
	hide()


func _build_fonts() -> void:
	for family in ["headline", "body", "mono"]:
		var f := SystemFont.new()
		match family:
			"headline":
				f.font_names = PackedStringArray(["Bahnschrift", "Arial", "DejaVu Sans"])
				f.font_weight = 700
			"body":
				f.font_names = PackedStringArray(["Segoe UI", "Helvetica Neue", "DejaVu Sans"])
			"mono":
				f.font_names = PackedStringArray(["Consolas", "Menlo", "DejaVu Sans Mono"])
		_fonts[family] = f


func _setup_particles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261127
	_mid_particles.clear()
	for i in 42:
		_mid_particles.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"vx": rng.randf_range(-0.025, 0.055),
			"vy": rng.randf_range(0.015, 0.085),
			"r": rng.randf_range(1.3, 3.2),
			"a": rng.randf_range(0.20, 0.55),
			"phase": rng.randf() * TAU,
			"len": rng.randf_range(16.0, 34.0)
		})
	_fg_particles.clear()
	for i in 16:
		_fg_particles.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"vx": rng.randf_range(-0.035, 0.075),
			"vy": rng.randf_range(0.020, 0.095),
			"r": rng.randf_range(4.2, 9.5),
			"a": rng.randf_range(0.10, 0.24),
			"phase": rng.randf() * TAU,
			"len": rng.randf_range(28.0, 56.0)
		})


func _build_ui() -> void:
	bg_video_player = VideoStreamPlayer.new()
	bg_video_player.name = "BriefingVideoPlayer"
	bg_video_player.position = Vector2.ZERO
	bg_video_player.size = Vector2(2, 2)
	bg_video_player.expand = true
	bg_video_player.loop = true
	bg_video_player.volume_db = -80.0
	bg_video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_video_player.visible = true
	add_child(bg_video_player)

	_vid_http = HTTPRequest.new()
	_vid_http.name = "BriefingVideoHttp"
	_vid_http.accept_gzip = false
	_vid_http.request_completed.connect(_on_vid_http_completed)
	add_child(_vid_http)

	_vid_prefetch_http = HTTPRequest.new()
	_vid_prefetch_http.name = "BriefingVideoPrefetchHttp"
	_vid_prefetch_http.accept_gzip = false
	_vid_prefetch_http.request_completed.connect(_on_vid_prefetch_completed)
	add_child(_vid_prefetch_http)

	bg_prev_rect = TextureRect.new()
	bg_prev_rect.name = "BriefingPrevBackdrop"
	bg_prev_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_prev_rect.stretch_mode = TextureRect.STRETCH_SCALE
	bg_prev_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg_prev_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_prev_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_prev_mat = ShaderMaterial.new()
	bg_prev_mat.shader = ART_SHADER
	bg_prev_rect.material = bg_prev_mat
	bg_prev_rect.hide()
	add_child(bg_prev_rect)

	bg_rect = TextureRect.new()
	bg_rect.name = "BriefingBackdrop"
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = ART_SHADER
	bg_rect.material = bg_mat
	add_child(bg_rect)

	# Plane 1 (1.8x): Midground atmospheric weather & anime speedlines
	mid_fx_layer = Control.new()
	mid_fx_layer.name = "MidFxLayer"
	mid_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid_fx_layer.draw.connect(_draw_mid_fx)
	add_child(mid_fx_layer)

	# Plane 2 (3.0x): Out-of-focus foreground cables, beams & framing silhouettes
	fg_sil_layer = Control.new()
	fg_sil_layer.name = "FgSilhouetteLayer"
	fg_sil_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fg_sil_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fg_sil_layer.draw.connect(_draw_fg_silhouettes)
	add_child(fg_sil_layer)

	# Plane 3 (4.2x): Close foreground bokeh / rain / ember particles
	fg_fx_layer = Control.new()
	fg_fx_layer.name = "FgFxLayer"
	fg_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fg_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fg_fx_layer.draw.connect(_draw_fg_fx)
	add_child(fg_fx_layer)

	content = Control.new()
	content.name = "BriefingLayout"
	content.size = Vector2(1280, 720)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)

	# Top cinema bar
	var top_bar := Panel.new()
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1280, 64)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_st := StyleBoxFlat.new()
	t_st.bg_color = Color(0.04, 0.07, 0.095, 0.86)
	t_st.border_width_bottom = 2
	t_st.border_color = Color("#2d4754")
	top_bar.add_theme_stylebox_override("panel", t_st)
	content.add_child(top_bar)

	mode_lbl = _make_label(top_bar, "БРИФИНГ ОПЕРАЦИИ", Vector2(36, 8), Vector2(360, 18), 11, Color("#5cb8ff"), "mono")
	mission_lbl = _make_label(top_bar, "Z1 · Дедлайн на Патриках", Vector2(36, 26), Vector2(640, 30), 22, PAPER, "headline")

	dots_ctrl = Control.new()
	dots_ctrl.position = Vector2(700, 22)
	dots_ctrl.size = Vector2(220, 20)
	dots_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	dots_ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	dots_ctrl.draw.connect(_draw_dots)
	dots_ctrl.gui_input.connect(_on_dots_click)
	top_bar.add_child(dots_ctrl)

	back_btn = _make_btn(top_bar, "BackToMap", "К миссиям", Vector2(954, 14), Vector2(142, 36), Color("#f06b52"), _cancel_now)
	skip_btn = _make_btn(top_bar, "SkipBriefing", "Пропустить", Vector2(1110, 14), Vector2(138, 36), Color("#6f858d"), _finish_now)

	# Bottom CO dialogue bar + portrait card (kept completely stationary for reading)
	dialog_panel = Panel.new()
	dialog_panel.position = _dialog_base_pos
	dialog_panel.size = Vector2(1208, 198)
	dialog_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	dialog_panel.gui_input.connect(_on_dialog_click)
	var d_st := StyleBoxFlat.new()
	d_st.bg_color = Color(0.055, 0.092, 0.114, 0.94)
	d_st.border_width_left = 4
	d_st.border_width_top = 1
	d_st.border_width_right = 1
	d_st.border_width_bottom = 1
	d_st.border_color = Color("#5cb8ff")
	dialog_panel.add_theme_stylebox_override("panel", d_st)
	content.add_child(dialog_panel)

	portrait_card = Panel.new()
	portrait_card.position = _portrait_base_pos
	portrait_card.size = Vector2(196, 196)
	portrait_card.clip_contents = true
	portrait_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_st := StyleBoxFlat.new()
	p_st.bg_color = Color("#0c161d")
	p_st.set_border_width_all(3)
	p_st.border_color = Color("#5cb8ff")
	portrait_card.add_theme_stylebox_override("panel", p_st)
	content.add_child(portrait_card)

	portrait_stripe = ColorRect.new()
	portrait_stripe.position = Vector2(0, 0)
	portrait_stripe.size = Vector2(196, 5)
	portrait_stripe.color = Color("#5cb8ff")
	portrait_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_card.add_child(portrait_stripe)

	portrait_rect = TextureRect.new()
	portrait_rect.position = Vector2(4, 5)
	portrait_rect.size = Vector2(188, 187)
	portrait_rect.clip_contents = true
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_card.add_child(portrait_rect)

	portrait_anon_ctrl = Control.new()
	portrait_anon_ctrl.position = Vector2(4, 5)
	portrait_anon_ctrl.size = Vector2(188, 169)
	portrait_anon_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_anon_ctrl.draw.connect(_draw_anon_portrait)
	portrait_anon_ctrl.hide()
	portrait_card.add_child(portrait_anon_ctrl)

	portrait_wave = Control.new()
	portrait_wave.name = "PortraitWave"
	portrait_wave.position = Vector2(4, 174)
	portrait_wave.size = Vector2(188, 18)
	portrait_wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_wave.draw.connect(_draw_portrait_wave)
	portrait_card.add_child(portrait_wave)

	other_portrait_card = Panel.new()
	other_portrait_card.position = _other_portrait_base_pos
	other_portrait_card.size = Vector2(196, 196)
	other_portrait_card.clip_contents = true
	other_portrait_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	other_portrait_card.modulate = Color(0.58, 0.63, 0.70, 0.85)
	other_portrait_card.scale = Vector2(0.92, 0.92)
	var op_st := StyleBoxFlat.new()
	op_st.bg_color = Color("#0c161d")
	op_st.set_border_width_all(2)
	op_st.border_color = Color("#5cb8ff")
	other_portrait_card.add_theme_stylebox_override("panel", op_st)
	other_portrait_card.hide()
	content.add_child(other_portrait_card)

	other_portrait_stripe = ColorRect.new()
	other_portrait_stripe.position = Vector2(0, 0)
	other_portrait_stripe.size = Vector2(196, 4)
	other_portrait_stripe.color = Color("#5cb8ff")
	other_portrait_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	other_portrait_card.add_child(other_portrait_stripe)

	other_portrait_rect = TextureRect.new()
	other_portrait_rect.position = Vector2(4, 4)
	other_portrait_rect.size = Vector2(188, 188)
	other_portrait_rect.clip_contents = true
	other_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	other_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	other_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	other_portrait_card.add_child(other_portrait_rect)

	other_portrait_anon_ctrl = Control.new()
	other_portrait_anon_ctrl.position = Vector2(4, 4)
	other_portrait_anon_ctrl.size = Vector2(188, 188)
	other_portrait_anon_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	other_portrait_anon_ctrl.draw.connect(_draw_other_anon_portrait)
	other_portrait_anon_ctrl.hide()
	other_portrait_card.add_child(other_portrait_anon_ctrl)

	# Keep main portrait and dialog panel layered cleanly over background
	content.move_child(other_portrait_card, content.get_child_count() - 2)
	content.move_child(portrait_card, content.get_child_count() - 1)

	speaker_lbl = _make_label(dialog_panel, "", Vector2(232, 16), Vector2(476, 30), 22, Color("#5cb8ff"), "headline")
	channel_lbl = _make_label(dialog_panel, "", Vector2(716, 20), Vector2(260, 22), 11, MUTED, "mono")
	channel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text_lbl = _make_label(dialog_panel, "", Vector2(232, 52), Vector2(744, 88), 18, PAPER, "body")
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	prev_btn = _make_btn(dialog_panel, "PrevBeat", "‹ Назад", Vector2(232, 148), Vector2(104, 36), Color("#6f858d"), _step_back)
	prev_btn.add_theme_font_size_override("font_size", 14)
	log_btn = _make_btn(dialog_panel, "LogBtn", "Лог", Vector2(344, 148), Vector2(72, 36), Color("#6f858d"), _toggle_log)
	log_btn.add_theme_font_size_override("font_size", 14)
	auto_btn = _make_btn(dialog_panel, "AutoBtn", "Авто", Vector2(424, 148), Vector2(80, 36), Color("#6f858d"), _toggle_auto)
	auto_btn.add_theme_font_size_override("font_size", 14)
	step_lbl = _make_label(dialog_panel, "1 / 1", Vector2(514, 156), Vector2(110, 22), 12, MUTED, "mono")
	next_btn = _make_btn(dialog_panel, "NextFrame", "Далее ›", Vector2(796, 144), Vector2(180, 42), Color("#5cb8ff"), _advance_or_complete)

	choice_btn_a = _make_btn(dialog_panel, "ChoiceA", "", Vector2(232, 142), Vector2(364, 44), Color("#5cb8ff"), func() -> void: _pick_choice(0))
	choice_btn_a.add_theme_font_size_override("font_size", 13)
	choice_btn_a.hide()
	choice_btn_b = _make_btn(dialog_panel, "ChoiceB", "", Vector2(612, 142), Vector2(364, 44), Color("#ff9852"), func() -> void: _pick_choice(1))
	choice_btn_b.add_theme_font_size_override("font_size", 13)
	choice_btn_b.hide()

	log_overlay = Panel.new()
	log_overlay.name = "BriefingLogOverlay"
	log_overlay.position = Vector2(190, 84)
	log_overlay.size = Vector2(900, 392)
	log_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var lo_st := StyleBoxFlat.new()
	lo_st.bg_color = Color(0.035, 0.06, 0.08, 0.96)
	lo_st.set_border_width_all(2)
	lo_st.border_color = Color("#5cb8ff")
	lo_st.set_corner_radius_all(4)
	log_overlay.add_theme_stylebox_override("panel", lo_st)
	log_overlay.hide()
	content.add_child(log_overlay)

	_make_label(log_overlay, "ЖУРНАЛ ПЕРЕГОВОРОВ", Vector2(24, 14), Vector2(420, 26), 17, PAPER, "headline")
	var close_log_btn := _make_btn(log_overlay, "CloseLog", "Закрыть ×", Vector2(752, 10), Vector2(130, 32), Color("#f06b52"), _toggle_log)
	close_log_btn.add_theme_font_size_override("font_size", 13)

	log_scroll = ScrollContainer.new()
	log_scroll.position = Vector2(24, 52)
	log_scroll.size = Vector2(852, 324)
	log_overlay.add_child(log_scroll)

	log_vbox = VBoxContainer.new()
	log_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_vbox.add_theme_constant_override("separation", 10)
	log_scroll.add_child(log_vbox)

	_fit_content()


func set_muted(is_muted: bool) -> void:
	if is_instance_valid(sfx):
		sfx.set_muted(is_muted)


func start_sequence(mission_id: String, mode: String = "briefing", launch_after: bool = false) -> void:
	var m := CampaignData.get_mission(mission_id)
	if m.is_empty():
		cancelled.emit()
		return
	_mission_id = mission_id
	_mode = mode
	_launch_after = launch_after
	_frames = m.get(mode, [])
	if _frames.is_empty():
		if mode == "briefing":
			_finish_now()
			return
		var cast_arr: Array = m.get("cast", ["max"])
		var sp := str(cast_arr[0]) if not cast_arr.is_empty() else "max"
		_frames = [{
			"bg": str(m.get("art", "res://assets/menu_kremlin.jpg")),
			"speaker": sp,
			"mood": "normal" if mode == "epilogue_win" else "alarm",
			"pan_from": Vector2(-0.02, 0.0),
			"pan_to": Vector2(0.02, -0.01),
			"zoom_from": 1.06,
			"zoom_to": 1.08,
			"text": "Задача района выполнена! Двигаемся дальше по линии метро." if mode == "epilogue_win" else "Операция сорвана. Перегруппируем силы и попробуем снова."
		}]
	_frame_idx = 0
	_beat_idx = 0
	_choice_replies.clear()
	_active_choices = []
	_current_choice_key = ""
	_auto_wait = 0.0
	_history_entries.clear()
	if is_instance_valid(log_overlay):
		log_overlay.hide()
	if is_instance_valid(other_portrait_card):
		other_portrait_card.hide()
	_cur_bg_path = ""
	_stop_bg_video()
	_fade = 1.0
	_parallax_offset = Vector2.ZERO
	_mouse_smooth = Vector2.ZERO
	_lightning = 0.0
	if is_instance_valid(bg_rect):
		bg_rect.modulate.a = 1.0
	if is_instance_valid(bg_prev_rect):
		bg_prev_rect.hide()
	var mode_title := "БРИФИНГ ОПЕРАЦИИ" if mode == "briefing" else ("ИТОГ · ПОБЕДА" if mode == "epilogue_win" else "ИТОГ · ПОРАЖЕНИЕ")
	mode_lbl.text = "%s  ·  %s" % [mode_title, str(m.location).to_upper()]
	mission_lbl.text = "%s · %s" % [str(m.code), str(m.title)]
	show()
	_load_frame(0)
	_queue_mission_video_prefetch()


func _resolve_fx_mode(fr: Dictionary, mission_id: String) -> String:
	var explicit := str(fr.get("fx", ""))
	if not explicit.is_empty():
		return explicit
	if mission_id in ["z5", "m5", "f7"]:
		return "storm"
	if mission_id in ["z2", "m2", "z6", "m6"]:
		return "metro"
	if mission_id == "z3":
		return "cyber"
	if mission_id in ["z4", "m3"]:
		return "sparks"
	return "dusk"


func _get_frame_beats(idx: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if idx < 0 or idx >= _frames.size():
		return out
	var fr: Dictionary = _frames[idx]
	var head := fr.duplicate()
	head["_choice_key"] = "%d:0" % idx
	out.append(head)
	if fr.has("choices"):
		var k0 := "%d:0" % idx
		if _choice_replies.has(k0):
			var ci0 := int(_choice_replies[k0])
			var ch0: Array = fr.get("choices", [])
			if ci0 >= 0 and ci0 < ch0.size():
				for r_item: Variant in (ch0[ci0] as Dictionary).get("reply", []):
					if r_item is Dictionary:
						out.append((r_item as Dictionary).duplicate())
	var sub_beats: Array = fr.get("beats", [])
	for si in sub_beats.size():
		if not (sub_beats[si] is Dictionary):
			continue
		var sb: Dictionary = (sub_beats[si] as Dictionary).duplicate()
		var sk := "%d:%d" % [idx, si + 1]
		sb["_choice_key"] = sk
		out.append(sb)
		if sb.has("choices") and _choice_replies.has(sk):
			var cis := int(_choice_replies[sk])
			var chs: Array = sb.get("choices", [])
			if cis >= 0 and cis < chs.size():
				for r_item: Variant in (chs[cis] as Dictionary).get("reply", []):
					if r_item is Dictionary:
						out.append((r_item as Dictionary).duplicate())
	return out


func _get_timeline_info() -> Dictionary:
	var total := 0
	var cur_pos := 0
	var prev_distinct: Dictionary = {}
	var cur_beat: Dictionary = {}
	var cur_beats := _get_frame_beats(_frame_idx)
	if _beat_idx >= 0 and _beat_idx < cur_beats.size():
		cur_beat = cur_beats[_beat_idx]
	var cur_sig := "%s|%s" % [str(cur_beat.get("speaker", "max")), str(cur_beat.get("speaker_override", ""))]
	for fi in _frames.size():
		var fb := _get_frame_beats(fi)
		for bi in fb.size():
			total += 1
			if fi == _frame_idx and bi == _beat_idx:
				cur_pos = total
			elif fi < _frame_idx or (fi == _frame_idx and bi < _beat_idx):
				var b: Dictionary = fb[bi]
				var sig := "%s|%s" % [str(b.get("speaker", "max")), str(b.get("speaker_override", ""))]
				if sig != cur_sig:
					prev_distinct = b
	return {"total": maxi(1, total), "pos": maxi(1, cur_pos), "prev_distinct": prev_distinct}


func _resolve_channel_tag(sp_id: String, sp_fac: int, mood: String, is_anon: bool) -> String:
	if sp_id == "lena":
		return "ЧАТ · СЕТЬ-04"
	if sp_id == "mosadmin" or is_anon or mood == "mosadmin":
		return "ПЕРЕХВАТ РКН"
	if mood == "alarm":
		return "ТРЕВОГА · ЭФИР"
	if sp_id == "rila":
		return "КАНАЛ КОНТРОЛЯ"
	if sp_fac == 0:
		return "КАНАЛ СИНДИКАТА"
	if sp_fac == 1:
		return "СВЯЗЬ ОРДЕНА"
	return "ПРЯМОЙ ЭФИР"


func _record_history(speaker_name: String, text: String, accent: Color, channel_tag: String) -> void:
	if text.strip_edges().is_empty():
		return
	if not _history_entries.is_empty():
		var last := _history_entries[_history_entries.size() - 1]
		if str(last.get("speaker", "")) == speaker_name and str(last.get("text", "")) == text:
			return
	_history_entries.append({
		"speaker": speaker_name,
		"text": text,
		"color": accent,
		"channel": channel_tag
	})


func _rebuild_log_ui() -> void:
	if not is_instance_valid(log_vbox):
		return
	for c in log_vbox.get_children():
		c.queue_free()
	for entry: Dictionary in _history_entries:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		var hdr := Label.new()
		hdr.text = "%s  ·  %s" % [str(entry.get("speaker", "")), str(entry.get("channel", ""))]
		hdr.add_theme_font_override("font", _fonts["headline"])
		hdr.add_theme_font_size_override("font_size", 14)
		hdr.add_theme_color_override("font_color", entry.get("color", PAPER))
		box.add_child(hdr)
		var msg := Label.new()
		msg.text = str(entry.get("text", ""))
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.add_theme_font_override("font", _fonts["body"])
		msg.add_theme_font_size_override("font_size", 15)
		msg.add_theme_color_override("font_color", PAPER)
		box.add_child(msg)
		log_vbox.add_child(box)


func _update_action_controls(is_last_overall: bool) -> void:
	var has_pending_choice := not _active_choices.is_empty() and not _choice_replies.has(_current_choice_key)
	if is_instance_valid(choice_btn_a) and is_instance_valid(choice_btn_b):
		if has_pending_choice and int(_shown_chars) >= _full_text.length():
			choice_btn_a.text = "1. " + str((_active_choices[0] as Dictionary).get("label", ""))
			choice_btn_a.show()
			if _active_choices.size() > 1:
				choice_btn_b.text = "2. " + str((_active_choices[1] as Dictionary).get("label", ""))
				choice_btn_b.show()
			else:
				choice_btn_b.hide()
		else:
			choice_btn_a.hide()
			choice_btn_b.hide()
	if is_instance_valid(next_btn):
		next_btn.visible = not (has_pending_choice and int(_shown_chars) >= _full_text.length())
		next_btn.text = ("В БОЙ! ›" if _launch_after else "НА СХЕМУ МЕТРО ›") if is_last_overall else "Далее ›"
	if is_instance_valid(prev_btn):
		prev_btn.disabled = (_frame_idx <= 0 and _beat_idx <= 0)
		prev_btn.visible = not (has_pending_choice and int(_shown_chars) >= _full_text.length())
	if is_instance_valid(log_btn):
		log_btn.visible = not (has_pending_choice and int(_shown_chars) >= _full_text.length())
	if is_instance_valid(auto_btn):
		auto_btn.visible = not (has_pending_choice and int(_shown_chars) >= _full_text.length())
		var ast := auto_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if ast != null:
			ast.border_color = Color("#58ffa8") if _auto_mode else Color("#6f858d")
		auto_btn.add_theme_color_override("font_color", Color("#58ffa8") if _auto_mode else PAPER)
	if is_instance_valid(step_lbl):
		step_lbl.visible = not (has_pending_choice and int(_shown_chars) >= _full_text.length())


func _load_frame(idx: int, beat_idx: int = 0, instant_text: bool = false) -> void:
	_frame_idx = idx
	_beat_idx = beat_idx
	_frame_time = 0.0
	_shown_chars = 0.0
	_flash = 1.0 if beat_idx == 0 else 0.0
	_pop = 0.0
	_auto_wait = 0.0
	var fr: Dictionary = _frames[idx]
	var beats := _get_frame_beats(idx)
	if _beat_idx < 0 or _beat_idx >= beats.size():
		_beat_idx = 0
	var bt: Dictionary = beats[_beat_idx] if not beats.is_empty() else fr

	var bg_path := str(fr.get("bg", ""))
	var bg_tex := _get_tex(bg_path)
	var bg_changed := bg_path != _cur_bg_path
	if bg_tex != null:
		if bg_changed and not _cur_bg_path.is_empty() and is_instance_valid(bg_prev_rect):
			var prev_static := _get_tex(_cur_bg_path)
			bg_prev_rect.texture = prev_static if prev_static != null else bg_rect.texture
			for p_name: String in ["tex_size", "view_size", "pan", "zoom", "tint_mode", "parallax_shift", "depth_strength", "anim_time", "water_shimmer", "glow_pulse", "chroma"]:
				var pv: Variant = bg_mat.get_shader_parameter(p_name)
				if pv != null:
					bg_prev_mat.set_shader_parameter(p_name, pv)
			if bg_prev_rect.texture != null:
				bg_prev_mat.set_shader_parameter("tex_size", bg_prev_rect.texture.get_size())
			bg_prev_mat.set_shader_parameter("flash", 0.0)
			bg_prev_rect.show()
			_fade = 0.0
			bg_rect.modulate.a = 0.0
		elif bg_changed:
			_fade = 1.0
			bg_rect.modulate.a = 1.0
			if is_instance_valid(bg_prev_rect):
				bg_prev_rect.hide()
		if bg_changed or not _vid_active:
			bg_rect.texture = bg_tex
			bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			bg_mat.set_shader_parameter("tex_size", bg_tex.get_size())
		_cur_bg_path = bg_path
		if bg_changed:
			_start_bg_video_for(bg_path)

	if bg_changed or _beat_idx == 0:
		var pan_a: Vector2 = fr.get("pan_from", Vector2(-0.02, 0.0))
		var pan_b: Vector2 = fr.get("pan_to", Vector2(0.02, 0.0))
		var dx := pan_b.x - pan_a.x
		if absf(dx) < 0.005:
			_pan_dir_x = 1.0 if (idx % 2 == 0) else -1.0
		else:
			_pan_dir_x = 1.0 if dx >= 0.0 else -1.0
		_pan_start = Vector2(-_pan_dir_x * 0.015, clampf(pan_a.y * 0.30, -0.007, 0.007))
		_pan_end = Vector2(_pan_dir_x * 0.015, clampf(pan_b.y * 0.30, -0.007, 0.007))
		_parallax_offset = Vector2.ZERO

	var sp_id := str(bt.get("speaker", fr.get("speaker", "max")))
	var ch := CampaignData.get_character(sp_id)
	var accent: Color = ch.get("color", Color("#5cb8ff"))
	var mood := str(bt.get("mood", fr.get("mood", "normal")))
	if mood == "mosadmin":
		accent = Color("#a8f26b")
	_accent = accent
	if mood == "alarm":
		bg_mat.set_shader_parameter("tint_mode", 1.0)
	elif mood == "mosadmin":
		bg_mat.set_shader_parameter("tint_mode", 2.0)
	else:
		bg_mat.set_shader_parameter("tint_mode", 0.0)
	_shake = float(bt.get("shake", fr.get("shake", 0.0)))

	_fx_mode = _resolve_fx_mode(fr, _mission_id)
	var wet_bg := (
		_fx_mode in ["metro", "storm", "emp"]
		or bg_path.find("patriki") >= 0
		or bg_path.find("sprint") >= 0
		or bg_path.find("clash") >= 0
		or bg_path.find("couriers") >= 0
		or bg_path.find("arbat") >= 0
		or bg_path.find("balcony") >= 0
		or bg_path.find("vdnh") >= 0
		or bg_path.find("dawn") >= 0
	)
	_water_shimmer = 0.80 if wet_bg else 0.25
	_action_hold = bool(bt.get("action", fr.get("action", false))) or mood == "alarm" or _shake > 0.1
	_speedlines = 0.85 if _action_hold else 0.0
	_lightning = 0.35 if _fx_mode == "storm" else 0.0

	var m := CampaignData.get_mission(_mission_id)
	var player_fac := int(m.get("faction", 0))
	var sp_fac := int(ch.get("faction", 0))
	var on_right := sp_fac != player_fac or mood == "mosadmin"

	# Place active portrait on speaker side, opposite portrait on rival side; keep central text box stationary
	if on_right:
		_portrait_base_pos = Vector2(1036.0, 466.0)
		_other_portrait_base_pos = Vector2(48.0, 466.0)
		_slide_in_dir = 1.0
	else:
		_portrait_base_pos = Vector2(48.0, 466.0)
		_other_portrait_base_pos = Vector2(1036.0, 466.0)
		_slide_in_dir = -1.0
	portrait_card.position = _portrait_base_pos

	var p_st := portrait_card.get_theme_stylebox("panel") as StyleBoxFlat
	if p_st != null:
		p_st.border_color = accent
	portrait_stripe.color = accent
	_anon_speaker = bool(bt.get("silhouette", fr.get("silhouette", false)))
	if _anon_speaker:
		portrait_rect.texture = null
		portrait_rect.visible = false
		if is_instance_valid(portrait_anon_ctrl):
			portrait_anon_ctrl.visible = true
			portrait_anon_ctrl.queue_redraw()
	else:
		var p_path := str(bt.get("portrait_override", ch.get("portrait", "")))
		if p_path.is_empty():
			p_path = str(ch.get("portrait", ""))
		portrait_rect.texture = _get_tex(p_path)
		portrait_rect.modulate = Color.WHITE
		portrait_rect.visible = true
		if is_instance_valid(portrait_anon_ctrl):
			portrait_anon_ctrl.visible = false

	var timeline := _get_timeline_info()
	var prev_d: Dictionary = timeline.get("prev_distinct", {})
	if is_instance_valid(other_portrait_card):
		if prev_d.is_empty():
			other_portrait_card.hide()
		else:
			var osp_id := str(prev_d.get("speaker", "max"))
			var och := CampaignData.get_character(osp_id)
			var o_accent: Color = och.get("color", Color("#5cb8ff"))
			if str(prev_d.get("mood", "normal")) == "mosadmin":
				o_accent = Color("#a8f26b")
			_other_accent = o_accent
			var op_st := other_portrait_card.get_theme_stylebox("panel") as StyleBoxFlat
			if op_st != null:
				op_st.border_color = o_accent
			other_portrait_stripe.color = o_accent
			_other_anon_speaker = bool(prev_d.get("silhouette", false))
			if _other_anon_speaker:
				other_portrait_rect.texture = null
				other_portrait_rect.visible = false
				other_portrait_anon_ctrl.visible = true
				other_portrait_anon_ctrl.queue_redraw()
			else:
				var op_path := str(prev_d.get("portrait_override", och.get("portrait", "")))
				if op_path.is_empty():
					op_path = str(och.get("portrait", ""))
				other_portrait_rect.texture = _get_tex(op_path)
				other_portrait_rect.visible = true
				other_portrait_anon_ctrl.visible = false
			other_portrait_card.position = _other_portrait_base_pos
			other_portrait_card.show()

	var d_st := dialog_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if d_st != null:
		d_st.border_color = accent
	var display_speaker := str(bt.get("speaker_override", ch.get("name", "")))
	var channel_tag := _resolve_channel_tag(sp_id, sp_fac, mood, _anon_speaker)
	speaker_lbl.text = display_speaker
	speaker_lbl.add_theme_color_override("font_color", accent)
	if is_instance_valid(channel_lbl):
		channel_lbl.text = channel_tag
		channel_lbl.add_theme_color_override("font_color", accent.lightened(0.22))

	var use_mono := (sp_id in ["lena", "mosadmin"]) or _anon_speaker
	text_lbl.add_theme_font_override("font", _fonts["mono"] if use_mono else _fonts["body"])
	_full_text = str(bt.get("text", ""))
	if instant_text:
		_shown_chars = float(_full_text.length())
		text_lbl.text = _full_text
	else:
		text_lbl.text = ""

	_active_choices = bt.get("choices", []) if bt.has("choices") else []
	_current_choice_key = str(bt.get("_choice_key", "%d:%d" % [idx, _beat_idx]))
	_record_history(display_speaker, _full_text, accent, channel_tag)
	if is_instance_valid(log_overlay) and log_overlay.visible:
		_rebuild_log_ui()

	var is_last_overall := idx >= _frames.size() - 1 and _beat_idx >= beats.size() - 1 and not (not _active_choices.is_empty() and not _choice_replies.has(_current_choice_key))
	if is_instance_valid(step_lbl):
		step_lbl.text = "%d / %d" % [int(timeline.get("pos", 1)), int(timeline.get("total", 1))]
	_update_action_controls(is_last_overall)
	var nb_st := next_btn.get_theme_stylebox("normal") as StyleBoxFlat
	if nb_st != null:
		nb_st.border_color = accent
	if is_instance_valid(dots_ctrl):
		dots_ctrl.queue_redraw()
	if is_instance_valid(sfx):
		sfx.play_open()


func _pick_choice(ci: int) -> void:
	if _active_choices.is_empty() or ci < 0 or ci >= _active_choices.size():
		return
	var chosen: Dictionary = _active_choices[ci]
	var m := CampaignData.get_mission(_mission_id)
	var player_sp := "igor" if int(m.get("faction", 0)) == 1 else "max"
	var ch := CampaignData.get_character(player_sp)
	_record_history(str(ch.get("name", "Выбор")) + " [Выбор]", str(chosen.get("label", "")), ch.get("color", PAPER), "ОТВЕТ")
	_choice_replies[_current_choice_key] = ci
	_load_frame(_frame_idx, _beat_idx + 1, false)


func _step_back() -> void:
	if _beat_idx > 0:
		_load_frame(_frame_idx, _beat_idx - 1, true)
	elif _frame_idx > 0:
		var prev_beats := _get_frame_beats(_frame_idx - 1)
		_load_frame(_frame_idx - 1, maxi(0, prev_beats.size() - 1), true)


func _toggle_log() -> void:
	if not is_instance_valid(log_overlay):
		return
	log_overlay.visible = not log_overlay.visible
	if log_overlay.visible:
		_rebuild_log_ui()


func _toggle_auto() -> void:
	_auto_mode = not _auto_mode
	_auto_wait = 0.0
	var beats := _get_frame_beats(_frame_idx)
	var is_last_overall := _frame_idx >= _frames.size() - 1 and _beat_idx >= beats.size() - 1
	_update_action_controls(is_last_overall)


func _advance_or_complete() -> void:
	if is_instance_valid(log_overlay) and log_overlay.visible:
		log_overlay.hide()
		return
	if int(_shown_chars) < _full_text.length():
		_shown_chars = float(_full_text.length())
		text_lbl.text = _full_text
		var beats_now := _get_frame_beats(_frame_idx)
		var is_last_now := _frame_idx >= _frames.size() - 1 and _beat_idx >= beats_now.size() - 1
		_update_action_controls(is_last_now)
		return
	if not _active_choices.is_empty() and not _choice_replies.has(_current_choice_key):
		return
	var beats := _get_frame_beats(_frame_idx)
	if _beat_idx + 1 < beats.size():
		_load_frame(_frame_idx, _beat_idx + 1, false)
	elif _frame_idx + 1 < _frames.size():
		_load_frame(_frame_idx + 1, 0, false)
	else:
		_finish_now()


func _finish_now() -> void:
	_stop_bg_video()
	_stop_vid_prefetch()
	if is_instance_valid(sfx):
		sfx.play_close()
	hide()
	finished.emit(_launch_after, _mission_id)


func _cancel_now() -> void:
	_stop_bg_video()
	_stop_vid_prefetch()
	if is_instance_valid(sfx):
		sfx.play_close()
	hide()
	cancelled.emit()


func _stop_vid_prefetch() -> void:
	if is_instance_valid(_vid_prefetch_http):
		_vid_prefetch_http.cancel_request()
	_vid_prefetch_queue.clear()
	_vid_prefetch_stem = ""
	_vid_prefetch_dst = ""


func _stop_bg_video() -> void:
	_vid_active = false
	_cur_bg_stem = ""
	_vid_logged_stem = ""
	_vid_play_elapsed = 0.0
	_vid_health_checked = false
	_vid_bound = false
	if is_instance_valid(_vid_http):
		_vid_http.cancel_request()
	_vid_req_stem = ""
	if not _vid_req_tmp.is_empty() and FileAccess.file_exists(_vid_req_tmp):
		DirAccess.remove_absolute(_vid_req_tmp)
	_vid_req_tmp = ""
	_vid_req_dst = ""
	if is_instance_valid(bg_video_player):
		bg_video_player.stop()
		bg_video_player.stream = null


func _is_valid_ogg_bytes(body: PackedByteArray) -> bool:
	return (
		body.size() > 10000
		and body[0] == 0x4F and body[1] == 0x67 and body[2] == 0x67 and body[3] == 0x53
	)


func _has_valid_cached_ogv(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var fa := FileAccess.open(path, FileAccess.READ)
	var fsz := fa.get_length() if fa != null else 0
	var hdr := fa.get_buffer(4) if fa != null and fsz > 10000 else PackedByteArray()
	if fa != null:
		fa.close()
	if fsz > 10000 and hdr.size() == 4 and hdr[0] == 0x4F and hdr[1] == 0x67 and hdr[2] == 0x67 and hdr[3] == 0x53:
		return true
	DirAccess.remove_absolute(path)
	return false


func _save_ogv_cache(dst: String, body: PackedByteArray) -> bool:
	var fa := FileAccess.open(dst, FileAccess.WRITE)
	if fa == null:
		push_error("BRIEFING_VID_WRITE_FAIL: dst=%s err=%d" % [dst, FileAccess.get_open_error()])
		return false
	fa.store_buffer(body)
	fa.flush()
	fa.close()
	return true


const WEB_VID_CACHE_VER := 6
const WEB_VID_CACHE_DIR := "user://briefing_videos_v6"
const WEB_VID_OLD_CACHE_DIRS := ["user://briefing_videos", "user://briefing_videos_v2", "user://briefing_videos_v3", "user://briefing_videos_v4", "user://briefing_videos_v5"]


func _ensure_web_vid_base() -> void:
	if not _vid_old_cache_purged:
		_vid_old_cache_purged = true
		for old_dir: String in WEB_VID_OLD_CACHE_DIRS:
			var old_da := DirAccess.open(old_dir)
			if old_da != null:
				old_da.list_dir_begin()
				var old_fn := old_da.get_next()
				while not old_fn.is_empty():
					if not old_da.current_is_dir():
						DirAccess.remove_absolute(old_dir + "/" + old_fn)
					old_fn = old_da.get_next()
				old_da.list_dir_end()
				DirAccess.remove_absolute(old_dir)
	DirAccess.make_dir_recursive_absolute(WEB_VID_CACHE_DIR)
	if _web_vid_base.is_empty():
		var raw_url: Variant = JavaScriptBridge.eval("new URL('videos/', window.location.href).href")
		var js_url := str(raw_url) if raw_url != null else ""
		_web_vid_base = js_url if js_url.begins_with("http") else "videos/"


func _play_ogv_file(path: String) -> void:
	if not is_instance_valid(bg_video_player):
		return
	var vs := VideoStreamTheora.new()
	vs.file = path
	bg_video_player.stream = vs
	bg_video_player.loop = true
	bg_video_player.volume_db = -80.0
	_vid_play_elapsed = 0.0
	_vid_health_checked = false
	_vid_bound = false
	bg_video_player.play()
	_vid_active = true


func _start_bg_video_for(bg_path: String) -> void:
	_stop_bg_video()
	var stem := bg_path.get_file().get_basename()
	_cur_bg_stem = stem
	if DisplayServer.get_name() == "headless" or stem.is_empty() or not is_instance_valid(bg_video_player):
		return
	var res_ogv := "res://assets/campaign/briefing_videos/%s.ogv" % stem
	if ResourceLoader.exists(res_ogv):
		var vs := load(res_ogv) as VideoStream
		if vs != null:
			bg_video_player.stream = vs
			bg_video_player.loop = true
			bg_video_player.volume_db = -80.0
			_vid_play_elapsed = 0.0
			_vid_health_checked = false
			_vid_bound = false
			bg_video_player.play()
			_vid_active = true
			return
	if OS.has_feature("web") and is_instance_valid(_vid_http):
		_ensure_web_vid_base()
		var cache_path := "%s/%s.ogv" % [WEB_VID_CACHE_DIR, stem]
		if _has_valid_cached_ogv(cache_path):
			_play_ogv_file(cache_path)
			return
		if stem == _vid_prefetch_stem:
			return
		_vid_req_stem = stem
		_vid_req_tmp = ""
		_vid_req_dst = cache_path
		_vid_http.download_file = ""
		var req_err := _vid_http.request("%s%s.ogv?v=%d" % [_web_vid_base, stem, WEB_VID_CACHE_VER])
		if req_err != OK:
			_vid_req_stem = ""
			_vid_req_dst = ""


func _queue_mission_video_prefetch() -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_feature("web") or not is_instance_valid(_vid_prefetch_http):
		return
	_stop_vid_prefetch()
	_ensure_web_vid_base()
	var seen := {}
	for i in range(1, _frames.size()):
		var fr: Dictionary = _frames[i]
		var stem := str(fr.get("bg", "")).get_file().get_basename()
		if stem.is_empty() or seen.has(stem):
			continue
		seen[stem] = true
		var cache_path := "%s/%s.ogv" % [WEB_VID_CACHE_DIR, stem]
		if not _has_valid_cached_ogv(cache_path) and stem != _cur_bg_stem:
			_vid_prefetch_queue.append(stem)
	_pump_vid_prefetch()


func _pump_vid_prefetch() -> void:
	if not visible or not is_instance_valid(_vid_prefetch_http) or not _vid_prefetch_stem.is_empty():
		return
	while not _vid_prefetch_queue.is_empty():
		var stem: String = _vid_prefetch_queue.pop_front()
		if stem == _vid_req_stem:
			continue
		var cache_path := "%s/%s.ogv" % [WEB_VID_CACHE_DIR, stem]
		if _has_valid_cached_ogv(cache_path):
			continue
		_vid_prefetch_stem = stem
		_vid_prefetch_dst = cache_path
		_vid_prefetch_http.download_file = ""
		var req_err := _vid_prefetch_http.request("%s%s.ogv?v=%d" % [_web_vid_base, stem, WEB_VID_CACHE_VER])
		if req_err != OK:
			_vid_prefetch_stem = ""
			_vid_prefetch_dst = ""
			continue
		return


func _on_vid_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var stem := _vid_req_stem
	var dst := _vid_req_dst
	_vid_req_stem = ""
	_vid_req_tmp = ""
	_vid_req_dst = ""
	if not (result == HTTPRequest.RESULT_SUCCESS and response_code == 200 and _is_valid_ogg_bytes(body)):
		if visible and _cur_bg_stem == stem:
			push_error("BRIEFING_VID_HTTP_FAIL: stem=%s res=%d code=%d bytes=%d h0=%d h1=%d" % [stem, result, response_code, body.size(), body[0] if body.size() > 0 else -1, body[1] if body.size() > 1 else -1])
		return
	if not _save_ogv_cache(dst, body):
		return
	if visible and _cur_bg_stem == stem:
		_play_ogv_file(dst)


func _on_vid_prefetch_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var stem := _vid_prefetch_stem
	var dst := _vid_prefetch_dst
	_vid_prefetch_stem = ""
	_vid_prefetch_dst = ""
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200 and _is_valid_ogg_bytes(body):
		if _save_ogv_cache(dst, body) and visible and _cur_bg_stem == stem and not _vid_active:
			_play_ogv_file(dst)
	_pump_vid_prefetch()


func _on_dialog_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_or_complete()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		var sz := Vector2(maxf(1.0, size.x), maxf(1.0, size.y))
		var mp: Vector2 = event.position
		_mouse_norm = Vector2(
			clampf((mp.x / sz.x - 0.5) * 2.0, -1.0, 1.0),
			clampf((mp.y / sz.y - 0.5) * 2.0, -1.0, 1.0)
		)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_RIGHT:
			_advance_or_complete()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_LEFT or event.keycode == KEY_BACKSPACE:
			_step_back()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_L:
			_toggle_log()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_1 and is_instance_valid(choice_btn_a) and choice_btn_a.visible:
			_pick_choice(0)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_2 and is_instance_valid(choice_btn_b) and choice_btn_b.visible:
			_pick_choice(1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if is_instance_valid(log_overlay) and log_overlay.visible:
				log_overlay.hide()
			else:
				_cancel_now()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	_frame_time += delta
	_flash = maxf(0.0, _flash - delta * 2.8)
	_shake = maxf(0.0, _shake - delta * 2.4)
	_pop = minf(1.0, _pop + delta * 6.0)
	_speedlines = maxf(0.14 if _action_hold else 0.0, _speedlines - delta * 0.85)
	_mouse_smooth = _mouse_smooth.lerp(_mouse_norm, minf(1.0, delta * 4.5))
	var mouse_pan := Vector2(-_mouse_smooth.x * 0.014, -_mouse_smooth.y * 0.008)

	if _fx_mode == "storm":
		_lightning = maxf(0.0, _lightning - delta * 3.8)
		_lightning_cd -= delta
		if _lightning_cd <= 0.0:
			_lightning = 0.85
			_lightning_cd = 3.1 + fmod(_anim_t * 1.7, 2.3)
	else:
		_lightning = 0.0

	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta * 2.4)
		if is_instance_valid(bg_rect):
			bg_rect.modulate.a = _fade * _fade * (3.0 - 2.0 * _fade)
		if _fade >= 1.0 and is_instance_valid(bg_prev_rect):
			bg_prev_rect.hide()

	var t := clampf(_frame_time / 15.0, 0.0, 1.0)
	var et := t * 0.35 + (t * t * (3.0 - 2.0 * t)) * 0.65
	var cur_pan := _pan_start.lerp(_pan_end, et)
	var cur_zoom := lerpf(1.065, 1.078, et)
	_parallax_offset = (cur_pan - _pan_start) + mouse_pan + Vector2(_pan_dir_x * minf(_frame_time, 18.0) * 0.0014, 0.0)
	var chroma_val := clampf(_shake * 0.45, 0.0, 1.0)

	if is_instance_valid(bg_prev_rect) and bg_prev_rect.visible:
		bg_prev_mat.set_shader_parameter("view_size", size)
		bg_prev_mat.set_shader_parameter("depth_strength", 0.0)
		bg_prev_mat.set_shader_parameter("parallax_shift", Vector2.ZERO)
		bg_prev_mat.set_shader_parameter("anim_time", _anim_t)
		bg_prev_mat.set_shader_parameter("water_shimmer", _water_shimmer)
		bg_prev_mat.set_shader_parameter("glow_pulse", 0.80)
		bg_prev_mat.set_shader_parameter("chroma", chroma_val)

	if _vid_active and is_instance_valid(bg_video_player):
		_vid_play_elapsed += delta
		var cur_pos := bg_video_player.stream_position
		if bg_video_player.is_playing() and cur_pos >= (0.04 if _vid_bound else 0.06):
			var vt := bg_video_player.get_video_texture()
			if vt != null and vt.get_size().x > 16.0:
				if not _vid_bound:
					_vid_bound = true
					if _fade >= 0.99 and bg_rect.texture != null and is_instance_valid(bg_prev_rect):
						bg_prev_rect.texture = bg_rect.texture
						for p_name: String in ["tex_size", "view_size", "pan", "zoom", "tint_mode", "parallax_shift", "depth_strength", "anim_time", "water_shimmer", "glow_pulse", "chroma"]:
							var pv: Variant = bg_mat.get_shader_parameter(p_name)
							if pv != null:
								bg_prev_mat.set_shader_parameter(p_name, pv)
						bg_prev_mat.set_shader_parameter("tex_size", bg_rect.texture.get_size())
						bg_prev_mat.set_shader_parameter("flash", 0.0)
						bg_prev_rect.show()
						_fade = 0.0
						bg_rect.modulate.a = 0.0
				if bg_rect.texture != vt:
					bg_rect.texture = vt
					bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				bg_mat.set_shader_parameter("tex_size", vt.get_size())
				if _vid_logged_stem != _cur_bg_stem:
					_vid_logged_stem = _cur_bg_stem
					print("BRIEFING_VIDEO_PLAYING: %s (%dx%d)" % [_cur_bg_stem, int(vt.get_size().x), int(vt.get_size().y)])
		if not _vid_health_checked and _vid_play_elapsed >= 2.5:
			_vid_health_checked = true
			var playing := bg_video_player.is_playing()
			var pos := bg_video_player.stream_position
			var vt2 := bg_video_player.get_video_texture()
			var vsz := vt2.get_size() if vt2 != null else Vector2.ZERO
			if not playing or pos < 0.05 or vt2 == null or vsz.x <= 16.0:
				push_error("BRIEFING_VID_STUCK: stem=%s playing=%s pos=%.3f sz=%s" % [_cur_bg_stem, playing, pos, vsz])

	if _frame_idx < _frames.size():
		var shake_off := Vector2(sin(_anim_t * 48.0), cos(_anim_t * 53.0)) * (_shake * 0.008)
		bg_mat.set_shader_parameter("view_size", size)
		bg_mat.set_shader_parameter("pan", cur_pan + mouse_pan + shake_off)
		bg_mat.set_shader_parameter("zoom", cur_zoom)
		bg_mat.set_shader_parameter("flash", clampf(_flash + _lightning * 0.18, 0.0, 1.0))
		bg_mat.set_shader_parameter("depth_strength", 0.0)
		bg_mat.set_shader_parameter("parallax_shift", Vector2.ZERO)
		bg_mat.set_shader_parameter("anim_time", _anim_t)
		bg_mat.set_shader_parameter("water_shimmer", _water_shimmer)
		bg_mat.set_shader_parameter("glow_pulse", 0.80)
		bg_mat.set_shader_parameter("chroma", chroma_val)

	var total := _full_text.length()
	if int(_shown_chars) < total:
		var prev := int(_shown_chars)
		_shown_chars = minf(float(total), _shown_chars + delta * 50.0)
		var cur := int(_shown_chars)
		if cur != prev:
			text_lbl.text = _full_text.substr(0, cur)
			if cur >= total:
				var beats_done := _get_frame_beats(_frame_idx)
				var is_last_done := _frame_idx >= _frames.size() - 1 and _beat_idx >= beats_done.size() - 1
				_update_action_controls(is_last_done)
			if cur % 3 == 0 and is_instance_valid(sfx) and _frame_idx < _frames.size():
				var cur_beats := _get_frame_beats(_frame_idx)
				var sp_cur := str(cur_beats[_beat_idx].get("speaker", "max")) if _beat_idx < cur_beats.size() else "max"
				var ch := CampaignData.get_character(sp_cur)
				sfx.play_tick(float(ch.get("pitch", 1.0)))
		var p_shake := Vector2.ZERO
		if _shake > 0.05 or _action_hold:
			p_shake = Vector2(sin(_anim_t * 42.0), cos(_anim_t * 37.0)) * (1.8 if _shake > 0.05 else 0.9)
		portrait_rect.position = Vector2(4.0, 5.0 + sin(_anim_t * 18.0) * 2.2) + p_shake
	else:
		portrait_rect.position = Vector2(4.0, 5.0)
		var waiting_choice := not _active_choices.is_empty() and not _choice_replies.has(_current_choice_key)
		var log_open := is_instance_valid(log_overlay) and log_overlay.visible
		if _auto_mode and not waiting_choice and not log_open:
			_auto_wait += delta
			var auto_limit := clampf(1.4 + float(total) * 0.026, 2.2, 5.0)
			if _auto_wait >= auto_limit:
				_auto_wait = 0.0
				_advance_or_complete()

	var ease_pop := 1.0 - pow(1.0 - _pop, 3.0)
	if is_instance_valid(dialog_panel):
		dialog_panel.position = _dialog_base_pos
	if is_instance_valid(portrait_card):
		portrait_card.scale = Vector2.ONE * lerpf(0.94, 1.0, ease_pop)
		portrait_card.position = _portrait_base_pos + Vector2(
			_slide_in_dir * 38.0 * (1.0 - ease_pop) - _mouse_smooth.x * 5.0,
			sin(_anim_t * 2.1) * 1.8 - _mouse_smooth.y * 2.5
		)
	if is_instance_valid(other_portrait_card) and other_portrait_card.visible:
		other_portrait_card.position = _other_portrait_base_pos + Vector2(
			-_mouse_smooth.x * 3.0,
			sin(_anim_t * 1.7 + 1.1) * 1.2 - _mouse_smooth.y * 1.8
		)
		if _other_anon_speaker and is_instance_valid(other_portrait_anon_ctrl):
			other_portrait_anon_ctrl.queue_redraw()
	if is_instance_valid(mid_fx_layer):
		mid_fx_layer.queue_redraw()
	if is_instance_valid(fg_sil_layer):
		fg_sil_layer.queue_redraw()
	if is_instance_valid(fg_fx_layer):
		fg_fx_layer.queue_redraw()
	if is_instance_valid(portrait_wave):
		portrait_wave.queue_redraw()


func _draw_dots() -> void:
	if not is_instance_valid(dots_ctrl):
		return
	var n := _frames.size()
	if n <= 0:
		return
	var start_x := 210.0 - float(n) * 16.0
	for i in n:
		var cx := start_x + float(i) * 16.0
		var active := i == _frame_idx
		var col := Color("#5cb8ff") if active else Color("#4a5f6b")
		dots_ctrl.draw_circle(Vector2(cx, 10.0), 5.0 if active else 3.5, col)


func _on_dots_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var n := _frames.size()
		if n <= 0:
			return
		var start_x := 210.0 - float(n) * 16.0
		var mx: float = event.position.x
		for i in n:
			var cx := start_x + float(i) * 16.0
			if absf(mx - cx) <= 8.0:
				_load_frame(i, 0, false)
				get_viewport().set_input_as_handled()
				return


func _draw_other_anon_portrait() -> void:
	if not is_instance_valid(other_portrait_anon_ctrl):
		return
	var w := other_portrait_anon_ctrl.size.x
	var h := other_portrait_anon_ctrl.size.y
	other_portrait_anon_ctrl.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.03, 0.06, 0.05, 1.0), true)
	var pts := PackedVector2Array()
	for i in range(25):
		var t := float(i) / 24.0
		var wy := h * 0.5 + sin(_anim_t * 8.0 + t * 14.0) * 6.0 * sin(t * PI)
		pts.append(Vector2(6.0 + t * (w - 12.0), wy))
	other_portrait_anon_ctrl.draw_polyline(pts, Color("#58ffa8"), 2.0, true)


func _draw_fx_particle_set(layer: Control, particles: Array[Dictionary], parallax_mult: float, is_foreground: bool) -> void:
	var shift := _parallax_offset * (size * parallax_mult)
	for p: Dictionary in particles:
		var px_base := float(p.x)
		var py_base := float(p.y)
		var ph := float(p.phase)
		var pulse := 0.55 + 0.45 * sin(_anim_t * 2.4 + ph)
		var a := float(p.a) * pulse

		if _fx_mode == "storm":
			var sx := fposmod(px_base - _anim_t * 0.16 * (1.4 if is_foreground else 1.0) + shift.x / size.x, 1.0) * size.x
			var sy := fposmod(py_base + _anim_t * (0.95 + float(p.vy) * 4.5) + shift.y / size.y, 1.0) * size.y
			var rlen := float(p.len) * (1.45 if is_foreground else 0.9)
			var r_col := Color(0.72, 0.92, 1.0, a * (0.65 if is_foreground else 0.85))
			layer.draw_line(Vector2(sx, sy), Vector2(sx - rlen * 0.24, sy + rlen), r_col, 2.0 if is_foreground else 1.2, true)
		elif _fx_mode == "sparks":
			var ux := fposmod(px_base + _anim_t * (0.04 + float(p.vx)) + sin(_anim_t * 2.0 + ph) * 0.018 + shift.x / size.x, 1.0) * size.x
			var uy := fposmod(py_base - _anim_t * (0.05 + absf(float(p.vy)) * 0.9) + shift.y / size.y, 1.0) * size.y
			var r := float(p.r) * (1.2 if is_foreground else 0.9)
			var s_col := Color(1.0, 0.62, 0.22, minf(0.85, a * 1.35))
			layer.draw_circle(Vector2(ux, uy), r, s_col)
			layer.draw_line(Vector2(ux, uy), Vector2(ux - 5.0, uy + 9.0), Color(1.0, 0.45, 0.14, a * 0.65), 1.4, true)
		elif _fx_mode == "metro":
			var ux := fposmod(px_base + _anim_t * 0.025 + shift.x / size.x, 1.0) * size.x
			var uy := fposmod(py_base + sin(_anim_t * 0.8 + ph) * 0.025 + shift.y / size.y, 1.0) * size.y
			var rad := float(p.r) * (3.6 if is_foreground else 2.2)
			var m_col := Color(0.56, 0.86, 0.92, a * (0.35 if is_foreground else 0.45))
			layer.draw_circle(Vector2(ux, uy), rad, m_col)
		elif _fx_mode == "emp":
			var ux := fposmod(px_base + _anim_t * float(p.vx) * 2.0 + shift.x / size.x, 1.0) * size.x
			var uy := fposmod(py_base - _anim_t * float(p.vy) * 0.8 + shift.y / size.y, 1.0) * size.y
			var rad := float(p.r) * (1.15 if is_foreground else 0.9)
			var e_col := Color(0.32, 0.95, 1.0, minf(0.85, a * 1.4))
			layer.draw_circle(Vector2(ux, uy), rad, e_col)
		elif _fx_mode == "cyber":
			var ux := fposmod(px_base + _anim_t * (0.020 + float(p.vx) * 0.4) + shift.x / size.x, 1.0) * size.x
			var uy := fposmod(py_base - _anim_t * 0.030 + shift.y / size.y, 1.0) * size.y
			var rad := float(p.r) * (1.35 if is_foreground else 0.95)
			layer.draw_circle(Vector2(ux, uy), rad * 2.1, Color(0.35, 0.94, 0.88, a * 0.22))
			layer.draw_circle(Vector2(ux, uy), rad * 0.7, Color(0.45, 0.98, 0.94, minf(0.70, a * 1.1)))
		else:
			var ux := fposmod(px_base + _anim_t * 0.016 + shift.x / size.x, 1.0) * size.x
			var uy := fposmod(py_base - _anim_t * 0.012 + sin(_anim_t + ph) * 0.015 + shift.y / size.y, 1.0) * size.y
			var rad := float(p.r) * (1.8 if is_foreground else 1.1)
			var d_col := Color(1.0, 0.86, 0.68, a * (0.65 if is_foreground else 0.95))
			layer.draw_circle(Vector2(ux, uy), rad, d_col)


func _draw_mid_fx() -> void:
	if not is_instance_valid(mid_fx_layer) or size.x <= 1.0:
		return
	var shift := _parallax_offset * (size * 1.8)
	if _fx_mode == "storm" and _lightning > 0.02:
		mid_fx_layer.draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.55)), Color(0.62, 0.95, 1.0, _lightning * 0.14), true)
	elif _fx_mode == "metro":
		for bi in 4:
			var band_y := size.y * (0.30 + float(bi) * 0.13) + sin(_anim_t * 0.6 + float(bi)) * 14.0 + shift.y
			var band_x := fposmod(_anim_t * (0.04 + float(bi) * 0.015), 1.4) * size.x - size.x * 0.20 + shift.x
			for wi in 3:
				var c_pt := Vector2(band_x + float(wi) * 95.0, band_y + sin(float(wi) + float(bi)) * 10.0)
				mid_fx_layer.draw_circle(c_pt, 110.0, Color(0.58, 0.88, 0.94, 0.016))
				mid_fx_layer.draw_circle(c_pt, 64.0, Color(0.58, 0.88, 0.94, 0.022))
	elif _fx_mode == "emp":
		var center := Vector2(size.x * 0.5, size.y * 0.42) + shift
		for ri in 3:
			var prog := fposmod(_frame_time * 0.55 + float(ri) * 0.33, 1.0)
			var rad := 60.0 + prog * size.x * 0.46
			var alpha := (1.0 - prog) * 0.34
			mid_fx_layer.draw_arc(center, rad, 0.0, TAU, 56, Color(0.32, 0.94, 1.0, alpha), 2.4, true)
	elif _fx_mode == "cyber":
		var hub := Vector2(size.x * 0.5, size.y * 0.38) + shift
		for ri in 2:
			var prog := fposmod(_anim_t * 0.32 + float(ri) * 0.5, 1.0)
			mid_fx_layer.draw_arc(hub, 80.0 + prog * size.x * 0.34, 0.0, TAU, 48, Color(0.36, 0.92, 0.86, (1.0 - prog) * 0.16), 1.5, true)

	_draw_fx_particle_set(mid_fx_layer, _mid_particles, 1.8, false)

	if _speedlines > 0.02:
		var center := size * 0.48
		var outer := size.length() * 0.62
		var inner := size.length() * 0.34
		for si in 24:
			var ang := float(si) / 24.0 * TAU + sin(_anim_t * 8.0 + float(si)) * 0.015
			var dir := Vector2(cos(ang), sin(ang))
			var p_in := center + dir * (inner + fmod(float(si) * 29.0 + _anim_t * 140.0, 55.0))
			var p_out := center + dir * outer
			var col := Color(0.95, 0.98, 1.0, _speedlines * 0.18)
			mid_fx_layer.draw_line(p_in, p_out, col, 1.4, true)


func _draw_soft_halo(ctrl: Control, center: Vector2, rad: float, tint: Color, alpha: float) -> void:
	ctrl.draw_circle(center, rad, Color(tint.r, tint.g, tint.b, alpha * 0.45))
	ctrl.draw_circle(center, rad * 0.62, Color(tint.r, tint.g, tint.b, alpha * 0.72))
	ctrl.draw_circle(center, rad * 0.32, Color(tint.r, tint.g, tint.b, alpha))


func _draw_fg_silhouettes() -> void:
	if not is_instance_valid(fg_sil_layer) or size.x <= 1.0:
		return
	var shift := _parallax_offset * (size * 2.8)
	var w := size.x
	var h := size.y
	var is_metro := (_fx_mode == "metro") or (_mission_id in ["z2", "m2", "z6", "m6"])

	if is_metro:
		var m_col := Color(0.56, 0.88, 0.94, 1.0)
		for i in 5:
			var cx := fposmod(0.12 + float(i) * 0.21 + _anim_t * 0.012, 1.2) * w - w * 0.1 + shift.x
			var cy := h * (0.32 + float(i % 3) * 0.16) + sin(_anim_t * 0.55 + float(i)) * 14.0 + shift.y
			_draw_soft_halo(fg_sil_layer, Vector2(cx, cy), 120.0 + float(i % 2) * 35.0, m_col, 0.024)
	elif _fx_mode in ["cyber", "emp"]:
		var c_col := Color(0.35, 0.95, 0.95, 1.0)
		for i in 4:
			var cx := w * (0.14 + float(i) * 0.24) + sin(_anim_t * 0.42 + float(i) * 1.4) * 28.0 + shift.x
			var cy := h * (0.24 + float(i % 2) * 0.24) + cos(_anim_t * 0.38 + float(i)) * 18.0 + shift.y
			_draw_soft_halo(fg_sil_layer, Vector2(cx, cy), 78.0 + float(i % 2) * 26.0, c_col, 0.026)
	elif _fx_mode == "sparks":
		var s_col := Color(1.0, 0.65, 0.25, 1.0)
		for i in 4:
			var cx := w * (0.16 + float(i) * 0.22) + sin(_anim_t * 0.52 + float(i)) * 22.0 + shift.x
			var cy := h * (0.28 + float((i + 1) % 2) * 0.20) + cos(_anim_t * 0.45 + float(i)) * 16.0 + shift.y
			_draw_soft_halo(fg_sil_layer, Vector2(cx, cy), 86.0 + float(i % 2) * 24.0, s_col, 0.024)
	elif _fx_mode == "storm":
		var r_col := Color(0.65, 0.88, 1.0, 1.0)
		for i in 4:
			var cx := w * (0.14 + float(i) * 0.24) + sin(_anim_t * 0.48 + float(i)) * 24.0 + shift.x
			var cy := h * (0.22 + float(i % 2) * 0.20) + shift.y
			_draw_soft_halo(fg_sil_layer, Vector2(cx, cy), 105.0 + float(i % 2) * 30.0, r_col, 0.020)
	else:
		var d_col := Color(1.0, 0.84, 0.60, 1.0)
		for i in 4:
			var cx := w * (0.15 + float(i) * 0.23) + sin(_anim_t * 0.36 + float(i) * 1.3) * 20.0 + shift.x
			var cy := h * (0.22 + float(i % 2) * 0.22) + cos(_anim_t * 0.32 + float(i)) * 14.0 + shift.y
			_draw_soft_halo(fg_sil_layer, Vector2(cx, cy), 82.0 + float(i % 2) * 22.0, d_col, 0.022)


func _draw_fg_fx() -> void:
	if not is_instance_valid(fg_fx_layer) or size.x <= 1.0:
		return
	_draw_fx_particle_set(fg_fx_layer, _fg_particles, 4.2, true)


func _draw_anon_portrait() -> void:
	if not is_instance_valid(portrait_anon_ctrl):
		return
	var w := portrait_anon_ctrl.size.x
	var h := portrait_anon_ctrl.size.y
	portrait_anon_ctrl.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.03, 0.06, 0.05, 1.0), true)
	# Subtle CRT grid
	for gx in range(20, int(w), 24):
		portrait_anon_ctrl.draw_line(Vector2(gx, 0), Vector2(gx, h), Color(0.16, 0.45, 0.28, 0.22), 1.0)
	for gy in range(20, int(h), 24):
		portrait_anon_ctrl.draw_line(Vector2(0, gy), Vector2(w, gy), Color(0.16, 0.45, 0.28, 0.22), 1.0)
	# Live oscilloscope waveform (zero villain face reveal!)
	var speaking := int(_shown_chars) < _full_text.length()
	var pts := PackedVector2Array()
	var segs := 36
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var env := sin(t * PI)
		var amp := (34.0 if speaking else 8.0) * env
		var wy := h * 0.5 + (sin(_anim_t * 16.0 + t * 18.0) * 0.6 + sin(_anim_t * 29.0 - t * 31.0) * 0.4) * amp
		pts.append(Vector2(6.0 + t * (w - 12.0), wy))
	portrait_anon_ctrl.draw_polyline(pts, Color("#58ffa8"), 2.4, true)
	# Pulsing REC indicator
	var rec_a := 0.45 + 0.55 * absf(sin(_anim_t * 5.0))
	portrait_anon_ctrl.draw_circle(Vector2(18.0, 18.0), 5.0, Color(1.0, 0.22, 0.30, rec_a))
	# Scanlines
	var sy := fmod(_anim_t * 24.0, 6.0)
	while sy < h:
		portrait_anon_ctrl.draw_line(Vector2(0, sy), Vector2(w, sy), Color(0.0, 0.0, 0.0, 0.24), 1.0)
		sy += 4.0


func _draw_portrait_wave() -> void:
	if _anon_speaker and is_instance_valid(portrait_anon_ctrl):
		portrait_anon_ctrl.queue_redraw()
	if not is_instance_valid(portrait_wave):
		return
	var w := portrait_wave.size.x
	var h := portrait_wave.size.y
	portrait_wave.draw_rect(Rect2(Vector2.ZERO, portrait_wave.size), Color(0.03, 0.06, 0.09, 0.72), true)
	var speaking := int(_shown_chars) < _full_text.length()
	var bars := 18
	var step := w / float(bars)
	for i in bars:
		var bar_h := 2.0
		if speaking:
			var wave := 0.5 + 0.5 * sin(_anim_t * 22.0 + float(i) * 0.85) * cos(_anim_t * 13.0 + float(i) * 0.4)
			bar_h = 3.0 + wave * (h - 5.0)
		var bx := float(i) * step + 2.0
		var bw := maxf(2.0, step - 4.0)
		var col := Color(_accent.r, _accent.g, _accent.b, 0.92 if speaking else 0.35)
		portrait_wave.draw_rect(Rect2(Vector2(bx, h - bar_h - 1.0), Vector2(bw, bar_h)), col, true)


func _fit_content() -> void:
	if content == null:
		return
	var zoom := minf(size.x / 1280.0, size.y / 720.0)
	content.scale = Vector2.ONE * zoom
	content.position = (size - Vector2(1280.0, 720.0) * zoom) * 0.5


func _get_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex := load(path) as Texture2D
	_tex_cache[path] = tex
	return tex


func _make_label(parent: Control, txt: String, pos: Vector2, sz: Vector2, pts: int, col: Color, face: String) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	l.size = sz
	l.text = txt
	l.add_theme_font_override("font", _fonts[face])
	l.add_theme_font_size_override("font_size", pts)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _make_btn(parent: Control, name_: String, txt: String, pos: Vector2, sz: Vector2, accent: Color, action: Callable) -> Button:
	var btn := Button.new()
	btn.name = name_
	btn.text = txt
	btn.position = pos
	btn.size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", _fonts["headline"])
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", PAPER)
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = {"normal": Color("#192933"), "hover": Color("#253b47"), "pressed": Color("#324d5c")}[state]
		st.border_width_left = 3
		st.border_color = accent
		btn.add_theme_stylebox_override(state, st)
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn
