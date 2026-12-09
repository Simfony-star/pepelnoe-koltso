extends Control

# Mid-battle animated radio comm banner mounted top-center in SurveyUI.

signal speaking_changed(active: bool)

const CampaignData := preload("res://scripts/campaign_data.gd")
const RadioSfx := preload("res://scripts/radio_sfx.gd")

const INK := Color("#0b1316")
const PAPER := Color("#f6eed9")
const MUTED := Color("#b7c7c2")

var card: Panel
var border_stripe: ColorRect
var portrait_bg: ColorRect
var portrait_rect: TextureRect
var scanline_overlay: Control
var eq_ctrl: Control
var speaker_lbl: Label
var body_lbl: Label
var queue_lbl: Label
var close_btn: Button
var sfx: RadioSfx
var _muted := false

var _queue: Array[Dictionary] = []
var _active := false
var _current: Dictionary = {}
var _full_text := ""
var _shown_chars := 0.0
var _hold_timer := 0.0
var _anim_t := 0.0
var _slide := 0.0
var top_offset: float = 16.0
var _portrait_cache: Dictionary = {}
var _fonts := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_fonts()
	sfx = RadioSfx.new()
	sfx.name = "BattleRadioSfx"
	add_child(sfx)
	_build_ui()
	card.hide()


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


func _build_ui() -> void:
	card = Panel.new()
	card.name = "RadioCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(_on_card_click)
	card.size = Vector2(536, 124)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.088, 0.102, 0.94)
	st.border_width_left = 4
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = Color("#5cb8ff")
	st.set_corner_radius_all(3)
	card.add_theme_stylebox_override("panel", st)
	add_child(card)

	border_stripe = ColorRect.new()
	border_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border_stripe.position = Vector2(0, 0)
	border_stripe.size = Vector2(4, 124)
	border_stripe.color = Color("#5cb8ff")
	card.add_child(border_stripe)

	portrait_bg = ColorRect.new()
	portrait_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_bg.position = Vector2(12, 20)
	portrait_bg.size = Vector2(84, 84)
	portrait_bg.clip_contents = true
	portrait_bg.color = Color("#132024")
	card.add_child(portrait_bg)

	portrait_rect = TextureRect.new()
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_rect.position = Vector2(2, 2)
	portrait_rect.size = Vector2(80, 80)
	portrait_rect.clip_contents = true
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_bg.add_child(portrait_rect)

	scanline_overlay = Control.new()
	scanline_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scanline_overlay.position = Vector2(2, 2)
	scanline_overlay.size = Vector2(80, 80)
	scanline_overlay.draw.connect(_draw_scanlines)
	portrait_bg.add_child(scanline_overlay)

	speaker_lbl = _make_label(Vector2(108, 10), Vector2(310, 22), 16, PAPER, "headline")
	body_lbl = _make_label(Vector2(108, 34), Vector2(414, 84), 13, PAPER, "body")
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	queue_lbl = _make_label(Vector2(424, 12), Vector2(36, 18), 11, MUTED, "mono")
	queue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	queue_lbl.hide()

	eq_ctrl = Control.new()
	eq_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eq_ctrl.position = Vector2(464, 12)
	eq_ctrl.size = Vector2(34, 18)
	eq_ctrl.draw.connect(_draw_eq)
	card.add_child(eq_ctrl)

	close_btn = Button.new()
	close_btn.name = "CloseRadio"
	close_btn.text = "×"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.position = Vector2(506, 8)
	close_btn.size = Vector2(22, 22)
	close_btn.add_theme_font_override("font", _fonts["headline"])
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.add_theme_color_override("font_color", MUTED)
	var b_st := StyleBoxFlat.new()
	b_st.bg_color = Color(0.12, 0.18, 0.21, 0.85)
	b_st.set_corner_radius_all(2)
	close_btn.add_theme_stylebox_override("normal", b_st)
	close_btn.pressed.connect(dismiss)
	card.add_child(close_btn)


func _make_label(pos: Vector2, sz: Vector2, pts: int, col: Color, face: String) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	l.size = sz
	l.add_theme_font_override("font", _fonts[face])
	l.add_theme_font_size_override("font_size", pts)
	l.add_theme_color_override("font_color", col)
	card.add_child(l)
	return l


func set_muted(is_muted: bool) -> void:
	_muted = is_muted
	if is_instance_valid(sfx):
		sfx.set_muted(is_muted)


func enqueue(speaker_id: String, text: String, duration: float = 5.4, mood: String = "normal", extra: Dictionary = {}) -> void:
	if text.strip_edges().is_empty():
		return
	var eff_dur := duration
	if eff_dur <= 0.0 or is_equal_approx(eff_dur, 5.4):
		eff_dur = clampf(2.4 + float(text.length()) * 0.042, 3.6, 7.8)
	var entry := {"speaker": speaker_id, "text": text, "duration": eff_dur, "mood": mood}
	for k: String in ["speaker_override", "silhouette", "portrait_override"]:
		if extra.has(k):
			entry[k] = extra[k]
	_queue.append(entry)
	if not _active:
		_pop_next()
	elif is_instance_valid(queue_lbl):
		queue_lbl.text = "+%d" % _queue.size()
		queue_lbl.visible = not _queue.is_empty()


func enqueue_batch(lines: Array) -> void:
	for item: Variant in lines:
		if item is Dictionary:
			var d: Dictionary = item
			enqueue(str(d.get("speaker", "max")), str(d.get("text", "")), float(d.get("duration", 5.4)), str(d.get("mood", "normal")), d)


func dismiss() -> void:
	if not _active:
		return
	_active = false
	card.hide()
	if is_instance_valid(sfx):
		sfx.play_close()
	if not _queue.is_empty():
		_pop_next()
	else:
		speaking_changed.emit(false)


func _pop_next() -> void:
	if _queue.is_empty():
		_active = false
		card.hide()
		speaking_changed.emit(false)
		return
	var was_active := _active
	_current = _queue.pop_front()
	var sp_id := str(_current.get("speaker", "max"))
	var ch := CampaignData.get_character(sp_id)
	var accent: Color = ch.get("color", Color("#5cb8ff"))
	var mood := str(_current.get("mood", "normal"))
	if mood == "alarm":
		accent = Color("#ff6f52")
	elif mood == "mosadmin":
		accent = Color("#a8f26b")

	var st := card.get_theme_stylebox("panel") as StyleBoxFlat
	if st != null:
		st.border_color = accent
	border_stripe.color = accent
	portrait_bg.color = accent.darkened(0.65)
	speaker_lbl.text = str(_current.get("speaker_override", ch.get("name", "Штаб")))
	speaker_lbl.add_theme_color_override("font_color", accent)

	var is_anon := bool(_current.get("silhouette", false))
	if is_anon:
		portrait_rect.texture = null
		portrait_rect.visible = false
	else:
		var p_path := str(_current.get("portrait_override", ch.get("portrait", "")))
		if p_path.is_empty():
			p_path = str(ch.get("portrait", ""))
		portrait_rect.texture = _get_portrait(p_path)
		portrait_rect.modulate = Color.WHITE
		portrait_rect.visible = true

	var use_mono := (sp_id in ["lena", "mosadmin"]) or is_anon
	body_lbl.add_theme_font_override("font", _fonts["mono"] if use_mono else _fonts["body"])
	_full_text = str(_current.get("text", ""))
	_shown_chars = 0.0
	body_lbl.text = ""
	_hold_timer = float(_current.get("duration", 5.4))
	_slide = 0.0
	_active = true
	if is_instance_valid(queue_lbl):
		queue_lbl.text = "+%d" % _queue.size()
		queue_lbl.visible = not _queue.is_empty()
	card.show()
	_layout_card()
	if not was_active:
		speaking_changed.emit(true)
	if is_instance_valid(sfx):
		sfx.play_open()


func _get_portrait(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path]
	var tex := load(path) as Texture2D
	_portrait_cache[path] = tex
	return tex


func _layout_card() -> void:
	if not is_instance_valid(card):
		return
	var vw := size.x if size.x > 10.0 else 1280.0
	var left_safe := 382.0
	var right_safe := vw - 280.0
	var avail_w := right_safe - left_safe
	var cw := 536.0
	var cx := 382.0
	var target_y := top_offset
	if avail_w >= 348.0:
		cw = clampf(avail_w, 348.0, 536.0)
		cx = left_safe + (avail_w - cw) * 0.5
	else:
		cw = clampf(vw - 312.0, 348.0, 500.0)
		cx = maxf(24.0, (vw - 276.0 - cw) * 0.5)
		target_y = maxf(top_offset, 148.0)
	var body_w := maxf(210.0, cw - 120.0)
	var text_h := 78.0
	if is_instance_valid(body_lbl) and not _full_text.is_empty():
		var fnt: Font = body_lbl.get_theme_font("font")
		if fnt != null:
			var sz := fnt.get_multiline_string_size(_full_text, HORIZONTAL_ALIGNMENT_LEFT, body_w, 13)
			text_h = sz.y + 8.0
	var ch_h := clampf(maxf(118.0, 44.0 + text_h), 118.0, 186.0)
	card.size = Vector2(cw, ch_h)
	if is_instance_valid(border_stripe):
		border_stripe.size.y = ch_h
	if is_instance_valid(speaker_lbl):
		speaker_lbl.size.x = maxf(140.0, cw - 236.0)
	if is_instance_valid(body_lbl):
		body_lbl.size = Vector2(body_w, ch_h - 42.0)
	if is_instance_valid(queue_lbl):
		queue_lbl.position.x = cw - 110.0
	if is_instance_valid(eq_ctrl):
		eq_ctrl.position.x = cw - 72.0
	if is_instance_valid(close_btn):
		close_btn.position.x = cw - 30.0
	var y := lerpf(-(ch_h + 14.0), target_y, 1.0 - pow(1.0 - _slide, 3.0))
	card.position = Vector2(cx, y)


func _on_card_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if int(_shown_chars) < _full_text.length():
			_shown_chars = float(_full_text.length())
			body_lbl.text = _full_text
		else:
			dismiss()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_anim_t += delta
	if not _active:
		return
	_slide = minf(1.0, _slide + delta * 6.5)
	_layout_card()
	var total := _full_text.length()
	if int(_shown_chars) < total:
		var prev := int(_shown_chars)
		_shown_chars = minf(float(total), _shown_chars + delta * 54.0)
		var cur := int(_shown_chars)
		if cur != prev:
			body_lbl.text = _full_text.substr(0, cur)
			if cur % 3 == 0 and is_instance_valid(sfx):
				var sp_cur := str(_current.get("speaker", "max"))
				var ch := CampaignData.get_character(sp_cur)
				sfx.play_tick(float(ch.get("pitch", 1.0)))
		portrait_rect.position = Vector2(2.0, 2.0 + sin(_anim_t * 20.0) * 1.8)
	else:
		portrait_rect.position = Vector2(2.0, 2.0)
		_hold_timer -= delta
		if _hold_timer <= 0.0:
			_active = false
			card.hide()
			if is_instance_valid(sfx):
				sfx.play_close()
			if not _queue.is_empty():
				_pop_next()
			else:
				speaking_changed.emit(false)
	if is_instance_valid(eq_ctrl):
		eq_ctrl.queue_redraw()
	if is_instance_valid(scanline_overlay):
		scanline_overlay.queue_redraw()


func _draw_scanlines() -> void:
	if not is_instance_valid(scanline_overlay):
		return
	var w := scanline_overlay.size.x
	var h := scanline_overlay.size.y
	if bool(_current.get("silhouette", false)):
		scanline_overlay.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.03, 0.06, 0.05, 0.96), true)
		var typing := int(_shown_chars) < _full_text.length()
		var pts := PackedVector2Array()
		for i in range(21):
			var t := float(i) / 20.0
			var amp := (18.0 if typing else 4.0) * sin(t * PI)
			var wy := h * 0.5 + sin(_anim_t * 18.0 + t * 14.0) * amp
			pts.append(Vector2(4.0 + t * (w - 8.0), wy))
		scanline_overlay.draw_polyline(pts, Color("#58ffa8"), 2.0, true)
		scanline_overlay.draw_circle(Vector2(10.0, 10.0), 3.2, Color(1.0, 0.22, 0.30, 0.5 + 0.5 * absf(sin(_anim_t * 5.0))))
	var y := fmod(_anim_t * 28.0, 8.0)
	while y < h:
		scanline_overlay.draw_line(Vector2(0, y), Vector2(w, y), Color(0.0, 0.0, 0.0, 0.14), 1.0)
		y += 4.0


func _draw_eq() -> void:
	if not is_instance_valid(eq_ctrl):
		return
	var accent := border_stripe.color
	var typing := int(_shown_chars) < _full_text.length()
	for i in 6:
		var phase := _anim_t * (14.0 if typing else 4.5) + float(i) * 1.15
		var amp := (0.35 + 0.65 * absf(sin(phase))) if typing else (0.18 + 0.16 * absf(sin(phase)))
		var bh := maxf(2.0, amp * 15.0)
		var bx := float(i) * 5.2
		eq_ctrl.draw_rect(Rect2(bx, 16.0 - bh, 3.2, bh), accent)


func _exit_tree() -> void:
	if _active:
		_active = false
		speaking_changed.emit(false)
