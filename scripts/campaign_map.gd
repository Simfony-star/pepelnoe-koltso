extends Control

# Interactive Moscow Metro Map screen in the official Artemy Lebedev Moscow Metro style
# (smooth Q-curve tracks, outward station ticks, twin-ring interchange capsule,
#  borderless 2-line typography) adapted cleanly to dark tactical UI.

signal back_requested()
signal briefing_requested(mission_id: String, launch_after: bool)
signal quick_start_requested(mission_id: String)
signal finale_replay_requested()

const CampaignData := preload("res://scripts/campaign_data.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")
const ART_SHADER := preload("res://scripts/briefing_art.gdshader")
const MAP_BG_PATH := "res://assets/campaign/moscow_tactical_bg.jpg"

const PAPER := Color("#f6eed9")
const MUTED := Color("#b7c7c2")
const BLUE_LINE := Color("#2ca4ff")
const RED_LINE := Color("#f05442")
const GOLD_UI := Color("#ffd166")
const GREEN_UI := Color("#42d99b")
const PRIM_OBJ := Color("#f5cf47")
const PRIM_TXT := Color("#ffe68a")
const SEC_OBJ := Color("#4ae08a")
const SEC_TXT := Color("#aef5c8")

static var _svg_cache: Dictionary = {}
static var _track_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}

var content: Control
var map_canvas: Control
var station_buttons: Dictionary = {}
var dossier_panel: Panel
var preview_rect: TextureRect
var preview_mat: ShaderMaterial
var preview_stamp: Control
var count_lbl: Label
var filter_buttons: Array[Button] = []

var selected_id := "z1"
var f7_faction := 0
var hovered_id := ""
var line_filter := -1 # -1 = all, 0 = blue, 1 = red
var progress: Dictionary = {}
var anim_t := 0.0
var _fonts := {}
var _tex_cache: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit_content)
	_build_fonts()
	_build_shell()
	refresh()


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


func _fit_content() -> void:
	if content == null:
		return
	var zoom := minf(size.x / 1280.0, size.y / 720.0)
	content.scale = Vector2.ONE * zoom
	content.position = (size - Vector2(1280.0, 720.0) * zoom) * 0.5


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#081015")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	content = Control.new()
	content.name = "MetroLayout"
	content.size = Vector2(1280, 720)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)

	# Top tactical header bar
	var top := Panel.new()
	top.position = Vector2(28, 20)
	top.size = Vector2(1224, 62)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_st := StyleBoxFlat.new()
	top_st.bg_color = Color("#0e1a22f2")
	top_st.border_width_bottom = 2
	top_st.border_color = Color("#2d4754")
	top.add_theme_stylebox_override("panel", top_st)
	content.add_child(top)

	_make_label(top, "СХЕМА МОСКОВСКОГО МЕТРО   /   СЮЖЕТНАЯ КАМПАНИЯ", Vector2(20, 6), Vector2(620, 20), 12, BLUE_LINE, "mono")
	_make_label(top, "ВЫБОР ОПЕРАЦИИ", Vector2(20, 24), Vector2(360, 32), 24, PAPER, "headline")

	var f_names := ["Все ветки", "Синяя · Самокат", "Красная · Орден"]
	var f_vals := [-1, 0, 1]
	filter_buttons.clear()
	for i in 3:
		var fv: int = f_vals[i]
		var fb := _make_btn(top, "Filter_%d" % i, f_names[i], Vector2(410 + i * 164, 14), Vector2(156, 34), BLUE_LINE if fv == 0 else (RED_LINE if fv == 1 else GOLD_UI), func():
			line_filter = fv
			_update_filter_styles()
			_rebuild_station_nodes()
			if is_instance_valid(map_canvas): map_canvas.queue_redraw())
		fb.add_theme_font_size_override("font_size", 13)
		filter_buttons.append(fb)

	count_lbl = _make_label(top, "Пройдено: 0 / 7", Vector2(920, 16), Vector2(174, 30), 13, GREEN_UI, "mono")
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_make_btn(top, "BackMenu", "В меню", Vector2(1110, 13), Vector2(100, 36), RED_LINE, func(): back_requested.emit())

	# Left interactive metro map canvas (780 x 594; map = 780x560, legend = 34px)
	var map_frame := Panel.new()
	map_frame.position = Vector2(28, 98)
	map_frame.size = Vector2(780, 594)
	map_frame.clip_contents = true
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mf_st := StyleBoxFlat.new()
	mf_st.bg_color = Color("#0b141b")
	mf_st.border_width_left = 3
	mf_st.border_width_top = 1
	mf_st.border_width_right = 1
	mf_st.border_width_bottom = 1
	mf_st.border_color = Color("#27404e")
	map_frame.add_theme_stylebox_override("panel", mf_st)
	content.add_child(map_frame)

	map_canvas = Control.new()
	map_canvas.name = "MetroCanvas"
	map_canvas.position = Vector2(0, 0)
	map_canvas.size = Vector2(780, 560)
	map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	map_canvas.draw.connect(_draw_metro_map)
	map_frame.add_child(map_canvas)

	# Footer strip
	var footer := ColorRect.new()
	footer.position = Vector2(0, 560)
	footer.size = Vector2(780, 34)
	footer.color = Color("#091117")
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_frame.add_child(footer)
	_make_label(footer, "ЛИНИЯ 1: СИНДИКАТ (Z1–Z6)   ·   ЛИНИЯ 2: ОРДЕН (M1–M6)   ·   ФИНАЛ: КРЕМЛЬ (F7)", Vector2(18, 6), Vector2(744, 22), 11, MUTED, "mono")

	# Right dossier panel (428 x 594)
	dossier_panel = Panel.new()
	dossier_panel.name = "DossierPanel"
	dossier_panel.position = Vector2(824, 98)
	dossier_panel.size = Vector2(428, 594)
	dossier_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d_st := StyleBoxFlat.new()
	d_st.bg_color = Color("#101d25f5")
	d_st.border_width_left = 4
	d_st.border_width_top = 1
	d_st.border_width_right = 1
	d_st.border_width_bottom = 1
	d_st.border_color = BLUE_LINE
	dossier_panel.add_theme_stylebox_override("panel", d_st)
	content.add_child(dossier_panel)

	_update_filter_styles()
	_rebuild_station_nodes()
	_fit_content()


func refresh() -> void:
	progress = CampaignStore.load_progress()
	f7_faction = clampi(int(progress.get("last_faction", f7_faction)), 0, 1)
	if selected_id.is_empty() or not bool(CampaignData.get_mission(selected_id).get("playable", false)):
		selected_id = str(progress.get("last_mission", "z1"))
		if not bool(CampaignData.get_mission(selected_id).get("playable", false)):
			selected_id = "z1"
	if is_instance_valid(count_lbl):
		var active_done := 0
		var active_total := 0
		for cm: Dictionary in CampaignData.MISSIONS:
			if bool(cm.get("playable", false)):
				active_total += 1
				if CampaignStore.is_completed(str(cm.id), progress):
					active_done += 1
		count_lbl.text = TranslationServer.translate("Пройдено: %d / %d") % [active_done, active_total]
	_rebuild_station_nodes()
	_rebuild_dossier()
	if is_instance_valid(map_canvas):
		map_canvas.queue_redraw()


func _update_filter_styles() -> void:
	var vals := [-1, 0, 1]
	for i in mini(filter_buttons.size(), vals.size()):
		var active: bool = line_filter == vals[i]
		var fb: Button = filter_buttons[i]
		var acc := BLUE_LINE if vals[i] == 0 else (RED_LINE if vals[i] == 1 else GOLD_UI)
		fb.add_theme_color_override("font_color", PAPER if active else MUTED)
		var st := fb.get_theme_stylebox("normal") as StyleBoxFlat
		if st != null:
			st.bg_color = Color("#1e323d") if active else Color("#121e25")
			st.border_color = acc if active else Color("#354b56")


func _rebuild_station_nodes() -> void:
	for b: Variant in station_buttons.values():
		if is_instance_valid(b):
			(b as Node).queue_free()
	station_buttons.clear()
	if not is_instance_valid(map_canvas):
		return

	for m: Dictionary in CampaignData.MISSIONS:
		var f: int = int(m.faction)
		var is_fin := bool(m.get("is_finale", false))
		if line_filter >= 0 and not is_fin and f != line_filter:
			continue
		var mid := str(m.id)
		var pos: Vector2 = m.map_pos
		var playable := bool(m.get("playable", false))
		var unlocked := CampaignStore.is_unlocked(mid, f, int(m.index), progress)
		var done := CampaignStore.is_completed(mid, progress)
		var btn := Button.new()
		btn.name = "Station_%s" % mid
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if is_fin:
			btn.position = pos - Vector2(37, 21)
			btn.size = Vector2(74, 42)
		else:
			btn.position = pos - Vector2(18, 18)
			btn.size = Vector2(36, 36)
		if is_fin and not unlocked:
			btn.tooltip_text = "F7 · ЗАСЕКРЕЧЕНО (пройдите любую ветку до конца)"
		elif not playable:
			btn.tooltip_text = TranslationServer.translate("%s · %s (Временно закрыто — кампания Ордена в разработке)") % [str(m.code), str(m.title)]
		elif not unlocked:
			btn.tooltip_text = "%s · %s" % [String(TranslationServer.translate("%s · ЗАКРЫТО")) % str(m.code), String(TranslationServer.translate(str(m.title)))]
		else:
			btn.tooltip_text = "%s · %s (%s)" % [str(m.code), str(m.title), str(m.location)]
		btn.mouse_entered.connect(func():
			hovered_id = mid
			if is_instance_valid(map_canvas): map_canvas.queue_redraw())
		btn.mouse_exited.connect(func():
			if hovered_id == mid:
				hovered_id = ""
				if is_instance_valid(map_canvas): map_canvas.queue_redraw())
		btn.pressed.connect(func():
			selected_id = mid
			_rebuild_dossier()
			_refresh_station_draws()
			if is_instance_valid(map_canvas): map_canvas.queue_redraw())
		btn.draw.connect(_draw_station_node.bind(btn, m, unlocked, done))
		map_canvas.add_child(btn)
		station_buttons[mid] = btn


func _refresh_station_draws() -> void:
	for b: Variant in station_buttons.values():
		if is_instance_valid(b):
			(b as Control).queue_redraw()


static func _get_svg_icon(key: String) -> ImageTexture:
	if _icon_cache.has(key):
		return _icon_cache[key] as ImageTexture
	var svg := ""
	match key:
		"station_done":
			svg = '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24">' \
				+ '<circle cx="12" cy="12" r="10.4" fill="#040a0f" fill-opacity="0.88"/>' \
				+ '<circle cx="12" cy="12" r="8.8" fill="#42d99b"/>' \
				+ '<circle cx="12" cy="12" r="8.1" fill="none" stroke="#a6ffda" stroke-opacity="0.40" stroke-width="0.9"/>' \
				+ '<path d="M 7.3 12.3 L 10.4 15.5 L 16.9 8.7" fill="none" stroke="#08141a" stroke-width="2.55" stroke-linecap="round" stroke-linejoin="round"/>' \
				+ '</svg>'
		"finale_done":
			svg = '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24">' \
				+ '<circle cx="12" cy="12" r="9.8" fill="#040a0f" fill-opacity="0.88"/>' \
				+ '<circle cx="12" cy="12" r="8.2" fill="#42d99b"/>' \
				+ '<path d="M 7.4 12.4 L 10.4 15.4 L 16.8 8.8" fill="none" stroke="#08141a" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>' \
				+ '</svg>'
		"station_halo":
			svg = '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24">' \
				+ '<circle cx="12" cy="12" r="10.4" fill="#ffffff" fill-opacity="0.22" stroke="#ffffff" stroke-opacity="0.92" stroke-width="1.35"/>' \
				+ '</svg>'
		"station_unlocked_0", "station_unlocked_1", "station_unlocked_0_sel", "station_unlocked_1_sel":
			var ring_col := "#2ca4ff" if key.contains("_0") else "#f05442"
			var core_col := "#f6eed9" if key.ends_with("_sel") else ring_col
			svg = '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24">' \
				+ '<circle cx="12" cy="12" r="10.2" fill="#040a0f" fill-opacity="0.82"/>' \
				+ '<circle cx="12" cy="12" r="8.2" fill="#0b141b" stroke="%s" stroke-width="3.0"/>' % ring_col \
				+ '<circle cx="12" cy="12" r="3.4" fill="%s"/>' % core_col \
				+ '</svg>'
		"station_locked":
			svg = '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24">' \
				+ '<circle cx="12" cy="12" r="9.8" fill="#040a0f" fill-opacity="0.80"/>' \
				+ '<circle cx="12" cy="12" r="8.0" fill="#0b141b" stroke="#4b5f6b" stroke-width="2.2"/>' \
				+ '<path d="M 9.6 11.4 V 9.8 A 2.4 2.4 0 0 1 14.4 9.8 V 11.4" fill="none" stroke="#8ba0ad" stroke-width="1.6" stroke-linecap="round"/>' \
				+ '<rect x="8.6" y="11.2" width="6.8" height="5.2" rx="1.1" fill="#8ba0ad"/>' \
				+ '</svg>'
		"badge_prim_done":
			svg = '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 16 16">' \
				+ '<rect x="1.2" y="1.2" width="13.6" height="13.6" rx="2.4" fill="#4f3e0b" stroke="#ffd84d" stroke-width="1.4"/>' \
				+ '<path d="M 4.1 8.3 L 6.8 11.1 L 12.1 5.1" fill="none" stroke="#fff4b8" stroke-width="2.0" stroke-linecap="round" stroke-linejoin="round"/>' \
				+ '</svg>'
		"badge_sec_done":
			svg = '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 16 16">' \
				+ '<rect x="1.2" y="1.2" width="13.6" height="13.6" rx="2.4" fill="#164f30" stroke="#5cf09a" stroke-width="1.35"/>' \
				+ '<path d="M 4.1 8.3 L 6.8 11.1 L 12.1 5.1" fill="none" stroke="#d4ffe6" stroke-width="2.0" stroke-linecap="round" stroke-linejoin="round"/>' \
				+ '</svg>'
		_:
			return null
	var img := Image.new()
	if img.load_svg_from_string(svg) != OK:
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex


func _draw_station_node(btn: Button, m: Dictionary, unlocked: bool, done: bool) -> void:
	var mid := str(m.id)
	var is_sel := mid == selected_id
	var is_hov := mid == hovered_id
	var f: int = int(m.faction)
	var is_fin := bool(m.get("is_finale", false))
	var c := btn.size * 0.5

	if is_fin:
		var fin_col := GREEN_UI if done else GOLD_UI
		if is_sel or is_hov:
			var pulse := 1.0 + 0.08 * sin(anim_t * 5.0)
			var glow_col := Color(fin_col.r, fin_col.g, fin_col.b, 0.35 if is_sel else 0.20)
			btn.draw_arc(Vector2(21, 21), 17.5 * pulse, PI * 0.5, PI * 1.5, 16, glow_col, 3.0, true)
			btn.draw_arc(Vector2(53, 21), 17.5 * pulse, -PI * 0.5, PI * 0.5, 16, glow_col, 3.0, true)
			btn.draw_line(Vector2(21, 21 - 17.5 * pulse), Vector2(53, 21 - 17.5 * pulse), glow_col, 3.0, true)
			btn.draw_line(Vector2(21, 21 + 17.5 * pulse), Vector2(53, 21 + 17.5 * pulse), glow_col, 3.0, true)
		if done:
			var ftex := _get_svg_icon("finale_done")
			if ftex != null:
				btn.draw_texture_rect(ftex, Rect2(c - Vector2(6.5, 6.5), Vector2(13.0, 13.0)), false)
		elif unlocked:
			btn.draw_circle(c, 4.2, GOLD_UI)
		return

	var playable := bool(m.get("playable", false))
	var col := BLUE_LINE if f == 0 else (RED_LINE if playable else Color("#6e5351"))
	if not playable and not is_fin:
		if is_sel or is_hov:
			btn.draw_circle(c, 12.5, Color(0.45, 0.35, 0.34, 0.18))
			btn.draw_arc(c, 12.5, 0.0, TAU, 24, Color(0.68, 0.54, 0.53, 0.55), 1.4, true)
		btn.draw_circle(c, 7.2, Color("#0b1218"))
		btn.draw_arc(c, 7.2, 0.0, TAU, 22, Color("#4e565d"), 2.1, true)
		btn.draw_line(c + Vector2(-4.4, 4.4), c + Vector2(4.4, -4.4), Color("#7a5c59"), 1.8, true)
		return
	var halo_col := GREEN_UI if done else col
	if is_sel or is_hov:
		var pulse := 13.5 + (sin(anim_t * 5.0) * 1.8 if is_sel else 0.0)
		var htex := _get_svg_icon("station_halo")
		if htex != null:
			var hr := pulse + 1.5
			btn.draw_texture_rect(htex, Rect2(c - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0)), false, Color(halo_col.r, halo_col.g, halo_col.b, 0.92 if is_sel else 0.52))

	# Sleek Lebedev station icons (supersampled SVG + mipmaps to eliminate staircase edges)
	if done:
		var dtex := _get_svg_icon("station_done")
		if dtex != null:
			btn.draw_texture_rect(dtex, Rect2(c - Vector2(10.5, 10.5), Vector2(21.0, 21.0)), false)
	elif unlocked:
		var ukey := "station_unlocked_%d%s" % [f, "_sel" if is_sel else ""]
		var utex := _get_svg_icon(ukey)
		if utex != null:
			btn.draw_texture_rect(utex, Rect2(c - Vector2(10.5, 10.5), Vector2(21.0, 21.0)), false)
	else:
		var ltex := _get_svg_icon("station_locked")
		if ltex != null:
			btn.draw_texture_rect(ltex, Rect2(c - Vector2(10.0, 10.0), Vector2(20.0, 20.0)), false)


static func _get_track_samples(faction: int) -> Dictionary:
	if _track_cache.has(faction):
		return _track_cache[faction] as Dictionary
	var mirror := faction == 1
	var mx := func(x: float) -> float: return 780.0 - x if mirror else x
	var p_start := Vector2(mx.call(216.0), 76.0)
	var p0 := Vector2(mx.call(216.0), 268.0)
	var p1 := Vector2(mx.call(216.0), 289.85)
	var p2 := Vector2(mx.call(230.3), 306.4)
	var p_z5 := Vector2(mx.call(256.0), 336.0)
	var p_z6 := Vector2(mx.call(308.0), 396.0)
	var p_end := Vector2(mx.call(374.0), 462.0)

	var pts := PackedVector2Array()
	pts.append(p_start)
	pts.append(p0)
	for k in range(1, 19):
		var t := float(k) / 18.0
		var omt := 1.0 - t
		pts.append(omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2)
	pts.append(p_z5)
	pts.append(p_z6)
	pts.append(p_end)

	var cum_len := PackedFloat32Array([0.0])
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
		cum_len.append(total)
	var data := {"pts": pts, "cum_len": cum_len, "total_len": total}
	_track_cache[faction] = data
	return data


static func _sample_track_at(track: Dictionary, dist: float) -> Vector2:
	var pts: PackedVector2Array = track.pts
	var cum_len: PackedFloat32Array = track.cum_len
	var total: float = float(track.total_len)
	var d := clampf(dist, 0.0, total)
	for i in cum_len.size() - 1:
		var a := cum_len[i]
		var b := cum_len[i + 1]
		if d <= b or i == cum_len.size() - 2:
			var frac := (d - a) / maxf(0.0001, b - a)
			return pts[i].lerp(pts[i + 1], frac)
	return pts[pts.size() - 1]


static func _build_metro_svg_tex(filter_mode: int = -1) -> ImageTexture:
	if _svg_cache.has(filter_mode):
		return _svg_cache[filter_mode] as ImageTexture
	var s := PackedStringArray([
		'<svg xmlns="http://www.w3.org/2000/svg" width="1560" height="1120" viewBox="0 0 780 560">'
	])

	# Transparent Lebedev-style Line 1 (Blue) with G1-tangent Q-curve & dark casing
	if filter_mode != 1:
		var d1 := "M 216,44 L 216,268 Q 216,289.85 230.3,306.4 L 256,336 L 308,396 L 374,462"
		s.append('<path d="%s" fill="none" stroke="#040a0f" stroke-opacity="0.78" stroke-width="11.0" stroke-linecap="round" stroke-linejoin="round"/>' % d1)
		s.append('<path d="%s" fill="none" stroke="#2ca4ff" stroke-width="6.5" stroke-linecap="round" stroke-linejoin="round"/>' % d1)
		s.append('<circle cx="216" cy="34" r="14.5" fill="#040a0f" fill-opacity="0.78"/>')
		s.append('<circle cx="216" cy="34" r="12" fill="#2ca4ff"/>')
		for sp: Vector2 in [Vector2(216, 76), Vector2(216, 140), Vector2(216, 204), Vector2(216, 268), Vector2(256, 336), Vector2(308, 396)]:
			s.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#040a0f" stroke-opacity="0.78" stroke-width="8.2" stroke-linecap="round"/>' % [sp.x, sp.y, sp.x - 13.0, sp.y])
			s.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#2ca4ff" stroke-width="4.8" stroke-linecap="round"/>' % [sp.x, sp.y, sp.x - 13.0, sp.y])

	# Active Lebedev-style Line 2 (Red — Order M1-M6)
	if filter_mode != 0:
		var d2 := "M 564,44 L 564,268 Q 564,289.85 549.7,306.4 L 524,336 L 472,396 L 406,462"
		s.append('<path d="%s" fill="none" stroke="#040a0f" stroke-opacity="0.78" stroke-width="11.0" stroke-linecap="round" stroke-linejoin="round"/>' % d2)
		s.append('<path d="%s" fill="none" stroke="#f05442" stroke-width="6.5" stroke-linecap="round" stroke-linejoin="round"/>' % d2)
		s.append('<circle cx="564" cy="34" r="14.5" fill="#040a0f" fill-opacity="0.78"/>')
		s.append('<circle cx="564" cy="34" r="12" fill="#f05442"/>')
		for sp: Vector2 in [Vector2(564, 76), Vector2(564, 140), Vector2(564, 204), Vector2(564, 268), Vector2(524, 336), Vector2(472, 396)]:
			s.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#040a0f" stroke-opacity="0.78" stroke-width="8.2" stroke-linecap="round"/>' % [sp.x, sp.y, sp.x + 13.0, sp.y])
			s.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#f05442" stroke-width="4.8" stroke-linecap="round"/>' % [sp.x, sp.y, sp.x + 13.0, sp.y])

	# Iconic Lebedev Twin-Circle Interchange Capsule at F7 (390, 462)
	s.append('<rect x="355" y="443" width="70" height="38" rx="19" fill="#040a0f" fill-opacity="0.82"/>')
	s.append('<rect x="358" y="446" width="64" height="32" rx="16" fill="#0e1b24" stroke="#ffd166" stroke-width="2.2"/>')
	s.append('<line x1="374" y1="462" x2="406" y2="462" stroke="#ffd166" stroke-width="2.6"/>')
	s.append('<circle cx="374" cy="462" r="8.5" fill="#0b141b" stroke="#2ca4ff" stroke-width="3.4"/>')
	s.append('<circle cx="406" cy="462" r="8.5" fill="#0b141b" stroke="#f05442" stroke-width="3.4"/>')
	s.append('</svg>')

	var img := Image.new()
	if img.load_svg_from_string("".join(s)) != OK:
		push_error("Не удалось сгенерировать SVG-схему Московского метро.")
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_svg_cache[filter_mode] = tex
	return tex


func _draw_metro_map() -> void:
	if not is_instance_valid(map_canvas):
		return
	var bg_tex := _get_tex(MAP_BG_PATH)
	if bg_tex != null:
		map_canvas.draw_texture_rect(bg_tex, Rect2(Vector2.ZERO, map_canvas.size), false, Color(0.86, 0.91, 0.96, 1.0))
		map_canvas.draw_rect(Rect2(Vector2.ZERO, map_canvas.size), Color(0.03, 0.06, 0.09, 0.28), true)
	else:
		map_canvas.draw_rect(Rect2(Vector2.ZERO, map_canvas.size), Color("#081118"), true)

	var tex := _build_metro_svg_tex(line_filter)
	if tex != null:
		map_canvas.draw_texture_rect(tex, Rect2(Vector2.ZERO, map_canvas.size), false)

	var font: Font = _fonts["body"]
	var mono: Font = _fonts["mono"]
	var bold: Font = _fonts["headline"]
	var sh_col := Color(0.02, 0.05, 0.08, 0.92)
	var sh_off := Vector2(1.0, 1.5)

	# Lebedev Line Number badges & full non-clipped branch titles
	if line_filter != 1:
		var lbl1 := String(TranslationServer.translate("СИНДИКАТ САМОКАТА"))
		var w1 := mono.get_string_size(lbl1, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		map_canvas.draw_string(bold, Vector2(212, 39), "1", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#091318"))
		map_canvas.draw_string(mono, Vector2(196.0 - w1, 38) + sh_off, lbl1, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, sh_col)
		map_canvas.draw_string(mono, Vector2(196.0 - w1, 38), lbl1, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, BLUE_LINE)
		_draw_route_train(0, BLUE_LINE)
	if line_filter != 0:
		var lbl2 := String(TranslationServer.translate("ОРДЕН ИПОТЕКИ"))
		map_canvas.draw_string(bold, Vector2(560, 39), "2", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#091318"))
		map_canvas.draw_string(mono, Vector2(584, 38) + sh_off, lbl2, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, sh_col)
		map_canvas.draw_string(mono, Vector2(584, 38), lbl2, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, RED_LINE)
		_draw_route_train(1, RED_LINE)

	# Airy borderless 2-line Lebedev station typography with subtle shadow for crisp contrast
	for m: Dictionary in CampaignData.MISSIONS:
		var f: int = int(m.faction)
		var is_fin := bool(m.get("is_finale", false))
		if line_filter >= 0 and not is_fin and f != line_filter:
			continue
		var mid := str(m.id)
		var pos: Vector2 = m.map_pos
		var playable := bool(m.get("playable", false))
		var unlocked := CampaignStore.is_unlocked(mid, f, int(m.index), progress)
		var done := CampaignStore.is_completed(mid, progress)
		var is_sel := mid == selected_id
		var is_hov := mid == hovered_id
		var col := GOLD_UI if is_fin else (BLUE_LINE if f == 0 else (RED_LINE if playable else Color("#7a5c59")))

		var fin_secret := is_fin and not unlocked
		var st_str := String(TranslationServer.translate("Кремль · ???" if fin_secret else str(m.station)))
		var sub_str := (String(TranslationServer.translate("ФИНАЛ · ДОСЬЕ ЗАСЕКРЕЧЕНО" if fin_secret else "ФИНАЛ · РЕШАЮЩИЙ ШТУРМ КРЕМЛЯ"))) if is_fin else ((String(TranslationServer.translate("%s · ЗАКРЫТО")) % str(m.code)) if (not playable or not unlocked) else ("%s · %s" % [str(m.code), String(TranslationServer.translate("МЕТРО" if bool(m.is_metro) else "ГОРОД"))]))
		var title_font := bold if (is_sel or is_hov or is_fin) else font
		var title_sz := 15 if is_fin else 14
		var sz_t := title_font.get_string_size(st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz)
		var sz_s := mono.get_string_size(sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var block_w := maxf(sz_t.x, sz_s.x)

		var title_col := Color("#ffffff") if (is_sel or is_hov) else (Color("#e8f0f2") if (unlocked or done) else Color("#7d94a0"))
		if not playable and not is_fin:
			title_col = Color("#b8c2c8") if (is_sel or is_hov) else Color("#7e8a92")
		elif is_fin:
			title_col = GOLD_UI if (unlocked or done or is_sel or is_hov) else Color("#c9a966")
		var sub_col := col if (is_sel or is_hov) else (Color("#7a6866") if (not playable and not is_fin) else (Color("#677d89") if (not unlocked and not is_fin) else Color("#728d9a")))

		var star_x := 0.0
		var align := str(m.get("label_align", "right"))
		if align == "center":
			var tx := pos.x - sz_t.x * 0.5
			var sx := pos.x - sz_s.x * 0.5
			if is_sel or is_hov:
				map_canvas.draw_rect(Rect2(pos.x - block_w * 0.5 - 10.0, pos.y + 24.0, block_w + 20.0, 34.0), Color(0.04, 0.08, 0.12, 0.72), true)
				map_canvas.draw_rect(Rect2(pos.x - block_w * 0.5 - 10.0, pos.y + 24.0, block_w + 20.0, 34.0), Color(col.r, col.g, col.b, 0.22), true)
			map_canvas.draw_string(title_font, Vector2(tx, pos.y + 40.0) + sh_off, st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, sh_col)
			map_canvas.draw_string(title_font, Vector2(tx, pos.y + 40.0), st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, title_col)
			map_canvas.draw_string(mono, Vector2(sx, pos.y + 54.0) + sh_off, sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sh_col)
			map_canvas.draw_string(mono, Vector2(sx, pos.y + 54.0), sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sub_col)
			star_x = pos.x - 10.0
		elif align == "left":
			var rx := pos.x - 20.0
			if is_sel or is_hov:
				map_canvas.draw_rect(Rect2(rx - block_w - 8.0, pos.y - 16.0, block_w + 14.0, 34.0), Color(0.04, 0.08, 0.12, 0.72), true)
				map_canvas.draw_rect(Rect2(rx - block_w - 8.0, pos.y - 16.0, block_w + 14.0, 34.0), Color(col.r, col.g, col.b, 0.22), true)
				map_canvas.draw_rect(Rect2(rx + 4.0, pos.y - 16.0, 2.0, 34.0), col, true)
			map_canvas.draw_string(title_font, Vector2(rx - sz_t.x, pos.y - 1.0) + sh_off, st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, sh_col)
			map_canvas.draw_string(title_font, Vector2(rx - sz_t.x, pos.y - 1.0), st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, title_col)
			map_canvas.draw_string(mono, Vector2(rx - sz_s.x, pos.y + 13.0) + sh_off, sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sh_col)
			map_canvas.draw_string(mono, Vector2(rx - sz_s.x, pos.y + 13.0), sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sub_col)
			star_x = rx - 24.0
		else:
			var lx := pos.x + 20.0
			if is_sel or is_hov:
				map_canvas.draw_rect(Rect2(lx - 6.0, pos.y - 16.0, block_w + 14.0, 34.0), Color(0.04, 0.08, 0.12, 0.72), true)
				map_canvas.draw_rect(Rect2(lx - 6.0, pos.y - 16.0, block_w + 14.0, 34.0), Color(col.r, col.g, col.b, 0.22), true)
				map_canvas.draw_rect(Rect2(lx - 6.0, pos.y - 16.0, 2.0, 34.0), col, true)
			map_canvas.draw_string(title_font, Vector2(lx, pos.y - 1.0) + sh_off, st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, sh_col)
			map_canvas.draw_string(title_font, Vector2(lx, pos.y - 1.0), st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, title_col)
			map_canvas.draw_string(mono, Vector2(lx, pos.y + 13.0) + sh_off, sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sh_col)
			map_canvas.draw_string(mono, Vector2(lx, pos.y + 13.0), sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sub_col)
			star_x = lx + 4.0
		var m_stars: int = CampaignStore.get_stars(mid, progress)
		if done and m_stars > 0:
			var sy: float = (pos.y + 62.0) if align == "center" else (pos.y + 22.0)
			for si in 3:
				_draw_star(map_canvas, Vector2(star_x + float(si) * 10.0, sy), 3.8, si < m_stars)


func _draw_route_train(faction: int, _col: Color) -> void:
	var track := _get_track_samples(faction)
	var total := float(track.total_len)
	if total < 30.0:
		return
	var start_d := 10.0
	var end_d := total - 10.0
	var span := maxf(1.0, end_d - start_d)
	var speed := 24.0
	var d := start_d + fmod(anim_t * speed + float(faction) * span * 0.5, span)
	var edge_a := clampf(minf((d - start_d) / 20.0, (end_d - d) / 20.0), 0.0, 1.0)

	var tail_steps := 7
	var tail_step_px := 3.2
	var prev_pt := _sample_track_at(track, d)
	for k in range(1, tail_steps + 1):
		var td := d - float(k) * tail_step_px
		if td < start_d:
			break
		var cur_pt := _sample_track_at(track, td)
		var frac := 1.0 - float(k) / float(tail_steps + 1)
		var tail_col := Color(0.92, 0.97, 1.0, 0.50 * frac * frac * edge_a)
		map_canvas.draw_line(prev_pt, cur_pt, tail_col, 3.2 * frac, true)
		prev_pt = cur_pt
	var head_pt := _sample_track_at(track, d)
	map_canvas.draw_circle(head_pt, 2.5, Color(1.0, 1.0, 1.0, 0.50 * edge_a))
	map_canvas.draw_circle(head_pt, 1.7, Color(1.0, 1.0, 1.0, 0.96 * edge_a))


func _rebuild_dossier() -> void:
	if not is_instance_valid(dossier_panel):
		return
	for ch in dossier_panel.get_children():
		dossier_panel.remove_child(ch)
		ch.queue_free()

	var m := CampaignData.get_mission(selected_id)
	if m.is_empty():
		return
	var f: int = int(m.faction)
	var is_fin := bool(m.get("is_finale", false))
	var accent := GOLD_UI if is_fin else (BLUE_LINE if f == 0 else RED_LINE)
	var st := dossier_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if st != null:
		st.border_color = accent

	var unlocked := CampaignStore.is_unlocked(selected_id, f, int(m.index), progress)
	var done := CampaignStore.is_completed(selected_id, progress)
	var playable := bool(m.playable)
	var fin_secret := is_fin and not unlocked

	# Header badges
	if fin_secret:
		_make_label(dossier_panel, "F7 · ДОСТУП ЗАКРЫТ", Vector2(18, 10), Vector2(184, 20), 10, accent, "mono")
		var sec_biome := _make_label(dossier_panel, "ЦЕНТР КОЛЬЦА · ???", Vector2(196, 10), Vector2(214, 20), 10, GOLD_UI, "mono")
		sec_biome.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		var fac_name := "СИНДИКАТ + ОРДЕН" if is_fin else ("СИНДИКАТ САМОКАТА" if f == 0 else "ОРДЕН ИПОТЕКИ")
		var type_label := str(m.get("mission_type_label", fac_name))
		_make_label(dossier_panel, "%s · %s" % [str(m.code), type_label], Vector2(18, 10), Vector2(184, 20), 10, accent, "mono")
		var biome_lbl := _make_label(dossier_panel, str(m.biome).to_upper(), Vector2(196, 10), Vector2(214, 20), 10, GOLD_UI if (bool(m.is_metro) or is_fin) else MUTED, "mono")
		biome_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Mission key art preview (GPU shader Ken Burns zoom/pan — zero 2D snapping)
	var frame := Panel.new()
	frame.position = Vector2(18, 34)
	frame.size = Vector2(392, 162)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fst := StyleBoxFlat.new()
	fst.bg_color = Color("#091116")
	fst.set_border_width_all(1)
	fst.border_color = accent.darkened(0.3)
	frame.add_theme_stylebox_override("panel", fst)
	dossier_panel.add_child(frame)

	preview_rect = TextureRect.new()
	preview_rect.position = Vector2(0, 0)
	preview_rect.size = Vector2(392, 162)
	preview_rect.scale = Vector2.ONE
	preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_rect.stretch_mode = TextureRect.STRETCH_SCALE
	preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var art_tex := _get_tex(str(m.art))
	preview_rect.texture = art_tex
	if fin_secret:
		preview_rect.modulate = Color(0.14, 0.17, 0.21, 1.0)
	elif not playable:
		preview_rect.modulate = Color(0.34, 0.36, 0.40, 1.0)
	elif not unlocked:
		preview_rect.modulate = Color(0.24, 0.28, 0.34, 1.0)
	preview_mat = ShaderMaterial.new()
	preview_mat.shader = ART_SHADER
	preview_mat.set_shader_parameter("view_size", Vector2(392.0, 162.0))
	preview_mat.set_shader_parameter("tex_size", art_tex.get_size() if art_tex != null else Vector2(1024.0, 576.0))
	preview_mat.set_shader_parameter("bottom_dim", 0.0)
	preview_mat.set_shader_parameter("vignette", 0.14)
	preview_mat.set_shader_parameter("tint_mode", 0.0)
	preview_mat.set_shader_parameter("flash", 0.0)
	preview_mat.set_shader_parameter("zoom", 1.055)
	preview_mat.set_shader_parameter("pan", Vector2.ZERO)
	preview_rect.material = preview_mat
	preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(preview_rect)

	if fin_secret:
		var secret_ov := Control.new()
		secret_ov.position = Vector2.ZERO
		secret_ov.size = Vector2(392, 162)
		secret_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		secret_ov.draw.connect(func():
			secret_ov.draw_rect(Rect2(0, 0, 392, 162), Color(0.03, 0.06, 0.09, 0.68), true)
			for sy in range(4, 162, 6):
				secret_ov.draw_line(Vector2(0, sy), Vector2(392, sy), Color(0.4, 0.6, 0.7, 0.05), 1.0)
			secret_ov.draw_rect(Rect2(101, 62, 190, 38), Color(0.06, 0.10, 0.14, 0.94), true)
			secret_ov.draw_rect(Rect2(101, 62, 190, 38), GOLD_UI, false, 1.6))
		frame.add_child(secret_ov)
		var sec_lbl := _make_label(secret_ov, "ЗАСЕКРЕЧЕНО", Vector2(101, 69), Vector2(190, 26), 15, GOLD_UI, "mono")
		sec_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif not playable:
		var closed_ov := Control.new()
		closed_ov.position = Vector2.ZERO
		closed_ov.size = Vector2(392, 162)
		closed_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		closed_ov.draw.connect(func():
			closed_ov.draw_rect(Rect2(0, 0, 392, 162), Color(0.03, 0.05, 0.08, 0.48), true)
			closed_ov.draw_rect(Rect2(76, 62, 240, 38), Color(0.08, 0.10, 0.13, 0.94), true)
			closed_ov.draw_rect(Rect2(76, 62, 240, 38), Color("#9d736e"), false, 1.5))
		frame.add_child(closed_ov)
		var cl_lbl := _make_label(closed_ov, "ЗАКРЫТО · В РАЗРАБОТКЕ", Vector2(76, 69), Vector2(240, 26), 13, Color("#e0bab4"), "mono")
		cl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif not unlocked:
		var locked_ov := Control.new()
		locked_ov.position = Vector2.ZERO
		locked_ov.size = Vector2(392, 162)
		locked_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		locked_ov.draw.connect(func():
			locked_ov.draw_rect(Rect2(0, 0, 392, 162), Color(0.03, 0.05, 0.08, 0.56), true)
			locked_ov.draw_rect(Rect2(116, 62, 160, 38), Color(0.06, 0.10, 0.14, 0.94), true)
			locked_ov.draw_rect(Rect2(116, 62, 160, 38), accent.darkened(0.25), false, 1.5))
		frame.add_child(locked_ov)
		var lk_lbl := _make_label(locked_ov, "ЗАКРЫТО", Vector2(116, 69), Vector2(160, 26), 14, accent.lightened(0.15), "mono")
		lk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif done:
		var m_stars: int = CampaignStore.get_stars(selected_id, progress)
		var bt_sec: int = int((progress.get("best_times", {}) as Dictionary).get(selected_id, 0))
		preview_stamp = Control.new()
		preview_stamp.position = Vector2(216, 10)
		preview_stamp.size = Vector2(166, 30)
		preview_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_stamp.draw.connect(func():
			preview_stamp.draw_rect(Rect2(0, 0, 166, 30), Color(0.06, 0.22, 0.16, 0.92), true)
			preview_stamp.draw_rect(Rect2(0, 0, 166, 30), GREEN_UI, false, 1.8)
			for si in 3:
				_draw_star(preview_stamp, Vector2(16.0 + float(si) * 16.0, 15.0), 6.2, si < m_stars))
		frame.add_child(preview_stamp)
		var st_lbl_txt := "ПРОЙДЕНО" if bt_sec <= 0 else ("%d:%02d" % [bt_sec / 60, bt_sec % 60])
		var st_lbl := _make_label(preview_stamp, st_lbl_txt, Vector2(62, 3), Vector2(98, 24), 12, GREEN_UI, "mono")
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if selected_id == "f7":
			var fin_btn := _make_btn(frame, "ReplayFinaleBtn", "ФИНАЛ ›", Vector2(10, 10), Vector2(108, 30), GOLD_UI, func(): finale_replay_requested.emit())
			fin_btn.add_theme_font_size_override("font_size", 12)

	# Title & Location (auto-fit headline size so long mission names never clip)
	var title_str := "Сектор «Центр»" if fin_secret else str(m.title)
	var title_pts := 21
	var h_font: Font = _fonts["headline"]
	while title_pts > 16 and h_font.get_string_size(title_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_pts).x > 390.0:
		title_pts -= 1
	_make_label(dossier_panel, title_str, Vector2(18, 202), Vector2(392, 28), title_pts, PAPER, "headline")
	_make_label(dossier_panel, "Кремль · данные недоступны" if fin_secret else ("%s  ·  10–15 мин" % str(m.location)), Vector2(18, 229), Vector2(392, 16), 11, accent, "mono")

	# Summary (mission description) — auto-fit font size & exact wrapped height so it never overlaps tasks
	var summary_txt := "Центр кольца перекрыт, все частоты заглушены неизвестным сигналом. Завершите любую ветку кампании, чтобы вскрыть досье." if fin_secret else str(m.summary)
	var body_font: Font = _fonts["body"]
	var sum_lbl := _make_label(dossier_panel, summary_txt, Vector2(18, 248), Vector2(392, 60), 12, PAPER, "body")
	sum_lbl.name = "SummaryLabel"
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sum_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	sum_lbl.add_theme_constant_override("line_spacing", 1)
	var sum_pts := 12
	var sum_h := 40.0
	while sum_pts >= 10:
		sum_lbl.add_theme_font_size_override("font_size", sum_pts)
		var lines := maxi(1, sum_lbl.get_line_count())
		var line_h := ceilf(body_font.get_height(sum_pts)) + 2.0
		var est_by_lines := float(lines) * line_h + 4.0
		var sum_sz := body_font.get_multiline_string_size(summary_txt, HORIZONTAL_ALIGNMENT_LEFT, 392.0, sum_pts, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
		sum_h = maxf(40.0, maxf(est_by_lines, ceilf(sum_sz.y) + float(lines) * 2.0 + 4.0))
		if sum_h <= 106.0 or sum_pts == 10:
			break
		sum_pts -= 1
	sum_lbl.size = Vector2(392, sum_h)

	if fin_secret:
		var clr := Panel.new()
		var clr_y := minf(336.0, maxf(322.0, 248.0 + sum_h + 10.0))
		clr.position = Vector2(18, clr_y)
		clr.size = Vector2(392, minf(168.0, 506.0 - clr_y))
		clr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cst := StyleBoxFlat.new()
		cst.bg_color = Color(0.06, 0.10, 0.14, 0.90)
		cst.set_border_width_all(1)
		cst.border_width_left = 3
		cst.border_color = GOLD_UI
		clr.add_theme_stylebox_override("panel", cst)
		dossier_panel.add_child(clr)

		var lock_ic := Control.new()
		lock_ic.position = Vector2(14, 14)
		lock_ic.size = Vector2(16, 18)
		lock_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_ic.draw.connect(func():
			lock_ic.draw_arc(Vector2(8.0, 6.5), 4.0, PI, TAU, 14, GOLD_UI, 1.8, true)
			lock_ic.draw_rect(Rect2(2.5, 7.5, 11.0, 8.5), Color(GOLD_UI.r, GOLD_UI.g, GOLD_UI.b, 0.25), true)
			lock_ic.draw_rect(Rect2(2.5, 7.5, 11.0, 8.5), GOLD_UI, false, 1.5))
		clr.add_child(lock_ic)
		_make_label(clr, "УСЛОВИЕ ДОПУСКА", Vector2(38, 14), Vector2(336, 18), 11, GOLD_UI, "mono")
		_make_label(clr, "Пройдите финальную станцию любой из веток:", Vector2(14, 42), Vector2(364, 22), 12, PAPER, "body")
		_make_label(clr, "Z6 · Метро-2 · Д-6 (Синяя ветка)", Vector2(14, 70), Vector2(364, 18), 11, BLUE_LINE, "mono")
		_make_label(clr, "M6 · Метро-2 · Архив (Красная ветка)", Vector2(14, 90), Vector2(364, 18), 11, RED_LINE, "mono")
		var note_lbl := _make_label(clr, "После разблокировки откроются брифинг, состав командиров и цели операции.", Vector2(14, 118), Vector2(364, 38), 11, MUTED, "body")
		note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var lock_bar := Panel.new()
		lock_bar.position = Vector2(18, 518)
		lock_bar.size = Vector2(392, 54)
		lock_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbst := StyleBoxFlat.new()
		lbst.bg_color = Color("#111b22")
		lbst.set_border_width_all(1)
		lbst.border_width_left = 3
		lbst.border_color = Color("#4d4428")
		lock_bar.add_theme_stylebox_override("panel", lbst)
		dossier_panel.add_child(lock_bar)
		var lb_lbl := _make_label(lock_bar, "ДОСЬЕ И БРИФИНГ ЗАСЕКРЕЧЕНЫ", Vector2(0, 14), Vector2(392, 26), 13, Color("#cbb169"), "mono")
		lb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return

	# Unified Mission Objectives section (no duplicate bar; yellow = primary, green = secondary)
	var tasks_y: float = maxf(318.0, 248.0 + sum_h + 8.0)
	var tasks_hdr := _make_label(dossier_panel, "ЗАДАЧИ МИССИИ", Vector2(18, tasks_y), Vector2(210, 16), 10, MUTED, "mono")
	tasks_hdr.name = "TasksHeader"
	var hdr_h: float = maxf(16.0, ceilf(tasks_hdr.get_minimum_size().y))
	tasks_hdr.size = Vector2(210, hdr_h)
	var leg_swatches := Control.new()
	leg_swatches.position = Vector2(288, tasks_y)
	leg_swatches.size = Vector2(122, hdr_h)
	leg_swatches.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg_swatches.draw.connect(func():
		leg_swatches.draw_rect(Rect2(0, 4, 8, 8), PRIM_OBJ, true)
		leg_swatches.draw_rect(Rect2(64, 4, 8, 8), SEC_OBJ, true))
	dossier_panel.add_child(leg_swatches)
	_make_label(dossier_panel, "ОСН.", Vector2(300, tasks_y), Vector2(44, hdr_h), 10, PRIM_OBJ, "mono")
	_make_label(dossier_panel, "ДОП.", Vector2(364, tasks_y), Vector2(46, hdr_h), 10, SEC_OBJ, "mono")

	var sec_objs: Array = m.get("objectives", [])
	var has_explicit_primary := false
	for arr_v: Variant in sec_objs:
		var arr := arr_v as Array
		if arr.size() >= 3 and bool(arr[2]):
			has_explicit_primary = true
			break
	var display_objs: Array = []
	if has_explicit_primary:
		for arr_v: Variant in sec_objs:
			var arr := arr_v as Array
			var obj_txt := str(arr[1]) if arr.size() >= 2 else ""
			var is_prim: bool = (arr.size() >= 3 and bool(arr[2])) or obj_txt.begins_with("Осн.")
			display_objs.append([obj_txt, is_prim])
	else:
		display_objs.append([String(TranslationServer.translate("Осн.: ")) + String(TranslationServer.translate(_primary_objective_text(m))), true])
		for arr_v: Variant in sec_objs:
			var arr := arr_v as Array
			var obj_txt := str(arr[1]) if arr.size() >= 2 else ""
			if not obj_txt.begins_with("Осн.") and not obj_txt.begins_with("Доп."):
				obj_txt = String(TranslationServer.translate("Доп.: ")) + String(TranslationServer.translate(obj_txt))
			else:
				obj_txt = String(TranslationServer.translate(obj_txt))
			display_objs.append([obj_txt, false])

	var max_rows := mini(display_objs.size(), 4)
	var row_y: float = tasks_y + hdr_h + 3.0
	for idx in max_rows:
		var entry: Array = display_objs[idx]
		var obj_txt := str(entry[0])
		var is_prim := bool(entry[1])
		var row_sz := body_font.get_multiline_string_size(obj_txt, HORIZONTAL_ALIGNMENT_LEFT, 370.0, 11, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
		var olbl := _make_label(dossier_panel, obj_txt, Vector2(38, row_y), Vector2(372, 18), 11, PRIM_TXT if is_prim else SEC_TXT, "body")
		olbl.name = "TaskRow_%d" % idx
		olbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		olbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		olbl.add_theme_constant_override("line_spacing", 1)
		var olines := maxi(1, olbl.get_line_count())
		var row_h: float = maxf(18.0, maxf(float(olines) * (ceilf(body_font.get_height(11)) + 2.0), ceilf(row_sz.y) + float(olines) * 1.5))
		olbl.size = Vector2(372, row_h)
		var s_icon := Control.new()
		s_icon.position = Vector2(20, row_y + 3.0)
		s_icon.size = Vector2(13, 13)
		s_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s_icon.draw.connect(_draw_dossier_badge.bind(s_icon, is_prim, done))
		dossier_panel.add_child(s_icon)
		row_y += row_h + 3.0

	# CO Cast portrait strip (leave room for F7 faction selector bar when F7 is unlocked)
	var show_f7_picker: bool = (selected_id == "f7" and playable and unlocked)
	var cast_y: float = maxf(418.0 if show_f7_picker else 438.0, row_y + 4.0)
	var cast_hdr := _make_label(dossier_panel, "КОМАНДИРЫ В ЭФИРЕ", Vector2(18, cast_y), Vector2(392, 16), 10, MUTED, "mono")
	cast_hdr.name = "CastHeader"
	var cast_hdr_h: float = maxf(16.0, ceilf(cast_hdr.get_minimum_size().y))
	cast_hdr.size = Vector2(392, cast_hdr_h)
	var cast_box_y: float = cast_y + cast_hdr_h + 2.0
	var cast_limit_y: float = 474.0 if show_f7_picker else 512.0
	var p_sz: float = clampf(cast_limit_y - cast_box_y, 26.0, 42.0)
	var cast: Array = m.get("cast", [])
	for i in mini(cast.size(), 6):
		var cid := str(cast[i])
		var ch := CampaignData.get_character(cid)
		var c_col: Color = ch.get("color", accent)
		var box := ColorRect.new()
		box.name = "CastBox_%d" % i
		box.position = Vector2(18 + i * 52, cast_box_y)
		box.size = Vector2(p_sz, p_sz)
		box.color = c_col
		box.tooltip_text = str(ch.name)
		dossier_panel.add_child(box)
		var img := TextureRect.new()
		img.position = Vector2(2, 2)
		img.size = Vector2(p_sz - 4.0, p_sz - 4.0)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.texture = _get_tex(str(ch.portrait))
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(img)

	# F7 Faction Selector: play as Syndicate (Blue, SE) or Order (Red, SW)
	if show_f7_picker:
		var syn_sel := (f7_faction == 0)
		var ord_sel := (f7_faction == 1)
		_make_btn(dossier_panel, "F7SideSyndicate", ("[ СИНДИКАТ ]" if syn_sel else "СИНДИКАТ"), Vector2(18, 480), Vector2(191, 32), Color("#38cfff") if syn_sel else Color("#4a5d68"), func():
			f7_faction = 0
			CampaignStore.set_last(0, "f7")
			_rebuild_dossier())
		_make_btn(dossier_panel, "F7SideOrder", ("[ ОРДЕН ]" if ord_sel else "ОРДЕН"), Vector2(219, 480), Vector2(191, 32), Color("#ff5a4a") if ord_sel else Color("#4a5d68"), func():
			f7_faction = 1
			CampaignStore.set_last(1, "f7")
			_rebuild_dossier())

	# Action buttons
	if playable and unlocked:
		_make_btn(dossier_panel, "BriefAndPlay", "БРИФИНГ И БОЙ ›", Vector2(18, 518), Vector2(252, 54), accent, func():
			briefing_requested.emit(selected_id, true))
		_make_btn(dossier_panel, "QuickStart", "Сразу в бой", Vector2(280, 518), Vector2(130, 54), Color("#6f858d"), func():
			quick_start_requested.emit(selected_id))
	elif playable and not unlocked:
		var prev_code := "%s%d" % ["Z" if f == 0 else "M", int(m.index)]
		var lock_txt := String(TranslationServer.translate("ЗАКРЫТО · ПРОЙДИТЕ %s")) % prev_code
		var locked_bar := Panel.new()
		locked_bar.name = "LockedMissionBar"
		locked_bar.position = Vector2(18, 518)
		locked_bar.size = Vector2(392, 54)
		locked_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lkst := StyleBoxFlat.new()
		lkst.bg_color = Color("#111b22")
		lkst.set_border_width_all(1)
		lkst.border_width_left = 3
		lkst.border_color = accent.darkened(0.35)
		locked_bar.add_theme_stylebox_override("panel", lkst)
		dossier_panel.add_child(locked_bar)
		var lk_bar_lbl := _make_label(locked_bar, lock_txt, Vector2(0, 14), Vector2(392, 26), 13, MUTED, "mono")
		lk_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lk_bar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		var closed_bar := Panel.new()
		closed_bar.name = "OrderClosedBar"
		closed_bar.position = Vector2(18, 518)
		closed_bar.size = Vector2(392, 54)
		closed_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cbst := StyleBoxFlat.new()
		cbst.bg_color = Color("#121a20")
		cbst.set_border_width_all(1)
		cbst.border_width_left = 3
		cbst.border_color = Color("#6e5351")
		closed_bar.add_theme_stylebox_override("panel", cbst)
		dossier_panel.add_child(closed_bar)
		var cb_lbl := _make_label(closed_bar, "МИССИЯ ВРЕМЕННО ЗАКРЫТА · В РАЗРАБОТКЕ", Vector2(0, 14), Vector2(392, 26), 12, Color("#cfa7a2"), "mono")
		cb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _draw_dossier_badge(ctrl: Control, is_primary: bool, is_done: bool) -> void:
	if is_done:
		var btex := _get_svg_icon("badge_prim_done" if is_primary else "badge_sec_done")
		if btex != null:
			ctrl.draw_texture_rect(btex, Rect2(0.0, 0.0, 13.0, 13.0), false)
		return
	var r := Rect2(1.0, 1.0, 11.0, 11.0)
	if is_primary:
		ctrl.draw_rect(r, Color(0.20, 0.16, 0.03, 0.90), true)
		ctrl.draw_rect(r, PRIM_OBJ, false, 1.4)
		ctrl.draw_circle(Vector2(6.5, 6.5), 1.8, PRIM_TXT)
	else:
		ctrl.draw_rect(r, Color(0.04, 0.17, 0.10, 0.90), true)
		ctrl.draw_rect(r, SEC_OBJ, false, 1.3)


func _draw_star(ctrl: Control, center: Vector2, r_out: float, filled: bool) -> void:
	var r_in: float = r_out * 0.44
	var pts := PackedVector2Array()
	for i in 10:
		var ang: float = -PI * 0.5 + float(i) * (TAU / 10.0)
		var rad: float = r_out if (i % 2) == 0 else r_in
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	var fill_col: Color = GOLD_UI if filled else Color(0.14, 0.20, 0.24, 0.85)
	var edge_col: Color = Color("#fff2b2") if filled else Color("#4b5f6b")
	ctrl.draw_colored_polygon(pts, fill_col)
	var ring := PackedVector2Array()
	for p: Vector2 in pts:
		ring.append(p)
	ring.append(pts[0])
	ctrl.draw_polyline(ring, edge_col, 1.1, true)


func _primary_objective_text(m: Dictionary) -> String:
	var custom_obj: String = str(m.get("primary_objective", ""))
	if not custom_obj.is_empty():
		return custom_obj
	match str(m.get("mission_type", "skirmish")):
		"sabotage":
			return "Построить Хаб курьеров и уничтожить 3 глушилки связи"
		"commando":
			return "Пробиться без базы и уничтожить вражеский штаб"
		"timed":
			return TranslationServer.translate("Уничтожить базу противника за %02d:00") % int(roundf(float(m.get("timer_seconds", 480.0)) / 60.0))
		"defense":
			return TranslationServer.translate("Удержать позиции до подкрепления (%02d:00)") % int(roundf(float(m.get("timer_seconds", 360.0)) / 60.0))
		"finale":
			return "Уничтожить цитадель Роскомнадзор-тян у Кремля"
		_:
			return "Развить базу и уничтожить постройки противника"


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


func _process(delta: float) -> void:
	if not visible:
		return
	anim_t += delta
	if is_instance_valid(map_canvas):
		map_canvas.queue_redraw()
	_refresh_station_draws()
	if is_instance_valid(preview_rect) and preview_mat != null:
		var z := 1.055 + 0.025 * sin(anim_t * 0.42)
		var px := 0.012 * sin(anim_t * 0.29)
		var py := 0.006 * cos(anim_t * 0.23)
		preview_mat.set_shader_parameter("zoom", z)
		preview_mat.set_shader_parameter("pan", Vector2(px, py))


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_instance_valid(map_canvas):
		map_canvas.queue_redraw()
