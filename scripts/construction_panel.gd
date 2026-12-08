extends PanelContainer

signal build_chosen(kind: String)
signal build_cancelled()
signal harvester_ordered()
signal return_home()
signal unit_ordered(kind: String)
signal map_focused(point: Vector3)
signal map_ordered(point: Vector3)
signal mute_toggled()
signal time_cycled()
signal ability_requested()
signal pause_requested()
signal repair_requested(building_id: int)
signal sell_requested(building_id: int)
signal upgrade_requested(key: String)
signal event_clicked()

const Symbol := preload("construction_symbol.gd")
const MiniMap := preload("minimap.gd")
const Economy := preload("base_economy.gd")
const KINDS := ["slab","yard","generator","refinery","barracks","factory","turret","wall","mine"]
const ARMIES := [
	["scout","drone","streamer","buggy","neuro","carrier","eva_mech"],
	["survivor","barista","engineer","apc","craft","howitzer","mammoth_zhek"],
	["rkn_rover","rkn_censor","rkn_enforcer","rkn_firewall","rkn_obelisk"]
]
const BUILDING_FLAVOR := {
	"slab": "Вечная московская традиция — весной переложим!",
	"yard": "Отсюда согласуется любая несанкционированная стройка.",
	"generator": "Жужжит, искрит и позволяет не сидеть без роутера.",
	"refinery": "Принимает литий без очереди, паспорта и СНИЛС.",
	"barracks": "Обучает бойцов за секунды, но без ДМС.",
	"factory": "Тяжёлая техника собирается строго из старых каршерингов.",
	"turret": "Не спрашивает прописку — сразу открывает огонь.",
	"wall": "Надёжнее, чем обещания застройщика сдать дом в срок.",
	"mine": "Фирменная дорожная яма для нежданных гостей."
}
const UNIT_FLAVOR := {
	"scout": "Несёт смерть по выделенке со скоростью 40 км/ч.",
	"drone": "Принесёт посылку прямо на голову (если GPS не промажет).",
	"streamer": "Отменяет врагов в прямом эфире за донаты.",
	"buggy": "Взял каршеринг, поставил неон и поехал на разборки.",
	"neuro": "Генерирует лучи смерти и галлюцинации по промпту.",
	"carrier": "Пункт выдачи заказов на гусеницах: доставка за 15 минут.",
	"eva_mech": "Убер-мех Синдиката: ЕВА-015 с рельсотроном, сплешем и самовосстановлением щита.",
	"survivor": "Запасся перцовкой и гречкой с 2007 года.",
	"barista": "Варит раф 900°C — врагу точно не понравится прожарка.",
	"engineer": "Чинит базу синей изолентой, захватывает здания по акту.",
	"apc": "Бронированный опенспейс с печеньками и дедлайнами.",
	"craft": "Танк с двойной прочностью и хмелем IBU 1000.",
	"howitzer": "Разрушительный капремонт на выезд: платёжка прилетит с неба.",
	"mammoth_zhek": "Убер-танк Ордена: двойные стволы, мега-бур спереди и авторемонт от бригады ЖЭКа."
}
const JOBS := {
	"to_ore":"Едет на месторождение",
	"mine":"Добывает литий",
	"to_demolish":"Едет на снос постройки",
	"demolish":"Сносит постройку",
	"to_refinery":"Возвращается на базу",
	"unload":"Разгружается",
	"wait":"Ожидает маршрут"
}
const INK := Color("#172026")
const PAPER := Color("#f6f1dc")
const MUTED := Color("#b4c3bf")
const MINT := Color("#66b8ff")
const COPPER := Color("#f3ad7a")
const ALERT := Color("#ff9a79")
const RULE := Color("#46534f")

var economy: Economy
var body: Control
var fonts := {}
var styles := {}
var cards := {}
var active_kind := ""
var radar: Control
var visibility_model: Node
var combat: Node
var rover_enemy_skin := false
var zombie_5g_enemy_skin := false
var selected_units: Array = []
var tab := "build"
var tab_build: Button
var tab_troops: Button
var mute_button: Button
var mute_label: Label
var build_section: Control
var troops_section: Control
var catalog_faction := -1
var unit_cards := {}
var upgrade_buttons := {}
var queue_rows := {}
var credits: Label
var power: Label
var power_status: Label
var power_fill: ColorRect
var order_button: Button
var order_cost: Label
var order_status: Label
var order_fill: ColorRect
var order_divider: ColorRect
var order_track: ColorRect
var detail_kicker: Label
var detail_title: Label
var detail_line: Label
var detail_stats: Label
var detail_fill: ColorRect
var detail_track: ColorRect
var repair_button: Button
var sell_button: Button
var ability_button: Button
var ability_label: Label
var pause_button: Button
var _selected_building_id := -1
var hint: Label
var hint_button: Button
var last_hint := ""
var message_until := 0

func setup(model: Economy) -> void:
	economy = model
	if body != null:
		refresh("",-1,"")
		_apply_tech_visibility()
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	for variant in ["display","body","mono"]:
		var type := SystemFont.new()
		if variant == "mono":
			type.font_names = PackedStringArray(["Consolas","Menlo","DejaVu Sans Mono"])
		elif variant == "display":
			type.font_names = PackedStringArray(["Bahnschrift","Segoe UI","DejaVu Sans"])
			type.font_weight = 650
		else:
			type.font_names = PackedStringArray(["Segoe UI","DejaVu Sans"])
		fonts[variant] = type
	styles.normal = plate(Color("#1d2830"), Color("#31424a"), 1)
	styles.hover = plate(Color("#2a3b44"), Color("#4d6975"), 1)
	styles.pressed = plate(Color("#384d56"), COPPER, 2)
	styles.active = plate(Color("#243942"), COPPER, 3)
	styles.disabled = plate(Color("#161f24"), Color("#243036"), 1)
	var root_sb := StyleBoxFlat.new()
	root_sb.bg_color = Color("#10181ef5")
	root_sb.border_color = COPPER
	root_sb.set_border_width_all(1)
	root_sb.border_width_left = 3
	root_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	root_sb.shadow_size = 6
	add_theme_stylebox_override("panel", root_sb)
	body = Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	make_resources()
	build_section = section()
	troops_section = section()
	troops_section.hide()
	make_catalog()
	make_order()
	make_detail()
	radar = MiniMap.new()
	radar.name = "Radar"
	body.add_child(radar)
	place(radar,171,10,142,142)
	radar.focused.connect(func(point: Vector3): map_focused.emit(point))
	radar.order_issued.connect(func(point: Vector3): map_ordered.emit(point))
	refresh("",-1,"")
	if economy != null and economy.player_no_base and combat != null:
		set_tab("troops")
	_apply_tech_visibility()

func add_ping(pos: Vector3, color: Color = ALERT) -> void:
	if is_instance_valid(radar):
		radar.add_ping(pos, color)

var _is_muted := false
var mute_icon: Control
var time_button: Button
var time_icon: Control
var time_label: Label
var _night_amt := 0.0

func set_clock(clock_str: String, night_amount: float, phase_label: String) -> void:
	_night_amt = night_amount
	if is_instance_valid(time_label):
		time_label.text = clock_str
		time_label.add_theme_color_override("font_color", Color("#9ec4ff") if night_amount > 0.55 else (COPPER if night_amount > 0.15 else PAPER))
	if is_instance_valid(time_icon):
		time_icon.queue_redraw()
	if is_instance_valid(time_button):
		time_button.tooltip_text = TranslationServer.translate("%s (%s) · Нажмите или [T], чтобы сменить время суток") % [phase_label, clock_str]

func _draw_time_icon() -> void:
	if not is_instance_valid(time_icon): return
	if _night_amt > 0.52:
		# Crisp vector crescent moon + star
		var moon_col := Color("#9ec4ff")
		time_icon.draw_circle(Vector2(10.5, 14.0), 5.2, moon_col)
		time_icon.draw_circle(Vector2(13.0, 12.2), 4.6, Color("#263238"))
		time_icon.draw_circle(Vector2(15.5, 8.8), 1.1, PAPER)
	else:
		# Crisp vector sun with 8 rays (gold by day, amber-orange at sunset/dawn)
		var sun_col := COPPER if _night_amt > 0.12 else Color("#ffd466")
		var c := Vector2(10.5, 14.0)
		time_icon.draw_circle(c, 3.6, sun_col)
		for i in 8:
			var a := i * PI * 0.25
			var d := Vector2(cos(a), sin(a))
			time_icon.draw_line(c + d * 5.0, c + d * 6.8, sun_col, 1.4, true)

func set_muted(is_muted: bool) -> void:
	_is_muted = is_muted
	if is_instance_valid(mute_icon):
		mute_icon.queue_redraw()
	if is_instance_valid(mute_button):
		mute_button.tooltip_text = "Включить звук" if is_muted else "Выключить звук"

func _draw_mute_icon() -> void:
	if not is_instance_valid(mute_icon): return
	var col: Color = ALERT if _is_muted else MINT
	var body := PackedVector2Array([Vector2(6, 11), Vector2(10, 11), Vector2(14.5, 7), Vector2(14.5, 21), Vector2(10, 17), Vector2(6, 17)])
	mute_icon.draw_colored_polygon(body, col)
	if _is_muted:
		mute_icon.draw_line(Vector2(18, 10.5), Vector2(24, 17.5), col, 2.0, true)
		mute_icon.draw_line(Vector2(24, 10.5), Vector2(18, 17.5), col, 2.0, true)
	else:
		mute_icon.draw_arc(Vector2(16.0, 14.0), 3.8, -0.78, 0.78, 10, col, 1.7, true)
		mute_icon.draw_arc(Vector2(16.0, 14.0), 7.0, -0.78, 0.78, 12, col, 1.7, true)

func bind_radar(grid: Node, resources: Node, units: Node, fog: Node, rig: Node) -> void:
	visibility_model = fog
	radar.bind(grid,resources,units,fog,rig)

func section() -> Control:
	var item := Control.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(item)
	item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return item

func bind_combat(sim: Node) -> void:
	combat = sim
	catalog_faction = -1
	selected_units.clear()
	if body != null:
		sync_catalog()
		set_tab("troops" if economy.player_no_base else "build")
		_apply_tech_visibility()

func set_selection(ids: Array) -> void:
	selected_units = ids.duplicate()

func plate(background: Color, border: Color = Color.TRANSPARENT, left: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(3)
	if border != Color.TRANSPARENT:
		style.border_color = border
		style.set_border_width_all(1)
		style.border_width_left = maxi(1, left)
	elif left > 0:
		style.border_color = Color("#364850")
		style.border_width_left = left
	style.set_content_margin_all(0)
	return style

func place(node: Control, x: float, y: float, width: float, height: float) -> void:
	node.position = Vector2(x,y)
	node.size = Vector2(width,height)

func text(parent: Control, title: String, x: float, y: float, width: float, height: float, pts: int, color: Color, variant: String = "body") -> Label:
	var item := Label.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_override("font",fonts[variant])
	item.add_theme_font_size_override("font_size",pts)
	item.add_theme_color_override("font_color",color)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(item)
	place(item,x,y,width,height)
	item.text = title
	return item

func bar(parent: Control, x: float, y: float, width: float, height: float, tint: Color) -> ColorRect:
	var item := ColorRect.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.color = tint
	parent.add_child(item)
	place(item,x,y,width,height)
	return item

func icon(parent: Control, kind: String, color: Color, x: float, y: float, scale_px: float) -> Control:
	var side := economy.faction if economy != null else 0
	var item := Symbol.new(kind, color, side)
	parent.add_child(item)
	place(item,x,y,scale_px,scale_px)
	return item

func control_button(parent: Control, x: float, y: float, w: float, h: float, callback: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled"]:
		button.add_theme_stylebox_override(state,styles[state])
	button.pressed.connect(callback)
	parent.add_child(button)
	place(button,x,y,w,h)
	return button

func make_resources() -> void:
	var cr_card := bar(body, 10, 8, 154, 51, Color("#172229"))
	bar(cr_card, 0, 0, 2, 51, COPPER)
	var pw_card := bar(body, 10, 62, 154, 90, Color("#172229"))
	bar(pw_card, 0, 0, 2, 90, MINT)
	var rad_frame := bar(body, 169, 8, 146, 146, Color("#0f171d"))
	bar(rad_frame, 0, 0, 146, 1, RULE)
	bar(rad_frame, 0, 145, 146, 1, RULE)
	bar(rad_frame, 0, 0, 1, 146, RULE)
	bar(rad_frame, 145, 0, 1, 146, RULE)
	text(body,"КРЕДИТЫ",16,10,122,17,11,MUTED,"mono")
	credits = text(body,"",15,23,136,35,28,COPPER,"display")
	text(body,"ЭНЕРГИЯ",16,65,136,15,11,MUTED,"mono")
	power = text(body,"",15,79,140,26,20,PAPER,"display")
	var track := bar(body,16,111,142,3,RULE)
	power_fill = bar(track,0,0,0,4,MINT)
	power_status = text(body,"",16,117,144,34,11,MUTED)
	power_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar(body,12,158,301,1,RULE)

func make_catalog() -> void:
	tab_build = control_button(body,12,164,82,29,set_tab.bind("build"))
	tab_troops = control_button(body,98,164,82,29,set_tab.bind("troops"))
	tab_build.name = "BuildTab"
	tab_troops.name = "TroopsTab"
	var first := text(tab_build,"Стройка",0,0,82,28,15,PAPER,"display")
	var second := text(tab_troops,"Войска",0,0,82,28,15,PAPER,"display")
	first.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	second.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_build.add_theme_stylebox_override("normal",styles.active)
	tab_troops.disabled = combat == null
	time_button = control_button(body,184,164,57,28,func(): time_cycled.emit())
	time_button.name = "TimeToggle"
	time_button.tooltip_text = "Время суток (T)"
	time_icon = Control.new()
	time_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_icon.size = Vector2(20, 28)
	time_icon.draw.connect(_draw_time_icon)
	time_button.add_child(time_icon)
	time_label = text(time_button,"14:30",19,1,36,26,11,PAPER,"mono")
	mute_button = control_button(body,245,164,32,28,func(): mute_toggled.emit())
	mute_button.tooltip_text = "Выключить звук"
	mute_icon = Control.new()
	mute_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mute_icon.size = Vector2(32, 28)
	mute_icon.draw.connect(_draw_mute_icon)
	mute_button.add_child(mute_icon)
	var home := control_button(body,281,164,32,28,func(): return_home.emit())
	home.tooltip_text = "К строительному двору"
	icon(home,"home",MUTED,7,5,18)
	for idx in KINDS.size():
		var kind: String = KINDS[idx]
		var spec: Dictionary = economy.DATA[kind]
		var row := control_button(build_section,12,199+idx*26,301,25,on_card.bind(kind))
		var glyph := icon(row,kind,MINT,7,3,19)
		var btitle := text(row,Economy.building_title(kind, economy.faction),34,0,164,24,14,PAPER,"display")
		var dims: Vector2i = spec.size
		text(row,"%d×%d" % [dims.x,dims.y],202,0,39,24,11,MUTED,"mono")
		var price := text(row,"%d" % int(spec.cost),242,1,47,22,14,COPPER,"mono")
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var b_flavor := str(BUILDING_FLAVOR.get(kind, ""))
		row.tooltip_text = TranslationServer.translate("%s · %d кр. · %d с%s") % [Economy.building_title(kind, economy.faction),int(spec.cost),ceili(spec.seconds),("" if b_flavor.is_empty() else "\n" + b_flavor)]
		cards[kind] = {"button":row,"price":price,"glyph":glyph,"title":btitle}

func make_order() -> void:
	order_divider = bar(build_section,15,440,296,1,RULE)
	order_button = control_button(build_section,12,447,301,38,func(): harvester_ordered.emit())
	order_button.tooltip_text = "Курьерский харвестер: возит литий и сносит старые дома под реновацию."
	icon(order_button,"harvester",COPPER,8,7,24)
	text(order_button,"Заказать харвестер",41,3,179,31,16,PAPER,"display")
	order_cost = text(order_button,"",244,5,45,28,16,COPPER,"mono")
	order_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	order_status = text(build_section,"",15,488,296,18,12,MUTED)
	order_track = bar(build_section,15,510,296,3,RULE)
	order_fill = bar(order_track,0,0,0,3,COPPER)


func _apply_tech_visibility() -> void:
	if body == null or economy == null:
		return
	var no_base: bool = bool(economy.player_no_base)
	if is_instance_valid(tab_build):
		tab_build.disabled = no_base
		tab_build.tooltip_text = "Тактический рейд без строительства базы" if no_base else ""
	if no_base and tab == "build" and combat != null:
		set_tab("troops")
	var vis_b := 0
	for kind: String in KINDS:
		if not cards.has(kind):
			continue
		var allowed: bool = (not no_base) and economy.is_building_allowed(kind)
		var btn: Button = cards[kind].button
		btn.visible = allowed
		if allowed:
			btn.position.y = 199 + vis_b * 26
			vis_b += 1
	if is_instance_valid(order_divider):
		order_divider.visible = not no_base
	if is_instance_valid(order_button):
		order_button.visible = not no_base
	if is_instance_valid(order_status):
		order_status.visible = not no_base
	if is_instance_valid(order_track):
		order_track.visible = not no_base
	if combat != null:
		var owns_facility := {"barracks": false, "factory": false}
		for b: Dictionary in economy.buildings.values():
			if int(b.get("team", 0)) == economy.local_team and not bool(b.get("ally", false)) and owns_facility.has(b.kind):
				owns_facility[b.kind] = true
		var lineup: Array = ARMIES[clampi(catalog_faction, 0, 1)]
		var allowed_list: Array[String] = []
		for kind: String in lineup:
			if not unit_cards.has(kind):
				continue
			var facility: String = str(combat.DATA[kind].get("facility", ""))
			var facility_ok: bool = no_base or facility.is_empty() or economy.is_building_allowed(facility) or bool(owns_facility.get(facility, false))
			if combat.is_unit_allowed(kind) and facility_ok:
				allowed_list.append(kind)
			else:
				(unit_cards[kind].button as Button).visible = false
		var compact := allowed_list.size() >= 7
		var row_h := 28.0 if compact else 32.0
		var step_y := 29.0 if compact else 34.0
		for vis_u in allowed_list.size():
			var kind: String = allowed_list[vis_u]
			var uc: Dictionary = unit_cards[kind]
			var ubtn: Button = uc.button
			ubtn.visible = true
			ubtn.position.y = 197.0 + float(vis_u) * step_y
			ubtn.size.y = row_h
			(uc.caption as Label).position.y = 14.0 if compact else 16.0
			if kind in ["eva_mech", "mammoth_zhek"]:
				(uc.title as Label).add_theme_color_override("font_color", Color("#ffd878"))
		var vis_q := 0
		for q_fac: String in ["barracks", "factory"]:
			if not queue_rows.has(q_fac):
				continue
			var qr: Dictionary = queue_rows[q_fac]
			var show_q: bool = no_base or economy.is_building_allowed(q_fac) or bool(owns_facility.get(q_fac, false))
			(qr.title as Control).visible = show_q
			(qr.status as Control).visible = show_q
			if qr.has("meter"):
				(qr.meter as Control).visible = show_q
			if show_q:
				var qy := 445 + vis_q * 34
				(qr.title as Control).position.y = qy
				(qr.status as Control).position.y = qy + 14
				if qr.has("meter"):
					(qr.meter as Control).position.y = qy + 30
				vis_q += 1
	var vis_up := 0
	for uk: String in ["armor", "speed", "weapon"]:
		if not upgrade_buttons.has(uk):
			continue
		var up_ok: bool = (not no_base) and economy.is_upgrade_allowed(uk)
		var upbtn: Button = upgrade_buttons[uk].button
		upbtn.visible = up_ok
		if up_ok:
			upbtn.position.x = 12 + vis_up * 102
			vis_up += 1

func set_tab(value: String) -> void:
	if value not in ["build","troops"] or (value == "troops" and combat == null):
		return
	tab = value
	tab_build.add_theme_stylebox_override("normal",styles.active if tab == "build" else styles.normal)
	tab_troops.add_theme_stylebox_override("normal",styles.active if tab == "troops" else styles.normal)
	build_section.visible = tab == "build"
	troops_section.visible = tab == "troops"
	if tab == "troops":
		if not active_kind.is_empty(): build_cancelled.emit()
		sync_catalog()
		_apply_tech_visibility()
		update_production()

func sync_catalog() -> void:
	if combat == null or catalog_faction == economy.faction: return
	catalog_faction = economy.faction
	unit_cards.clear()
	upgrade_buttons.clear()
	queue_rows.clear()
	for child in troops_section.get_children():
		troops_section.remove_child(child)
		child.queue_free()
	tab_troops.disabled = false
	var lineup: Array = ARMIES[clampi(catalog_faction,0,2)]
	for idx in lineup.size():
		var kind: String = lineup[idx]
		var spec: Dictionary = combat.DATA[kind]
		var row := control_button(troops_section,12,199+idx*34,301,32,order_unit.bind(kind))
		row.name = "Train_" + kind
		icon(row,kind,MINT,5,3,26)
		var title := text(row,"",36,0,204,17,14,PAPER,"display")
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var title_size := 14
		while title_size > 11 and title.get_theme_font("font").get_string_size(spec.title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x > 204:
			title_size -= 1
		title.add_theme_font_size_override("font_size",title_size)
		title.text = spec.title
		var price := text(row,str(spec.cost),245,1,44,18,14,COPPER,"mono")
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var caption := text(row,"",36,16,254,14,11,MUTED)
		unit_cards[kind] = {"button":row,"caption":caption,"price":price,"title":title}
	var upg_keys := ["armor", "speed", "weapon"]
	var upg_short := ["Броня", "Скорость", "Урон"]
	for i in upg_keys.size():
		var uk: String = upg_keys[i]
		var ub := control_button(troops_section, 12 + i * 102, 405, 97, 25, func(): upgrade_requested.emit(uk))
		var ul := text(ub, upg_short[i], 0, 0, 97, 24, 12, PAPER, "display")
		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var uchk := Control.new()
		uchk.position = Vector2(6, 5)
		uchk.size = Vector2(14, 14)
		uchk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		uchk.visible = false
		uchk.draw.connect(func() -> void:
			uchk.draw_polyline(PackedVector2Array([Vector2(2.5, 7.2), Vector2(5.4, 10.2), Vector2(11.0, 3.8)]), MINT, 2.0, true))
		ub.add_child(uchk)
		upgrade_buttons[uk] = {"button": ub, "label": ul, "check": uchk}
	text(troops_section,"ПРОИЗВОДСТВО",15,430,295,14,10,MINT,"mono")
	for idx in 2:
		var facility: String = ["barracks","factory"][idx]
		var y := 445 + idx*34
		var badge := text(troops_section,Economy.building_title(facility, economy.faction),15,y,130,15,13,PAPER,"display")
		var status := text(troops_section,"",15,y+14,295,15,11,MUTED)
		var meter := bar(troops_section,15,y+30,296,2,RULE)
		queue_rows[facility] = {"title":badge,"status":status,"meter":meter,"fill":bar(meter,0,0,0,3,MINT)}
	_refresh_building_labels()

func _refresh_building_labels() -> void:
	if economy == null:
		return
	for kind: String in cards:
		var spec: Dictionary = economy.DATA[kind]
		var card: Dictionary = cards[kind]
		var title_str: String = Economy.building_title(kind, economy.faction)
		if card.has("glyph") and card.glyph is Symbol:
			(card.glyph as Symbol).faction = clampi(economy.faction, 0, 2)
			(card.glyph as Symbol).queue_redraw()
		if card.has("title"):
			(card.title as Label).text = title_str
		var flavor: String = str(BUILDING_FLAVOR.get(kind, ""))
		if kind == "barracks":
			flavor = "Выдаёт терморюкзаки и ставит курьеров на смену за секунды — без ДМС." if economy.faction == 0 else "Собирает народную дружину ТСЖ по чату подъезда и по ГОСТу."
		(card.button as Button).tooltip_text = TranslationServer.translate("%s · %d кр. · %d с%s") % [title_str, int(spec.cost), ceili(spec.seconds), ("" if flavor.is_empty() else "\n" + flavor)]
	if queue_rows.has("barracks"):
		(queue_rows["barracks"].title as Label).text = Economy.building_title("barracks", economy.faction)

func order_unit(kind: String) -> void:
	if combat != null and combat.can_train(kind, economy.local_team):
		unit_ordered.emit(kind)

func update_production() -> void:
	if combat == null or tab != "troops": return
	var available := {"barracks":0,"factory":0}
	var jobs := {"barracks":[],"factory":[]}
	for id in economy.buildings:
		var b: Dictionary = economy.buildings[id]
		if b.get("team",0) != economy.local_team or not b.ready or not available.has(b.kind): continue
		available[b.kind] += 1
		if combat.queues.has(id): jobs[b.kind].append(combat.queues[id])
	for kind in unit_cards:
		var spec: Dictionary = combat.DATA[kind]
		var card: Dictionary = unit_cards[kind]
		var reason: String = combat.train_reason(kind, economy.local_team)
		var allowed := reason.is_empty()
		var facility_name: String = Economy.building_title(str(spec.facility), economy.faction)
		var duration := str(float(spec.seconds)).trim_suffix(".0").replace(".",",")
		var basic := TranslationServer.translate("%s · %s с") % [facility_name,duration]
		var note := ""
		if not allowed:
			if int(available[spec.facility]) == 0: note = "нужна постройка"
			elif economy.credits < spec.cost: note = "мало кредитов"
			elif jobs[spec.facility].size() >= int(available[spec.facility]): note = "занято"
			else: note = reason
		card.button.disabled = not allowed
		card.caption.text = basic if note.is_empty() else basic+" · "+note
		card.price.add_theme_color_override("font_color",ALERT if economy.credits < spec.cost else COPPER)
		var u_flavor := str(UNIT_FLAVOR.get(kind, ""))
		var wtype := str(spec.get("weapon", ""))
		var role_str := ""
		match wtype:
			"flame", "rifle": role_str = "Роль: против пехоты (+35%)"
			"beam", "shell": role_str = "Роль: бронебойный по технике и зданиям (+30%)"
			"pulse": role_str = "Роль: ЭМИ по технике (+25%)"
			"repair": role_str = "Роль: ремонт и захват зданий"
			"blade": role_str = "Роль: быстрая разведка и ближний бой"
		card.button.tooltip_text = TranslationServer.translate("%s · %d кр.\n%s%s\n%s%s") % [spec.title,int(spec.cost),basic,("" if role_str.is_empty() else "\n" + role_str),"Готов к заказу" if allowed else reason,("" if u_flavor.is_empty() else "\n" + u_flavor)]
	for facility in queue_rows:
		var row: Dictionary = queue_rows[facility]
		if economy.player_no_base:
			row.status.text = "Тактический рейд · без подкреплений"
			row.fill.size.x = 0
			continue
		var batch: Array = jobs[facility]
		var count: int = available[facility]
		if batch.is_empty():
			row.status.text = "Требуется постройка" if count == 0 else TranslationServer.translate("Готово к заказу · свободно %d") % count
			row.fill.size.x = 0
		else:
			var q: Dictionary = batch[0]
			var progress := clampf(float(q.progress),0,1)
			var name_: String = combat.DATA[q.kind].title
			var queued_total := 0
			for job_q: Dictionary in batch:
				queued_total += (job_q.get("items", [job_q.kind]) as Array).size()
			var count_text := TranslationServer.translate(" · в очереди %d") % queued_total if queued_total > 1 else ""
			row.status.text = "%s · %d%%%s" % [name_,roundi(progress*100),count_text]
			row.fill.size.x = 296*progress

func make_detail() -> void:
	var card := bar(body,12,517,301,84,Color("#263334"))
	bar(card,0,0,2,84,Color("#78ad97"))
	detail_kicker = text(card,"",10,4,165,14,11,MINT,"mono")
	detail_title = text(card,"",9,18,281,22,17,PAPER,"display")
	detail_line = text(card,"",10,41,281,17,12,PAPER)
	detail_stats = text(card,"",10,58,281,16,11,MUTED)
	detail_track = bar(card,10,78,281,2,RULE)
	detail_fill = bar(detail_track,0,0,0,2,MINT)
	repair_button = control_button(card,176,4,58,19,func(): if _selected_building_id >= 0: repair_requested.emit(_selected_building_id))
	var rlbl := text(repair_button,"Ремонт",0,0,58,19,11,MINT,"display")
	rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	repair_button.hide()
	sell_button = control_button(card,238,4,56,19,func(): if _selected_building_id >= 0: sell_requested.emit(_selected_building_id))
	var slbl := text(sell_button,"Продать",0,0,56,19,11,COPPER,"display")
	slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sell_button.hide()
	ability_button = control_button(body,12,606,226,25,func(): ability_requested.emit())
	ability_button.tooltip_text = "Суперспособность фракции (Q)"
	ability_label = text(ability_button,"Q · Способность",8,0,210,24,13,PAPER,"display")
	pause_button = control_button(body,243,606,70,25,func(): pause_requested.emit())
	pause_button.tooltip_text = "Меню паузы и скорость (Esc)"
	var plbl := text(pause_button,"Пауза",0,0,70,24,13,MUTED,"display")
	plbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_button = Button.new()
	hint_button.flat = true
	hint_button.focus_mode = Control.FOCUS_NONE
	hint_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hint_button.tooltip_text = "Нажмите или [Пробел] — перейти к событию"
	hint_button.pressed.connect(func(): event_clicked.emit())
	body.add_child(hint_button)
	place(hint_button,12,634,301,40)
	hint = text(hint_button,"",3,1,295,38,11,MUTED)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func on_card(kind: String) -> void:
	if active_kind == kind:
		build_cancelled.emit()
	else:
		build_chosen.emit(kind)

func refresh(selected_kind: String, picked_id: int, pick_type: String, preview: Dictionary = {}) -> void:
	if body == null:
		return
	var changed := active_kind != selected_kind
	active_kind = selected_kind
	credits.text = str(int(economy.credits))
	var supply := int(economy.power_supply)
	var demand := int(economy.power_demand)
	var low := demand > supply
	power.text = "%d / %d" % [supply,demand]
	power.add_theme_color_override("font_color",ALERT if low else PAPER)
	power_fill.size.x = 142.0*clampf(float(demand)/maxf(1.0,float(supply)),0.0,1.0)
	power_fill.color = ALERT if low else MINT
	power_status.text = TranslationServer.translate("Турели выкл. · выпуск %d%%") % roundi(100*float(economy.production_rate)) if low else TranslationServer.translate("Выработка / расход\nРезерв %d") % (supply-demand)
	power_status.add_theme_color_override("font_color",ALERT if low else MUTED)
	for kind in KINDS:
		var parts: Dictionary = cards[kind]
		if changed:
			parts.button.add_theme_stylebox_override("normal",styles.active if kind == active_kind else styles.normal)
			parts.glyph.ink = COPPER if kind == active_kind else MINT
			parts.glyph.queue_redraw()
		var amount := int(economy.DATA[kind].cost)
		if active_kind == kind:
			amount = int(preview.get("cost",amount))
		parts.price.text = "%d" % amount
		parts.price.add_theme_color_override("font_color",COPPER if economy.credits >= amount else ALERT)
	update_order()
	sync_catalog()
	_refresh_building_labels()
	_apply_tech_visibility()
	update_production()
	if tab == "troops":
		for uk: String in upgrade_buttons:
			var item: Dictionary = upgrade_buttons[uk]
			var owned: bool = economy.upgrades[economy.local_team].has(uk)
			var spec: Dictionary = economy.UPGRADES[uk]
			var btn: Button = item.button
			var lbl: Label = item.label
			btn.disabled = owned or economy.credits < int(spec.cost)
			btn.tooltip_text = TranslationServer.translate("%s (%d кр.)") % [str(spec.title), int(spec.cost)]
			var chk: Control = item.check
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
				lbl.add_theme_color_override("font_color", PAPER if economy.credits >= int(spec.cost) else MUTED)
	if combat != null and is_instance_valid(ability_button):
		if not combat.ability_unlocked:
			ability_button.disabled = true
			ability_button.tooltip_text = "Суперспособность откроется в 6-й миссии"
			ability_label.text = "Q · Откроется позже"
			ability_label.add_theme_color_override("font_color", MUTED)
		else:
			var cd := float(combat.ability_cd[economy.local_team])
			var title_ab: String = combat.ability_title(economy.local_team)
			ability_button.disabled = cd > 0.05
			ability_button.tooltip_text = "Суперспособность фракции (Q)"
			if cd > 0.05:
				ability_label.text = TranslationServer.translate("Q · %s (%d с)") % [title_ab, ceili(cd)]
				ability_label.add_theme_color_override("font_color", MUTED)
			else:
				ability_label.text = TranslationServer.translate("Q · %s [ГОТОВО]") % title_ab
				ability_label.add_theme_color_override("font_color", MINT if economy.faction == 0 else (Color("#ff5ea8") if economy.faction == 2 else COPPER))
	if visibility_model != null and pick_type in ["unit","building","harvester"] and picked_id >= 0 and not visibility_model.entity_visible(pick_type,picked_id):
		pick_type = ""
		picked_id = -1
	update_detail(picked_id,pick_type,preview)
	if Time.get_ticks_msec() >= message_until:
		hint.text = last_hint
		hint.add_theme_color_override("font_color",MUTED)

func update_order() -> void:
	if not economy.is_building_allowed("refinery"):
		order_button.disabled = true
		order_cost.text = "---"
		order_cost.add_theme_color_override("font_color", MUTED)
		order_fill.size.x = 0.0
		order_status.text = "Сбор запрещён · доход от 3 дата-центров"
		order_button.tooltip_text = order_status.text
		return
	var refinery := false
	for b: Dictionary in economy.buildings.values():
		if b.kind == "refinery" and b.ready and b.get("team",0) == economy.local_team:
			refinery = true
			break
	var price := int(economy.HARVESTER_COST)
	var progress := float(economy.harvest_progress)
	order_button.disabled = not refinery or progress >= 0.0 or economy.credits < price
	order_cost.text = "%d" % price
	order_cost.add_theme_color_override("font_color",COPPER if economy.credits >= price else ALERT)
	order_fill.size.x = 296.0*clampf(progress,0,1)
	if progress >= 1.0:
		order_status.text = "Машина готова · ожидает свободный выезд"
	elif progress >= 0.0:
		order_status.text = TranslationServer.translate("Сборка харвестера · %d%%") % roundi(progress*100)
	elif not refinery:
		order_status.text = "Первый харвестер — с переработчиком"
	elif economy.credits < price:
		order_status.text = TranslationServer.translate("Не хватает %d кр.") % (price-int(economy.credits))
	else:
		order_status.text = TranslationServer.translate("Переработчик готов · сборка %d с") % int(economy.HARVESTER_SECONDS)
	order_button.tooltip_text = order_status.text

func update_detail(id: int, pick_type: String, preview: Dictionary) -> void:
	detail_track.visible = false
	detail_kicker.add_theme_color_override("font_color",MINT)
	detail_fill.color = MINT
	_selected_building_id = -1
	if is_instance_valid(repair_button): repair_button.hide()
	if is_instance_valid(sell_button): sell_button.hide()
	last_hint = "Выберите постройку. ЛКМ — поставить, ПКМ — отменить."
	if active_kind != "" and economy.DATA.has(active_kind):
		var spec: Dictionary = economy.DATA[active_kind]
		detail_kicker.text = "РАЗМЕЩЕНИЕ"
		detail_title.text = Economy.building_title(active_kind, economy.faction)
		var cost := int(preview.get("cost",spec.cost))
		detail_line.text = TranslationServer.translate("Стоимость %d кр. · %.1f с") % [cost,float(spec.seconds)] if active_kind == "slab" else TranslationServer.translate("Стоимость %d кр. · %d с") % [cost,ceili(spec.seconds)]
		if active_kind == "slab":
			detail_stats.text = "100% здоровья зданий · +18% скорости техники"
		elif preview.has("coverage"):
			detail_stats.text = TranslationServer.translate("Плитка %d%% · здоровье %d/%d") % [roundi(100*float(preview.coverage)),int(preview.get("hp",spec.hp)),int(preview.get("max_hp",spec.hp))]
		else:
			detail_stats.text = "Без плитки здание теряет часть здоровья"
		if preview.has("ok") and not preview.ok and not str(preview.get("reason","")).is_empty():
			last_hint = str(preview.reason)
		else:
			last_hint = "ЛКМ — поставить. ПКМ или повторный выбор — отменить."
	elif pick_type == "unit" and combat != null and combat.units.has(id) and (combat.units[id].team != economy.local_team or selected_units.size() <= 1):
		show_unit(combat.units[id])
	elif not selected_units.is_empty() and combat != null and pick_type not in ["building","harvester"]:
		show_group()
	elif pick_type == "building" and economy.buildings.has(id):
		var b: Dictionary = economy.buildings[id]
		var bkind_p: String = str(b.kind)
		var is_jammer: bool = bkind_p in ["jammer", "sound_stage", "metro_feeder", "proxy_core", "gost_breaker"]
		var is_core: bool = bkind_p == "proxy_core"
		var is_feeder: bool = bkind_p == "metro_feeder"
		var is_repair_tgt: bool = bool(b.get("repair_target", false))
		var is_breaker: bool = bkind_p == "gost_breaker"
		var is_stage: bool = bkind_p == "sound_stage"
		detail_kicker.text = "ЦЕЛЬ МИССИИ · РЕМОНТ" if is_repair_tgt else ("ЦЕЛЬ МИССИИ · ПРОТИВНИК" if is_jammer else ("ЗДАНИЕ ПРОТИВНИКА" if b.get("team",0) != economy.local_team else "ВЫБРАНО ЗДАНИЕ"))
		if is_repair_tgt:
			detail_kicker.add_theme_color_override("font_color", MINT)
			detail_fill.color = MINT
			if is_instance_valid(repair_button): repair_button.hide()
			if is_instance_valid(sell_button): sell_button.hide()
		elif b.get("team",0) != economy.local_team:
			detail_kicker.add_theme_color_override("font_color",ALERT)
			detail_fill.color = ALERT
		else:
			_selected_building_id = id
			if is_instance_valid(repair_button):
				repair_button.visible = b.ready and float(b.hp) < float(b.max_hp) - 0.5
				repair_button.tooltip_text = "Остановить ремонт" if economy.repair_buildings.has(id) else "Починить здание за кредиты"
			if is_instance_valid(sell_button):
				sell_button.visible = true
				sell_button.tooltip_text = TranslationServer.translate("Продать здание (+%d кр.)") % roundi(float(economy.DATA[b.kind].cost) * 0.5)
		detail_title.text = Economy.building_title(bkind_p, int(b.get("faction", economy.faction)))
		if is_jammer:
			detail_stats.text = TranslationServer.translate("Прочность %d / %d") % [ceili(b.hp), ceili(b.max_hp)]
			detail_line.text = "Повреждённый фидер 825В · почините механиком до 100%!" if is_repair_tgt else ("Прокси-сервер РКН · уничтожьте для прорыва!" if is_core else ("Тяговый фидер метро 825В · захватите или уничтожьте!" if is_feeder else ("Ручной рубильник ГОСТ-74 · захватите или уничтожьте!" if is_breaker else ("Концертная саунд-сцена · заглушите звук!" if is_stage else "Подавляет сигнал 5G · уничтожьте!"))))
			set_detail_progress(float(b.hp)/maxf(1.0,float(b.max_hp)))
			last_hint = "Подведите Сеньор-инженера (механика) или нажмите ПКМ по фидеру, чтобы починить его." if is_repair_tgt else ("Уничтожьте Прокси-ядро Д-6, чтобы снять блокировку Кремля." if is_core else ("Уничтожьте или захватите главный фидер, чтобы обесточить узел." if is_feeder else ("Захватите инженером или уничтожьте рубильник ГОСТ-74." if is_breaker else ("Уничтожьте концертную саунд-сцену, чтобы восстановить связь 5G." if is_stage else "Уничтожьте глушилку связи, чтобы восстановить сигнал 5G."))))
			return
		detail_stats.text = TranslationServer.translate("Плитка %d%% · здоровье %d/%d") % [roundi(100*float(b.coverage)),ceili(b.hp),ceili(b.max_hp)]
		if b.get("team", 0) == economy.local_team and b.kind in ["barracks", "factory"]:
			last_hint = "ПКМ по карте — задать точку сбора новых отрядов."
		if not b.ready:
			var progress := clampf(float(b.progress),0,1)
			detail_line.text = TranslationServer.translate("Строительство · %d%%") % roundi(progress*100)
			set_detail_progress(progress)
		else:
			detail_line.text = "Отключена · не хватает энергии" if b.kind == "turret" and not b.powered else "Постройка готова"
			if combat != null and combat.queues.has(id):
				var q: Dictionary = combat.queues[id]
				detail_line.text = "%s · %d%%" % [combat.DATA[q.kind].title,roundi(float(q.progress)*100)]
			set_detail_progress(float(b.hp)/maxf(1.0,float(b.max_hp)))
	elif pick_type == "harvester" and economy.harvesters.has(id):
		var h: Dictionary = economy.harvesters[id]
		detail_kicker.text = "МАШИНА ПРОТИВНИКА" if h.get("team",0) != economy.local_team else "ВЫБРАНА МАШИНА"
		detail_title.text = "Харвестер"
		if h.job == "demolish":
			var prog := clampf(float(h.get("demolish_progress", 0.0)), 0.0, 1.0)
			detail_line.text = TranslationServer.translate("Сносит постройку · %d%%") % roundi(prog * 100.0)
			detail_stats.text = TranslationServer.translate("Лом в кузове %d / %d") % [floori(h.cargo), int(h.capacity)]
			set_detail_progress(prog)
		else:
			detail_line.text = JOBS.get(h.job,"Ожидание")
			detail_stats.text = TranslationServer.translate("Груз %d / %d") % [floori(h.cargo),int(h.capacity)]
			set_detail_progress(float(h.cargo)/maxf(1.0,float(h.capacity)))
		if h.get("team", 0) == economy.local_team:
			last_hint = "ПКМ по старому дому — снести под застройку (+лом), по литию — добывать."
	elif tab == "troops":
		detail_kicker.text = "ГАРНИЗОН"
		detail_title.text = "Синдикат Самоката" if economy.faction == 0 else "Орден Ипотеки"
		var count := 0
		for unit: Dictionary in combat.units.values():
			if unit.team == economy.local_team: count += 1
		detail_line.text = TranslationServer.translate("Ваши бойцы и техника · %d") % count
		detail_stats.text = "ЛКМ или рамка — выбор отряда"
		last_hint = "ПКМ по земле — движение, по противнику — атака."
	else:
		detail_kicker.text = "ДОБЫЧА"
		var own_harvesters := 0
		for h: Dictionary in economy.harvesters.values():
			if h.get("team",0) == economy.local_team: own_harvesters += 1
		detail_title.text = TranslationServer.translate("Харвестеры · %d") % own_harvesters
		detail_line.text = TranslationServer.translate("Доставлено лития · %d") % int(economy.unloaded_total)
		detail_stats.text = TranslationServer.translate("Выпуск техники · %d%% скорости") % roundi(100*float(economy.production_rate))
		if own_harvesters == 0:
			last_hint = "Без плитки здание теряет часть здоровья. ЛКМ — поставить, ПКМ — отменить."

func show_unit(unit: Dictionary) -> void:
	var spec: Dictionary = combat.DATA[unit.kind]
	var rnk := int(unit.get("rank", 0))
	var kills := int(unit.get("kills", 0))
	var is_native_rkn := str(unit.kind).begins_with("rkn_") or str(unit.kind) == "gendo_mech"
	var is_rkn_rover := rover_enemy_skin and int(unit.team) != economy.local_team and not is_native_rkn
	var is_zombie_5g := zombie_5g_enemy_skin and int(unit.team) != economy.local_team
	if is_zombie_5g:
		detail_kicker.text = String(TranslationServer.translate("ЗОМБИ 5G · «НАДЗОР-9000»")) + (String(TranslationServer.translate(" · РАНГ %d")) % rnk if rnk > 0 else "")
		detail_kicker.add_theme_color_override("font_color", Color("#e068ff"))
		detail_fill.color = Color("#cf4eff")
		detail_title.text = "Пиро-зомби Ордена (5G)" if str(unit.kind) == "barista" else "Зомби Ордена (5G)"
	else:
		detail_kicker.text = String(TranslationServer.translate("РОБОТ РКН-ТЯН" if is_rkn_rover else ("ПРОТИВНИК" if unit.team != economy.local_team else "СВОЙ БОЕЦ"))) + (String(TranslationServer.translate(" · РАНГ %d")) % rnk if rnk > 0 else "")
		if unit.team != economy.local_team:
			detail_kicker.add_theme_color_override("font_color",ALERT)
			detail_fill.color = ALERT
		if is_rkn_rover:
			if unit.kind in ["eva_mech", "mammoth_zhek", "howitzer", "carrier"]:
				detail_title.text = "Тяжёлый ровер «Голиаф»"
			elif unit.kind in ["buggy", "neuro", "apc", "craft"]:
				detail_title.text = "Боевой ровер-доставщик"
			else:
				detail_title.text = "Робот-доставщик (РКН)"
		else:
			detail_title.text = spec.title
	detail_line.text = TranslationServer.translate("Здоровье %d / %d") % [ceili(unit.hp),ceili(unit.max_hp)]
	var stat_str := TranslationServer.translate("Урон %d · дальность %.1f м") % [roundi(float(spec.damage)),float(spec.range)]
	if kills > 0:
		stat_str += TranslationServer.translate(" · фраги %d") % kills
	detail_stats.text = stat_str
	set_detail_progress(float(unit.hp)/maxf(1.0,float(unit.max_hp)))
	last_hint = "Выберите свой отряд и нажмите ПКМ по противнику." if unit.team != economy.local_team else "ПКМ по земле — движение, по противнику — атака."
	if unit.team == economy.local_team and unit.kind == "engineer":
		last_hint = "ПКМ по повреждённому союзнику — ремонт, по вражескому зданию — захват."

func show_group() -> void:
	var squad: Array[Dictionary] = []
	var hp := 0.0
	var maximum := 0.0
	for id in selected_units:
		var unit: Dictionary = combat.units.get(id,{})
		if unit.is_empty() or unit.team != economy.local_team: continue
		squad.append(unit)
		hp += float(unit.hp)
		maximum += float(unit.max_hp)
	if squad.size() == 1:
		show_unit(squad[0])
		return
	detail_kicker.text = "ВЫБРАНО"
	detail_title.text = TranslationServer.translate("Отряд · %d") % squad.size()
	detail_line.text = TranslationServer.translate("Общее здоровье %d / %d") % [ceili(hp),ceili(maximum)]
	detail_stats.text = "ПКМ — приказ всему отряду"
	set_detail_progress(hp/maxf(1.0,maximum))
	last_hint = "ПКМ по земле — движение, по противнику — атака."

func set_detail_progress(fraction: float) -> void:
	detail_track.show()
	detail_fill.size.x = 281.0*clampf(fraction,0,1)

func show_message(value: String) -> void:
	if body == null or value.is_empty():
		return
	hint.text = value
	hint.add_theme_color_override("font_color",COPPER)
	message_until = Time.get_ticks_msec()+3500
