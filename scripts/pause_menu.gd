extends Control

signal resumed()
signal speed_changed(mult: float)
signal graphics_quality_changed(q: int)
signal cel_mode_changed(m: int)
signal music_volume_changed(vol: float)
signal sfx_volume_changed(vol: float)
signal restart_requested()
signal campaign_map_requested()
signal menu_requested()
signal locale_changed(loc: String)
signal fullscreen_toggled()

const PAPER := Color("#f6eed9")
const MUTED := Color("#b8c7c2")
const MINT := Color("#98d5bd")
const COPPER := Color("#f3ad7a")
const GOLD := Color("#ffd166")

var card_panel: Panel
var speed_buttons: Array[Button] = []
var current_speed := 1.0
var gfx_buttons: Array[Button] = []
var current_gfx := 1
var cel_buttons: Array[Button] = []
var current_cel := 2
var music_slider: HSlider
var sfx_slider: HSlider
var music_val_lbl: Label
var sfx_val_lbl: Label
var resume_btn: Button
var restart_btn: Button
var campaign_btn: Button
var menu_btn: Button
var lang_btn: Button
var fs_btn: Button
var current_locale := "ru"
var hint_lbl: Label
var _in_campaign := false
var _fonts := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for k in ["display", "body", "mono"]:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono"] if k == "mono" else ["Bahnschrift", "Segoe UI", "DejaVu Sans"])
		if k == "display": f.font_weight = 700
		_fonts[k] = f

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.06, 0.08, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	card_panel = Panel.new()
	card_panel.custom_minimum_size = Vector2(432, 424)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#131d21fa")
	style.border_width_left = 4
	style.border_color = COPPER
	card_panel.add_theme_stylebox_override("panel", style)
	center.add_child(card_panel)

	_label(card_panel, "ПЕПЕЛЬНОЕ КОЛЬЦО", Vector2(24, 18), 192, 20, 12, COPPER, "mono")
	fs_btn = _btn(card_panel, "Экран · F11", Vector2(222, 14), Vector2(88, 26), MINT, func(): fullscreen_toggled.emit(), "FsToggleBtn")
	fs_btn.add_theme_font_size_override("font_size", 11)
	lang_btn = _btn(card_panel, "Язык: RU", Vector2(316, 14), Vector2(92, 26), COPPER, func(): _toggle_locale(), "LangToggleBtn")
	lang_btn.add_theme_font_size_override("font_size", 12)
	lang_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label(card_panel, "Меню паузы", Vector2(24, 38), 284, 34, 28, PAPER, "display")
	_label(card_panel, "Кофе-брейк · время на паузе (ипотека — нет)", Vector2(24, 70), 384, 18, 11, MUTED, "body")

	_label(card_panel, "СКОРОСТЬ ИГРЫ", Vector2(24, 90), 384, 18, 12, MINT, "mono")
	var speeds := [1.0, 1.5, 2.0]
	var labels := ["1×", "1.5×", "2×"]
	for i in speeds.size():
		var spd: float = speeds[i]
		var b := _btn(card_panel, labels[i], Vector2(24 + i * 132, 114), Vector2(120, 32), MINT if i == 0 else Color("#4a5c58"), func(): _pick_speed(spd))
		speed_buttons.append(b)
	_apply_speed_styles()

	_label(card_panel, "КАЧЕСТВО ГРАФИКИ", Vector2(24, 156), 384, 18, 12, MINT, "mono")
	var gfx_labels := ["Низкие", "Средние", "Ультра"]
	for i in gfx_labels.size():
		var qi: int = i
		var gb := _btn(card_panel, gfx_labels[i], Vector2(24 + i * 132, 178), Vector2(120, 32), MINT if i == current_gfx else Color("#4a5c58"), func(): _pick_gfx(qi), "GfxBtn_%d" % i)
		gb.add_theme_font_size_override("font_size", 14)
		gfx_buttons.append(gb)
	_apply_gfx_styles()

	_label(card_panel, "СТИЛЬ ГРАФИКИ", Vector2(24, 218), 384, 18, 12, MINT, "mono")
	var cel_labels := ["PBR", "Toon", "Toon+Конт."]
	for i in cel_labels.size():
		var ci: int = i
		var cb := _btn(card_panel, cel_labels[i], Vector2(24 + i * 132, 240), Vector2(120, 32), GOLD if i == current_cel else Color("#4a5c58"), func(): _pick_cel(ci), "CelBtn_%d" % i)
		cb.add_theme_font_size_override("font_size", 13)
		cel_buttons.append(cb)
	_apply_cel_styles()

	_label(card_panel, "ГРОМКОСТЬ МУЗЫКИ", Vector2(24, 284), 280, 18, 12, MUTED, "mono")
	music_val_lbl = _label(card_panel, "72%", Vector2(312, 284), 96, 18, 12, PAPER, "mono")
	music_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	music_slider = HSlider.new()
	music_slider.focus_mode = Control.FOCUS_NONE
	music_slider.position = Vector2(24, 306)
	music_slider.size = Vector2(384, 20)
	music_slider.min_value = 0.0
	music_slider.max_value = 1.0
	music_slider.step = 0.05
	music_slider.value = 0.72
	music_slider.value_changed.connect(func(v: float):
		if is_instance_valid(music_val_lbl):
			music_val_lbl.text = "%d%%" % roundi(clampf(v, 0.0, 1.0) * 100.0)
		music_volume_changed.emit(v))
	card_panel.add_child(music_slider)

	_label(card_panel, "ГРОМКОСТЬ ЭФФЕКТОВ", Vector2(24, 336), 280, 18, 12, MUTED, "mono")
	sfx_val_lbl = _label(card_panel, "100%", Vector2(312, 336), 96, 18, 12, PAPER, "mono")
	sfx_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sfx_slider = HSlider.new()
	sfx_slider.focus_mode = Control.FOCUS_NONE
	sfx_slider.position = Vector2(24, 358)
	sfx_slider.size = Vector2(384, 20)
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.05
	sfx_slider.value = 1.0
	sfx_slider.value_changed.connect(func(v: float):
		if is_instance_valid(sfx_val_lbl):
			sfx_val_lbl.text = "%d%%" % roundi(clampf(v, 0.0, 1.0) * 100.0)
		sfx_volume_changed.emit(v))
	card_panel.add_child(sfx_slider)

	resume_btn = _btn(card_panel, "Продолжить (Esc / P)", Vector2(24, 396), Vector2(384, 38), MINT, func(): resumed.emit(), "ResumeBtn")
	restart_btn = _btn(card_panel, "Начать заново", Vector2(24, 442), Vector2(186, 36), COPPER, func(): restart_requested.emit(), "RestartBtn")
	campaign_btn = _btn(card_panel, "К миссиям", Vector2(222, 442), Vector2(186, 36), GOLD, func(): campaign_map_requested.emit(), "CampaignMapBtn")
	menu_btn = _btn(card_panel, "В главное меню", Vector2(222, 442), Vector2(186, 36), Color("#ff8a65"), func(): menu_requested.emit(), "MainMenuBtn")
	hint_lbl = _label(card_panel, "Esc / P — пауза · Пробел — событие · Q — абилка · A — атака · 1-5 — отряды", Vector2(24, 490), 384, 44, 11, MUTED, "body")
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_campaign_mode(false)


func _apply_speed_styles() -> void:
	var vals := [1.0, 1.5, 2.0]
	for i in speed_buttons.size():
		var active := absf(vals[i] - current_speed) < 0.05
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#34453d") if active else Color("#222d30")
		s.border_width_left = 3
		s.border_color = MINT if active else Color("#4a5c58")
		speed_buttons[i].add_theme_stylebox_override("normal", s)


func set_speed(spd: float) -> void:
	current_speed = spd
	_apply_speed_styles()


func _pick_speed(spd: float) -> void:
	current_speed = spd
	_apply_speed_styles()
	speed_changed.emit(spd)


func _apply_gfx_styles() -> void:
	for i in gfx_buttons.size():
		var active := (i == current_gfx)
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#34453d") if active else Color("#222d30")
		s.border_width_left = 3
		s.border_color = (GOLD if i == 2 else MINT) if active else Color("#4a5c58")
		gfx_buttons[i].add_theme_stylebox_override("normal", s)


func set_graphics_quality(q: int) -> void:
	current_gfx = clampi(q, 0, 2)
	_apply_gfx_styles()


func _pick_gfx(q: int) -> void:
	current_gfx = clampi(q, 0, 2)
	_apply_gfx_styles()
	graphics_quality_changed.emit(current_gfx)


func _apply_cel_styles() -> void:
	for i in cel_buttons.size():
		var active := (i == current_cel)
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#34453d") if active else Color("#222d30")
		s.border_width_left = 3
		s.border_color = (GOLD if i == 2 else MINT) if active else Color("#4a5c58")
		cel_buttons[i].add_theme_stylebox_override("normal", s)


func set_cel_mode(m: int) -> void:
	current_cel = clampi(m, 0, 2)
	_apply_cel_styles()


func _pick_cel(m: int) -> void:
	current_cel = clampi(m, 0, 2)
	_apply_cel_styles()
	cel_mode_changed.emit(current_cel)


func set_music_volume(v: float) -> void:
	var clamped := clampf(v, 0.0, 1.0)
	if is_instance_valid(music_slider):
		music_slider.set_value_no_signal(clamped)
	if is_instance_valid(music_val_lbl):
		music_val_lbl.text = "%d%%" % roundi(clamped * 100.0)


func set_sfx_volume(v: float) -> void:
	var clamped := clampf(v, 0.0, 1.0)
	if is_instance_valid(sfx_slider):
		sfx_slider.set_value_no_signal(clamped)
	if is_instance_valid(sfx_val_lbl):
		sfx_val_lbl.text = "%d%%" % roundi(clamped * 100.0)


func set_locale_state(loc: String) -> void:
	current_locale = "en" if loc == "en" else "ru"
	if is_instance_valid(lang_btn):
		lang_btn.text = "Lang: EN" if current_locale == "en" else "Язык: RU"


func _toggle_locale() -> void:
	var next_loc := "en" if current_locale == "ru" else "ru"
	set_locale_state(next_loc)
	locale_changed.emit(next_loc)


func refresh_fullscreen_state() -> void:
	if is_instance_valid(fs_btn):
		var m := DisplayServer.window_get_mode()
		var is_fs := (m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		fs_btn.text = "В окне · F11" if is_fs else "Экран · F11"


func set_campaign_mode(in_campaign: bool) -> void:
	_in_campaign = in_campaign
	if is_instance_valid(card_panel):
		card_panel.custom_minimum_size = Vector2(432, 590 if in_campaign else 546)
	if is_instance_valid(campaign_btn):
		campaign_btn.visible = in_campaign
	if is_instance_valid(menu_btn):
		if in_campaign:
			menu_btn.position = Vector2(24, 486)
			menu_btn.size = Vector2(384, 36)
		else:
			menu_btn.position = Vector2(222, 442)
			menu_btn.size = Vector2(186, 36)
	if is_instance_valid(hint_lbl):
		hint_lbl.position = Vector2(24, 534 if in_campaign else 490)
		hint_lbl.size = Vector2(384, 44)


func _label(parent: Control, txt: String, pos: Vector2, w: float, h: float, pts: int, col: Color, face: String) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(w, h)
	l.text = txt
	l.add_theme_font_override("font", _fonts[face])
	l.add_theme_font_size_override("font_size", pts)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _btn(parent: Control, txt: String, pos: Vector2, sz: Vector2, accent: Color, cb: Callable, node_name: String = "") -> Button:
	var b := Button.new()
	if not node_name.is_empty():
		b.name = node_name
	b.text = txt
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _fonts["display"])
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", PAPER)
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color("#222d30"), "hover": Color("#304042"), "pressed": Color("#41524a")}[st]
		s.border_width_left = 3
		s.border_color = accent
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
