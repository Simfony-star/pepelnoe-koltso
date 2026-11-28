p = r'C:\Users\Simfony\Desktop\ms\scripts\moscow_humor_props.gd'
s = open(p, encoding='utf-8', newline='').read()
crlf = '\r\n' in s
s = s.replace('\r\n', '\n')

a = s.index('\tvar render_px := maxi(font_px, 44)')
b = s.index('\troot.add_child(lbl)')
new = '''	var render_px: int = maxi(font_px, 64)
	var lines: PackedStringArray = txt.split("\\n")
	var max_line_w: float = 1.0
	var line_h: float = 1.0
	for line: String in lines:
		var lsz: Vector2 = _get_font().get_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, -1, render_px)
		var lw: float = lsz.x if lsz.x >= 1.0 else float(line.length()) * float(render_px) * 0.62
		max_line_w = maxf(max_line_w, lw + 18.0)
		line_h = maxf(line_h, maxf(lsz.y, float(render_px) * 1.12))
	var total_h: float = line_h * float(lines.size()) + float(maxi(0, lines.size() - 1)) * 6.0
	var fit_px: float = minf((board_w * 0.91) / maxf(1.0, max_line_w), (board_h * 0.84) / maxf(1.0, total_h))
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.font = _get_font()
	lbl.font_size = render_px
	lbl.pixel_size = clampf(fit_px, 0.0025, 0.018)
	lbl.modulate = text_col
	lbl.outline_size = 8
	lbl.outline_modulate = Color("#090e12")
	lbl.line_spacing = 4.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.shaded = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	lbl.position = Vector3(0.0, base_y, 0.065)
'''
s = s[:a] + new + s[b:]

reps = [
 ('"ШАУРМА 24/7", Color("#7a1410"), gold, gold, 1.66, 0.38, 30, 0.0)', '"ШАУРМА 24/7", Color("#7a1410"), gold, gold, 1.92, 0.54, 48, 0.0)'),
 ('"РЕМОНТ ПЛИТКИ", Color("#1b262c"), Color("#ff9829"), Color("#ffe699"), 1.82, 0.42, 28, 1.10)', '"РЕМОНТ\\nПЛИТКИ", Color("#1b262c"), Color("#ff9829"), Color("#ffe699"), 1.95, 0.78, 48, 0.95)'),
 ('shelter0 + Vector3(-0.65, 1.85, -0.15), 0.62, "САМОКАТЫ НЕ БРОСАТЬ!", Color("#123c73"), Color("#63c5ff"), Color("#ffffff"), 2.15, 0.40, 23, 0.0)', 'shelter0 + Vector3(-0.65, 1.82, -0.15), 0.62, "САМОКАТЫ\\nНЕ БРОСАТЬ!", Color("#123c73"), Color("#63c5ff"), Color("#ffffff"), 2.45, 0.80, 48, 0.0)'),
 ('shelter2 + Vector3(0.0, 1.62, 0.10), 0.62, "ПАРКОВКА ЗАПРЕЩЕНА", Color("#731616"), Color("#ff7052"), Color("#ffffff"), 2.10, 0.40, 26, 0.0)', 'shelter2 + Vector3(0.0, 1.58, 0.10), 0.62, "ПАРКОВКА\\nЗАПРЕЩЕНА", Color("#731616"), Color("#ff7052"), Color("#ffffff"), 2.35, 0.80, 48, 0.0)'),
 ('"РЕМОНТ ДО ВТОРНИКА", Color("#261b14"), Color("#ffa22e"), Color("#ffe6a3"), 2.15, 0.44, 26, 1.25)', '"РЕМОНТ\\nДО ВТОРНИКА", Color("#261b14"), Color("#ffa22e"), Color("#ffe6a3"), 2.45, 0.82, 48, 1.10)'),
 ('"ИПОТЕКА 30% · НАВСЕГДА", Color("#221712"), Color("#ff9c38"), Color("#fff0cc"), 2.65, 0.52, 28, 1.65)', '"ИПОТЕКА 30%\\nНАВСЕГДА", Color("#221712"), Color("#ff9c38"), Color("#fff0cc"), 2.85, 0.96, 48, 1.45)'),
 ('"САМОКАТ В КРЕДИТ 0%", Color("#0d1e33"), Color("#3baaff"), Color("#d6f2ff"), 2.55, 0.52, 28, 1.65)', '"САМОКАТ\\nВ КРЕДИТ 0%", Color("#0d1e33"), Color("#3baaff"), Color("#d6f2ff"), 2.75, 0.96, 48, 1.45)'),
]
for o, n in reps:
    assert o in s, o
    s = s.replace(o, n, 1)
if crlf: s = s.replace('\n', '\r\n')
open(p, 'w', encoding='utf-8', newline='').write(s)
print('ok')
