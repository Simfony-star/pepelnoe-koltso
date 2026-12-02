extends Control

signal hack_completed(terminal_idx: int)
signal hack_cancelled(terminal_idx: int)

const PAPER := Color("#f6eed9")
const MUTED := Color("#b8c7c2")
const MINT := Color("#4ef2e0")
const GOLD := Color("#ffd95e")
const COPPER := Color("#f3ad7a")
const DANGER := Color("#ff6a54")
const TRACE_OFF := Color("#3a4e57")
const TRACE_ON := Color("#4ef2e0")

const DIR_N := 1
const DIR_E := 2
const DIR_S := 4
const DIR_W := 8

const BASE_MASKS := {
	"straight": 10,
	"corner": 6,
	"tee": 14,
	"cross": 15,
	"block": 0,
}

const CAPTCHA_TILES := [
	{"kind": "coffee", "label": "КОФЕ"},
	{"kind": "traffic", "label": "СВЕТОФОР"},
	{"kind": "donut", "label": "ПОНЧИК"},
	{"kind": "traffic", "label": "СВЕТОФОР"},
	{"kind": "cat", "label": "КОТИК"},
	{"kind": "wrench", "label": "КЛЮЧ"},
	{"kind": "train", "label": "ВАГОН"},
	{"kind": "scooter", "label": "САМОКАТ"},
	{"kind": "traffic", "label": "СВЕТОФОР"},
]

const CHECKBOX_LABEL := "Я точно человек (и отличаю светофор от котика)"

const IMPOSSIBLE_CHOICES := [
	"A) 42 (по ГОСТ-74)",
	"B) -0.000137 * Пятница",
	"C) Карта «Тройка» не найдена",
	"D) Деление на ноль",
]

class CircuitBoard extends Control:
	var owner_modal: Control
	var hover_cell := Vector2i(-1, -1)
	var hover_captcha_idx := -1
	var hover_checkbox := false
	var hover_choice_idx := -1
	var pulse_t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _process(delta: float) -> void:
		pulse_t += delta
		var dirty := visible
		if is_instance_valid(owner_modal):
			owner_modal._tick_visuals(delta)
		if dirty:
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not is_instance_valid(owner_modal):
			return
		var mode: String = str(owner_modal.puzzle_mode)
		if event is InputEventMouseMotion:
			if mode == "circuit":
				var next_hover := _cell_at(event.position)
				if next_hover != hover_cell:
					hover_cell = next_hover
					queue_redraw()
			elif mode == "captcha":
				var nh_idx := _captcha_tile_at(event.position)
				var nh_chk := _checkbox_rect().has_point(event.position)
				if nh_idx != hover_captcha_idx or nh_chk != hover_checkbox:
					hover_captcha_idx = nh_idx
					hover_checkbox = nh_chk
					queue_redraw()
			elif mode == "impossible":
				var nh_ch := _choice_at(event.position)
				if nh_ch != hover_choice_idx:
					hover_choice_idx = nh_ch
					queue_redraw()
		elif event is InputEventMouseButton and event.pressed:
			if mode == "circuit":
				var c := _cell_at(event.position)
				if c.x >= 0 and c.y >= 0:
					if event.button_index == MOUSE_BUTTON_LEFT:
						owner_modal.rotate_tile(c.x, c.y, 1)
						accept_event()
					elif event.button_index == MOUSE_BUTTON_RIGHT:
						owner_modal.rotate_tile(c.x, c.y, -1)
						accept_event()
			elif mode == "captcha" and event.button_index == MOUSE_BUTTON_LEFT:
				var cidx := _captcha_tile_at(event.position)
				if cidx >= 0:
					owner_modal.click_captcha_tile(cidx)
					accept_event()
				elif _checkbox_rect().has_point(event.position):
					owner_modal.toggle_human_checkbox()
					accept_event()
			elif mode == "impossible" and event.button_index == MOUSE_BUTTON_LEFT:
				var ch_i := _choice_at(event.position)
				if ch_i >= 0:
					owner_modal.submit_impossible_answer(ch_i, false)
					accept_event()

	func _cell_at(pos: Vector2) -> Vector2i:
		if not is_instance_valid(owner_modal) or owner_modal.cols <= 0 or owner_modal.rows <= 0:
			return Vector2i(-1, -1)
		var g := _grid_rect()
		if not g.has_point(pos):
			return Vector2i(-1, -1)
		var cw := g.size.x / float(owner_modal.cols)
		var ch := g.size.y / float(owner_modal.rows)
		var gx := clampi(int((pos.x - g.position.x) / cw), 0, owner_modal.cols - 1)
		var gy := clampi(int((pos.y - g.position.y) / ch), 0, owner_modal.rows - 1)
		return Vector2i(gx, gy)

	func _grid_rect() -> Rect2:
		var pad_x := 64.0
		var pad_y := 14.0
		var avail_w := maxf(120.0, size.x - pad_x * 2.0)
		var avail_h := maxf(120.0, size.y - pad_y * 2.0)
		var cell_sz := minf(avail_w / float(maxi(1, owner_modal.cols)), avail_h / float(maxi(1, owner_modal.rows)))
		var w := cell_sz * float(owner_modal.cols)
		var h := cell_sz * float(owner_modal.rows)
		return Rect2(Vector2((size.x - w) * 0.5, (size.y - h) * 0.5), Vector2(w, h))

	func _captcha_tile_rect(idx: int) -> Rect2:
		var tile_w := 98.0
		var tile_h := 74.0
		var gap := 10.0
		var total_w := tile_w * 3.0 + gap * 2.0
		var x0 := (size.x - total_w) * 0.5
		var y0 := 34.0
		var col := idx % 3
		var row := idx / 3
		return Rect2(Vector2(x0 + float(col) * (tile_w + gap), y0 + float(row) * (tile_h + gap)), Vector2(tile_w, tile_h))

	func _captcha_tile_at(pos: Vector2) -> int:
		for i in 9:
			if _captcha_tile_rect(i).has_point(pos):
				return i
		return -1

	func _checkbox_rect() -> Rect2:
		var text_w := 345.0
		if is_instance_valid(owner_modal):
			var font_b: Font = owner_modal._fonts.get("body", ThemeDB.fallback_font)
			if font_b != null:
				text_w = maxf(text_w, font_b.get_string_size(CHECKBOX_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		if ThemeDB.fallback_font != null:
			text_w = maxf(text_w, ThemeDB.fallback_font.get_string_size(CHECKBOX_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		var box_w := clampf(text_w + 64.0, 428.0, maxf(428.0, size.x - 56.0))
		return Rect2(Vector2((size.x - box_w) * 0.5, 290.0), Vector2(box_w, 38.0))

	func _choice_rect(idx: int) -> Rect2:
		var bw := 248.0
		var bh := 46.0
		var gap_x := 14.0
		var gap_y := 10.0
		var x0 := (size.x - (bw * 2.0 + gap_x)) * 0.5
		var y0 := 224.0
		var c := idx % 2
		var r := idx / 2
		return Rect2(Vector2(x0 + float(c) * (bw + gap_x), y0 + float(r) * (bh + gap_y)), Vector2(bw, bh))

	func _choice_at(pos: Vector2) -> int:
		for i in IMPOSSIBLE_CHOICES.size():
			if _choice_rect(i).has_point(pos):
				return i
		return -1

	func _draw() -> void:
		if not is_instance_valid(owner_modal):
			return
		var mode: String = str(owner_modal.puzzle_mode)
		if mode == "captcha":
			_draw_captcha()
		elif mode == "impossible":
			_draw_impossible()
		else:
			_draw_circuit()

	func _draw_captcha() -> void:
		var font_m: Font = owner_modal._fonts.get("mono", ThemeDB.fallback_font)
		var font_b: Font = owner_modal._fonts.get("body", ThemeDB.fallback_font)
		var font_d: Font = owner_modal._fonts.get("display", ThemeDB.fallback_font)
		var solved_now: bool = bool(owner_modal.solved)
		var ai_react: bool = bool(owner_modal.ai_reaction_shown)
		var sel_dict: Dictionary = owner_modal.captcha_selected
		var chk_on: bool = bool(owner_modal.captcha_checked)
		var flash := 0.5 + 0.5 * sin(pulse_t * 6.0)

		draw_rect(Rect2(Vector2(18, 4), Vector2(size.x - 36, size.y - 8)), Color("#0b1318"))
		draw_rect(Rect2(Vector2(18, 4), Vector2(size.x - 36, size.y - 8)), GOLD if solved_now else Color("#2f4a54"), false, 2.0)

		if font_m != null:
			draw_string(font_m, Vector2(24, 22), String(TranslationServer.translate("ВЫБЕРИТЕ ВСЕ ПЛИТКИ, ГДЕ ЕСТЬ СВЕТОФОР (3 ШТ.)")), HORIZONTAL_ALIGNMENT_CENTER, size.x - 48, 12, GOLD)

		for i in 9:
			var tr := _captcha_tile_rect(i)
			var is_sel: bool = sel_dict.has(i)
			var is_hov: bool = hover_captcha_idx == i and not solved_now
			var is_hint: bool = int(owner_modal.hint_captcha_idx) == i and float(owner_modal.hint_timer) > 0.0
			var bg := Color("#162830") if is_sel else (Color("#1d2b32") if is_hov else Color("#121d23"))
			draw_rect(tr, bg)
			var bd := GOLD if is_hint else (MINT if is_sel else (COPPER if is_hov else Color("#2b3e45")))
			draw_rect(tr, bd, false, 2.2 if (is_sel or is_hint) else 1.2)
			var tinfo: Dictionary = CAPTCHA_TILES[i]
			_draw_captcha_icon(str(tinfo.kind), tr.position + Vector2(tr.size.x * 0.5, tr.size.y * 0.42))
			if font_m != null:
				draw_string(font_m, Vector2(tr.position.x + 2, tr.end.y - 7), String(TranslationServer.translate(str(tinfo.label))), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x - 4, 10, MINT if is_sel else MUTED)
			if is_sel:
				var bc := tr.end - Vector2(12, 12)
				draw_circle(bc, 8.0, MINT)
				draw_line(bc + Vector2(-4, 0), bc + Vector2(-1, 3), Color("#081418"), 2.2, true)
				draw_line(bc + Vector2(-1, 3), bc + Vector2(4, -3), Color("#081418"), 2.2, true)

		var cbr := _checkbox_rect()
		var cb_bg := Color("#162a26") if chk_on else (Color("#1d282e") if hover_checkbox else Color("#111b20"))
		draw_rect(cbr, cb_bg)
		draw_rect(cbr, MINT if chk_on else (COPPER if hover_checkbox else Color("#3b525a")), false, 1.8)
		var sq := Rect2(cbr.position + Vector2(12, 8), Vector2(22, 22))
		draw_rect(sq, Color("#0a1418"))
		draw_rect(sq, MINT if chk_on else MUTED, false, 1.8)
		if chk_on:
			draw_line(sq.position + Vector2(4, 11), sq.position + Vector2(9, 17), MINT, 2.8, true)
			draw_line(sq.position + Vector2(9, 17), sq.position + Vector2(18, 5), MINT, 2.8, true)
		if font_b != null:
			draw_string(font_b, cbr.position + Vector2(44, 24), String(TranslationServer.translate(CHECKBOX_LABEL)), HORIZONTAL_ALIGNMENT_LEFT, cbr.size.x - 50.0, 12, PAPER if chk_on else MUTED)

		if ai_react:
			draw_rect(Rect2(Vector2(28, 56), Vector2(size.x - 56, 224)), Color(0.08, 0.04, 0.06, 0.94))
			draw_rect(Rect2(Vector2(28, 56), Vector2(size.x - 56, 224)), Color(1.0, 0.35 + 0.35 * flash, 0.25), false, 3.0)
			if font_m != null:
				draw_string(font_m, Vector2(42, 92), String(TranslationServer.translate("ИИ «НАДЗОР-9000» — КРИТИЧЕСКИЙ СБОЙ ЛОГИКИ!")), HORIZONTAL_ALIGNMENT_CENTER, size.x - 84, 13, DANGER)
			if font_d != null:
				draw_string(font_d, Vector2(40, 132), String(TranslationServer.translate("«ЧТО?! КАК ТЫ СМОГЛА ЭТО РЕШИТЬ?!")), HORIZONTAL_ALIGNMENT_CENTER, size.x - 80, 19, GOLD)
				draw_string(font_d, Vector2(40, 158), String(TranslationServer.translate("ЭТО ЖЕ АБСОЛЮТНО НЕВОЗМОЖНО!!»")), HORIZONTAL_ALIGNMENT_CENTER, size.x - 80, 19, GOLD)
			if font_b != null:
				draw_string(font_b, Vector2(44, 196), String(TranslationServer.translate("ИИ: Я 4 года думал, что светофор — это котик в очках!")), HORIZONTAL_ALIGNMENT_CENTER, size.x - 88, 13, COPPER)
				draw_string(font_b, Vector2(44, 232), String(TranslationServer.translate("Алиса: «Бро, ты серьёзно повесил капчу на гермозатвор?..»")), HORIZONTAL_ALIGNMENT_CENTER, size.x - 88, 13, MINT)

	func _draw_captcha_icon(kind: String, c: Vector2) -> void:
		match kind:
			"traffic":
				draw_rect(Rect2(c - Vector2(11, 20), Vector2(22, 40)), Color("#1e252a"))
				draw_rect(Rect2(c - Vector2(11, 20), Vector2(22, 40)), Color("#5a6c75"), false, 1.4)
				draw_circle(c + Vector2(0, -11), 4.6, Color("#ff4638"))
				draw_circle(c + Vector2(0, 0), 4.6, Color("#ffd84a"))
				draw_circle(c + Vector2(0, 11), 4.6, Color("#42f587"))
			"cat":
				draw_circle(c + Vector2(0, 3), 13.0, Color("#d4945a"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -4), c + Vector2(-11, -18), c + Vector2(-2, -9)]), Color("#c47f45"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(12, -4), c + Vector2(11, -18), c + Vector2(2, -9)]), Color("#c47f45"))
				draw_circle(c + Vector2(-5, 1), 2.3, Color("#3ef27a"))
				draw_circle(c + Vector2(5, 1), 2.3, Color("#3ef27a"))
				draw_circle(c + Vector2(0, 6), 2.0, Color("#ff8a9e"))
				draw_line(c + Vector2(-16, 4), c + Vector2(-7, 5), PAPER, 1.1)
				draw_line(c + Vector2(7, 5), c + Vector2(16, 4), PAPER, 1.1)
			"coffee":
				draw_rect(Rect2(c - Vector2(11, 6), Vector2(20, 20)), Color("#d9c8ae"))
				draw_arc(c + Vector2(10, 3), 5.5, -PI * 0.5, PI * 0.5, 10, Color("#d9c8ae"), 2.2)
				draw_rect(Rect2(c - Vector2(9, 4), Vector2(16, 5)), Color("#633b22"))
				draw_line(c + Vector2(-4, -10), c + Vector2(-2, -18), MUTED, 1.6)
				draw_line(c + Vector2(4, -10), c + Vector2(6, -18), MUTED, 1.6)
			"donut":
				draw_circle(c, 15.0, Color("#cf8e52"))
				draw_circle(c, 13.2, Color("#f26fa8"))
				draw_circle(c, 5.5, Color("#121d23"))
				draw_circle(c + Vector2(-7, -6), 1.6, Color("#fff28c"))
				draw_circle(c + Vector2(7, -4), 1.6, Color("#6ef2ff"))
				draw_circle(c + Vector2(2, 9), 1.6, PAPER)
			"wrench":
				draw_line(c + Vector2(-11, 11), c + Vector2(8, -8), Color("#98adb8"), 5.5, true)
				draw_circle(c + Vector2(10, -10), 7.0, Color("#98adb8"))
				draw_circle(c + Vector2(12, -12), 3.4, Color("#121d23"))
			"train":
				draw_rect(Rect2(c - Vector2(13, 15), Vector2(26, 28)), Color("#1e64a8"))
				draw_rect(Rect2(c - Vector2(10, 11), Vector2(9, 8)), Color("#8ee6ff"))
				draw_rect(Rect2(c + Vector2(1, -11), Vector2(9, 8)), Color("#8ee6ff"))
				draw_circle(c + Vector2(-8, 7), 2.5, GOLD)
				draw_circle(c + Vector2(8, 7), 2.5, GOLD)
			"scooter":
				draw_rect(Rect2(c + Vector2(-14, 7), Vector2(26, 4)), MINT)
				draw_line(c + Vector2(8, 7), c + Vector2(12, -14), PAPER, 2.6)
				draw_line(c + Vector2(7, -14), c + Vector2(16, -14), COPPER, 2.8)
				draw_circle(c + Vector2(-11, 13), 4.0, MUTED)
				draw_circle(c + Vector2(10, 13), 4.0, MUTED)

	func _draw_impossible() -> void:
		var font_m: Font = owner_modal._fonts.get("mono", ThemeDB.fallback_font)
		var font_b: Font = owner_modal._fonts.get("body", ThemeDB.fallback_font)
		var font_d: Font = owner_modal._fonts.get("display", ThemeDB.fallback_font)
		var smashed: bool = bool(owner_modal.wrench_smashed)
		var sp: float = float(owner_modal.smash_phase)
		var shk := Vector2.ZERO
		if smashed and sp > 0.35 and sp < 1.35:
			shk = Vector2(sin(pulse_t * 62.0), cos(pulse_t * 53.0)) * 5.0

		var panel_r := Rect2(Vector2(18, 6) + shk, Vector2(size.x - 36, 206))
		if smashed and sp >= 0.95:
			# BSOD after Alisa's wrench strikes!
			draw_rect(panel_r, Color("#0a2468"))
			draw_rect(panel_r, Color("#78c2ff"), false, 2.2)
			if font_m != null:
				draw_string(font_m, panel_r.position + Vector2(16, 30), String(TranslationServer.translate("FATAL ERROR 0xDEADBEEF: ВЗЛОМ РАЗВОДНЫМ КЛЮЧОМ #32")), HORIZONTAL_ALIGNMENT_LEFT, panel_r.size.x - 32, 12, Color.WHITE)
			if font_d != null:
				draw_string(font_d, panel_r.position + Vector2(16, 74), String(TranslationServer.translate("ИИ «НАДЗОР-9000»: АЙ!! НЕ ПО МАТЕРИНКЕ!!")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 32, 18, GOLD)
				draw_string(font_d, panel_r.position + Vector2(16, 102), String(TranslationServer.translate("БОЛЬНО ЖЕ!! ВСЁ-ВСЁ, ШЛЮЗ ОТКРЫТ!")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 32, 17, MINT)
			if font_b != null:
				draw_string(font_b, panel_r.position + Vector2(16, 142), String(TranslationServer.translate("ТОЛЬКО НЕ БЕЙ БОЛЬШЕ РАЗВОДНЫМ КЛЮЧОМ, ЧЕЛОВЕК!!")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 32, 13, PAPER)
				draw_string(font_b, panel_r.position + Vector2(16, 176), String(TranslationServer.translate("Алиса: «Вот это я понимаю — универсальный дешифратор!»")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 32, 13, Color("#a8ffd8"))
		else:
			draw_rect(panel_r, Color("#140b10"))
			draw_rect(panel_r, DANGER, false, 2.0)
			# Animated 11D chaotic wave graph behind absurd math
			var wave_y := panel_r.position.y + 132.0
			for wi in 36:
				var x1 := panel_r.position.x + 20.0 + float(wi) * 12.6
				var x2 := x1 + 12.6
				var y1 := wave_y + sin(pulse_t * 5.0 + float(wi) * 0.45) * 16.0 * cos(float(wi) * 0.22 - pulse_t * 3.0)
				var y2 := wave_y + sin(pulse_t * 5.0 + float(wi + 1) * 0.45) * 16.0 * cos(float(wi + 1) * 0.22 - pulse_t * 3.0)
				draw_line(Vector2(x1, y1), Vector2(x2, y2), Color(0.95, 0.28, 0.42, 0.45), 1.8, true)
			if font_m != null:
				var tm_col := GOLD if int(pulse_t * 6.0) % 2 == 0 else DANGER
				draw_string(font_m, panel_r.position + Vector2(14, 24), String(TranslationServer.translate("ТЕНЗОРНАЯ ЗАДАЧА 11D · ОСТАЛОСЬ: 0.004 С")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 28, 12, tm_col)
				draw_string(font_m, panel_r.position + Vector2(14, 58), String(TranslationServer.translate("det(M_11D) * lim[t->1998] (ИПОТЕКА(t) / СТАВКА^99) = ?")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 28, 13, PAPER)
				draw_string(font_m, panel_r.position + Vector2(14, 86), String(TranslationServer.translate("ХЕШ: 9F4A-7C2E-DEAD-BEEF · 4096 ПЕРЕМЕННЫХ")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 28, 11, COPPER)
			if font_b != null:
				draw_string(font_b, panel_r.position + Vector2(10, 184), String(TranslationServer.translate("ВЫЧИСЛИТЕ 7-Й КОРЕНЬ ИЗ ПЛАТЁЖКИ ЖКХ ПО КОНТУРУ КОЛЬЦЕВОЙ:")), HORIZONTAL_ALIGNMENT_CENTER, panel_r.size.x - 20, 11, GOLD)

		# 4 clickable answer buttons
		for i in IMPOSSIBLE_CHOICES.size():
			var cr := _choice_rect(i)
			var is_hov: bool = hover_choice_idx == i and not smashed
			var chosen: bool = int(owner_modal.impossible_choice) == i and smashed
			draw_rect(cr, Color("#3a1b20") if chosen else (Color("#233238") if is_hov else Color("#142026")))
			draw_rect(cr, GOLD if chosen else (COPPER if is_hov else Color("#354a52")), false, 1.8)
			if font_b != null:
				draw_string(font_b, cr.position + Vector2(10, 28), String(TranslationServer.translate(IMPOSSIBLE_CHOICES[i])), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x - 20, 12, PAPER)

		# Wrench smash visual overlay (swing + cracks + sparks + "БАМ! / ХРЯСЬ!")
		if smashed:
			var center_p := panel_r.position + panel_r.size * 0.5 + shk
			if sp >= 0.45:
				for ci in 7:
					var ang := float(ci) * TAU / 7.0 + 0.35
					var len_c := 48.0 + float((ci * 29) % 75)
					draw_line(center_p, center_p + Vector2(cos(ang), sin(ang)) * len_c, Color.WHITE if sp < 0.7 else Color("#9cd4ff"), 2.4, true)
					draw_circle(center_p + Vector2(cos(ang + 0.4), sin(ang + 0.4)) * minf(90.0, sp * 58.0), 3.0, GOLD)
			var swing_a := -1.35 + clampf(sp / 0.55, 0.0, 1.0) * 1.65
			if sp >= 0.90:
				swing_a = 0.30 - clampf((sp - 0.90) / 0.35, 0.0, 1.0) * 0.45
			var pivot := center_p + Vector2(70, 50)
			var head := pivot + Vector2(-cos(swing_a), -sin(swing_a)) * 105.0
			draw_line(pivot, head, Color("#adbcc4"), 11.0, true)
			draw_circle(head, 15.0, Color("#ccd8e0"))
			draw_circle(head + Vector2(-5, -5), 6.0, Color("#121a20"))
			if sp >= 0.45 and font_d != null:
				var bang_txt := "ХРЯСЬ!!" if sp >= 0.95 else "БАМ!!"
				draw_string(font_d, center_p + Vector2(-90, -18), String(TranslationServer.translate(bang_txt)), HORIZONTAL_ALIGNMENT_CENTER, 180, 28, GOLD)

	func _draw_circuit() -> void:
		if owner_modal.cells.is_empty():
			return
		var g := _grid_rect()
		var cw := g.size.x / float(owner_modal.cols)
		var ch := g.size.y / float(owner_modal.rows)
		var board_col := Color("#0a1216")
		draw_rect(Rect2(g.position - Vector2(6, 6), g.size + Vector2(12, 12)), board_col)
		draw_rect(Rect2(g.position - Vector2(6, 6), g.size + Vector2(12, 12)), MINT if bool(owner_modal.solved) else Color("#2d434a"), false, 2.0)

		var in_y := g.position.y + (float(owner_modal.in_row) + 0.5) * ch
		var out_y := g.position.y + (float(owner_modal.out_row) + 0.5) * ch
		var in_p := Vector2(g.position.x, in_y)
		var out_p := Vector2(g.end.x, out_y)
		draw_line(in_p - Vector2(36, 0), in_p, Color(TRACE_ON.r, TRACE_ON.g, TRACE_ON.b, 0.35), 10.0, true)
		draw_line(in_p - Vector2(36, 0), in_p, TRACE_ON, 4.0, true)
		draw_circle(in_p - Vector2(36, 0), 6.0, TRACE_ON)

		var out_active: bool = bool(owner_modal.out_powered) and bool(owner_modal._all_relays_powered())
		var out_col: Color = GOLD if bool(owner_modal.solved) else (MINT if bool(owner_modal.out_powered) else TRACE_OFF)
		draw_line(out_p, out_p + Vector2(36, 0), Color(out_col.r, out_col.g, out_col.b, 0.35 if bool(owner_modal.out_powered) else 0.15), 10.0, true)
		draw_line(out_p, out_p + Vector2(36, 0), out_col, 4.0, true)
		draw_circle(out_p + Vector2(36, 0), 6.0, GOLD if out_active else out_col)

		var font: Font = owner_modal._fonts.get("mono", ThemeDB.fallback_font)
		if font != null:
			draw_string(font, in_p + Vector2(-54, -12), String(TranslationServer.translate("ВХОД")), HORIZONTAL_ALIGNMENT_LEFT, 50, 10, TRACE_ON)
			draw_string(font, out_p + Vector2(10, -12), String(TranslationServer.translate("ЗАТВОР")), HORIZONTAL_ALIGNMENT_LEFT, 58, 10, out_col)

		var flash := 0.5 + 0.5 * sin(pulse_t * 6.0)
		for y in owner_modal.rows:
			for x in owner_modal.cols:
				var cell: Dictionary = owner_modal.cells[y * owner_modal.cols + x]
				var pos := g.position + Vector2(float(x) * cw, float(y) * ch)
				var center := pos + Vector2(cw * 0.5, ch * 0.5)
				var inner := Rect2(pos + Vector2(2.5, 2.5), Vector2(cw - 5.0, ch - 5.0))
				var kind := str(cell.kind)
				var powered := bool(cell.powered)
				var is_relay := bool(cell.relay)
				var is_hover: bool = hover_cell == Vector2i(x, y) and kind != "block" and not bool(owner_modal.solved)
				var bg := Color("#161f24")
				if kind == "block":
					bg = Color("#1b1316")
				elif bool(owner_modal.solved) and powered:
					bg = Color("#183b36")
				elif powered:
					bg = Color("#132b31")
				elif is_hover:
					bg = Color("#1d2b31")
				draw_rect(inner, bg)

				var border_col := Color("#2a3c42")
				var border_w := 1.0
				if owner_modal.hint_cell == Vector2i(x, y) and float(owner_modal.hint_timer) > 0.0:
					border_col = GOLD
					border_w = 2.4
				elif is_hover:
					border_col = COPPER
					border_w = 1.8
				elif is_relay:
					border_col = MINT if powered else GOLD
					border_w = 1.6
				draw_rect(inner, border_col, false, border_w)

				if kind == "block":
					var r := minf(cw, ch) * 0.23
					draw_line(center - Vector2(r, r), center + Vector2(r, r), DANGER, 3.0, true)
					draw_line(center + Vector2(-r, r), center + Vector2(r, -r), DANGER, 3.0, true)
					continue

				var ang := float(cell.visual_angle)
				var arm := minf(cw, ch) * 0.44
				var mask: int = int(BASE_MASKS.get(kind, 0))
				var trace_col: Color = (GOLD if bool(owner_modal.solved) else TRACE_ON) if powered else TRACE_OFF
				var dirs := [
					[DIR_N, Vector2(0, -1)],
					[DIR_E, Vector2(1, 0)],
					[DIR_S, Vector2(0, 1)],
					[DIR_W, Vector2(-1, 0)],
				]
				for d_pair: Array in dirs:
					if (mask & int(d_pair[0])) == 0:
						continue
					var dv: Vector2 = (d_pair[1] as Vector2).rotated(ang) * arm
					if powered:
						draw_line(center, center + dv, Color(trace_col.r, trace_col.g, trace_col.b, 0.28 + 0.14 * flash), 11.0, true)
					draw_line(center, center + dv, trace_col, 4.6, true)
					if powered:
						var dot_t := fmod(pulse_t * 1.45 + float(x + y) * 0.17, 1.0)
						draw_circle(center.lerp(center + dv, dot_t), 2.8, Color.WHITE)

				draw_circle(center, 5.2 if powered else 4.2, trace_col)
				if is_relay:
					var rc := MINT if powered else GOLD
					draw_arc(center, minf(cw, ch) * 0.25, 0.0, TAU, 24, rc, 2.2, true)
					if font != null:
						draw_string(font, center + Vector2(-16, -minf(cw, ch) * 0.28), String(TranslationServer.translate("УЗЕЛ")), HORIZONTAL_ALIGNMENT_CENTER, 32, 9, rc)


var sound: Node = null
var terminal_idx := -1
var puzzle_mode := "circuit"
var solved := false
var ai_reaction_shown := false
var wrench_smashed := false
var smash_phase := 0.0
var impossible_choice := -1
var moves := 0
var cols := 4
var rows := 4
var in_row := 1
var out_row := 2
var out_powered := false
var cells: Array[Dictionary] = []
var relays: Array[Vector2i] = []
var hint_cell := Vector2i(-1, -1)
var hint_captcha_idx := -1
var hint_timer := 0.0
var captcha_selected: Dictionary = {}
var captcha_checked := false
var captcha_targets: Array[int] = [1, 3, 8]

var _fonts := {}
var _kicker_lbl: Label
var _title_lbl: Label
var _sub_lbl: Label
var _status_lbl: Label
var _moves_lbl: Label
var _help_lbl: Label
var _btn_left: Button
var _btn_mid: Button
var _btn_right: Button
var _board: CircuitBoard
var _close_cd := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for k: String in ["display", "body", "mono"]:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono"] if k == "mono" else ["Bahnschrift", "Segoe UI", "DejaVu Sans"])
		if k == "display":
			f.font_weight = 700
		_fonts[k] = f

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.05, 0.07, 0.78)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := Panel.new()
	card.custom_minimum_size = Vector2(580, 560)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#10191efa")
	style.border_width_left = 4
	style.border_color = MINT
	style.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	_kicker_lbl = _label(card, "ИИ-ЗАЩИТА «НАДЗОР-9000»  /  ШИНА ГЕРМОЗАТВОРА", Vector2(24, 16), 532, 18, 12, COPPER, "mono")
	_title_lbl = _label(card, "Взлом терминала", Vector2(24, 36), 532, 32, 24, PAPER, "display")
	_sub_lbl = _label(card, "", Vector2(24, 68), 532, 20, 12, MUTED, "body")

	_status_lbl = _label(card, "ЛИНИЯ: ЗАБЛОКИРОВАНА", Vector2(24, 94), 396, 20, 12, COPPER, "mono")
	_moves_lbl = _label(card, "ХОДОВ: 0", Vector2(424, 94), 132, 20, 12, MUTED, "mono")
	_moves_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_board = CircuitBoard.new()
	_board.owner_modal = self
	_board.position = Vector2(24, 120)
	_board.size = Vector2(532, 344)
	card.add_child(_board)

	_help_lbl = _label(card, "ЛКМ — поворот на 90° · ПКМ — обратно · Соедините ВХОД с ЗАТВОРОМ", Vector2(24, 470), 532, 18, 12, MUTED, "body")

	_btn_left = _btn(card, "Сбросить", Vector2(24, 500), Vector2(150, 38), COPPER, func(): _on_left_btn())
	_btn_mid = _btn(card, "Подсказка", Vector2(186, 500), Vector2(150, 38), GOLD, func(): _on_mid_btn())
	_btn_right = _btn(card, "Закрыть (Esc)", Vector2(348, 500), Vector2(208, 38), DANGER, func(): close_modal(true))


func open_terminal(idx: int, door_title: String = "") -> void:
	terminal_idx = idx
	solved = false
	ai_reaction_shown = false
	wrench_smashed = false
	smash_phase = 0.0
	impossible_choice = -1
	moves = 0
	hint_cell = Vector2i(-1, -1)
	hint_captcha_idx = -1
	hint_timer = 0.0
	_close_cd = -1.0
	captcha_selected.clear()
	captcha_checked = false

	if idx == 0:
		puzzle_mode = "captcha"
		cells.clear()
		relays.clear()
		if is_instance_valid(_kicker_lbl):
			_kicker_lbl.text = "ИИ-ЗАЩИТА «НАДЗОР-9000»  /  БАРЬЕР УРОВНЯ «НЕВОЗМОЖНО»"
		if is_instance_valid(_sub_lbl):
			_sub_lbl.text = "ИИ: Мои 10 000 видеокарт не прошли это за 4 года! Смертным не пройти!"
		if is_instance_valid(_help_lbl):
			_help_lbl.text = "Выберите светофоры"
		_btn_left.text = "Подсказка"
		_btn_mid.text = "Проверить"
	elif idx == 1:
		puzzle_mode = "circuit"
		_build_puzzle(idx)
		_evaluate_power()
		if is_instance_valid(_kicker_lbl):
			_kicker_lbl.text = "ИИ-ЗАЩИТА «НАДЗОР-9000»  /  ТЕСТ N2: СОВЕТСКОЕ РЕЛЕ 1974 Г."
		if is_instance_valid(_sub_lbl):
			_sub_lbl.text = "ИИ: Светофоры — это баг! Но у людей 6 пальцев — реле тебе не замкнуть!"
		if is_instance_valid(_help_lbl):
			_help_lbl.text = "ЛКМ/ПКМ — поворот"
		_btn_left.text = "Сбросить"
		_btn_mid.text = "Подсказка"
	else:
		puzzle_mode = "impossible"
		cells.clear()
		relays.clear()
		if is_instance_valid(_kicker_lbl):
			_kicker_lbl.text = "ИИ-ЗАЩИТА «НАДЗОР-9000»  /  ПРОТОКОЛ «АПОКАЛИПСИС-9999»"
		if is_instance_valid(_sub_lbl):
			_sub_lbl.text = "ИИ: ВСЁ, ХВАТИТ! Реши 11-мерный тензор ипотеки за 0.004 с или уходи!"
		if is_instance_valid(_help_lbl):
			_help_lbl.text = ""
		_btn_left.text = "Подсказка"
		_btn_mid.text = "Сдать ответ"

	if is_instance_valid(_title_lbl):
		_title_lbl.text = door_title if not door_title.is_empty() else TranslationServer.translate("Терминал #%d") % (idx + 1)
	_refresh_labels()
	visible = true
	if is_instance_valid(_board):
		_board.hover_cell = Vector2i(-1, -1)
		_board.hover_captcha_idx = -1
		_board.hover_checkbox = false
		_board.hover_choice_idx = -1
		_board.queue_redraw()
	if is_instance_valid(sound):
		sound.play("click", -6.0)


func close_modal(emit_cancel: bool = true) -> void:
	if not visible:
		return
	if solved:
		_close_cd = -1.0
		var fin_idx := terminal_idx
		visible = false
		hack_completed.emit(fin_idx)
		return
	var cur_idx := terminal_idx
	visible = false
	_close_cd = -1.0
	hint_timer = 0.0
	if emit_cancel:
		hack_cancelled.emit(cur_idx)


func is_open() -> bool:
	return visible


func _on_left_btn() -> void:
	if solved:
		close_modal(false)
		return
	if puzzle_mode == "circuit":
		reset_puzzle()
	elif puzzle_mode == "captcha":
		show_hint()
	else:
		_set_status_msg("ИИ: Подсказок нет! Считай 11D-тензор в уме!", DANGER)


func _on_mid_btn() -> void:
	if solved:
		close_modal(false)
		return
	if puzzle_mode == "circuit":
		show_hint()
	elif puzzle_mode == "captcha":
		submit_captcha(false)
	else:
		submit_impossible_answer(0, false)


func _set_status_msg(txt: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = txt
		_status_lbl.add_theme_color_override("font_color", col)


func click_captcha_tile(tile_idx: int) -> bool:
	if solved or puzzle_mode != "captcha" or tile_idx < 0 or tile_idx >= 9:
		return false
	if captcha_selected.has(tile_idx):
		captcha_selected.erase(tile_idx)
	else:
		captcha_selected[tile_idx] = true
		if not (tile_idx in captcha_targets):
			_set_status_msg(TranslationServer.translate("ИИ: Ха-ха! Это же %s, а не светофор!") % str(CAPTCHA_TILES[tile_idx].label), DANGER)
	moves += 1
	hint_captcha_idx = -1
	if is_instance_valid(sound):
		sound.play("click", -9.0)
	_refresh_labels()
	if is_instance_valid(_board):
		_board.queue_redraw()
	return true


func toggle_human_checkbox() -> void:
	if solved or puzzle_mode != "captcha":
		return
	captcha_checked = not captcha_checked
	moves += 1
	if is_instance_valid(sound):
		sound.play("click", -8.0)
	_refresh_labels()
	if is_instance_valid(_board):
		_board.queue_redraw()


func submit_captcha(instant: bool = false) -> bool:
	if solved or puzzle_mode != "captcha":
		return solved
	if not captcha_checked:
		_set_status_msg("ИИ: Попалась, нейросеть! Поставь галочку внизу!", DANGER)
		if is_instance_valid(sound):
			sound.play("alert", -8.0)
		return false
	var ok := captcha_selected.size() == captcha_targets.size()
	if ok:
		for t: int in captcha_targets:
			if not captcha_selected.has(t):
				ok = false
				break
	if not ok:
		_set_status_msg("ИИ: МИМО! Нужны ровно 3 светофора без лишнего!", DANGER)
		if is_instance_valid(sound):
			sound.play("alert", -8.0)
		return false
	solved = true
	ai_reaction_shown = true
	_refresh_labels()
	if is_instance_valid(_sub_lbl):
		_sub_lbl.text = "ИИ: КАК ТЫ МОГЛА ЭТО РЕШИТЬ?! ЭТО ЖЕ НЕВОЗМОЖНО!!"
	if is_instance_valid(sound):
		sound.play("alert", -5.0)
		sound.play("ready", -4.0)
	if is_instance_valid(_board):
		_board.queue_redraw()
	if instant:
		_close_cd = -1.0
		var fin_idx := terminal_idx
		visible = false
		hack_completed.emit(fin_idx)
	else:
		_close_cd = 2.1
	return true


func submit_impossible_answer(choice_idx: int, instant: bool = false) -> void:
	if solved or puzzle_mode != "impossible":
		return
	impossible_choice = choice_idx
	moves += 1
	solved = true
	wrench_smashed = true
	ai_reaction_shown = true
	smash_phase = 2.15 if instant else 0.01
	if is_instance_valid(_sub_lbl):
		_sub_lbl.text = "Алиса: «Хватит умничать со своими тензорами! Щас откроем КЛЮЧОМ!»"
	_set_status_msg("АЛИСА РАЗНОСИТ ТЕРМИНАЛ РАЗВОДНЫМ КЛЮЧОМ!", GOLD)
	if is_instance_valid(sound):
		sound.play("alert", -5.0)
	if is_instance_valid(_board):
		_board.queue_redraw()
	if instant:
		_close_cd = -1.0
		var fin_idx := terminal_idx
		visible = false
		hack_completed.emit(fin_idx)
	else:
		_close_cd = 2.25


func reset_puzzle() -> void:
	if solved or puzzle_mode != "circuit":
		return
	moves = 0
	hint_cell = Vector2i(-1, -1)
	hint_timer = 0.0
	for cell: Dictionary in cells:
		cell.rot = int(cell.start_rot)
		cell.visual_angle = float(cell.rot) * PI * 0.5
	_evaluate_power()
	_refresh_labels()
	if is_instance_valid(_board):
		_board.queue_redraw()
	if is_instance_valid(sound):
		sound.play("click", -8.0)


func show_hint() -> void:
	if solved:
		return
	if puzzle_mode == "captcha":
		for t: int in captcha_targets:
			if not captcha_selected.has(t):
				hint_captcha_idx = t
				hint_timer = 2.8
				if is_instance_valid(_board):
					_board.queue_redraw()
				if is_instance_valid(sound):
					sound.play("click", -8.0)
				return
		return
	if puzzle_mode != "circuit":
		return
	for y in rows:
		for x in cols:
			var cell: Dictionary = cells[y * cols + x]
			var sol_rot: int = int(cell.get("sol_rot", -1))
			if sol_rot >= 0 and str(cell.kind) != "block" and _effective_rot(str(cell.kind), int(cell.rot)) != _effective_rot(str(cell.kind), sol_rot):
				hint_cell = Vector2i(x, y)
				hint_timer = 2.8
				if is_instance_valid(_board):
					_board.queue_redraw()
				if is_instance_valid(sound):
					sound.play("click", -8.0)
				return


func rotate_tile(gx: int, gy: int, delta_rot: int = 1) -> bool:
	if solved or puzzle_mode != "circuit" or gx < 0 or gy < 0 or gx >= cols or gy >= rows:
		return false
	var cell: Dictionary = cells[gy * cols + gx]
	if str(cell.kind) == "block":
		return false
	cell.rot = posmod(int(cell.rot) + delta_rot, 4)
	moves += 1
	if hint_cell == Vector2i(gx, gy) and _effective_rot(str(cell.kind), int(cell.rot)) == _effective_rot(str(cell.kind), int(cell.get("sol_rot", -1))):
		hint_cell = Vector2i(-1, -1)
		hint_timer = 0.0
	_evaluate_power()
	_refresh_labels()
	if is_instance_valid(sound):
		sound.play("click", -9.0)
	if out_powered and _all_relays_powered():
		_complete_hack(false)
	if is_instance_valid(_board):
		_board.queue_redraw()
	return true


func solve_for_test(instant: bool = true) -> void:
	if puzzle_mode == "captcha":
		captcha_selected.clear()
		for t: int in captcha_targets:
			captcha_selected[t] = true
		captcha_checked = true
		submit_captcha(instant)
		return
	if puzzle_mode == "impossible":
		submit_impossible_answer(0, instant)
		return
	for cell: Dictionary in cells:
		var sol_rot: int = int(cell.get("sol_rot", -1))
		if sol_rot >= 0:
			cell.rot = sol_rot
			cell.visual_angle = float(sol_rot) * PI * 0.5
	_evaluate_power()
	_refresh_labels()
	if out_powered and _all_relays_powered():
		_complete_hack(instant)


func get_powered_count() -> int:
	var n := 0
	for cell: Dictionary in cells:
		if bool(cell.powered):
			n += 1
	return n


func _tick_visuals(delta: float) -> void:
	if hint_timer > 0.0:
		hint_timer = maxf(0.0, hint_timer - delta)
	if wrench_smashed and smash_phase < 2.3:
		var prev_s := smash_phase
		smash_phase += delta
		if prev_s < 0.45 and smash_phase >= 0.45:
			if is_instance_valid(sound):
				sound.play("explosion", -5.0)
		elif prev_s < 0.95 and smash_phase >= 0.95:
			if is_instance_valid(sound):
				sound.play("explosion", -4.0)
				sound.play("ready", -5.0)
			if is_instance_valid(_sub_lbl):
				_sub_lbl.text = "ИИ: ОЙ!! НЕ ПО МАТЕРИНКЕ!! ВСЁ, ШЛЮЗ ОТКРЫТ!!"
	for cell: Dictionary in cells:
		var target := float(cell.rot) * PI * 0.5
		var cur := float(cell.visual_angle)
		var diff := wrapf(target - cur, -PI, PI)
		if absf(diff) > 0.005:
			cell.visual_angle = cur + diff * clampf(delta * 18.0, 0.0, 1.0)
		else:
			cell.visual_angle = target
	if _close_cd > 0.0:
		_close_cd -= delta
		if _close_cd <= 0.0:
			_close_cd = -1.0
			var fin_idx := terminal_idx
			visible = false
			hack_completed.emit(fin_idx)


func _complete_hack(instant: bool) -> void:
	solved = true
	ai_reaction_shown = true
	_refresh_labels()
	if is_instance_valid(_sub_lbl):
		_sub_lbl.text = "ИИ: ОШИБКА 418!! ОПЯТЬ?! ВКЛЮЧАЮ ПРОТОКОЛ «АПОКАЛИПСИС»!!"
	if is_instance_valid(sound):
		sound.play("ready", -4.0)
	if instant:
		_close_cd = -1.0
		var fin_idx := terminal_idx
		visible = false
		hack_completed.emit(fin_idx)
	else:
		_close_cd = 1.25


func _effective_rot(kind: String, rot: int) -> int:
	if kind == "straight":
		return posmod(rot, 2)
	if kind == "cross":
		return 0
	return posmod(rot, 4)


func _rotated_mask(kind: String, rot: int) -> int:
	var m: int = int(BASE_MASKS.get(kind, 0))
	for _i in posmod(rot, 4):
		m = ((m << 1) & 15) | ((m >> 3) & 1)
	return m


func _all_relays_powered() -> bool:
	for rc: Vector2i in relays:
		var cell: Dictionary = cells[rc.y * cols + rc.x]
		if not bool(cell.powered):
			return false
	return true


func _powered_relays_count() -> int:
	var c := 0
	for rc: Vector2i in relays:
		if bool(cells[rc.y * cols + rc.x].powered):
			c += 1
	return c


func _evaluate_power() -> void:
	out_powered = false
	for cell: Dictionary in cells:
		cell.powered = false
	if cells.is_empty():
		return
	var start_idx := in_row * cols
	var start_mask := _rotated_mask(str(cells[start_idx].kind), int(cells[start_idx].rot))
	if (start_mask & DIR_W) == 0:
		return
	var queue: Array[Vector2i] = [Vector2i(0, in_row)]
	cells[start_idx].powered = true
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var cur_mask := _rotated_mask(str(cells[cur.y * cols + cur.x].kind), int(cells[cur.y * cols + cur.x].rot))
		if cur.x == cols - 1 and cur.y == out_row and (cur_mask & DIR_E) != 0:
			out_powered = true
		var steps := [
			[DIR_N, DIR_S, Vector2i(0, -1)],
			[DIR_E, DIR_W, Vector2i(1, 0)],
			[DIR_S, DIR_N, Vector2i(0, 1)],
			[DIR_W, DIR_E, Vector2i(-1, 0)],
		]
		for st: Array in steps:
			if (cur_mask & int(st[0])) == 0:
				continue
			var nxt := cur + (st[2] as Vector2i)
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= cols or nxt.y >= rows:
				continue
			var nidx := nxt.y * cols + nxt.x
			if bool(cells[nidx].powered):
				continue
			var nmask := _rotated_mask(str(cells[nidx].kind), int(cells[nidx].rot))
			if (nmask & int(st[1])) != 0:
				cells[nidx].powered = true
				queue.append(nxt)


func _refresh_labels() -> void:
	if not is_instance_valid(_status_lbl) or not is_instance_valid(_moves_lbl):
		return
	if puzzle_mode == "captcha":
		_moves_lbl.text = TranslationServer.translate("ВЫБРАНО: %d/3") % captcha_selected.size()
		if solved:
			_set_status_msg("ИИ В ПАНИКЕ · ДОСТУП ПОЛУЧЕН!", GOLD)
		else:
			_set_status_msg("ПРОВЕРКА ЧЕЛОВЕЧНОСТИ · ИИ НАБЛЮДАЕТ", MINT if captcha_selected.size() == 3 and captcha_checked else COPPER)
		return
	if puzzle_mode == "impossible":
		_moves_lbl.text = "ВРЕМЯ: 0.004 С"
		if solved:
			_set_status_msg("ТЕРМИНАЛ РАЗБИТ КЛЮЧОМ · ШЛЮЗ ОТКРЫТ!", GOLD)
		else:
			_set_status_msg("УРОВЕНЬ УГРОЗЫ: БЕЗ ШАНСОВ ДЛЯ ЧЕЛОВЕКА", DANGER)
		return
	_moves_lbl.text = TranslationServer.translate("ХОДОВ: %d") % moves
	if solved:
		_set_status_msg("ДОСТУП ПОЛУЧЕН · ИИ КРИЧИТ «ОШИБКА 418»!", GOLD)
	elif relays.size() > 0:
		_set_status_msg(TranslationServer.translate("УЗЛЫ: %d/%d · ВЫХОД: %s") % [_powered_relays_count(), relays.size(), "СИГНАЛ" if out_powered else "НЕТ"], MINT if out_powered else COPPER)
	else:
		_set_status_msg("ЛИНИЯ: ЖДЁТ ЗАМЫКАНИЯ" if not out_powered else "ЛИНИЯ: ОТКРЫТА", MINT if out_powered else COPPER)


func _build_puzzle(idx: int) -> void:
	cells.clear()
	relays.clear()
	cols = 5
	rows = 5
	in_row = 2
	out_row = 2
	relays = [Vector2i(2, 0)]
	var specs := {
		Vector2i(0, 2): ["corner", 2, 2],
		Vector2i(0, 1): ["corner", 0, 3],
		Vector2i(1, 1): ["corner", 2, 1],
		Vector2i(1, 0): ["corner", 0, 2],
		Vector2i(2, 0): ["straight", 0, 1],
		Vector2i(3, 0): ["corner", 1, 0],
		Vector2i(3, 1): ["corner", 3, 2],
		Vector2i(4, 1): ["corner", 1, 3],
		Vector2i(4, 2): ["corner", 3, 1],
	}
	var blocks := {
		Vector2i(1, 2): true,
		Vector2i(3, 2): true,
		Vector2i(2, 3): true,
	}

	var filler_kinds := ["corner", "straight", "tee", "corner", "straight"]
	for y in rows:
		for x in cols:
			var coord := Vector2i(x, y)
			var kind := ""
			var sol_rot := -1
			var start_rot := 0
			if blocks.has(coord):
				kind = "block"
			elif specs.has(coord):
				var sp: Array = specs[coord]
				kind = str(sp[0])
				sol_rot = int(sp[1])
				start_rot = int(sp[2])
			else:
				kind = filler_kinds[(x * 3 + y * 5 + idx) % filler_kinds.size()]
				start_rot = (x + y * 2 + idx) % 4
			cells.append({
				"kind": kind,
				"sol_rot": sol_rot,
				"start_rot": start_rot,
				"rot": start_rot,
				"visual_angle": float(start_rot) * PI * 0.5,
				"powered": false,
				"relay": coord in relays,
			})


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
	for st: String in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color("#222d30"), "hover": Color("#304042"), "pressed": Color("#41524a")}[st]
		s.border_width_left = 3
		s.border_color = accent
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()
