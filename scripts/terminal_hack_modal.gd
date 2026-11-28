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

const FLAVOR_LINES := [
	"Защита уровня «Тройка без баланса» · проверни шину до зелёного сигнала",
	"Узел усиления Ордена · пропусти ток через контрольный ретранслятор",
	"Глубинный бункер · запитай оба узла и дотяни магистраль до выхода",
]

class CircuitBoard extends Control:
	var owner_modal: Control
	var hover_cell := Vector2i(-1, -1)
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
		if event is InputEventMouseMotion:
			var next_hover := _cell_at(event.position)
			if next_hover != hover_cell:
				hover_cell = next_hover
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed:
			var c := _cell_at(event.position)
			if c.x >= 0 and c.y >= 0:
				if event.button_index == MOUSE_BUTTON_LEFT:
					owner_modal.rotate_tile(c.x, c.y, 1)
					accept_event()
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					owner_modal.rotate_tile(c.x, c.y, -1)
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

	func _draw() -> void:
		if not is_instance_valid(owner_modal) or owner_modal.cells.is_empty():
			return
		var g := _grid_rect()
		var cw := g.size.x / float(owner_modal.cols)
		var ch := g.size.y / float(owner_modal.rows)
		var board_col := Color("#0a1216")
		draw_rect(Rect2(g.position - Vector2(6, 6), g.size + Vector2(12, 12)), board_col)
		draw_rect(Rect2(g.position - Vector2(6, 6), g.size + Vector2(12, 12)), MINT if owner_modal.solved else Color("#2d434a"), false, 2.0)

		# Input port on the left and Output port on the right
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
			draw_string(font, in_p + Vector2(-54, -12), "ВХОД", HORIZONTAL_ALIGNMENT_LEFT, 50, 10, TRACE_ON)
			draw_string(font, out_p + Vector2(10, -12), "ЗАТВОР", HORIZONTAL_ALIGNMENT_LEFT, 58, 10, out_col)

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
						draw_string(font, center + Vector2(-16, -minf(cw, ch) * 0.28), "УЗЕЛ", HORIZONTAL_ALIGNMENT_CENTER, 32, 9, rc)


var sound: Node = null
var terminal_idx := -1
var solved := false
var moves := 0
var cols := 4
var rows := 4
var in_row := 1
var out_row := 2
var out_powered := false
var cells: Array[Dictionary] = []
var relays: Array[Vector2i] = []
var hint_cell := Vector2i(-1, -1)
var hint_timer := 0.0

var _fonts := {}
var _title_lbl: Label
var _sub_lbl: Label
var _status_lbl: Label
var _moves_lbl: Label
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

	_label(card, "ТЕРМИНАЛ МЕТРОПОЛИТЕНА  /  ШИНА ГЕРМОЗАТВОРА", Vector2(24, 16), 532, 18, 12, COPPER, "mono")
	_title_lbl = _label(card, "Взлом терминала", Vector2(24, 36), 532, 32, 24, PAPER, "display")
	_sub_lbl = _label(card, FLAVOR_LINES[0], Vector2(24, 68), 532, 20, 12, MUTED, "body")

	_status_lbl = _label(card, "ЛИНИЯ: ЗАБЛОКИРОВАНА", Vector2(24, 94), 350, 20, 13, COPPER, "mono")
	_moves_lbl = _label(card, "ХОДОВ: 0", Vector2(390, 94), 166, 20, 13, MUTED, "mono")
	_moves_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_board = CircuitBoard.new()
	_board.owner_modal = self
	_board.position = Vector2(24, 120)
	_board.size = Vector2(532, 344)
	card.add_child(_board)

	_label(card, "ЛКМ — поворот на 90° · ПКМ — обратно · Соедините ВХОД с ЗАТВОРОМ", Vector2(24, 470), 532, 18, 12, MUTED, "body")

	_btn(card, "Сбросить", Vector2(24, 500), Vector2(150, 38), COPPER, func(): reset_puzzle())
	_btn(card, "Подсказка", Vector2(186, 500), Vector2(150, 38), GOLD, func(): show_hint())
	_btn(card, "Закрыть (Esc)", Vector2(348, 500), Vector2(208, 38), DANGER, func(): close_modal(true))


func open_terminal(idx: int, door_title: String = "") -> void:
	terminal_idx = idx
	solved = false
	moves = 0
	hint_cell = Vector2i(-1, -1)
	hint_timer = 0.0
	_close_cd = -1.0
	_build_puzzle(idx)
	_evaluate_power()
	if is_instance_valid(_title_lbl):
		_title_lbl.text = door_title if not door_title.is_empty() else "Терминал #%d" % (idx + 1)
	if is_instance_valid(_sub_lbl):
		_sub_lbl.text = FLAVOR_LINES[posmod(idx, FLAVOR_LINES.size())]
	_refresh_labels()
	visible = true
	if is_instance_valid(_board):
		_board.hover_cell = Vector2i(-1, -1)
		_board.queue_redraw()
	if is_instance_valid(sound):
		sound.play("click", -6.0)


func close_modal(emit_cancel: bool = true) -> void:
	if not visible:
		return
	var cur_idx := terminal_idx
	visible = false
	_close_cd = -1.0
	hint_timer = 0.0
	if emit_cancel and not solved:
		hack_cancelled.emit(cur_idx)


func is_open() -> bool:
	return visible


func reset_puzzle() -> void:
	if solved:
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
	if solved or gx < 0 or gy < 0 or gx >= cols or gy >= rows:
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
	_refresh_labels()
	if is_instance_valid(sound):
		sound.play("ready", -4.0)
	if instant:
		_close_cd = -1.0
		var fin_idx := terminal_idx
		visible = false
		hack_completed.emit(fin_idx)
	else:
		_close_cd = 0.65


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
	_moves_lbl.text = "ХОДОВ: %d" % moves
	if solved:
		_status_lbl.text = "ДОСТУП ПОЛУЧЕН · ГЕРМОЗАТВОР РАЗБЛОКИРОВАН"
		_status_lbl.add_theme_color_override("font_color", GOLD)
	elif relays.size() > 0:
		_status_lbl.text = "УЗЛЫ: %d/%d · ВЫХОД: %s" % [_powered_relays_count(), relays.size(), "СИГНАЛ" if out_powered else "НЕТ"]
		_status_lbl.add_theme_color_override("font_color", MINT if out_powered else COPPER)
	else:
		_status_lbl.text = "ЛИНИЯ: ЖДЁТ ЗАМЫКАНИЯ" if not out_powered else "ЛИНИЯ: ОТКРЫТА"
		_status_lbl.add_theme_color_override("font_color", MINT if out_powered else COPPER)


func _build_puzzle(idx: int) -> void:
	cells.clear()
	relays.clear()
	var specs := {}
	var blocks := {}
	if idx == 0:
		cols = 4
		rows = 4
		in_row = 1
		out_row = 2
		specs = {
			Vector2i(0, 1): ["corner", 1, 1],
			Vector2i(0, 2): ["corner", 3, 1],
			Vector2i(1, 2): ["corner", 2, 0],
			Vector2i(1, 1): ["corner", 0, 3],
			Vector2i(2, 1): ["straight", 0, 1],
			Vector2i(3, 1): ["corner", 1, 2],
			Vector2i(3, 2): ["corner", 3, 2],
		}
		blocks[Vector2i(2, 2)] = true
	elif idx == 1:
		cols = 5
		rows = 5
		in_row = 2
		out_row = 2
		relays = [Vector2i(2, 0)]
		specs = {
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
		blocks[Vector2i(1, 2)] = true
		blocks[Vector2i(3, 2)] = true
		blocks[Vector2i(2, 3)] = true
	else:
		cols = 5
		rows = 5
		in_row = 0
		out_row = 4
		relays = [Vector2i(2, 1), Vector2i(2, 3)]
		specs = {
			Vector2i(0, 0): ["straight", 0, 0],
			Vector2i(1, 0): ["corner", 1, 3],
			Vector2i(1, 1): ["corner", 3, 1],
			Vector2i(2, 1): ["straight", 0, 1],
			Vector2i(3, 1): ["corner", 1, 0],
			Vector2i(3, 2): ["corner", 2, 0],
			Vector2i(2, 2): ["corner", 0, 2],
			Vector2i(2, 3): ["straight", 1, 0],
			Vector2i(2, 4): ["corner", 3, 1],
			Vector2i(3, 4): ["straight", 0, 1],
			Vector2i(4, 4): ["straight", 0, 1],
		}
		blocks[Vector2i(0, 2)] = true
		blocks[Vector2i(4, 2)] = true
		blocks[Vector2i(1, 3)] = true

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
