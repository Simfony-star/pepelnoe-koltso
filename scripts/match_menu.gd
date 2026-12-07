extends Control

signal campaign_requested()
signal start_requested(faction: int, difficulty: int, survival: bool)
signal daily_requested()
signal restart_requested()
signal menu_requested()
signal campaign_next_requested(mission_id: String)
signal campaign_map_requested()
signal music_toggled()
signal locale_toggled()
signal fullscreen_toggled()
signal graphics_toggled()
signal pvp_quick_requested(faction: int)
signal pvp_create_requested(faction: int)
signal pvp_join_requested(code: String, faction: int)
signal pvp_cancel_requested()

const StatsStore := preload("res://scripts/stats_store.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")
const Achievements := preload("res://scripts/achievements.gd")
const RecordsModal := preload("res://scripts/records_modal.gd")
const CodexModal := preload("res://scripts/codex_modal.gd")
const DailyOps := preload("res://scripts/daily_ops.gd")

const INK := Color("#0e1518")
const PAPER := Color("#f6eed9")
const MUTED := Color("#c6d1cb")
const MINT := Color("#5cb8ff")
const COPPER := Color("#ecad7e")
const RKN_PINK := Color("#ff3578")
const SIDES := ["Синдикат Самоката","Орден Ипотеки","Роскомнадзор-тян"]
const EMBLEM_PATHS := [
	"res://assets/icons/factions/emblem_syndicate.png",
	"res://assets/icons/factions/emblem_order.png",
	"res://assets/icons/factions/emblem_rkn.png",
]
const EMBLEM_LOCKED := "res://assets/icons/factions/emblem_locked.png"
const DIFFICULTIES := ["Чилл","Нормис","Душнила"]
const GFX_BTN_LABELS := ["Граф: Низк.", "Граф: Средн.", "Граф: Ультра"]
const SKIRMISH_MAPS := [
	["center", "Центр · Зарядье"],
	["patriki", "Патриаршие пруды"],
	["arbat", "Старый Арбат"],
	["moscow_city", "Москва-Сити (Ночь)"],
	["zil_factory", "Промзона ЗИЛ"],
	["mkad_highway", "Развязка МКАД"],
	["vdnh_park", "ВДНХ · Космос"],
	["ostankino", "Останкино (Ночь)"],
	["msu_hills", "МГУ · Воробьёвы горы"],
	["kremlin_finale", "Красная площадь (Шторм)"]
]
const BG_ART := preload("res://assets/menu_kremlin.jpg")
const BG_SHADER := preload("res://scripts/menu_bg.gdshader")
const FIRE_SOURCES: Array[Vector2] = [
	Vector2(0.525, 0.530),
	Vector2(0.595, 0.490),
	Vector2(0.642, 0.452),
	Vector2(0.626, 0.585),
	Vector2(0.728, 0.515),
	Vector2(0.634, 0.785),
	Vector2(0.642, 0.775)
]

var faction_buttons: Array[Button] = []
var diff_buttons: Array[Button] = []
var restart_button: Button
var menu_button: Button
var music_button: Button
var music_label: Label
var music_icon: Control
var music_muted := false
var lang_button: Button
var lang_label: Label
var fs_button: Button
var fs_label: Label
var gfx_button: Button
var gfx_label: Label
var graphics_quality := 1
var records_button: Button
var records_label: Label
var records_icon: Control
var records_modal: Control
var codex_button: Button
var codex_label: Label
var codex_icon: Control
var codex_modal: Control
var leaderboard_client: Node
var current_locale := "ru"
var _last_result_args: Dictionary = {}
var _last_campaign_summary: Dictionary = {}
var content: Control
var bg_rect: TextureRect
var bg_mat: ShaderMaterial
var ember_layer: Control
var fonts := {}
var end_screen := false
var won_round := false
var loading_screen := false
var loading_progress := 0.0
var loading_accent := MINT
var loading_status_label: Label
var loading_pct_label: Label
var loading_bar: Control
var selected_side := 0
var selected_difficulty := 1
var selected_survival := false
var selected_daily := false
var selected_pvp := false
var selected_map_idx := 0
var selected_map_id: String:
	get: return str(SKIRMISH_MAPS[clampi(selected_map_idx, 0, SKIRMISH_MAPS.size() - 1)][0])
var pvp_faction := 0
var pvp_state := "idle"
var pvp_code := ""
var pvp_join_code := ""
var pvp_message := ""
var anim_time := 0.0
var parallax := Vector2.ZERO
var embers: Array[Dictionary] = []
var leaves: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(fit_content)
	_setup_background()
	_setup_embers()
	if content == null: show_start()

func _setup_background() -> void:
	bg_rect = TextureRect.new()
	bg_rect.name = "KremlinArt"
	bg_rect.texture = BG_ART
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = BG_SHADER
	bg_mat.set_shader_parameter("tex_size", BG_ART.get_size())
	bg_rect.material = bg_mat
	add_child(bg_rect)
	move_child(bg_rect, 0)
	ember_layer = Control.new()
	ember_layer.name = "EmberLayer"
	ember_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ember_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ember_layer.draw.connect(_draw_embers)
	add_child(ember_layer)
	move_child(ember_layer, 1)

func _setup_embers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 94817
	embers.clear()
	for i in 76:
		embers.append({
			"src": i % FIRE_SOURCES.size(),
			"jitter": Vector2(rng.randf_range(-0.016, 0.016), rng.randf_range(-0.010, 0.008)),
			"phase": rng.randf(),
			"speed": rng.randf_range(0.15, 0.36),
			"rise": rng.randf_range(0.20, 0.54),
			"drift": rng.randf_range(-0.055, 0.105),
			"sway_f": rng.randf_range(2.4, 5.6),
			"sway_a": rng.randf_range(0.006, 0.020),
			"radius": rng.randf_range(0.45, 1.15)
		})
	leaves.clear()
	for i in 14:
		leaves.append({
			"y": rng.randf_range(0.48, 0.94),
			"phase": rng.randf(),
			"speed": rng.randf_range(0.045, 0.095),
			"bob": rng.randf_range(1.6, 3.4),
			"spin": rng.randf_range(2.2, 5.4),
			"size": rng.randf_range(2.4, 4.6),
			"warm": i % 3 == 0
		})

func _process(delta: float) -> void:
	if not visible: return
	anim_time += delta
	var mouse_norm := Vector2.ZERO
	if size.x > 1.0 and size.y > 1.0:
		mouse_norm = (get_local_mouse_position() / size - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	parallax = parallax.lerp(-mouse_norm * Vector2(26.0, 14.0), clampf(delta * 4.5, 0.0, 1.0))
	if is_instance_valid(bg_mat):
		bg_mat.set_shader_parameter("view_size", size)
		bg_mat.set_shader_parameter("parallax", parallax)
		bg_mat.set_shader_parameter("victory_tint", 1.0 if (end_screen and won_round) else 0.0)
	if is_instance_valid(ember_layer):
		ember_layer.queue_redraw()
	if loading_screen and is_instance_valid(loading_bar):
		loading_bar.queue_redraw()

func prepare() -> void:
	if content == null:
		content = Control.new()
		content.name = "Layout"
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(content)
		content.size = Vector2(1280,720)
		for family in ["headline","body","mono"]:
			var font := SystemFont.new()
			match family:
				"headline":
					font.font_names = PackedStringArray(["Bahnschrift","Arial","DejaVu Sans"])
					font.font_weight = 700
				"body":
					font.font_names = PackedStringArray(["Segoe UI","Helvetica Neue","DejaVu Sans"])
				"mono":
					font.font_names = PackedStringArray(["Consolas","Menlo","DejaVu Sans Mono"])
			fonts[family] = font
	else:
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
	faction_buttons.clear()
	diff_buttons.clear()
	restart_button = null
	menu_button = null
	gfx_button = null
	gfx_label = null
	loading_status_label = null
	loading_pct_label = null
	loading_bar = null
	records_modal = null
	codex_modal = null
	codex_button = choice("CodexToggle",Vector2(564,656),96,38,COPPER,func(): open_codex("units"))
	codex_icon = Control.new()
	codex_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	codex_icon.position = Vector2(8, 7)
	codex_icon.size = Vector2(22, 24)
	codex_icon.draw.connect(_draw_codex_icon)
	codex_button.add_child(codex_icon)
	codex_label = label(codex_button,"Архив",Vector2(30,0),62,36,13,PAPER,"headline")
	codex_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records_button = choice("RecordsToggle",Vector2(666,656),144,38,Color("#ffd166"),func(): open_records("leaderboard"))
	records_icon = Control.new()
	records_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	records_icon.position = Vector2(10, 7)
	records_icon.size = Vector2(22, 24)
	records_icon.draw.connect(_draw_trophy_icon)
	records_button.add_child(records_icon)
	records_label = label(records_button,tr("Рекорды · %d/%d") % [Achievements.unlocked_count(), Achievements.DEFS.size()],Vector2(34,0),106,36,13,PAPER,"headline")
	records_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gfx_acc: Color = MUTED if graphics_quality <= 0 else (MINT if graphics_quality == 1 else Color("#ffd166"))
	gfx_button = choice("GfxToggle",Vector2(816,656),116,38,gfx_acc,func(): graphics_toggled.emit())
	gfx_label = label(gfx_button,GFX_BTN_LABELS[clampi(graphics_quality, 0, 2)],Vector2(0,0),116,36,13,PAPER,"headline")
	gfx_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fs_button = choice("FullscreenToggle",Vector2(938,656),116,38,MINT,func(): fullscreen_toggled.emit())
	fs_label = label(fs_button,"В окне (F11)" if _is_fullscreen() else "Полный экран",Vector2(0,0),116,36,13,PAPER,"headline")
	fs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lang_button = choice("LangToggle",Vector2(1060,656),84,38,COPPER if current_locale == "en" else MINT,func(): locale_toggled.emit())
	lang_label = label(lang_button,"Lang: EN" if current_locale == "en" else "Язык: RU",Vector2(0,0),84,36,13,PAPER,"headline")
	lang_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lang_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	music_button = choice("MusicToggle",Vector2(1150,656),106,38,MINT if not music_muted else COPPER,func(): music_toggled.emit())
	music_icon = Control.new()
	music_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	music_icon.position = Vector2(10, 7)
	music_icon.size = Vector2(24, 24)
	music_icon.draw.connect(_draw_music_icon)
	music_button.add_child(music_icon)
	music_label = label(music_button,"Музыка",Vector2(36,0),66,36,13,MUTED if music_muted else PAPER,"headline")
	music_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	visible = true
	fit_content()
	queue_redraw()

func _draw_codex_icon() -> void:
	if not is_instance_valid(codex_icon): return
	var col := COPPER
	# Crisp isometric wireframe cube icon representing 3D Codex
	var top := PackedVector2Array([Vector2(11, 4), Vector2(19, 8), Vector2(11, 12), Vector2(3, 8)])
	var left := PackedVector2Array([Vector2(3, 8), Vector2(11, 12), Vector2(11, 20), Vector2(3, 16)])
	var right := PackedVector2Array([Vector2(19, 8), Vector2(11, 12), Vector2(11, 20), Vector2(19, 16)])
	codex_icon.draw_colored_polygon(top, Color(col.r, col.g, col.b, 0.85))
	codex_icon.draw_colored_polygon(left, Color(col.r * 0.65, col.g * 0.65, col.b * 0.65, 0.85))
	codex_icon.draw_colored_polygon(right, Color(col.r * 0.45, col.g * 0.45, col.b * 0.45, 0.85))

func open_codex(start_tab: String = "units") -> void:
	if content == null or loading_screen:
		return
	if is_instance_valid(records_modal):
		records_modal.visible = false
	if not is_instance_valid(codex_modal):
		codex_modal = CodexModal.new()
		codex_modal.name = "CodexModal"
		content.add_child(codex_modal)
	content.move_child(codex_modal, content.get_child_count() - 1)
	codex_modal.open_modal(start_tab)

func _draw_trophy_icon() -> void:
	if not is_instance_valid(records_icon): return
	var col := Color("#ffd166")
	var cup := PackedVector2Array([Vector2(4, 4), Vector2(18, 4), Vector2(16, 13), Vector2(12.5, 16), Vector2(9.5, 16), Vector2(6, 13)])
	records_icon.draw_colored_polygon(cup, col)
	records_icon.draw_rect(Rect2(9.5, 16, 3, 3.5), col, true)
	records_icon.draw_rect(Rect2(6, 19.5, 10, 2.5), col, true)
	records_icon.draw_arc(Vector2(4.5, 8.5), 3.0, PI * 0.5, PI * 1.5, 8, col, 1.5, true)
	records_icon.draw_arc(Vector2(17.5, 8.5), 3.0, -PI * 0.5, PI * 0.5, 8, col, 1.5, true)

func set_leaderboard_client(client: Node) -> void:
	leaderboard_client = client
	if is_instance_valid(records_modal):
		records_modal.setup(leaderboard_client, records_modal.active_section)

func open_records(start_section: String = "leaderboard", start_board: String = "") -> void:
	if content == null or loading_screen:
		return
	if is_instance_valid(codex_modal):
		codex_modal.close_modal()
	if not is_instance_valid(records_modal):
		records_modal = RecordsModal.new()
		records_modal.name = "RecordsModal"
		records_modal.closed.connect(func() -> void:
			if is_instance_valid(records_label):
				records_label.text = tr("Рекорды · %d/%d") % [Achievements.unlocked_count(), Achievements.DEFS.size()])
		content.add_child(records_modal)
	content.move_child(records_modal, content.get_child_count() - 1)
	if not start_board.is_empty():
		records_modal.active_board = start_board
	records_modal.setup(leaderboard_client, start_section)
	records_modal.visible = true

func _draw_music_icon() -> void:
	if not is_instance_valid(music_icon): return
	var col: Color = COPPER if music_muted else MINT
	# Vector speaker cone
	var body := PackedVector2Array([Vector2(3, 9), Vector2(7, 9), Vector2(12, 4.5), Vector2(12, 19.5), Vector2(7, 15), Vector2(3, 15)])
	music_icon.draw_colored_polygon(body, col)
	if music_muted:
		music_icon.draw_line(Vector2(15, 8.5), Vector2(21, 15.5), col, 2.0, true)
		music_icon.draw_line(Vector2(21, 8.5), Vector2(15, 15.5), col, 2.0, true)
	else:
		music_icon.draw_arc(Vector2(13.5, 12.0), 4.0, -0.78, 0.78, 10, col, 1.8, true)
		music_icon.draw_arc(Vector2(13.5, 12.0), 7.5, -0.78, 0.78, 12, col, 1.8, true)

func set_music_muted(is_muted: bool) -> void:
	music_muted = is_muted
	if is_instance_valid(music_label):
		music_label.text = "Музыка"
		music_label.add_theme_color_override("font_color", MUTED if music_muted else PAPER)
	if is_instance_valid(music_icon):
		music_icon.queue_redraw()

func _is_fullscreen() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func refresh_fullscreen_state() -> void:
	if is_instance_valid(fs_label):
		fs_label.text = "В окне (F11)" if _is_fullscreen() else "Полный экран"


func set_graphics_quality(q: int) -> void:
	graphics_quality = clampi(q, 0, 2)
	if is_instance_valid(gfx_label):
		gfx_label.text = GFX_BTN_LABELS[graphics_quality]
	if is_instance_valid(gfx_button):
		var gfx_acc: Color = MUTED if graphics_quality <= 0 else (MINT if graphics_quality == 1 else Color("#ffd166"))
		for state in ["normal", "hover", "pressed"]:
			var st := gfx_button.get_theme_stylebox(state)
			if st is StyleBoxFlat:
				var copy := (st as StyleBoxFlat).duplicate() as StyleBoxFlat
				copy.border_color = gfx_acc
				gfx_button.add_theme_stylebox_override(state, copy)

func set_locale_state(loc: String) -> void:
	current_locale = "en" if loc == "en" else "ru"
	if is_instance_valid(lang_label):
		lang_label.text = "Lang: EN" if current_locale == "en" else "Язык: RU"
	if content == null or loading_screen:
		return
	var reopen_section := ""
	var reopen_board := "survival"
	var reopen_codex := ""
	if is_instance_valid(records_modal) and records_modal.visible:
		reopen_section = str(records_modal.active_section)
		reopen_board = str(records_modal.active_board)
	elif is_instance_valid(codex_modal) and codex_modal.visible:
		reopen_codex = str(codex_modal.active_tab)
	if end_screen:
		if not _last_campaign_summary.is_empty():
			show_campaign_result(_last_campaign_summary)
		elif not _last_result_args.is_empty():
			var r := _last_result_args
			show_result(bool(r.won), int(r.faction), float(r.elapsed), int(r.delivered), int(r.waves), r.extra)
	else:
		show_start()
	if not reopen_section.is_empty():
		open_records(reopen_section, reopen_board)
	elif not reopen_codex.is_empty():
		open_codex(reopen_codex)

func fit_content() -> void:
	if content == null: return
	var zoom := minf(size.x/1280.0,size.y/720.0)
	content.scale = Vector2.ONE*zoom
	content.position = (size-Vector2(1280,720)*zoom)*0.5
	queue_redraw()

func label(parent: Control, value: String, at: Vector2, width: float, height: float, pts: int, tint: Color, face: String) -> Label:
	var node := Label.new()
	node.add_theme_font_override("font",fonts[face])
	node.add_theme_font_size_override("font_size",pts)
	node.add_theme_color_override("font_color",tint)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = at
	node.size = Vector2(width,height)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.text = value
	parent.add_child(node)
	return node

func stripe(parent: Control, at: Vector2, dimensions: Vector2, tint: Color) -> void:
	var rule := ColorRect.new()
	rule.color = tint
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.position = at
	rule.size = dimensions
	parent.add_child(rule)

func choice(name_: String, at: Vector2, width: float, height: float, accent: Color, action: Callable) -> Button:
	var btn := Button.new()
	btn.name = name_
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal":Color("#24302ff7"),"hover":Color("#34403a"),"pressed":Color("#475347"),"focus":Color.TRANSPARENT}[state]
		style.border_width_left = 3
		style.border_color = accent
		if state == "focus":
			style.set_border_width_all(2)
			style.draw_center = false
		style.set_content_margin_all(0)
		btn.add_theme_stylebox_override(state,style)
	btn.position = at
	btn.size = Vector2(width,height)
	btn.pressed.connect(action)
	content.add_child(btn)
	return btn

func show_start() -> void:
	end_screen = false
	loading_screen = false
	prepare()
	label(content,"ПЕПЕЛЬНОЕ",Vector2(66,126),520,90,77,PAPER,"headline")
	label(content,"КОЛЬЦО",Vector2(66,196),470,92,81,PAPER,"headline")
	label(content,"В руинах Москвы не осталось ни Wi-Fi, ни скидок на кофе.\nДелите последний литий и выясните, чьё поколение право.",Vector2(70,295),490,56,17,MUTED,"body")
	var mode_kicker := "РЕЖИМ · ОНЛАЙН 1×1" if selected_pvp else ("РЕЖИМ · ЕЖЕДНЕВНАЯ ОПЕРАЦИЯ" if selected_daily else "РЕЖИМ И СЛОЖНОСТЬ ПРОТИВНИКА")
	label(content,mode_kicker,Vector2(70,356),490,20,13,Color("#ffd166") if selected_daily else MINT,"mono")
	var mode_names := ["Кампания", "Схватка", "Выживание", "Сводка дня", "PvP 1×1"]
	for m in 5:
		var m_on: bool = (m == 1 and not selected_survival and not selected_daily and not selected_pvp) or (m == 2 and selected_survival) or (m == 3 and selected_daily) or (m == 4 and selected_pvp)
		var m_acc: Color = Color("#ffd166") if (m == 0 or (m == 3 and m_on)) else (COPPER if m_on else Color("#4a5c58"))
		var mbtn := choice("Mode_%d" % m, Vector2(70 + m * 93, 380), 88, 32, m_acc, _select_mode.bind(m))
		var mlbl := label(mbtn, mode_names[m], Vector2(0, 0), 88, 30, 12, PAPER if (m == 0 or m_on) else MUTED, "headline")
		mlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if selected_pvp:
		_build_pvp_panel()
	elif selected_daily:
		_build_daily_panel()
	else:
		for d in 3:
			var accent: Color = MINT if d == selected_difficulty else Color("#4a5c58")
			var dbtn := choice("Diff_%d" % d,Vector2(70+d*156,416),148,30,accent,_select_difficulty.bind(d))
			var lbl := label(dbtn,DIFFICULTIES[d],Vector2(0,0),148,28,14,PAPER if d == selected_difficulty else MUTED,"headline")
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			diff_buttons.append(dbtn)
		# Skirmish map selector
		var map_row_y := 452
		var m_prev := choice("MapPrev", Vector2(70, map_row_y), 38, 28, MINT, func():
			selected_map_idx = (selected_map_idx - 1 + SKIRMISH_MAPS.size()) % SKIRMISH_MAPS.size()
			show_start())
		var pl := label(m_prev, "‹", Vector2(0, -2), 38, 28, 20, PAPER, "headline")
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var map_lbl := label(content, tr("КАРТА: %s") % tr(str(SKIRMISH_MAPS[selected_map_idx][1])), Vector2(114, map_row_y + 4), 372, 22, 13, PAPER, "mono")
		map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var m_next := choice("MapNext", Vector2(492, map_row_y), 38, 28, MINT, func():
			selected_map_idx = (selected_map_idx + 1) % SKIRMISH_MAPS.size()
			show_start())
		var nl := label(m_next, "›", Vector2(0, -2), 38, 28, 20, PAPER, "headline")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label(content,"ВЫБЕРИТЕ ФРАКЦИЮ ДЛЯ НАЧАЛА МАТЧА",Vector2(70,486),490,18,12,COPPER,"mono")
		var descriptions := [
			"Влетают на самокатах, стримят бой и кидают дроны",
			"Платили ипотеку 30 лет — не отдадут ни метра",
			"Роверы, лазеры и протокол «Блокировка 451»"
		]
		var btn_names := ["SyndicateStart", "OrderStart", "RknStart"]
		var rkn_unlocked := CampaignStore.is_rkn_unlocked()
		for i in 3:
			var is_locked := (i == 2 and not rkn_unlocked)
			var accent: Color = Color("#4a5864") if is_locked else (MINT if i == 0 else (COPPER if i == 1 else RKN_PINK))
			var btn := choice(btn_names[i],Vector2(70,508+i*50),460,45,accent,func():
				if not is_locked:
					start_requested.emit(i, selected_difficulty, selected_survival))
			var emb_path: String = EMBLEM_LOCKED if is_locked else EMBLEM_PATHS[i]
			if ResourceLoader.exists(emb_path):
				var emb_tex := load(emb_path) as Texture2D
				if emb_tex != null:
					var emb := TextureRect.new()
					emb.texture = emb_tex
					emb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					emb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
					emb.position = Vector2(10, 5)
					emb.size = Vector2(34, 34)
					btn.add_child(emb)
			if is_locked:
				btn.disabled = true
				btn.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
				var dstyle := StyleBoxFlat.new()
				dstyle.bg_color = Color("#161d22e8")
				dstyle.border_width_left = 3
				dstyle.border_color = accent
				dstyle.set_content_margin_all(0)
				btn.add_theme_stylebox_override("disabled", dstyle)
				btn.tooltip_text = "Пройдите сюжетную кампанию, чтобы открыть секретную фракцию"
				label(btn, "??? · ЗАСЕКРЕЧЕНО", Vector2(52, 2), 360, 23, 18, MUTED.darkened(0.22), "headline")
				label(btn, "Откроется после прохождения кампании", Vector2(53, 24), 360, 18, 12, MUTED.darkened(0.35), "body")
				label(btn, "?", Vector2(424, 2), 26, 38, 24, accent, "headline")
			else:
				btn.tooltip_text = tr("Начать матч за фракцию «%s»") % tr(SIDES[i])
				label(btn,SIDES[i],Vector2(52,2),360,23,19,PAPER,"headline")
				label(btn,descriptions[i],Vector2(53,24),360,18,12,MUTED,"body")
				label(btn,"›",Vector2(424,2),26,38,30,accent,"headline")
			faction_buttons.append(btn)
	var st := StatsStore.load_stats()
	var best_t := "—" if int(st.best_time_s) <= 0 else ("%d:%02d" % [int(st.best_time_s) / 60, int(st.best_time_s) % 60])
	var show_rkn_stats: bool = CampaignStore.is_rkn_unlocked() or int(st.get("wins_2", 0)) > 0
	var wins_txt := "%d / %d / %d" % [int(st.wins_0), int(st.wins_1), int(st.get("wins_2", 0))] if show_rkn_stats else "%d / %d" % [int(st.wins_0), int(st.wins_1)]
	var rec_lbl := label(content,tr("РЕКОРДЫ: Победы %s  ·  Лучшее время %s  ·  Выживание: волна %d") % [wins_txt, best_t, int(st.best_survival_wave)],
		Vector2(70, 663), 482, 24, 11, MUTED, "mono")
	rec_lbl.clip_text = true
	rec_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rec_lbl.custom_minimum_size = Vector2(482, 24)
	rec_lbl.size = Vector2(482, 24)

func _select_mode(m: int) -> void:
	if m == 0:
		if selected_pvp and pvp_state != "idle":
			pvp_cancel_requested.emit()
			pvp_state = "idle"
		campaign_requested.emit()
		return
	if selected_pvp and m != 4 and pvp_state != "idle":
		pvp_cancel_requested.emit()
		pvp_state = "idle"
	selected_survival = m == 2
	selected_daily = m == 3
	selected_pvp = m == 4
	show_start()

func _build_daily_panel() -> void:
	var today_k := DailyOps.today_utc_key()
	var spec := DailyOps.spec_for_date(today_k)
	var pfac := clampi(int(spec.get("player_faction", 0)), 0, 2)
	var efac := clampi(int(spec.get("enemy_faction", 1)), 0, 2)
	var diff_i := clampi(int(spec.get("difficulty", 1)), 0, 2)
	var gold := Color("#ffd166")

	var card := Panel.new()
	card.name = "DailyOpsCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(70, 422)
	card.size = Vector2(460, 164)
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color("#121c20f0")
	cst.border_width_left = 4
	cst.border_color = gold
	card.add_theme_stylebox_override("panel", cst)
	content.add_child(card)

	label(card, tr("СВОДКА ДНЯ · %s (UTC)") % today_k, Vector2(18, 10), 424, 18, 12, gold, "mono")
	label(card, str(spec.get("codename", "")), Vector2(18, 28), 424, 28, 21, PAPER, "headline")
	label(card, tr("Район: %s  ·  %s") % [tr(str(spec.get("map_title", ""))), tr(DIFFICULTIES[diff_i])], Vector2(18, 58), 424, 20, 13, MINT, "mono")
	label(card, "%s  vs  %s" % [tr(SIDES[pfac]), tr(SIDES[efac])], Vector2(18, 78), 424, 20, 13, PAPER, "body")
	label(card, tr("Мутатор: %s") % tr(str(spec.get("mutator_title", ""))), Vector2(18, 102), 424, 20, 13, COPPER, "headline")
	var md := label(card, str(spec.get("mutator_desc", "")), Vector2(18, 121), 424, 20, 12, MUTED, "body")
	md.clip_text = true
	var dbest := StatsStore.get_daily_best(today_k)
	var btxt := tr("Ваш рекорд сегодня: %d:%02d") % [dbest / 60, dbest % 60] if dbest > 0 else "Сегодня ещё не пройдена — займите #1 в мире!"
	label(card, btxt, Vector2(18, 141), 424, 18, 11, Color("#58e0b0") if dbest > 0 else MUTED, "mono")

	var go_btn := choice("DailyStartBtn", Vector2(70, 594), 298, 50, gold, func(): daily_requested.emit())
	label(go_btn, "В бой · Сводка дня", Vector2(16, 2), 240, 44, 20, PAPER, "headline")
	label(go_btn, "›", Vector2(266, 2), 24, 44, 30, gold, "headline")

	var lb_btn := choice("DailyLeaderboardBtn", Vector2(376, 594), 154, 50, MINT, func(): open_records("leaderboard", "daily"))
	label(lb_btn, "Рейтинг дня", Vector2(0, 2), 154, 44, 15, PAPER, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _build_pvp_panel() -> void:
	if pvp_state == "idle":
		label(content,"ВАША ФРАКЦИЯ",Vector2(70,422),300,20,13,COPPER,"mono")
		for i in 2:
			var on: bool = pvp_faction == i
			var accent: Color = MINT if i == 0 else COPPER
			var fb := choice("PvpFaction_%d" % i,Vector2(70+i*234,444),226,38,accent if on else Color("#4a5c58"),func(): _pvp_pick(i))
			var fl := label(fb,SIDES[i],Vector2(0,0),226,36,15,PAPER if on else MUTED,"headline")
			fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var quick := choice("PvpQuick",Vector2(70,496),460,56,MINT,func(): _pvp_go("quick"))
		label(quick,"Найти соперника",Vector2(18,3),380,32,23,PAPER,"headline")
		label(quick,"Быстрый бой 1×1 с первым свободным игроком",Vector2(19,34),400,20,13,MUTED,"body")
		label(quick,"›",Vector2(424,6),26,44,34,MINT,"headline")
		var create := choice("PvpCreate",Vector2(70,562),226,44,COPPER,func(): _pvp_go("create"))
		label(create,"Создать комнату",Vector2(14,2),200,40,17,PAPER,"headline")
		var le := LineEdit.new()
		le.name = "PvpCodeInput"
		le.position = Vector2(308,562)
		le.size = Vector2(118,44)
		le.max_length = 4
		le.placeholder_text = "КОД"
		le.text = pvp_join_code
		le.alignment = HORIZONTAL_ALIGNMENT_CENTER
		le.add_theme_font_override("font",fonts["mono"])
		le.add_theme_font_size_override("font_size",22)
		le.text_changed.connect(func(t: String) -> void: pvp_join_code = t.strip_edges().to_upper())
		le.text_submitted.connect(func(_t: String) -> void: _pvp_go("join"))
		content.add_child(le)
		var join := choice("PvpJoin",Vector2(432,562),98,44,MINT,func(): _pvp_go("join"))
		label(join,"Войти",Vector2(0,2),98,40,17,PAPER,"headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label(content,"Друг создаёт комнату и присылает 4-значный код · «Войти» подключает по коду",Vector2(70,612),470,32,12,MUTED,"body")
		if not pvp_message.is_empty():
			label(content,pvp_message,Vector2(70,640),470,22,13,COPPER,"body")
	else:
		var card := Panel.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.position = Vector2(70,430)
		card.size = Vector2(460,190)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#121c1ff0")
		style.border_width_left = 4
		style.border_color = MINT
		card.add_theme_stylebox_override("panel", style)
		content.add_child(card)
		if pvp_state == "waiting_room" and not pvp_code.is_empty():
			label(card,"КОД КОМНАТЫ — ПЕРЕДАЙТЕ ДРУГУ",Vector2(22,14),420,22,13,MINT,"mono")
			label(card,pvp_code,Vector2(22,38),300,70,62,PAPER,"headline")
			var copy := choice("PvpCopy",Vector2(70+310,430+52),130,40,COPPER,func(): _pvp_copy())
			label(copy,"Копировать",Vector2(0,2),130,36,15,PAPER,"headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label(card,"Ждём игрока по коду…",Vector2(22,114),420,24,16,MUTED,"body")
		else:
			label(card,"ПОИСК СОПЕРНИКА",Vector2(22,14),420,22,13,MINT,"mono")
			label(card,"Ищем соперника…" if pvp_state != "connecting" else "Подключаемся к серверу…",Vector2(22,46),420,44,28,PAPER,"headline")
			label(card,tr("Фракция: %s") % tr(SIDES[pvp_faction]),Vector2(22,98),420,24,15,MUTED,"body")
		var cancel := choice("PvpCancel",Vector2(70,430+190-48),180,38,COPPER,func(): _pvp_cancel())
		label(cancel,"Отмена",Vector2(0,1),180,36,16,PAPER,"headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _pvp_pick(i: int) -> void:
	pvp_faction = i
	show_start()

func _pvp_go(kind: String) -> void:
	pvp_message = ""
	if kind == "join":
		var code := pvp_join_code.strip_edges().to_upper()
		if code.length() != 4:
			pvp_message = "Введите 4-значный код комнаты"
			show_start()
			return
		pvp_state = "connecting"
		show_start()
		pvp_join_requested.emit(code, pvp_faction)
		return
	pvp_state = "connecting"
	show_start()
	if kind == "quick":
		pvp_quick_requested.emit(pvp_faction)
	else:
		pvp_create_requested.emit(pvp_faction)

func _pvp_cancel() -> void:
	pvp_state = "idle"
	pvp_code = ""
	pvp_cancel_requested.emit()
	show_start()

func _pvp_copy() -> void:
	if not pvp_code.is_empty():
		DisplayServer.clipboard_set(pvp_code)

func set_pvp_waiting(mode: String, code: String) -> void:
	pvp_state = "waiting_room" if mode == "room" else "waiting_quick"
	pvp_code = code
	pvp_message = ""
	if visible and not loading_screen and not end_screen:
		show_start()

func set_pvp_error(msg: String) -> void:
	pvp_state = "idle"
	pvp_code = ""
	pvp_message = msg
	if visible and not loading_screen and not end_screen:
		show_start()

func reset_pvp() -> void:
	pvp_state = "idle"
	pvp_code = ""
	pvp_message = ""

func _select_difficulty(level: int) -> void:
	selected_difficulty = clampi(level, 0, 2)
	show_start()

func show_loading(side: int, level: int, mission_label: String = "") -> void:
	end_screen = false
	loading_screen = true
	selected_side = clampi(side, 0, 2)
	selected_difficulty = clampi(level, 0, 2)
	loading_accent = MINT if selected_side == 0 else (COPPER if selected_side == 1 else RKN_PINK)
	loading_progress = 0.16
	prepare()
	if is_instance_valid(codex_button):
		codex_button.hide()
	if is_instance_valid(records_button):
		records_button.hide()
	if is_instance_valid(music_button):
		music_button.hide()
	if is_instance_valid(lang_button):
		lang_button.hide()
	if is_instance_valid(fs_button):
		fs_button.hide()
	if is_instance_valid(gfx_button):
		gfx_button.hide()
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(70, 250)
	card.size = Vector2(510, 214)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0f191ef5")
	style.set_corner_radius_all(4)
	style.set_border_width_all(1)
	style.border_width_left = 4
	style.border_color = Color(loading_accent.r, loading_accent.g, loading_accent.b, 0.55)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 10
	card.add_theme_stylebox_override("panel", style)
	content.add_child(card)
	stripe(card, Vector2.ZERO, Vector2(4, 214), loading_accent)
	var kicker := tr("ЗАГРУЗКА ОПЕРАЦИИ   /   %s") % tr(mission_label).to_upper() if not mission_label.is_empty() else tr("ЗАГРУЗКА МАТЧА   /   МОСКВА")
	var klbl := label(card, kicker, Vector2(26, 20), 458, 22, 13, loading_accent, "mono")
	klbl.clip_text = true
	label(card, SIDES[selected_side], Vector2(26, 48), 380, 44, 34, PAPER, "headline")
	label(card, tr("Сложность: %s") % tr(DIFFICULTIES[selected_difficulty]), Vector2(26, 94), 380, 24, 15, MUTED, "body")
	var load_emb_p: String = EMBLEM_PATHS[clampi(selected_side, 0, EMBLEM_PATHS.size() - 1)]
	if ResourceLoader.exists(load_emb_p):
		var load_emb_tex := load(load_emb_p) as Texture2D
		if load_emb_tex != null:
			var lemb := TextureRect.new()
			lemb.texture = load_emb_tex
			lemb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lemb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lemb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lemb.position = Vector2(416, 46)
			lemb.size = Vector2(68, 68)
			card.add_child(lemb)
	loading_bar = Control.new()
	loading_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loading_bar.position = Vector2(26, 134)
	loading_bar.size = Vector2(458, 18)
	loading_bar.draw.connect(_draw_loading_bar)
	card.add_child(loading_bar)
	loading_status_label = label(card, "Разворачиваем карту Москвы…", Vector2(26, 162), 376, 26, 15, PAPER, "body")
	loading_status_label.clip_text = true
	loading_pct_label = label(card, "%d%%" % roundi(loading_progress * 100.0), Vector2(410, 162), 74, 26, 14, loading_accent, "mono")
	loading_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	loading_bar.queue_redraw()

func set_loading_progress(progress: float, status_text: String) -> void:
	loading_progress = clampf(progress, 0.0, 1.0)
	if is_instance_valid(loading_status_label):
		loading_status_label.text = status_text
	if is_instance_valid(loading_pct_label):
		loading_pct_label.text = "%d%%" % roundi(loading_progress * 100.0)
	if is_instance_valid(loading_bar):
		loading_bar.queue_redraw()

func _draw_loading_bar() -> void:
	if not is_instance_valid(loading_bar): return
	var w := loading_bar.size.x
	var h := loading_bar.size.y
	var bh := 10.0
	var by := (h - bh) * 0.5
	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = Color("#0b1318")
	track_sb.set_corner_radius_all(3)
	track_sb.set_border_width_all(1)
	track_sb.border_color = Color(loading_accent.r, loading_accent.g, loading_accent.b, 0.30)
	loading_bar.draw_style_box(track_sb, Rect2(0.0, by, w, bh))

	var inner_w := w - 4.0
	var fill_w := clampf(inner_w * loading_progress, 8.0, inner_w)
	var y0 := by + 2.0
	var y1 := by + bh - 2.0
	var x0 := 2.0
	var x1 := x0 + fill_w
	var c_left := loading_accent.darkened(0.28)
	var c_right := loading_accent.lightened(0.22)
	var pts := PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
	var cols := PackedColorArray([c_left, c_right, c_right, c_left])
	loading_bar.draw_polygon(pts, cols)
	loading_bar.draw_line(Vector2(x0, y0 + 0.5), Vector2(x1, y0 + 0.5), Color(1.0, 1.0, 1.0, 0.24), 1.0)
	if fill_w >= 4.0:
		loading_bar.draw_rect(Rect2(x1 - 3.0, y0, 3.0, y1 - y0), Color(1.0, 1.0, 1.0, 0.65))
	for ti in range(1, 10):
		var tx := floorf(w * float(ti) * 0.1)
		loading_bar.draw_line(Vector2(tx, y0), Vector2(tx, y1), Color(0.04, 0.08, 0.10, 0.36), 1.0)

func show_result(won: bool, faction: int, elapsed: float, delivered: int, waves: int, extra: Dictionary = {}) -> void:
	end_screen = true
	loading_screen = false
	_last_campaign_summary = {}
	_last_result_args = {"won": won, "faction": faction, "elapsed": elapsed, "delivered": delivered, "waves": waves, "extra": extra}
	won_round = won
	selected_side = clampi(faction,0,2)
	prepare()
	var accent: Color = (RKN_PINK if selected_side == 2 else MINT) if won else COPPER
	stripe(content,Vector2(70,110),Vector2(37,3),accent)
	label(content,"ПЕПЕЛЬНОЕ КОЛЬЦО   /   ИТОГ МАТЧА",Vector2(70,125),460,27,14,accent,"mono")
	label(content,"Победа!" if won else "Район слит",Vector2(66,177),492,92,76,PAPER,"headline")
	label(content,SIDES[selected_side],Vector2(69,272),456,35,27,PAPER,"headline")
	var verdict := ""
	var v_idx := floori(elapsed) % 3
	if won:
		var z_wins := [
			"Миллениалы отменены! Самокаты безраздельно правят Садовым.",
			"Стрим набрал миллион донатов! Все хрущёвки сданы в каршеринг.",
			"Нейросети победили ипотеку: на Арбате теперь сплошной коворкинг."
		]
		var m_wins := [
			"Ипотека закрыта досрочно! На районе тихо и пахнет лавандовым рафом.",
			"Самокаты разрядились, ЖКХ выставило счёт: победа строго по ГОСТу!",
			"Вражеский бунт подавлен — все на корпоратив с оливье!"
		]
		var rkn_wins := [
			"Протокол 451 исполнен! Район переведён в суверенный интранет по реестру.",
			"Банхаммер очистил квартал — несертифицированный трафик заблокирован!",
			"Порты закрыты, жалобы отклонены: порядок наведён строго по предписанию."
		]
		verdict = rkn_wins[v_idx] if selected_side == 2 else (z_wins[v_idx] if selected_side == 0 else m_wins[v_idx])
	else:
		var loses := [
			"Вашу базу снесли под реновацию. Придётся искать новую хрущёвку.",
			"Управляющая компания отключила свет и отобрала литий за неуплату.",
			"Ваш штаб отменили в комментариях и закатали в свежую плитку."
		]
		verdict = loses[v_idx]
	label(content,verdict,Vector2(70,309),490,48,17,MUTED,"body")
	var seconds := maxi(0,floori(elapsed))
	var totals := ["%d:%02d" % [floori(seconds/60.0),seconds%60],str(maxi(0,delivered)),str(maxi(0,waves))]
	var titles := ["ВРЕМЯ МАТЧА","ДОСТАВЛЕНО ЛИТИЯ","ВОЛН ОТБИТО"]
	stripe(content,Vector2(70,378),Vector2(460,1),Color("#64756d"))
	for i in 3:
		var x := 70+i*153
		label(content,titles[i],Vector2(x,387),151,20,12,MUTED,"mono")
		label(content,totals[i],Vector2(x-1,408),149,40,32,accent,"headline")
	var sub_titles := ["УНИЧТОЖЕНО / ПОТЕРИ","СНЕСЕНО ДОМОВ","ЯЩИКИ СНАБЖЕНИЯ"]
	var sub_vals := ["%d / %d" % [int(extra.get("kills", 0)), int(extra.get("losses", 0))], str(int(extra.get("ruins", 0))), str(int(extra.get("crates", 0)))]
	for i in 3:
		var x := 70+i*153
		label(content,sub_titles[i],Vector2(x,452),151,18,11,MUTED,"mono")
		label(content,sub_vals[i],Vector2(x-1,470),149,28,22,PAPER,"headline")
	stripe(content,Vector2(70,504),Vector2(460,1),Color("#64756d"))
	restart_button = choice("PlayAgain",Vector2(70,521),209,54,accent,restart_requested.emit)
	menu_button = choice("ChangeFaction",Vector2(291,521),239,54,COPPER,menu_requested.emit)
	label(restart_button,"Ещё раз",Vector2(18,4),170,44,21,PAPER,"headline")
	label(menu_button,"Сменить фракцию",Vector2(18,4),205,44,21,PAPER,"headline")
	var new_achs: Array = extra.get("new_achievements", [])
	if not new_achs.is_empty():
		_add_achievement_strip(Vector2(70, 588), 460, new_achs)

func _add_achievement_strip(at: Vector2, width: float, new_achs: Array) -> void:
	var strip := Panel.new()
	strip.position = at
	strip.size = Vector2(width, 42)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14, 0.12, 0.05, 0.94)
	st.border_width_left = 4
	st.border_color = Color("#ffd166")
	strip.add_theme_stylebox_override("panel", st)
	content.add_child(strip)
	var names: Array[String] = []
	for a: Variant in new_achs:
		if a is Dictionary:
			names.append(tr(str((a as Dictionary).get("title", ""))))
	var msg := tr("ОТКРЫТО ДОСТИЖЕНИЕ: %s") % ", ".join(names)
	var sl := label(strip, msg, Vector2(14, 0), width - 24, 42, 14, Color("#ffe68a"), "headline")
	sl.clip_text = true

func _draw_vector_star(ctrl: Control, center: Vector2, r_out: float, r_in: float, filled: bool, fill_col: Color, edge_col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang: float = -PI * 0.5 + float(i) * (TAU / 10.0)
		var rad: float = r_out if (i % 2) == 0 else r_in
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	if filled:
		ctrl.draw_circle(center, r_out * 1.15, Color(fill_col.r, fill_col.g, fill_col.b, 0.20))
	ctrl.draw_colored_polygon(pts, fill_col)
	var ring := PackedVector2Array()
	for p: Vector2 in pts:
		ring.append(p)
	ring.append(pts[0])
	ctrl.draw_polyline(ring, edge_col, 1.5, true)

func show_campaign_result(summary: Dictionary) -> void:
	end_screen = true
	loading_screen = false
	_last_result_args = {}
	_last_campaign_summary = summary.duplicate(true)
	var won: bool = bool(summary.get("won", false))
	won_round = won
	selected_side = clampi(int(summary.get("faction", 0)), 0, 1)
	prepare()
	var accent: Color = MINT if selected_side == 0 else COPPER
	if won:
		accent = Color("#58e0b0")
	var gold := Color("#ffd95e")
	var code := str(summary.get("code", ""))
	var mtitle := str(summary.get("title", "Миссия"))
	var stars: int = clampi(int(summary.get("stars", 0)), 0, 3)
	var prev_stars: int = clampi(int(summary.get("best_stars_prev", 0)), 0, 3)
	stripe(content, Vector2(70, 52), Vector2(44, 3), accent)
	label(content, tr("ПЕПЕЛЬНОЕ КОЛЬЦО   /   ИТОГИ МИССИИ · %s") % code, Vector2(70, 62), 480, 22, 13, accent, "mono")
	if won and stars > prev_stars:
		label(content, "НОВЫЙ РЕКОРД!", Vector2(560, 62), 180, 22, 13, gold, "mono")
	label(content, "Миссия выполнена!" if won else "Миссия провалена", Vector2(68, 88), 580, 62, 54, PAPER, "headline")
	label(content, "%s · %s" % [tr(mtitle), tr(SIDES[selected_side])], Vector2(70, 154), 600, 28, 21, MUTED, "headline")

	var star_box := Panel.new()
	star_box.name = "CampaignStarsPanel"
	star_box.position = Vector2(70, 192)
	star_box.size = Vector2(590, 74)
	star_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s_st := StyleBoxFlat.new()
	s_st.bg_color = Color("#121c1fe8")
	s_st.border_width_left = 4
	s_st.border_color = gold if stars > 0 else COPPER
	star_box.add_theme_stylebox_override("panel", s_st)
	content.add_child(star_box)
	var stars_ctrl := Control.new()
	stars_ctrl.position = Vector2(12, 5)
	stars_ctrl.size = Vector2(190, 64)
	stars_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars_ctrl.draw.connect(func() -> void:
		for si in 3:
			var filled: bool = si < stars
			_draw_vector_star(
				stars_ctrl,
				Vector2(28.0 + float(si) * 60.0, 32.0),
				22.0, 10.0, filled,
				gold if filled else Color("#243239"),
				Color("#fff3b8") if filled else Color("#4a5c64")
			))
	star_box.add_child(stars_ctrl)
	var grade := "ПОПРОБУЙТЕ ЕЩЁ РАЗ"
	if stars == 3:
		grade = "ИДЕАЛЬНАЯ ОПЕРАЦИЯ"
	elif stars == 2:
		grade = "ОТЛИЧНАЯ РАБОТА"
	elif stars == 1:
		grade = "ЗАДАЧА ВЫПОЛНЕНА"
	label(star_box, grade, Vector2(214, 12), 360, 26, 20, gold if stars > 0 else COPPER, "headline")
	label(star_box, tr("Оценка: %d из 3 звёзд") % stars, Vector2(214, 40), 360, 20, 13, MUTED, "mono")

	var criteria: Array = summary.get("star_criteria", [])
	for ci in mini(criteria.size(), 3):
		var cdict: Dictionary = criteria[ci]
		var cdone: bool = bool(cdict.get("done", false))
		var cy: float = 280.0 + float(ci) * 30.0
		var chk := Control.new()
		chk.position = Vector2(72.0, cy + 4.0)
		chk.size = Vector2(18.0, 18.0)
		chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chk.draw.connect(func() -> void:
			var r := Rect2(1.0, 1.0, 16.0, 16.0)
			if ci == 0:
				if cdone:
					chk.draw_rect(r, Color(0.32, 0.25, 0.04, 0.95), true)
					chk.draw_rect(r, Color("#ffd84d"), false, 1.4)
					chk.draw_polyline(PackedVector2Array([Vector2(4.0, 9.2), Vector2(7.6, 13.0), Vector2(14.0, 5.0)]), Color("#fff4b8"), 2.2, true)
				else:
					chk.draw_rect(r, Color(0.20, 0.16, 0.03, 0.90), true)
					chk.draw_rect(r, Color("#f5cf47"), false, 1.3)
			elif ci == 1:
				if cdone:
					chk.draw_rect(r, Color(0.09, 0.31, 0.19, 0.95), true)
					chk.draw_rect(r, Color("#5cf09a"), false, 1.4)
					chk.draw_polyline(PackedVector2Array([Vector2(4.0, 9.2), Vector2(7.6, 13.0), Vector2(14.0, 5.0)]), Color("#c4ffdc"), 2.2, true)
				else:
					chk.draw_rect(r, Color(0.04, 0.17, 0.10, 0.90), true)
					chk.draw_rect(r, Color("#4ae08a"), false, 1.3)
			elif cdone:
				chk.draw_rect(r, Color(0.11, 0.30, 0.24, 0.95), true)
				chk.draw_rect(r, Color("#6ef0ba"), false, 1.4)
				chk.draw_polyline(PackedVector2Array([Vector2(4.0, 9.2), Vector2(7.6, 13.0), Vector2(14.0, 5.0)]), Color("#8affce"), 2.2, true)
			else:
				chk.draw_rect(r, Color(0.08, 0.12, 0.14, 0.90), true)
				chk.draw_rect(r, Color("#566a70"), false, 1.3))
		content.add_child(chk)
		var crit_col := (Color("#ffe68a") if ci == 0 else (Color("#aef5c8") if ci == 1 else PAPER)) if cdone else MUTED
		label(content, str(cdict.get("label", "")), Vector2(98.0, cy), 560.0, 24.0, 15, crit_col, "body")

	stripe(content, Vector2(70, 378), Vector2(590, 1), Color("#64756d"))
	var seconds := maxi(0, floori(float(summary.get("elapsed_s", 0.0))))
	var stat_titles := ["ВРЕМЯ", "ФРАГИ / ПОТЕРИ", "ДОБЫТО ЛИТИЯ", "ГЛУШИЛКИ / 5G" if bool(summary.get("sabotage", false)) else "РУИНЫ / ЯЩИКИ"]
	var fourth_val := "%d/%d · %d/%d" % [int(summary.get("jammers_destroyed", 0)), int(summary.get("jammers_total", 0)), int(summary.get("towers_captured", 0)), int(summary.get("towers_total", 0))] if bool(summary.get("sabotage", false)) else "%d / %d" % [int(summary.get("ruins", 0)), int(summary.get("crates", 0))]
	var stat_vals := [
		"%d:%02d" % [seconds / 60, seconds % 60],
		"%d / %d" % [int(summary.get("kills", 0)), int(summary.get("losses", 0))],
		str(maxi(0, int(summary.get("delivered", 0)))),
		fourth_val
	]
	for si in 4:
		var sx: float = 70.0 + float(si) * 148.0
		label(content, stat_titles[si], Vector2(sx, 390), 144, 18, 11, MUTED, "mono")
		label(content, stat_vals[si], Vector2(sx - 1, 410), 144, 34, 24, accent, "headline")
	stripe(content, Vector2(70, 454), Vector2(590, 1), Color("#64756d"))

	if won and code == "F7":
		var prog := CampaignStore.load_progress()
		var comp_dict: Dictionary = prog.get("completed", {})
		var stars_dict: Dictionary = prog.get("stars", {})
		var total_stars := 0
		for sv in stars_dict.values():
			total_stars += int(sv)
		var fin_banner := Panel.new()
		fin_banner.name = "CampaignCompleteBanner"
		fin_banner.position = Vector2(70, 536)
		fin_banner.size = Vector2(590, 74)
		fin_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fst := StyleBoxFlat.new()
		fst.bg_color = Color(0.08, 0.14, 0.12, 0.94)
		fst.border_width_left = 4
		fst.border_color = gold
		fin_banner.add_theme_stylebox_override("panel", fst)
		content.add_child(fin_banner)
		label(fin_banner, "КАМПАНИЯ «ПЕПЕЛЬНОЕ КОЛЬЦО» ПРОЙДЕНА!", Vector2(14, 6), 560, 20, 14, gold, "mono")
		label(fin_banner, tr("Пройдено миссий: %d / 13   ·   Собрано звёзд: %d / 39   ·   Москва свободна!") % [comp_dict.size(), total_stars], Vector2(14, 27), 560, 20, 13, PAPER, "body")
		label(fin_banner, "ОТКРЫТО: 3-я фракция «Роскомнадзор-тян» в режимах Схватка и Выживание!", Vector2(14, 49), 560, 20, 13, RKN_PINK.lightened(0.18), "headline")

	var next_id := str(summary.get("next_id", ""))
	if won and not next_id.is_empty():
		var nxt := choice("NextMission", Vector2(70, 472), 232, 54, Color("#58e0b0"), func(): campaign_next_requested.emit(next_id))
		label(nxt, "Следующая ›", Vector2(18, 4), 196, 44, 21, PAPER, "headline")
		restart_button = choice("PlayAgain", Vector2(314, 472), 166, 54, accent, restart_requested.emit)
		label(restart_button, "Ещё раз", Vector2(18, 4), 130, 44, 20, PAPER, "headline")
		menu_button = choice("CampaignMapBtn", Vector2(492, 472), 168, 54, COPPER, campaign_map_requested.emit)
		label(menu_button, "К миссиям", Vector2(18, 4), 134, 44, 20, PAPER, "headline")
	else:
		restart_button = choice("PlayAgain", Vector2(70, 472), 210, 54, accent, restart_requested.emit)
		label(restart_button, "Ещё раз", Vector2(18, 4), 174, 44, 21, PAPER, "headline")
		menu_button = choice("CampaignMapBtn", Vector2(296, 472), 220, 54, COPPER, campaign_map_requested.emit)
		label(menu_button, "К миссиям", Vector2(18, 4), 184, 44, 21, PAPER, "headline")
	var c_achs: Array = summary.get("new_achievements", [])
	if not c_achs.is_empty():
		var ay := 616.0 if (won and code == "F7") else 540.0
		_add_achievement_strip(Vector2(70, ay), 590, c_achs)

func polygon(points: Array, tint: Color) -> void:
	var verts := PackedVector2Array()
	for p in points: verts.append(Vector2(float(p[0]),float(p[1])))
	draw_colored_polygon(verts,tint)

func tower(x: float, base: float, width: float, height: float, depth: float, face: Color, lights: bool, rng: RandomNumberGenerator) -> void:
	var top := base-height
	polygon([[x,top],[x+width,top],[x+width,base],[x,base]],face)
	polygon([[x+width,top],[x+width+depth,top-depth*0.52],[x+width+depth,base-depth*0.52],[x+width,base]],face.darkened(0.35))
	polygon([[x,top],[x+depth,top-depth*0.52],[x+width+depth,top-depth*0.52],[x+width,top]],face.lightened(0.16))
	if width >= 18:
		for row in range(1,int(height / 13)):
			for col in range(0,int((width-5)/10)):
				var tint := face.darkened(0.35)
				if lights and rng.randf() < 0.13: tint = Color("#dba77d")
				draw_rect(Rect2(x+4+col*10,top+row*13,4,4),tint)

func _draw_embers() -> void:
	if size.x <= 1.0 or size.y <= 1.0 or BG_ART == null or not is_instance_valid(ember_layer):
		return
	var tex_sz := BG_ART.get_size()
	var cover := maxf(size.x / maxf(1.0, tex_sz.x), size.y / maxf(1.0, tex_sz.y))
	var breathe := 1.034 + 0.012 * sin(anim_time * 0.42)
	var draw_sz := tex_sz * cover * breathe
	var drift := Vector2(sin(anim_time * 0.27) * 9.0, cos(anim_time * 0.21) * 5.0) + parallax
	var draw_pos := (size - draw_sz) * 0.5 + drift
	for e in embers:
		var life := fmod(anim_time * float(e.speed) + float(e.phase), 1.0)
		var origin: Vector2 = FIRE_SOURCES[int(e.src)] + Vector2(e.jitter)
		var sway_t := anim_time * float(e.sway_f) + float(e.phase) * TAU
		var u := origin.x + float(e.drift) * pow(life, 1.15) + sin(sway_t) * float(e.sway_a) * life
		var v := origin.y - float(e.rise) * pow(life, 0.85)
		var prev_life := maxf(0.0, life - 0.018)
		var prev_u := origin.x + float(e.drift) * pow(prev_life, 1.15) + sin(sway_t - 0.12) * float(e.sway_a) * prev_life
		var prev_v := origin.y - float(e.rise) * pow(prev_life, 0.85)
		var pos := draw_pos + Vector2(u * draw_sz.x, v * draw_sz.y)
		var prev_pos := draw_pos + Vector2(prev_u * draw_sz.x, prev_v * draw_sz.y)
		var flicker := 0.65 + 0.35 * sin(anim_time * 13.0 + float(e.phase) * 37.0)
		var alpha := (1.0 - life * life) * smoothstep(0.0, 0.09, life) * flicker
		var r := float(e.radius) * (1.08 - life * 0.45)
		var heat := Color(1.0, lerpf(0.92, 0.32, life), lerpf(0.55, 0.06, life), alpha)
		ember_layer.draw_line(prev_pos, pos, Color(heat.r, heat.g, heat.b, alpha * 0.52), maxf(0.65, r * 0.75), true)
		ember_layer.draw_circle(pos, r * 1.55, Color(heat.r, heat.g * 0.65, 0.1, alpha * 0.16))
		ember_layer.draw_circle(pos, r, heat)
	for lf in leaves:
		var life := fmod(anim_time * float(lf.speed) + float(lf.phase), 1.0)
		var lx := draw_pos.x + draw_sz.x * (0.28 + life * 0.74)
		var ly := draw_pos.y + draw_sz.y * (float(lf.y) + sin(anim_time * float(lf.bob) + float(lf.phase) * TAU) * 0.035 - life * 0.06)
		var a := anim_time * float(lf.spin) + float(lf.phase) * TAU
		var sz := float(lf.size)
		var alpha := sin(life * PI) * 0.58
		var col := Color(0.54, 0.42, 0.22, alpha) if lf.warm else Color(0.24, 0.46, 0.22, alpha)
		var dir := Vector2(cos(a), sin(a)) * sz
		var side := Vector2(-sin(a), cos(a)) * (sz * 0.42)
		var pts := PackedVector2Array([Vector2(lx, ly) - dir, Vector2(lx, ly) + side, Vector2(lx, ly) + dir, Vector2(lx, ly) - side])
		ember_layer.draw_colored_polygon(pts, col)
