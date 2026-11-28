extends Control

signal resumed()
signal speed_changed(mult: float)
signal music_volume_changed(vol: float)
signal sfx_volume_changed(vol: float)
signal restart_requested()
signal menu_requested()

const PAPER := Color("#f6eed9")
const MUTED := Color("#b8c7c2")
const MINT := Color("#98d5bd")
const COPPER := Color("#f3ad7a")

var speed_buttons: Array[Button] = []
var current_speed := 1.0
var music_slider: HSlider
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

	var card := Panel.new()
	card.custom_minimum_size = Vector2(400, 412)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#131d21fa")
	style.border_width_left = 4
	style.border_color = COPPER
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	_label(card, "ПЕПЕЛЬНОЕ КОЛЬЦО  /  ПАУЗА", Vector2(24, 18), 352, 20, 12, COPPER, "mono")
	_label(card, "Меню паузы", Vector2(24, 38), 352, 34, 28, PAPER, "display")
	_label(card, "Кофе-брейк · время на паузе (ипотека — нет)", Vector2(24, 70), 352, 18, 11, MUTED, "body")

	_label(card, "СКОРОСТЬ ИГРЫ", Vector2(24, 90), 352, 18, 12, MINT, "mono")
	var speeds := [1.0, 1.5, 2.0]
	var labels := ["1×", "1.5×", "2×"]
	for i in speeds.size():
		var spd: float = speeds[i]
		var b := _btn(card, labels[i], Vector2(24 + i * 120, 114), Vector2(112, 34), MINT if i == 0 else Color("#4a5c58"), func(): _pick_speed(spd))
		speed_buttons.append(b)

	_label(card, "ГРОМКОСТЬ МУЗЫКИ", Vector2(24, 162), 352, 18, 12, MUTED, "mono")
	music_slider = HSlider.new()
	music_slider.position = Vector2(24, 184)
	music_slider.size = Vector2(352, 20)
	music_slider.min_value = 0.0
	music_slider.max_value = 1.0
	music_slider.step = 0.05
	music_slider.value = 0.72
	music_slider.value_changed.connect(func(v: float): music_volume_changed.emit(v))
	card.add_child(music_slider)

	_label(card, "ГРОМКОСТЬ ЭФФЕКТОВ", Vector2(24, 214), 352, 18, 12, MUTED, "mono")
	var sfx := HSlider.new()
	sfx.position = Vector2(24, 236)
	sfx.size = Vector2(352, 20)
	sfx.min_value = 0.0
	sfx.max_value = 1.0
	sfx.step = 0.05
	sfx.value = 1.0
	sfx.value_changed.connect(func(v: float): sfx_volume_changed.emit(v))
	card.add_child(sfx)

	_btn(card, "Продолжить (Esc)", Vector2(24, 274), Vector2(352, 38), MINT, func(): resumed.emit())
	_btn(card, "Начать заново", Vector2(24, 320), Vector2(170, 36), COPPER, func(): restart_requested.emit())
	_btn(card, "В главное меню", Vector2(206, 320), Vector2(170, 36), Color("#ff8a65"), func(): menu_requested.emit())
	_label(card, "Пробел — к событию · Q — способность · A — атака-движение", Vector2(24, 368), 352, 28, 11, MUTED, "body")


func _pick_speed(spd: float) -> void:
	current_speed = spd
	var vals := [1.0, 1.5, 2.0]
	for i in speed_buttons.size():
		var active := absf(vals[i] - spd) < 0.05
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#34453d") if active else Color("#222d30")
		s.border_width_left = 3
		s.border_color = MINT if active else Color("#4a5c58")
		speed_buttons[i].add_theme_stylebox_override("normal", s)
	speed_changed.emit(spd)


func set_music_volume(v: float) -> void:
	if is_instance_valid(music_slider):
		music_slider.set_value_no_signal(clampf(v, 0.0, 1.0))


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


func _btn(parent: Control, txt: String, pos: Vector2, sz: Vector2, accent: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = sz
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
