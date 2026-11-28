import re
p = r'C:\Users\Simfony\Desktop\ms\scripts\main.gd'
s = open(p, encoding='utf-8', newline='').read()
crlf = '\r\n' in s
s = s.replace('\r\n', '\n')

s = s.replace('var objectives_label: Label\n', 'var objectives_label: Label\nvar objectives_rows: Dictionary = {}\n', 1)

a = s.index('func _build_objectives_panel() -> void:')
b = s.index('func _on_buy_upgrade(key: String) -> void:')
new = '''func _build_objectives_panel() -> void:
	var box := Panel.new()
	box.name = "ObjectivesPanel"
	box.position = Vector2(24, 24)
	box.size = Vector2(276, 102)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.066, 0.095, 0.106, 0.88)
	st.border_width_left = 3
	st.border_color = Color("#98d5bd")
	box.add_theme_stylebox_override("panel", st)
	$SurveyUI.add_child(box)
	objectives_label = Label.new()
	objectives_label.position = Vector2(12, 8)
	objectives_label.size = Vector2(254, 18)
	objectives_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objectives_label.add_theme_font_size_override("font_size", 12)
	objectives_label.add_theme_color_override("font_color", Color("#98d5bd"))
	box.add_child(objectives_label)
	objectives_rows.clear()
	var rows: Array = [["metro", "Захватить метро (+150)"], ["factory", "Построить завод (+150)"], ["ruin", "Снести дом харвестером (+120)"]]
	for idx in rows.size():
		var key: String = rows[idx][0]
		var title: String = rows[idx][1]
		var y: float = 30.0 + float(idx) * 21.0
		var chk := Control.new()
		chk.position = Vector2(12.0, y + 2.0)
		chk.size = Vector2(14, 14)
		chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chk.draw.connect(_draw_objective_check.bind(chk, key))
		box.add_child(chk)
		var lbl := Label.new()
		lbl.position = Vector2(32.0, y)
		lbl.size = Vector2(234.0, 18.0)
		lbl.text = title
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color("#e8e4d3"))
		box.add_child(lbl)
		objectives_rows[key] = {"check": chk, "label": lbl}
	_refresh_objectives()

func _draw_objective_check(ctrl: Control, key: String) -> void:
	var done: bool = bool(objectives_done.get(key, false))
	var r := Rect2(1.0, 1.0, 12.0, 12.0)
	if done:
		ctrl.draw_rect(r, Color(0.11, 0.30, 0.24, 0.95), true)
		ctrl.draw_rect(r, Color("#6ef0ba"), false, 1.4)
		ctrl.draw_polyline(PackedVector2Array([Vector2(3.2, 7.2), Vector2(5.9, 10.1), Vector2(10.8, 4.0)]), Color("#8affce"), 2.0, true)
	else:
		ctrl.draw_rect(r, Color(0.05, 0.08, 0.09, 0.85), true)
		ctrl.draw_rect(r, Color("#6f848a"), false, 1.3)

func _refresh_objectives() -> void:
	if not is_instance_valid(objectives_label): return
	objectives_label.text = ("ВЫЖИВАНИЕ · ВОЛНА #%d" % commander.waves_sent) if survival_mode else "ЗАДАЧИ РАЙОНА"
	for key: String in objectives_rows:
		var row: Dictionary = objectives_rows[key]
		var done: bool = bool(objectives_done.get(key, false))
		(row.check as Control).queue_redraw()
		(row.label as Label).add_theme_color_override("font_color", Color("#98d5bd") if done else Color("#e8e4d3"))

'''
s = s[:a] + new + s[b:]
if crlf: s = s.replace('\n', '\r\n')
open(p, 'w', encoding='utf-8', newline='').write(s)

p = r'C:\Users\Simfony\Desktop\ms\scripts\construction_panel.gd'
s = open(p, encoding='utf-8', newline='').read()
crlf = '\r\n' in s
s = s.replace('\r\n', '\n')
old = '''		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		upgrade_buttons[uk] = {"button": ub, "label": ul}
'''
new = '''		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var uchk := Control.new()
		uchk.position = Vector2(6, 5)
		uchk.size = Vector2(14, 14)
		uchk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		uchk.visible = false
		uchk.draw.connect(func() -> void:
			uchk.draw_polyline(PackedVector2Array([Vector2(2.5, 7.2), Vector2(5.4, 10.2), Vector2(11.0, 3.8)]), MINT, 2.0, true))
		ub.add_child(uchk)
		upgrade_buttons[uk] = {"button": ub, "label": ul, "check": uchk}
'''
assert old in s
s = s.replace(old, new, 1)
old2 = '''			if owned:
				lbl.text = "✓ " + str(spec.title).split(" ")[0]
				lbl.add_theme_color_override("font_color", MINT)
			else:
				lbl.text = "%s %d" % [str(spec.title).split(" ")[0], int(spec.cost)]
'''
new2 = '''			var chk: Control = item.check
			if owned:
				chk.visible = true
				chk.queue_redraw()
				lbl.position.x = 14.0
				lbl.size.x = 80.0
				lbl.text = str(spec.title).split(" ")[0]
				lbl.add_theme_color_override("font_color", MINT)
			else:
				chk.visible = false
				lbl.position.x = 0.0
				lbl.size.x = 97.0
				lbl.text = "%s %d" % [str(spec.title).split(" ")[0], int(spec.cost)]
'''
assert old2 in s
s = s.replace(old2, new2, 1)
if crlf: s = s.replace('\n', '\r\n')
open(p, 'w', encoding='utf-8', newline='').write(s)
print('ok')
