extends Control

signal command_pressed(cmd: String)
signal group_clicked(num: int, focus: bool)
signal unit_clicked(unit_id: int, filter_kind: bool)

const SHORT_NAMES := {
	"scout": "Самокат",
	"drone": "Дронщик",
	"streamer": "Стример",
	"buggy": "Багги",
	"neuro": "Нейро",
	"carrier": "ПВЗ",
	"eva_mech": "ЕВА-015",
	"alisa_hero": "Алиса",
	"survivor": "Выжив.",
	"barista": "Бариста",
	"engineer": "Сеньор",
	"apc": "БТР",
	"craft": "Крафт",
	"howitzer": "ЖЭК-САУ",
	"mammoth_zhek": "Мамонт",
	"rkn_rover": "Ровер",
	"rkn_censor": "Цензор",
	"rkn_enforcer": "Блок-бот",
	"rkn_firewall": "Файрвол",
	"rkn_obelisk": "Банхаммер",
	"rkn_boss": "РКН-тян",
	"gendo_mech": "БТИ-ЕВА-01"
}

const PAPER := Color("#f6f1dc")
const MUTED := Color("#a8b8b4")
const MINT := Color("#66b8ff")
const COPPER := Color("#f3ad7a")
const ALERT := Color("#ff7c68")
const LOW := Color("#ffcf72")

var combat: Node
var economy: Node
var _fonts := {}
var _styles := {}

var _feed_panel: PanelContainer
var _feed_vbox: VBoxContainer
var _feed_items: Array[Dictionary] = []

var _dock: Panel
var _div2: ColorRect
var _base_dock_w := 460.0
var _slots_x := 464.0
var _max_dock_w := 896.0
var _cmd_btns: Dictionary = {}
var _group_btns: Dictionary = {}
var _unit_slots: Array[Dictionary] = []
var _squad_badge: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_age := 0.0
var _toast_life := 0.0
var _toast_sticky := false
var _toast_col := PAPER
var _last_group_click := -1
var _last_group_ms := 0
var _last_vp_size := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v: String in ["display", "mono", "body"]:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono"] if v == "mono" else ["Bahnschrift", "Segoe UI", "DejaVu Sans"])
		if v == "display":
			f.font_weight = 700
		_fonts[v] = f
	_styles["dock"] = _box_style(Color("#0e161ce8"), COPPER, 2, 1)
	_styles["feed"] = _box_style(Color("#0e151be6"), MINT, 2, 1)
	_styles["btn_n"] = _box_style(Color("#1c272f"), Color("#32444d"), 1, 1)
	_styles["btn_h"] = _box_style(Color("#293943"), Color("#52707d"), 1, 1)
	_styles["btn_p"] = _box_style(Color("#364c57"), COPPER, 2, 1)
	_styles["btn_a"] = _box_style(Color("#233a45"), COPPER, 2, 1)
	_styles["btn_d"] = _box_style(Color("#141c21"), Color("#232f35"), 1, 1)
	_build_feed()
	_build_toast()
	_build_dock()
	_layout()


func setup(combat_node: Node, economy_node: Node) -> void:
	combat = combat_node
	economy = economy_node


func set_feed_top(y: float) -> void:
	if is_instance_valid(_feed_panel):
		_feed_panel.position.y = maxf(96.0, y)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "HudToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _box_style(Color("#0d151be8"), COPPER, 3, 1))
	_toast_panel.hide()
	add_child(_toast_panel)
	_toast_lbl = Label.new()
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.custom_minimum_size = Vector2(220, 18)
	_toast_lbl.add_theme_font_override("font", _fonts["body"])
	_toast_lbl.add_theme_font_size_override("font_size", 12)
	_toast_lbl.add_theme_color_override("font_color", PAPER)
	_toast_panel.add_child(_toast_lbl)


func show_toast(msg: String, col: Color = PAPER, sticky: bool = false) -> void:
	if not is_instance_valid(_toast_panel) or not is_instance_valid(_toast_lbl):
		return
	if msg.strip_edges().is_empty():
		_toast_sticky = false
		_toast_panel.hide()
		return
	_toast_col = col
	_toast_sticky = sticky
	_toast_age = 0.0
	_toast_life = 3.2
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", col)
	var st := _toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if st != null:
		st.border_color = col if sticky else COPPER
	_toast_panel.size = Vector2.ZERO
	_toast_panel.show()
	_layout_toast()


func clear_sticky_toast() -> void:
	if _toast_sticky:
		_toast_sticky = false
		if is_instance_valid(_toast_panel):
			_toast_panel.hide()


func _layout_toast() -> void:
	if not is_instance_valid(_toast_panel) or not is_instance_valid(_dock):
		return
	var h := maxf(24.0, _toast_panel.size.y)
	_toast_panel.position = Vector2(_dock.position.x, _dock.position.y - h - 6.0)


func _box_style(bg: Color, border: Color, left_w: int = 1, all_w: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(all_w)
	s.border_width_left = maxi(all_w, left_w)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(4)
	return s


func _build_feed() -> void:
	_feed_panel = PanelContainer.new()
	_feed_panel.name = "KillFeedPanel"
	_feed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_panel.position = Vector2(24, 134)
	_feed_panel.size = Vector2(304, 24)
	_feed_panel.add_theme_stylebox_override("panel", _styles["feed"])
	_feed_panel.hide()
	add_child(_feed_panel)
	_feed_vbox = VBoxContainer.new()
	_feed_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_vbox.add_theme_constant_override("separation", 2)
	_feed_panel.add_child(_feed_vbox)


func _build_dock() -> void:
	_dock = Panel.new()
	_dock.name = "CommandDock"
	_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_dock.add_theme_stylebox_override("panel", _styles["dock"])
	add_child(_dock)

	var cmd_specs := [
		["attack_move", "A", "Атака", "Атака-движение (A)", 42.0],
		["hold", "H", "Держ.", "Удерживать позицию (H)", 42.0],
		["stop", "X", "Стоп", "Остановить отряд (X)", 40.0],
		["select_screen", "F1", "Экран", "Выбрать войска на экране (F1)", 42.0],
		["select_all", "F2", "Все", "Выбрать все войска (F2)", 36.0],
		["select_harv", "F3", "Харв", "Найти харвестер (F3)", 40.0],
		["jump_event", "Прб", "Событ.", "Перейти к последнему событию (Пробел)", 48.0]
	]
	var x := 6.0
	for spec: Array in cmd_specs:
		var cmd: String = str(spec[0])
		var w := float(spec[4])
		var b := _make_btn(Vector2(x, 4), Vector2(w, 34), str(spec[3]), func() -> void: command_pressed.emit(cmd))
		b.name = "Cmd_" + cmd
		var k_lbl := _lbl(b, str(spec[1]), Vector2(1, 2), Vector2(w - 2, 13), 9, COPPER, "mono")
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var t_lbl := _lbl(b, str(spec[2]), Vector2(1, 15), Vector2(w - 2, 16), 10, PAPER, "display")
		t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dock.add_child(b)
		_cmd_btns[cmd] = b
		x += w + 3.0

	var div := ColorRect.new()
	div.position = Vector2(x + 2.0, 7.0)
	div.size = Vector2(1.0, 28.0)
	div.color = Color("#364850")
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock.add_child(div)
	x += 8.0

	for g in range(1, 6):
		var num := g
		var gx := x + float(g - 1) * 26.0
		var gb := _make_btn(Vector2(gx, 4), Vector2(24, 34), TranslationServer.translate("Группа %d (клик — выбрать, 2× — камера)") % num, func() -> void: _on_group_btn(num))
		gb.name = "Grp_%d" % num
		var gl := _lbl(gb, str(num), Vector2(0, 2), Vector2(24, 14), 11, PAPER, "display")
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cl := _lbl(gb, "0", Vector2(0, 17), Vector2(24, 13), 9, MUTED, "mono")
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dock.add_child(gb)
		_group_btns[num] = {"btn": gb, "count": cl, "key": gl}
	x += 5.0 * 26.0 - 2.0
	_base_dock_w = x + 7.0

	_div2 = ColorRect.new()
	_div2.position = Vector2(x + 5.0, 7.0)
	_div2.size = Vector2(1.0, 28.0)
	_div2.color = Color("#364850")
	_div2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_div2.visible = false
	_dock.add_child(_div2)
	_slots_x = x + 11.0

	for idx in 10:
		var slot_idx := idx
		var ux := _slots_x + float(idx) * 49.0
		var ub := _make_btn(Vector2(ux, 4), Vector2(46, 34), "", func() -> void: _on_unit_slot(slot_idx))
		ub.name = "UnitSlot_%d" % idx
		ub.visible = false
		var ul := _lbl(ub, "", Vector2(2, 2), Vector2(42, 13), 9, PAPER, "display")
		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ul.clip_text = true
		ul.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var rl := _lbl(ub, "", Vector2(2, 14), Vector2(42, 12), 9, Color("#ffd85e"), "mono")
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var rd := Control.new()
		rd.position = Vector2(2, 14)
		rd.size = Vector2(42, 12)
		rd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rd.visible = false
		rd.draw.connect(_draw_rank_badges.bind(rd, slot_idx))
		ub.add_child(rd)
		var hp_bg := ColorRect.new()
		hp_bg.position = Vector2(4, 27)
		hp_bg.size = Vector2(38, 3)
		hp_bg.color = Color("#12191e")
		hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ub.add_child(hp_bg)
		var hp_fg := ColorRect.new()
		hp_fg.position = Vector2(0, 0)
		hp_fg.size = Vector2(38, 3)
		hp_fg.color = MINT
		hp_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.add_child(hp_fg)
		_dock.add_child(ub)
		_unit_slots.append({"btn": ub, "name": ul, "stars": rl, "rank_draw": rd, "rank": 0, "hp_fill": hp_fg, "uid": -1})

	_squad_badge = _lbl(_dock, "", Vector2(_slots_x, 12), Vector2(30, 18), 11, MINT, "mono")
	_squad_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_squad_badge.visible = false


func _make_btn(pos: Vector2, sz: Vector2, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = tip
	b.add_theme_stylebox_override("normal", _styles["btn_n"])
	b.add_theme_stylebox_override("hover", _styles["btn_h"])
	b.add_theme_stylebox_override("pressed", _styles["btn_p"])
	b.add_theme_stylebox_override("disabled", _styles["btn_d"])
	b.pressed.connect(cb)
	return b


func _lbl(parent: Control, txt: String, pos: Vector2, sz: Vector2, pts: int, col: Color, face: String) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _fonts[face])
	l.add_theme_font_size_override("font_size", pts)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _on_group_btn(num: int) -> void:
	var now := Time.get_ticks_msec()
	var dbl := _last_group_click == num and (now - _last_group_ms) < 420
	_last_group_click = num
	_last_group_ms = now
	group_clicked.emit(num, dbl)


func _on_unit_slot(idx: int) -> void:
	if idx < 0 or idx >= _unit_slots.size():
		return
	var uid := int(_unit_slots[idx].uid)
	if uid < 0:
		return
	var shift := Input.is_key_pressed(KEY_SHIFT)
	unit_clicked.emit(uid, shift)


func add_feed(msg: String, col: Color = PAPER, icon_kind: String = "") -> void:
	if msg.is_empty() or not is_instance_valid(_feed_vbox):
		return
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(292, 16)
	row.add_theme_constant_override("separation", 5)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(12, 14)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(_draw_feed_icon.bind(ic, icon_kind, col))
	row.add_child(ic)
	var l := Label.new()
	l.text = msg
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(272, 16)
	l.add_theme_font_override("font", _fonts["body"])
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", col)
	row.add_child(l)
	_feed_vbox.add_child(row)
	_feed_items.append({"row": row, "lbl": l, "col": col, "age": 0.0, "life": 7.5})
	while _feed_items.size() > 5:
		var old: Dictionary = _feed_items.pop_front()
		if is_instance_valid(old.row):
			old.row.queue_free()
	_feed_panel.visible = not _feed_items.is_empty()
	_feed_panel.size.y = float(_feed_items.size()) * 18.0 + 10.0


func _draw_feed_icon(ctrl: Control, kind: String, col: Color) -> void:
	match kind:
		"kill":
			ctrl.draw_line(Vector2(2.5, 3.5), Vector2(9.5, 10.5), col, 1.8, true)
			ctrl.draw_line(Vector2(9.5, 3.5), Vector2(2.5, 10.5), col, 1.8, true)
		"alert":
			ctrl.draw_colored_polygon(PackedVector2Array([Vector2(6.0, 2.0), Vector2(11.0, 11.5), Vector2(1.0, 11.5)]), col)
			ctrl.draw_line(Vector2(6.0, 5.0), Vector2(6.0, 8.2), Color("#0e151b"), 1.6)
			ctrl.draw_circle(Vector2(6.0, 9.9), 0.9, Color("#0e151b"))
		"rank":
			ctrl.draw_polyline(PackedVector2Array([Vector2(2.5, 8.5), Vector2(6.0, 4.5), Vector2(9.5, 8.5)]), col, 1.6, true)
			ctrl.draw_polyline(PackedVector2Array([Vector2(2.5, 11.5), Vector2(6.0, 7.5), Vector2(9.5, 11.5)]), col, 1.6, true)
		"uber":
			ctrl.draw_polyline(PackedVector2Array([Vector2(7.5, 1.8), Vector2(3.5, 7.2), Vector2(6.5, 7.2), Vector2(4.5, 12.2)]), col, 1.8, true)
		"streak":
			ctrl.draw_colored_polygon(PackedVector2Array([Vector2(6.0, 2.0), Vector2(10.0, 7.0), Vector2(6.0, 12.0), Vector2(2.0, 7.0)]), col)
		"blast":
			ctrl.draw_line(Vector2(6.0, 2.0), Vector2(6.0, 12.0), col, 1.4, true)
			ctrl.draw_line(Vector2(1.5, 4.5), Vector2(10.5, 9.5), col, 1.4, true)
			ctrl.draw_line(Vector2(10.5, 4.5), Vector2(1.5, 9.5), col, 1.4, true)
		"collapse":
			ctrl.draw_rect(Rect2(2.0, 5.0, 8.0, 7.0), col, false, 1.4)
			ctrl.draw_line(Vector2(4.0, 5.0), Vector2(8.0, 12.0), col, 1.3, true)
		_:
			ctrl.draw_rect(Rect2(3.5, 4.5, 5.0, 5.0), col, true)


func _draw_rank_badges(ctrl: Control, slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= _unit_slots.size():
		return
	var rnk := clampi(int(_unit_slots[slot_idx].get("rank", 0)), 0, 3)
	if rnk <= 0:
		return
	var spacing := 9.0
	var start_x := 21.0 - float(rnk - 1) * spacing * 0.5
	for k in rnk:
		var cx := start_x + float(k) * spacing
		var pts := PackedVector2Array([Vector2(cx - 3.2, 8.2), Vector2(cx, 3.8), Vector2(cx + 3.2, 8.2)])
		ctrl.draw_polyline(pts, Color(0.05, 0.08, 0.10, 0.85), 3.0, true)
		ctrl.draw_polyline(pts, Color("#ffd85e"), 1.7, true)


func sync_state(selected_ids: Array, groups_dict: Dictionary, cmd_mode: String, has_event: bool) -> void:
	if not is_instance_valid(_dock):
		return
	_layout()
	var has_sel := not selected_ids.is_empty()
	for cmd: String in ["attack_move", "hold", "stop"]:
		var b: Button = _cmd_btns[cmd]
		b.disabled = not has_sel
		b.add_theme_stylebox_override("normal", _styles["btn_a"] if (cmd == "attack_move" and cmd_mode == "attack_move") else _styles["btn_n"])
	(_cmd_btns["jump_event"] as Button).disabled = not has_event

	var sel_set := {}
	for sid_v: Variant in selected_ids:
		sel_set[int(sid_v)] = true
	for g in range(1, 6):
		var g_entry: Dictionary = _group_btns[g]
		var ids: Array = groups_dict.get(g, [])
		var cnt := 0
		var matches_sel := has_sel and not ids.is_empty()
		if is_instance_valid(combat):
			for uid_v: Variant in ids:
				var uid_i := int(uid_v)
				if combat.units.has(uid_i):
					cnt += 1
					if not sel_set.has(uid_i):
						matches_sel = false
		if cnt == 0 or cnt != selected_ids.size():
			matches_sel = false
		var gb: Button = g_entry.btn
		gb.disabled = cnt == 0
		gb.add_theme_stylebox_override("normal", _styles["btn_a"] if matches_sel else _styles["btn_n"])
		(g_entry.count as Label).text = str(cnt) if cnt > 0 else "·"
		(g_entry.count as Label).add_theme_color_override("font_color", COPPER if matches_sel else (MINT if cnt > 0 else MUTED))

	var shown := 0
	var last_vis_slot := -1
	if is_instance_valid(combat):
		for i in _unit_slots.size():
			var slot: Dictionary = _unit_slots[i]
			var ub: Button = slot.btn
			if i < selected_ids.size() and _slot_visible_for(i):
				var uid := int(selected_ids[i])
				var u: Dictionary = combat.units.get(uid, {})
				if not u.is_empty():
					ub.visible = true
					slot.uid = uid
					(slot.name as Label).text = str(SHORT_NAMES.get(str(u.kind), str(u.kind)))
					var rnk := int(u.get("rank", 0))
					slot.rank = rnk
					(slot.rank_draw as Control).visible = rnk > 0
					(slot.rank_draw as Control).queue_redraw()
					var stars_lbl: Label = slot.stars
					stars_lbl.text = ""
					var ratio := clampf(float(u.hp) / maxf(1.0, float(u.max_hp)), 0.0, 1.0)
					var fill: ColorRect = slot.hp_fill
					fill.size.x = maxf(1.0, 38.0 * ratio)
					fill.color = ALERT if ratio < 0.25 else (LOW if ratio < 0.55 else MINT)
					ub.tooltip_text = TranslationServer.translate("%s · %d/%d HP (клик — фокус, Shift — выбрать этот тип)") % [str(combat.DATA[u.kind].title), ceili(float(u.hp)), ceili(float(u.max_hp))]
					shown += 1
					last_vis_slot = i
					continue
			ub.visible = false
			slot.uid = -1
			slot.rank = 0
			(slot.rank_draw as Control).visible = false
	if selected_ids.size() > shown and last_vis_slot >= 0:
		var overflow := selected_ids.size() - shown
		_unit_slots[last_vis_slot].rank = 0
		(_unit_slots[last_vis_slot].rank_draw as Control).visible = false
		var ov_lbl: Label = _unit_slots[last_vis_slot].stars
		ov_lbl.text = "+%d" % overflow
		ov_lbl.add_theme_color_override("font_color", Color("#88f5c8"))
	if is_instance_valid(_div2):
		_div2.visible = has_sel and shown > 0
	if has_sel and shown > 0:
		var last_right := _slots_x + float(last_vis_slot) * 49.0 + 46.0
		_dock.size.x = minf(_max_dock_w, last_right + 40.0)
		if is_instance_valid(_squad_badge):
			_squad_badge.visible = true
			_squad_badge.text = "×%d" % selected_ids.size()
			_squad_badge.position = Vector2(last_right + 5.0, 12.0)
	else:
		_dock.size.x = _base_dock_w
		if is_instance_valid(_squad_badge):
			_squad_badge.visible = false


func _slot_visible_for(idx: int) -> bool:
	if not is_instance_valid(_dock):
		return false
	var slot_right := _slots_x + float(idx) * 49.0 + 46.0
	return slot_right <= _max_dock_w - 42.0


func _layout() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 10.0:
		vp = Vector2(1280.0, 720.0)
	if vp != _last_vp_size and is_instance_valid(_dock):
		_last_vp_size = vp
		_max_dock_w = clampf(vp.x - 384.0, _base_dock_w, 960.0)
		_dock.position = Vector2(18.0, vp.y - 54.0)
		_dock.size.y = 42.0
		_dock.size.x = _base_dock_w if _dock.size.x <= 1.0 else clampf(_dock.size.x, _base_dock_w, _max_dock_w)
	_layout_toast()


func _process(delta: float) -> void:
	_layout()
	if is_instance_valid(_toast_panel) and _toast_panel.visible and not _toast_sticky:
		_toast_age += delta
		var tt := _toast_age / maxf(0.01, _toast_life)
		if tt >= 1.0:
			_toast_panel.hide()
		elif tt > 0.72 and is_instance_valid(_toast_lbl):
			var a := clampf((1.0 - tt) / 0.28, 0.0, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(_toast_col.r, _toast_col.g, _toast_col.b, a))
	if _feed_items.is_empty():
		return
	var changed := false
	for i in range(_feed_items.size() - 1, -1, -1):
		var item: Dictionary = _feed_items[i]
		item.age = float(item.age) + delta
		var t := float(item.age) / float(item.life)
		if t >= 1.0:
			if is_instance_valid(item.row):
				item.row.queue_free()
			_feed_items.remove_at(i)
			changed = true
		elif t > 0.72 and is_instance_valid(item.row):
			(item.row as Control).modulate.a = clampf((1.0 - t) / 0.28, 0.0, 1.0)
	if changed and is_instance_valid(_feed_panel):
		_feed_panel.visible = not _feed_items.is_empty()
		_feed_panel.size.y = float(_feed_items.size()) * 18.0 + 10.0
