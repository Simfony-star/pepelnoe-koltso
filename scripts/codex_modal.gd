extends Control

# 3D Moscow Codex ("3D-Архив Москвы"):
# Interactive 3D turntable inspector for all 21 units, 9 buildings/harvesters, and 11 CO dossiers.

signal closed()

const CombatSim := preload("res://scripts/combat_sim.gd")
const BaseEconomy := preload("res://scripts/base_economy.gd")
const UnitModels := preload("res://scripts/unit_models.gd")
const BaseModels := preload("res://scripts/base_models.gd")
const CampaignData := preload("res://scripts/campaign_data.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")
const StatsStore := preload("res://scripts/stats_store.gd")
const CelStyle := preload("res://scripts/cel_style.gd")

const PAPER := Color("#f6eed9")
const MUTED := Color("#c6d1cb")
const MINT := Color("#5cb8ff")
const COPPER := Color("#ecad7e")
const GOLD := Color("#ffd166")
const RKN_PINK := Color("#ff3578")
const GREEN := Color("#58e0b0")

const SIDES := ["Синдикат Самоката", "Орден Ипотеки", "Роскомнадзор-тян"]
const SIDE_COLORS := [Color("#5cb8ff"), Color("#ecad7e"), Color("#ff3578")]

const UNIT_ORDER := [
	["scout", "drone", "streamer", "buggy", "neuro", "carrier", "eva_mech", "alisa_hero"],
	["survivor", "barista", "engineer", "apc", "craft", "howitzer", "mammoth_zhek"],
	["rkn_rover", "rkn_censor", "rkn_enforcer", "rkn_firewall", "rkn_obelisk", "gendo_mech", "rkn_boss"]
]

const UNIT_LORE := {
	"scout": {"desc": "Стремительный разведчик на электросамокате. Легко обходит фланги и снимает одиночную пехоту, но не любит тяжёлую броню.", "quote": "«На тротуаре не жмись! Батарея 11%, успею!»"},
	"drone": {"desc": "Оператор ударного квадрокоптера. Бьёт с большой дистанции импульсными зарядами, идеален для поддержки второй линии.", "quote": "«Улыбочку, вы в рилсе! Доставка прямо в каску!»"},
	"streamer": {"desc": "Мобильный боец-пропагандист со скорострельной винтовкой. Хорош против пехоты и быстрых рейдов по точкам метро.", "quote": "«Кринж! Отменяем! Чат, жмём F!»"},
	"buggy": {"desc": "Тюнингованный каршеринг с пулемётной турелью. Быстрый перехватчик вражеских харвестеров и разведгрупп.", "quote": "«Каршеринг не мой, го! Неон на максимум!»"},
	"neuro": {"desc": "Средний танк с лучевой нейропушкой. Надёжный костяк ударной колонны Синдиката против техники и укреплений.", "quote": "«Ошибка 404: твоя база! Токены не жалеем!»"},
	"carrier": {"desc": "Тяжёлый мобильный ПВЗ, запускающий рой ударных дронов на сверхдальнюю дистанцию.", "quote": "«Выпускайте рой курьеров! Доставка за 15 мин!»"},
	"eva_mech": {"desc": "Супер-юнит Синдиката: гигантский боевой титан-курьер с рельсовым лучом по площади и саморемонтом.", "quote": "«Синхронизация 400%, заказ принят! Перешагну любую пробку!»"},
	"alisa_hero": {"desc": "Герой-спецагент кампании. Взламывает гермотерминалы метро и поражает врагов ЭМИ-лучом в ближнем и среднем бою.", "quote": "«Роутер на 5 ГГц — сигнал есть! Ща взломаем их шлюзы!»"},
	"survivor": {"desc": "Закалённый боец квартала с перцовым импульсником. Крепкая базовая пехота Ордена для удержания перекрёстков.", "quote": "«Тишина после 23:00! Понаехали на самокатах!»"},
	"barista": {"desc": "Штурмовик с перегретым паровым огнемётом. Выжигает пехоту и лёгкие отряды струёй лавандового рафа 900 °C.", "quote": "«Лавандовый раф 900 °C! С вас 650 рублей!»"},
	"engineer": {"desc": "Специалист ЖКХ с синей изолентой. Чинит союзную технику и ускоряет восстановление обрушенных мостов в 5 раз.", "quote": "«Без ТЗ не чиню! Ща синей изолентой!»"},
	"apc": {"desc": "Бронированный офисный микроавтобус с автопушкой. Универсальная машина поддержки против лёгкой техники.", "quote": "«Опенспейс на гусеницах! Согласовано в 3 инстанциях!»"},
	"craft": {"desc": "Тяжёлый гусеничный танк на крафтовом топливе. Выдерживает плотный огонь и проламывает вражеские линии обороны.", "quote": "«Хмель и броня! Двойной стаут в борт!»"},
	"howitzer": {"desc": "Дальнобойная самоходная гаубица 152 мм. Сносит базы, турели и скопления техники мощным сплеш-уроном.", "quote": "«Платёжка за ЖКХ пришла! Лови квитанцию 152 мм!»"},
	"mammoth_zhek": {"desc": "Супер-юнит Ордена: двухствольный дредноут капремонта с колоссальной бронёй и сокрушительными залпами.", "quote": "«ЖЭК-дредноут выехал на заявку! Два калибра 152 мм — без сдачи!»"},
	"rkn_rover": {"desc": "Быстрый патрульный робот-коллектор. Сканирует частоты и преследует нарушителей протокола.", "quote": "«Сканирую частоту! Выписан цифровой штраф!»"},
	"rkn_censor": {"desc": "Дальнобойный дрон-цензор с фокусированным лучом. Вырезает приоритетные цели за пределами их радиуса огня.", "quote": "«Контент удалён лучом! Глушу сигнал!»"},
	"rkn_enforcer": {"desc": "Тяжёлый бот-блокировщик со щитом протокола. Держит удар на передовой и прикрывает лучевые расчёты.", "quote": "«Доступ запрещён! Статья 451 в действии!»"},
	"rkn_firewall": {"desc": "Скоростной броневик сетевой защиты с пробивным лазером. Одинаково опасен для пехоты и средних танков.", "quote": "«Брандмауэр на марше! Порт 443 закрыт!»"},
	"rkn_obelisk": {"desc": "Тяжёлый штурмовой танк с излучателем «Банхаммер». Сжигает бронетехнику импульсом по площади.", "quote": "«ПЕРМАЧ В ГОЛОВУ! Полная деавторизация!»"},
	"rkn_boss": {"desc": "Финальный босс кампании у Кремля. Двухфазный колосс с круговым ЭМИ-выбросом и сокрушительным лучом.", "quote": "«ПРОТОКОЛ 451: ВСЕХ ЗАБЛОКИРОВАТЬ!»"},
	"gendo_mech": {"desc": "Босс спец-архива под Лубянкой: опытный мех БТИ под управлением робота-предателя ГЕНДО-БТИ-01 с рельсовой пушкой, ЭМИ-импульсом и режимом берсерка.", "quote": "«Полезай в робота, Орден! Комплементация ЖКХ по ГОСТ-74!»"}
}

const BUILDING_LIST := [
	{"id": "yard", "title": "Строительный двор", "desc": "Главный штаб базы. Обеспечивает расширение района и базовую выработку энергии. Потеря всех дворов ведёт к поражению."},
	{"id": "generator", "title": "Генератор", "desc": "Вырабатывает +40 энергии. При нехватке энергии скорость производства юнитов и темп турелей падают."},
	{"id": "refinery", "title": "Переработчик", "desc": "Принимает и перерабатывает руду лития от харвестеров. Первый переработчик поставляется вместе с бесплатным харвестером."},
	{"id": "harvester", "title": "Харвестер лития", "desc": "Автономный сборщик ресурсов. Добывает литий, расчищает городские руины и привозит кредиты на переработчик."},
	{"id": "barracks", "title": "Казармы", "desc": "Центр подготовки пехоты, дронщиков, бариста и инженеров. Быстро разворачивает мобильные отряды."},
	{"id": "factory", "title": "Завод", "desc": "Сборочный цех бронетехники, артиллерии и супер-юнитов. Ключ к доминированию в поздней стадии боя."},
	{"id": "turret", "title": "Турель", "desc": "Автоматическая огневая точка обороны. Надёжно прикрывает подступы к базе и рудные поля при достаточном питании."},
	{"id": "jammer", "title": "Глушилка связи", "desc": "Специальный объект кампании, подавляющий городскую сеть 5G и навигацию союзников."},
	{"id": "proxy_core", "title": "Прокси-ядро Д-6", "desc": "Сверхзащищённый подземный серверный узел под Москвой, координирующий протокол блокировки."}
]

const CO_ORDER := ["max", "alisa", "serega", "lena", "kostya", "igor", "galina", "dimon", "gennady", "mosadmin", "rila"]

const CO_BIOS := {
	"max": "Бывший фронтенд-тимлид из коворкинга на Патриках. Объединил разрозненных курьеров в Синдикат Самоката, когда в городе пропал Wi-Fi и закрыли последнюю кофейню. Планирует штурмы в таск-трекере по двухнедельным спринтам.",
	"alisa": "Инженер-самоучка и гроза подпольных дата-центров. Способна перепаять роутер в темноте под обстрелом и вскрыть любой гермотерминал метро с помощью ключа на 32.",
	"serega": "Легендарный ветеран доставки, который ни разу не опоздал на заказ даже во время 10-балльных пробок и артобстрела на Садовом. Отвечает за логистику харвестеров и снабжение.",
	"lena": "Таинственный сетевой оператор ночных кварталов Москва-Сити. Выходит на связь только текстом в зашифрованных каналах и направляет рои дронов Синдиката.",
	"kostya": "Механик-философ с развязки МКАД. Держит парк кибер-багги и нейро-танков на ходу под джазовые кассеты и запах солярки.",
	"igor": "Стоический лидер Ордена Ипотеки. Выплачивал кредит за двушку двадцать лет и твёрдо намерен защищать каждый квадратный метр строго по СНиПу и ГОСТу.",
	"galina": "Непререкаемая хозяйка подъезда и домового чата. Вооружена синей печатью ТСЖ и умеет организовать круговую оборону двора быстрее любого генерала.",
	"dimon": "Главный инженер капремонта и виртуоз субботнего перфоратора. Лично разработал броню осадных ЖЭК-гаубиц и сверхтанка «Мамонт-ЖЭК».",
	"gennady": "Архивариус секретных планов БТИ и подземных коммуникаций. Знает каждую несущую стену Москвы, отвечает в домовом чате за 0.002 секунды и подозрительно сильно греется в сырую погоду. Ходят слухи, что настоящий Геннадий ушёл на пенсию ещё в 2020-м…",
	"mosadmin": "Голос суверенного интранета и куратор «Протокола 451». Вежливо, но безапелляционно стремится перевести всю столицу в режим тотальной фильтрации и вечного капремонта.",
	"rila": "Следователь по особо дерзким нейросетям и пиратским ретрансляторам. Командует кордонами брандмауэров и проверяет сертификацию каждого самоката."
}

var fonts := {}
var active_tab := "units" # "units" | "buildings" | "commanders"
var active_faction := 0 # 0 | 1 | 2
var selected_unit := "scout"
var selected_building := "yard"
var selected_co := "max"
var cel_mode: int = CelStyle.MODE_TOON_OUTLINE

var _body_box: Control
var _viewport: SubViewport
var _world_env: WorldEnvironment
var _vp_container: SubViewportContainer
var _stage_pivot: Node3D
var _stage_disc: MeshInstance3D
var _preview_root: Node3D
var _cam: Camera3D
var _key_light: DirectionalLight3D
var _rim_light: OmniLight3D
var _disc_mat: ShaderMaterial
static var _disc_shader: Shader
var _dragging := false
var _last_drag_x := 0.0
var _yaw := 0.45
var _preview_time := 0.0
var _preview_rig := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(1280, 720)
	position = Vector2.ZERO
	_init_fonts()
	cel_mode = clampi(int(StatsStore.load_settings().get("cel_mode", CelStyle.MODE_TOON_OUTLINE)), 0, 2)
	_rebuild()


func _init_fonts() -> void:
	if not fonts.is_empty():
		return
	for family in ["headline", "body", "mono"]:
		var font := SystemFont.new()
		match family:
			"headline":
				font.font_names = PackedStringArray(["Bahnschrift", "Arial", "DejaVu Sans"])
				font.font_weight = 700
			"body":
				font.font_names = PackedStringArray(["Segoe UI", "Helvetica Neue", "DejaVu Sans"])
			"mono":
				font.font_names = PackedStringArray(["Consolas", "Menlo", "DejaVu Sans Mono"])
		fonts[family] = font


func open_modal(start_tab: String = "units") -> void:
	active_tab = start_tab
	visible = true
	var cfg := StatsStore.load_settings()
	cel_mode = clampi(int(cfg.get("cel_mode", CelStyle.MODE_TOON_OUTLINE)), 0, 2)
	_rebuild()
	apply_graphics_quality(int(cfg.get("graphics_quality", 1)))
	_sync_viewport_active()


func apply_graphics_quality(gq: int) -> void:
	var q := clampi(gq, 0, 2)
	if is_instance_valid(_viewport):
		_viewport.msaa_3d = Viewport.MSAA_DISABLED if q <= 0 else (Viewport.MSAA_2X if (q == 1 or OS.has_feature("web")) else Viewport.MSAA_4X)
	if is_instance_valid(_key_light):
		_key_light.shadow_enabled = (q >= 1)


func apply_cel_mode(mode: int) -> void:
	cel_mode = clampi(mode, CelStyle.MODE_PBR, CelStyle.MODE_TOON_OUTLINE)
	if is_instance_valid(_preview_root):
		var is_bldg := (active_tab == "buildings")
		for ch in _preview_root.get_children():
			CelStyle.apply_to_node(ch, cel_mode, is_bldg)


func close_modal() -> void:
	visible = false
	_sync_viewport_active()
	closed.emit()


func refresh_locale() -> void:
	if visible:
		_rebuild()


func _sync_viewport_active() -> void:
	if is_instance_valid(_viewport):
		var want_3d := visible and (active_tab == "units" or active_tab == "buildings")
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if want_3d else SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(_stage_pivot):
		return
	if active_tab == "units" or active_tab == "buildings":
		var rot_spd := 0.34 if (active_tab == "units" and selected_unit == "rkn_boss") else 0.65
		if not _dragging:
			_yaw += delta * rot_spd
		_stage_pivot.rotation.y = _yaw
		_animate_preview(delta)


func _animate_preview(delta: float) -> void:
	_preview_time += delta
	if active_tab != "units" or _preview_rig.is_empty():
		return
	var t := _preview_time
	var kind := str(_preview_rig.get("kind", ""))
	if kind == "rkn_boss":
		var pelvis := _preview_rig.get("pelvis") as Node3D
		if is_instance_valid(pelvis):
			pelvis.position.y = float(_preview_rig.get("pelvis_y0", 0.0)) + sin(t * 2.1) * 0.032
			pelvis.rotation.z = sin(t * 1.05) * 0.025
		var torso := _preview_rig.get("torso") as Node3D
		if is_instance_valid(torso):
			torso.rotation.x = sin(t * 2.1 - 0.35) * 0.042
			torso.rotation.y = sin(t * 0.85) * 0.065
		var head := _preview_rig.get("head") as Node3D
		if is_instance_valid(head):
			head.rotation.y = sin(t * 0.92 + 0.6) * 0.14 + sin(t * 2.3) * 0.025
			head.rotation.x = sin(t * 1.65) * 0.045 - 0.02
			head.rotation.z = sin(t * 0.72) * 0.055
		var arm_r := _preview_rig.get("arm_r") as Node3D
		if is_instance_valid(arm_r):
			arm_r.rotation.x = sin(t * 2.1 - 0.7) * 0.065 - 0.03
			arm_r.rotation.z = sin(t * 1.05) * 0.03
		var arm_l := _preview_rig.get("arm_l") as Node3D
		if is_instance_valid(arm_l):
			arm_l.rotation.x = sin(t * 1.7 + 0.8) * 0.06
			arm_l.rotation.z = sin(t * 1.05 + 0.4) * 0.045
		var hair_l := _preview_rig.get("hair_l") as Node3D
		var hair_r := _preview_rig.get("hair_r") as Node3D
		if is_instance_valid(hair_l):
			hair_l.rotation.x = sin(t * 2.6 + 0.3) * 0.08 + 0.05
			hair_l.rotation.z = sin(t * 1.8) * 0.045
		if is_instance_valid(hair_r):
			hair_r.rotation.x = sin(t * 2.6 + 0.9) * 0.08 + 0.05
			hair_r.rotation.z = -sin(t * 1.8 + 0.4) * 0.045
		var wing_l := _preview_rig.get("wing_l") as Node3D
		var wing_r := _preview_rig.get("wing_r") as Node3D
		if is_instance_valid(wing_l) and is_instance_valid(wing_r):
			var wflap := sin(t * 2.3) * 0.065 + 0.04
			wing_l.rotation.y = wflap
			wing_r.rotation.y = -wflap
			wing_l.rotation.z = wflap * 0.42
			wing_r.rotation.z = -wflap * 0.42
		var h_out := _preview_rig.get("halo_out") as Node3D
		if is_instance_valid(h_out):
			var s_o := 1.0 + sin(t * 2.4) * 0.055
			h_out.rotation = Vector3(PI * 0.5 + sin(t * 1.3) * 0.07, cos(t * 0.9) * 0.06, t * 0.75)
			h_out.scale = Vector3.ONE * s_o
		var h_in := _preview_rig.get("halo_in") as Node3D
		if is_instance_valid(h_in):
			var s_i := 1.0 + cos(t * 3.1) * 0.065
			h_in.rotation = Vector3(PI * 0.5 + cos(t * 1.6) * 0.09, sin(t * 1.2) * 0.08, -t * 1.15)
			h_in.scale = Vector3.ONE * s_i
		var mons := _preview_rig.get("monoliths") as Node3D
		if is_instance_valid(mons):
			mons.rotation.y = t * 0.68
			mons.position.y = 3.4 + sin(t * 2.2) * 0.20
			for mi in mons.get_child_count():
				var slab := mons.get_child(mi) as Node3D
				if is_instance_valid(slab):
					slab.position.y = sin(t * 2.8 + float(mi) * 1.57) * 0.16
		var aura := _preview_rig.get("aura_light") as OmniLight3D
		if is_instance_valid(aura):
			aura.light_energy = 1.45 + sin(t * 3.0) * 0.35
		var motes := _preview_rig.get("motes") as Node3D
		if is_instance_valid(motes):
			for mch in motes.get_children():
				var mn := mch as Node3D
				if is_instance_valid(mn):
					var a0 := float(mn.get_meta("mote_ang", 0.0))
					var r0 := float(mn.get_meta("mote_rad", 1.7))
					var y0 := float(mn.get_meta("mote_y0", 2.5))
					var spd := float(mn.get_meta("mote_spd", 1.0))
					var ang := a0 + t * spd
					mn.position = Vector3(cos(ang) * r0, y0 + sin(t * (1.8 + spd * 0.5) + a0) * 0.32, sin(ang) * r0)
					mn.rotation.y = t * 2.4 + a0
					mn.rotation.x = t * 1.5 + a0
	else:
		var torso := _preview_rig.get("torso") as Node3D
		if is_instance_valid(torso):
			torso.rotation.x = sin(t * 2.2) * 0.025
		var head := _preview_rig.get("head") as Node3D
		if is_instance_valid(head):
			head.rotation.y = sin(t * 1.1) * 0.08


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			close_modal()
			get_viewport().set_input_as_handled()


func _on_vp_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_yaw += dx * 0.014


func _label(parent: Control, value: String, at: Vector2, width: float, height: float, pts: int, tint: Color, face: String) -> Label:
	var node := Label.new()
	node.add_theme_font_override("font", fonts[face])
	node.add_theme_font_size_override("font_size", pts)
	node.add_theme_color_override("font_color", tint)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = at
	node.size = Vector2(width, height)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.text = value
	parent.add_child(node)
	return node


func _btn(parent: Control, name_: String, at: Vector2, width: float, height: float, accent: Color, active: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = name_
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		var st := StyleBoxFlat.new()
		var base_bg := Color("#23343b") if active else Color("#162126")
		st.bg_color = {"normal": base_bg, "hover": Color("#2d4048"), "pressed": Color("#3b5058"), "focus": Color.TRANSPARENT}[state]
		st.border_width_left = 3
		st.border_color = accent
		if state == "focus":
			st.set_border_width_all(2)
			st.draw_center = false
		st.set_content_margin_all(0)
		b.add_theme_stylebox_override(state, st)
	b.position = at
	b.size = Vector2(width, height)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _apply_locked_btn(b: Button) -> void:
	b.disabled = true
	b.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	b.tooltip_text = "Пройдите сюжетную кампанию, чтобы открыть секретную фракцию"
	var dstyle := StyleBoxFlat.new()
	dstyle.bg_color = Color("#141b20")
	dstyle.border_width_left = 3
	dstyle.border_color = Color("#4a5864")
	dstyle.set_content_margin_all(0)
	b.add_theme_stylebox_override("disabled", dstyle)


func _rebuild() -> void:
	_viewport = null
	_vp_container = null
	_stage_pivot = null
	_stage_disc = null
	_preview_root = null
	_cam = null
	_rim_light = null
	_dragging = false
	_preview_time = 0.0
	_preview_rig = {}
	for c in get_children():
		remove_child(c)
		c.queue_free()

	var dim := Button.new()
	dim.name = "CodexBackdrop"
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	var dst := StyleBoxFlat.new()
	dst.bg_color = Color(0.03, 0.05, 0.07, 0.82)
	for s in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(s, dst)
	dim.pressed.connect(close_modal)
	add_child(dim)

	var card := Panel.new()
	card.name = "CodexCard"
	card.position = Vector2(76, 36)
	card.size = Vector2(1128, 648)
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color("#0d161af7")
	cst.set_corner_radius_all(4)
	cst.set_border_width_all(1)
	cst.border_width_left = 4
	cst.border_color = COPPER
	cst.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	cst.shadow_size = 14
	card.add_theme_stylebox_override("panel", cst)
	add_child(card)

	_label(card, "ПЕПЕЛЬНОЕ КОЛЬЦО   /   3D-АРХИВ МОСКВЫ", Vector2(26, 14), 560, 20, 12, COPPER, "mono")
	_label(card, "АРХИВ ТЕХНИКИ И КОМАНДИРОВ", Vector2(26, 34), 600, 34, 28, PAPER, "headline")

	var close_b := _btn(card, "CloseCodex", Vector2(986, 28), 116, 36, COPPER, false, close_modal)
	_label(close_b, "Закрыть", Vector2(0, 0), 116, 34, 14, PAPER, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Top tabs
	var tabs := [
		["units", "ЮНИТЫ (21)", MINT],
		["buildings", "ПОСТРОЙКИ (9)", COPPER],
		["commanders", "КОМАНДИРЫ (11)", GOLD]
	]
	for ti in tabs.size():
		var tid := str(tabs[ti][0])
		var on := active_tab == tid
		var tacc: Color = tabs[ti][2] if on else Color("#4a5c58")
		var tb := _btn(card, "CodexTab_%s" % tid, Vector2(26 + ti * 224, 80), 214, 38, tacc, on, func() -> void:
			active_tab = tid
			_rebuild())
		_label(tb, str(tabs[ti][1]), Vector2(0, 0), 214, 36, 15, PAPER if on else MUTED, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var rule := ColorRect.new()
	rule.color = Color("#394b50")
	rule.position = Vector2(26, 128)
	rule.size = Vector2(1076, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rule)

	_body_box = Control.new()
	_body_box.name = "CodexBody"
	_body_box.position = Vector2(26, 138)
	_body_box.size = Vector2(1076, 492)
	_body_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_body_box)

	if active_tab == "commanders":
		_build_commanders_view()
	else:
		_build_3d_inspector_view()
	_sync_viewport_active()


func _build_3d_stage(parent: Control) -> void:
	var frame := Panel.new()
	frame.position = Vector2(342, 46)
	frame.size = Vector2(436, 362)
	var fst := StyleBoxFlat.new()
	fst.bg_color = Color("#16222c")
	fst.set_border_width_all(1)
	fst.border_color = Color("#2e424a")
	frame.add_theme_stylebox_override("panel", fst)
	parent.add_child(frame)

	_vp_container = SubViewportContainer.new()
	_vp_container.name = "TurntableContainer"
	_vp_container.position = Vector2(3, 3)
	_vp_container.size = Vector2(430, 356)
	_vp_container.stretch = true
	_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_vp_container.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_vp_container.gui_input.connect(_on_vp_input)
	frame.add_child(_vp_container)

	_viewport = SubViewport.new()
	_viewport.name = "TurntableViewport"
	_viewport.size = Vector2i(430, 356)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp_container.add_child(_viewport)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1a2733")
	if ResourceLoader.exists("res://assets/textures/moscow_sky_day.hdr"):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load("res://assets/textures/moscow_sky_day.hdr") as Texture2D
		pano.energy_multiplier = 0.72
		var sky := Sky.new()
		sky.radiance_size = Sky.RADIANCE_SIZE_128
		sky.sky_material = pano
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.55
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8faec4")
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.08
	env_node.name = "CodexEnv"
	env_node.environment = env
	_world_env = env_node
	_viewport.add_child(env_node)

	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-42.0, 34.0, 0.0)
	_key_light.light_color = Color("#fff3e2")
	_key_light.light_energy = 1.15
	_key_light.shadow_enabled = true
	_key_light.shadow_opacity = 0.60
	_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key_light.directional_shadow_max_distance = 24.0
	_viewport.add_child(_key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-22.0, -140.0, 0.0)
	fill_light.light_color = Color("#7db8e8")
	fill_light.light_energy = 0.32
	_viewport.add_child(fill_light)

	_rim_light = OmniLight3D.new()
	_rim_light.position = Vector3(-2.4, 2.2, -2.0)
	_rim_light.light_energy = 0.85
	_rim_light.omni_range = 10.0
	_rim_light.light_color = SIDE_COLORS[active_faction]
	_viewport.add_child(_rim_light)

	_stage_pivot = Node3D.new()
	_stage_pivot.name = "StagePivot"
	_viewport.add_child(_stage_pivot)

	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 2.85
	cyl.height = 0.16
	cyl.radial_segments = 48
	disc.mesh = cyl
	if _disc_shader == null:
		_disc_shader = Shader.new()
		_disc_shader.code = """shader_type spatial;
uniform vec3 accent_col = vec3(0.36, 0.72, 1.0);
varying vec3 v_local_pos;
varying vec3 v_local_nrm;
void vertex() {
	v_local_pos = VERTEX;
	v_local_nrm = NORMAL;
}
void fragment() {
	float r = length(v_local_pos.xz) / 2.62;
	float is_top = smoothstep(0.55, 0.85, v_local_nrm.y);
	vec3 base = mix(vec3(0.045, 0.072, 0.095), vec3(0.088, 0.128, 0.165), smoothstep(0.0, 0.95, r));
	float ring1 = smoothstep(0.018, 0.004, abs(r - 0.36));
	float ring2 = smoothstep(0.018, 0.004, abs(r - 0.68));
	float ring_rim = smoothstep(0.032, 0.008, abs(r - 0.955));
	float ang = atan(v_local_pos.z, v_local_pos.x);
	float ticks = smoothstep(0.93, 0.992, cos(ang * 24.0)) * smoothstep(0.71, 0.74, r) * (1.0 - smoothstep(0.86, 0.89, r));
	float cross_ax = smoothstep(0.994, 0.999, abs(cos(ang * 2.0))) * smoothstep(0.14, 0.22, r) * (1.0 - smoothstep(0.90, 0.94, r));
	float sweep_ang = mod(ang - TIME * 0.65, 6.2831853);
	float sweep = exp(-sweep_ang * 2.4) * smoothstep(0.10, 0.30, r) * (1.0 - smoothstep(0.92, 0.98, r));
	float side_glow = (1.0 - is_top) * smoothstep(0.025, 0.075, v_local_pos.y + 0.08) * 0.48;
	float holo = is_top * (ring1 * 0.38 + ring2 * 0.55 + ring_rim * 0.95 + ticks * 0.45 + cross_ax * 0.16 + sweep * 0.34) + side_glow;
	ALBEDO = mix(base, accent_col, clamp(holo * 0.55, 0.0, 0.85));
	EMISSION = accent_col * holo * 1.15;
	METALLIC = mix(0.58, 0.18, clamp(holo, 0.0, 1.0));
	ROUGHNESS = mix(0.32, 0.16, clamp(holo, 0.0, 1.0));
	SPECULAR = 0.75;
}
"""
	_disc_mat = ShaderMaterial.new()
	_disc_mat.shader = _disc_shader
	var init_ac: Color = SIDE_COLORS[active_faction]
	_disc_mat.set_shader_parameter("accent_col", Vector3(init_ac.r, init_ac.g, init_ac.b))
	disc.material_override = _disc_mat
	disc.position = Vector3(0.0, -0.09, 0.0)
	_stage_pivot.add_child(disc)
	_stage_disc = disc

	_preview_root = Node3D.new()
	_preview_root.name = "PreviewRoot"
	_stage_pivot.add_child(_preview_root)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.position = Vector3(0.0, 2.4, 4.8)
	_viewport.add_child(_cam)
	_cam.look_at(Vector3(0.0, 0.7, 0.0), Vector3.UP)
	_cam.make_current()
	apply_graphics_quality(int(StatsStore.load_settings().get("graphics_quality", 1)))

	var drag_bg := ColorRect.new()
	drag_bg.name = "DragHintBg"
	drag_bg.position = Vector2(3, 333)
	drag_bg.size = Vector2(430, 26)
	drag_bg.color = Color(0.035, 0.060, 0.088, 0.74)
	drag_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(drag_bg)
	var drag_hint := _label(frame, "Тяните мышью для вращения 3D-модели", Vector2(10, 334), 416, 22, 11, Color("#dbe6e0"), "mono")
	drag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _spawn_preview_model() -> void:
	if not is_instance_valid(_preview_root) or not is_instance_valid(_cam):
		return
	for ch in _preview_root.get_children():
		_preview_root.remove_child(ch)
		ch.queue_free()
	if is_instance_valid(_rim_light):
		_rim_light.light_color = SIDE_COLORS[active_faction]
	if _disc_mat != null:
		var ac: Color = SIDE_COLORS[active_faction]
		_disc_mat.set_shader_parameter("accent_col", Vector3(ac.r, ac.g, ac.b))
	if is_instance_valid(_stage_disc):
		_stage_disc.scale = Vector3(1.22, 1.0, 1.22) if (active_tab == "units" and selected_unit == "rkn_boss") else Vector3.ONE

	var model: Node3D = null
	var cam_dist := 4.4
	var cam_h := 2.2
	var look_y := 0.65

	_preview_rig = {}
	_preview_time = 0.0
	if active_tab == "units":
		var ukind := selected_unit
		var udata: Dictionary = CombatSim.DATA.get(ukind, {})
		var ufac := int(udata.get("faction", active_faction))
		if ukind == "rkn_boss":
			model = UnitModels.make_rkn_boss()
			cam_dist = 13.2
			cam_h = 4.4
			look_y = 3.15
			_yaw = 0.18
			_stage_pivot.rotation.y = _yaw
		elif ukind == "gendo_mech":
			model = UnitModels.make_gendo_mech()
			cam_dist = 8.4
			cam_h = 3.2
			look_y = 1.85
			_yaw = 0.22
			_stage_pivot.rotation.y = _yaw
		else:
			model = UnitModels.make(ukind, ufac)
			if bool(udata.get("uber", false)):
				cam_dist = 6.9
				cam_h = 2.95
				look_y = 1.48
			elif ukind in UnitModels.VEHICLES:
				cam_dist = 4.8
				cam_h = 2.3
				look_y = 0.75
			else:
				cam_dist = 3.1
				cam_h = 1.65
				look_y = 0.65
	else:
		var bkind := selected_building
		if bkind == "harvester":
			model = BaseModels.harvester(active_faction)
			cam_dist = 4.8
			cam_h = 2.3
			look_y = 0.75
		else:
			var bdata: Dictionary = BaseEconomy.DATA.get(bkind, {})
			var bsz: Vector2i = bdata.get("size", Vector2i(2, 2))
			model = BaseModels.building(bkind, active_faction, bsz)
			var span := float(maxi(bsz.x, bsz.y))
			cam_dist = 5.4 + span * 2.2
			cam_h = 3.2 + span * 1.15
			look_y = 0.9 + span * 0.25

	if model != null:
		_preview_root.add_child(model)
		CelStyle.apply_to_node(model, cel_mode, active_tab == "buildings")
		if active_tab == "units":
			var pelvis_p := model.find_child("Pelvis", true, false) as Node3D
			_preview_rig = {
				"kind": selected_unit,
				"pelvis": pelvis_p,
				"pelvis_y0": pelvis_p.position.y if is_instance_valid(pelvis_p) else 0.0,
				"torso": model.find_child("Torso", true, false) as Node3D,
				"head": model.find_child("Head", true, false) as Node3D,
				"arm_l": model.find_child("ArmL", true, false) as Node3D,
				"arm_r": model.find_child("ArmR", true, false) as Node3D,
				"wing_l": model.find_child("WingL", true, false) as Node3D,
				"wing_r": model.find_child("WingR", true, false) as Node3D,
				"hair_l": model.find_child("HairL", true, false) as Node3D,
				"hair_r": model.find_child("HairR", true, false) as Node3D,
				"halo_out": model.get_node_or_null("BossHaloOuter") as Node3D,
				"halo_in": model.get_node_or_null("BossHaloInner") as Node3D,
				"monoliths": model.get_node_or_null("BossMonoliths") as Node3D,
				"aura_light": model.get_node_or_null("BossAuraLight") as OmniLight3D,
				"motes": model.get_node_or_null("BossEnergyMotes") as Node3D,
			}
	_cam.position = Vector3(0.0, cam_h, cam_dist)
	_cam.look_at(Vector3(0.0, look_y, 0.0), Vector3.UP)


func _build_3d_inspector_view() -> void:
	var rkn_ok := CampaignStore.is_rkn_unlocked()
	var d6_ok := rkn_ok or CampaignStore.is_completed("z6") or CampaignStore.is_completed("m6")
	var m6_ok := rkn_ok or CampaignStore.is_completed("m6")
	if active_faction == 2 and not rkn_ok:
		active_faction = 0
		selected_unit = str(UNIT_ORDER[0][0])
	if active_tab == "buildings" and selected_building == "proxy_core" and not d6_ok:
		selected_building = "yard"

	# Faction selector pills at top of body
	for fi in 3:
		var fac_locked := (fi == 2 and not rkn_ok)
		var on := (active_faction == fi) and not fac_locked
		var fac_acc: Color = Color("#4a5864") if fac_locked else (SIDE_COLORS[fi] if on else Color("#4a5c58"))
		var fb := _btn(_body_box, "CodexFac_%d" % fi, Vector2(fi * 224, 0), 214, 34, fac_acc, on, func() -> void:
			if not fac_locked:
				active_faction = fi
				if active_tab == "units":
					selected_unit = str(UNIT_ORDER[fi][0])
				_rebuild())
		if fac_locked:
			_apply_locked_btn(fb)
			_label(fb, "??? · ЗАСЕКРЕЧЕНО", Vector2(0, 0), 214, 32, 13, MUTED.darkened(0.28), "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			_label(fb, SIDES[fi], Vector2(0, 0), 214, 32, 13, PAPER if on else MUTED, "headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Left item list (max 9 items cleanly fitting in 440px height)
	if active_tab == "units":
		var ulist: Array = UNIT_ORDER[active_faction]
		if not (selected_unit in ulist):
			selected_unit = str(ulist[0])
		if (selected_unit == "rkn_boss" and not rkn_ok) or (selected_unit == "gendo_mech" and not m6_ok):
			selected_unit = str(ulist[0])
		for idx in ulist.size():
			var uid := str(ulist[idx])
			var is_boss_locked := (uid == "rkn_boss" and not rkn_ok) or (uid == "gendo_mech" and not m6_ok)
			var udata: Dictionary = CombatSim.DATA.get(uid, {})
			var on := selected_unit == uid
			var acc: Color = Color("#4a5864") if is_boss_locked else (SIDE_COLORS[active_faction] if on else Color("#3c4b52"))
			var ib := _btn(_body_box, "CodexItem_%s" % uid, Vector2(0, 46 + idx * 52), 326, 46, acc, on, func() -> void:
				if not is_boss_locked:
					selected_unit = uid
					_rebuild())
			if is_boss_locked:
				_apply_locked_btn(ib)
				_label(ib, "??? · Секретный объект", Vector2(14, 4), 296, 22, 15, MUTED.darkened(0.25), "headline")
				_label(ib, "Откроется после миссии M6 под Лубянкой" if uid == "gendo_mech" else "Откроется после финала кампании", Vector2(14, 24), 296, 18, 11, MUTED.darkened(0.35), "body")
			else:
				var utitle := _label(ib, str(udata.get("title", uid)), Vector2(14, 3), 246, 22, 15, PAPER if on else MUTED, "headline")
				utitle.clip_text = true
				var ucost := int(udata.get("cost", 0))
				var sub_txt := tr("%d кр. · HP %d") % [ucost, int(udata.get("hp", 0))] if ucost > 0 else tr("Спецотряд · HP %d") % int(udata.get("hp", 0))
				_label(ib, sub_txt, Vector2(14, 24), 296, 18, 11, MUTED, "mono")
	else:
		for idx in BUILDING_LIST.size():
			var bd: Dictionary = BUILDING_LIST[idx]
			var bid := str(bd.id)
			var b_locked := (bid == "proxy_core" and not d6_ok)
			var on := (selected_building == bid) and not b_locked
			var acc: Color = Color("#4a5864") if b_locked else (SIDE_COLORS[active_faction] if on else Color("#3c4b52"))
			var ib := _btn(_body_box, "CodexBldg_%s" % bid, Vector2(0, 46 + idx * 48), 326, 42, acc, on, func() -> void:
				if not b_locked:
					selected_building = bid
					_rebuild())
			if b_locked:
				_apply_locked_btn(ib)
				_label(ib, "??? · ЗАСЕКРЕЧЕНО", Vector2(14, 0), 296, 40, 14, MUTED.darkened(0.28), "headline")
			else:
				var bl := _label(ib, str(bd.title), Vector2(14, 0), 296, 40, 15, PAPER if on else MUTED, "headline")
				bl.clip_text = true

	# Center 3D turntable viewport
	_build_3d_stage(_body_box)
	_spawn_preview_model()

	# Right Tactical Spec Panel + bottom lore box
	var spec := Panel.new()
	spec.position = Vector2(792, 46)
	spec.size = Vector2(284, 362)
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color("#121d22f0")
	sp_st.border_width_left = 3
	sp_st.border_color = SIDE_COLORS[active_faction]
	spec.add_theme_stylebox_override("panel", sp_st)
	_body_box.add_child(spec)

	var lore_box := Panel.new()
	lore_box.position = Vector2(342, 418)
	lore_box.size = Vector2(734, 72)
	var lst := StyleBoxFlat.new()
	lst.bg_color = Color("#111b20ee")
	lst.border_width_left = 3
	lst.border_color = GOLD
	lore_box.add_theme_stylebox_override("panel", lst)
	_body_box.add_child(lore_box)

	if active_tab == "units":
		var udata: Dictionary = CombatSim.DATA.get(selected_unit, {})
		var ulore: Dictionary = UNIT_LORE.get(selected_unit, {})
		_label(spec, tr(SIDES[active_faction]).to_upper(), Vector2(16, 12), 252, 18, 11, SIDE_COLORS[active_faction], "mono")
		var t_lbl := _label(spec, str(udata.get("title", selected_unit)), Vector2(16, 30), 252, 46, 20, PAPER, "headline")
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var fac_key := str(udata.get("facility", ""))
		var fac_name := "Казармы" if fac_key == "barracks" else ("Завод" if fac_key == "factory" else "Особый юнит")
		var cost_v := int(udata.get("cost", 0))
		var cost_txt := tr("%d кр. · %.0f с") % [cost_v, float(udata.get("seconds", 0.0))] if cost_v > 0 else "Сюжетный / Босс"
		_label(spec, tr("Тип: %s") % tr(fac_name), Vector2(16, 82), 252, 20, 12, MUTED, "mono")
		_label(spec, tr("Цена: %s") % tr(cost_txt), Vector2(16, 102), 252, 20, 12, GOLD, "mono")

		_add_stat_bar(spec, "ПРОЧНОСТЬ", str(int(udata.get("hp", 0))), clampf(float(udata.get("hp", 0)) / 1500.0, 0.06, 1.0), 138, GREEN)
		_add_stat_bar(spec, "УРОН ЗАЛПА", str(int(udata.get("damage", 0))), clampf(float(udata.get("damage", 0)) / 120.0, 0.04, 1.0), 184, COPPER)
		_add_stat_bar(spec, "ДАЛЬНОСТЬ", "%.1f" % float(udata.get("range", 0.0)), clampf(float(udata.get("range", 0.0)) / 16.0, 0.1, 1.0), 230, MINT)
		_add_stat_bar(spec, "СКОРОСТЬ", "%.1f" % float(udata.get("speed", 0.0)), clampf(float(udata.get("speed", 0.0)) / 7.5, 0.1, 1.0), 276, GOLD)
		var q_lbl := _label(spec, str(ulore.get("quote", "")), Vector2(16, 322), 252, 34, 12, COPPER, "body")
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var d_lbl := _label(lore_box, str(ulore.get("desc", "")), Vector2(16, 8), 702, 56, 14, PAPER, "body")
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		var b_entry: Dictionary = BUILDING_LIST[0]
		for bd: Dictionary in BUILDING_LIST:
			if str(bd.id) == selected_building:
				b_entry = bd
				break
		_label(spec, tr(SIDES[active_faction]).to_upper(), Vector2(16, 12), 252, 18, 11, SIDE_COLORS[active_faction], "mono")
		var bt_lbl := _label(spec, str(b_entry.title), Vector2(16, 32), 252, 40, 22, PAPER, "headline")
		bt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		if selected_building == "harvester":
			_add_stat_bar(spec, "ЦЕНА", tr("%d кр.") % BaseEconomy.HARVESTER_COST, 0.4, 96, GOLD)
			_add_stat_bar(spec, "ПРОЧНОСТЬ", "420", 0.35, 148, GREEN)
			_add_stat_bar(spec, "ВМЕСТИМОСТЬ", "%d" % int(BaseEconomy.HARVESTER_CAPACITY), 0.75, 200, MINT)
			_add_stat_bar(spec, "СБОРКА", tr("%.0f с") % BaseEconomy.HARVESTER_SECONDS, 0.55, 252, COPPER)
		else:
			var bdata: Dictionary = BaseEconomy.DATA.get(selected_building, {})
			var bcost := int(bdata.get("cost", 0))
			var bhp := int(bdata.get("hp", 0))
			var bpow := int(bdata.get("power", 0))
			var bsz: Vector2i = bdata.get("size", Vector2i(2, 2))
			_add_stat_bar(spec, "ЦЕНА", (tr("%d кр.") % bcost) if bcost > 0 else "Объект карты", clampf(float(bcost) / 500.0, 0.1, 1.0), 96, GOLD)
			_add_stat_bar(spec, "ПРОЧНОСТЬ", str(bhp), clampf(float(bhp) / 1850.0, 0.12, 1.0), 148, GREEN)
			var ptxt := ("+%d" % bpow) if bpow > 0 else str(bpow)
			_add_stat_bar(spec, "ЭНЕРГИЯ", ptxt, clampf(absf(float(bpow)) / 40.0, 0.12, 1.0), 200, MINT if bpow >= 0 else COPPER)
			_add_stat_bar(spec, "РАЗМЕР", "%d×%d" % [bsz.x, bsz.y], clampf(float(bsz.x) / 3.0, 0.33, 1.0), 252, PAPER)

		var bd_lbl := _label(lore_box, str(b_entry.desc), Vector2(16, 8), 702, 56, 14, PAPER, "body")
		bd_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _add_stat_bar(parent: Control, title: String, val_txt: String, ratio: float, y: float, col: Color) -> void:
	_label(parent, title, Vector2(16, y), 144, 18, 11, MUTED, "mono")
	var vl := _label(parent, val_txt, Vector2(160, y), 108, 18, 12, PAPER, "mono")
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var track := ColorRect.new()
	track.color = Color("#0a1216")
	track.position = Vector2(16, y + 21)
	track.size = Vector2(252, 8)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(track)
	var fill := ColorRect.new()
	fill.color = col
	fill.position = Vector2(16, y + 21)
	fill.size = Vector2(252.0 * clampf(ratio, 0.04, 1.0), 8)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fill)


func _build_commanders_view() -> void:
	var rkn_ok := CampaignStore.is_rkn_unlocked()
	if not rkn_ok and int((CampaignData.CHARACTERS.get(selected_co, {}) as Dictionary).get("faction", 0)) == 2:
		selected_co = "max"
	for idx in CO_ORDER.size():
		var cid := str(CO_ORDER[idx])
		var ch: Dictionary = CampaignData.CHARACTERS.get(cid, {})
		var co_locked := (int(ch.get("faction", 0)) == 2 and not rkn_ok)
		var on := (selected_co == cid) and not co_locked
		var col: Color = ch.get("color", COPPER)
		var acc: Color = Color("#4a5864") if co_locked else (col if on else Color("#3c4b52"))
		var cb := _btn(_body_box, "CodexCO_%s" % cid, Vector2(0, idx * 44), 326, 39, acc, on, func() -> void:
			if not co_locked:
				selected_co = cid
				_rebuild())
		if co_locked:
			_apply_locked_btn(cb)
			_label(cb, "??? · ЗАСЕКРЕЧЕНО", Vector2(14, 0), 298, 37, 13, MUTED.darkened(0.28), "headline")
		else:
			var cl := _label(cb, str(ch.get("name", cid)), Vector2(14, 0), 298, 37, 14, PAPER if on else MUTED, "headline")
			cl.clip_text = true

	var cur: Dictionary = CampaignData.CHARACTERS.get(selected_co, {})
	var ccol: Color = cur.get("color", COPPER)
	var cfac := clampi(int(cur.get("faction", 0)), 0, 2)

	var dossier := Panel.new()
	dossier.position = Vector2(346, 0)
	dossier.size = Vector2(730, 480)
	var dst := StyleBoxFlat.new()
	dst.bg_color = Color("#121c21f2")
	dst.border_width_left = 4
	dst.border_color = ccol
	dossier.add_theme_stylebox_override("panel", dst)
	_body_box.add_child(dossier)

	var p_frame := Panel.new()
	p_frame.name = "PortraitFrame"
	p_frame.clip_contents = true
	p_frame.position = Vector2(26, 26)
	p_frame.size = Vector2(236, 236)
	var pf_st := StyleBoxFlat.new()
	pf_st.bg_color = Color("#091014")
	pf_st.set_border_width_all(2)
	pf_st.border_color = ccol
	p_frame.add_theme_stylebox_override("panel", pf_st)
	dossier.add_child(p_frame)

	var p_path := str(cur.get("portrait", ""))
	if ResourceLoader.exists(p_path):
		var ptex := load(p_path) as Texture2D
		if ptex != null:
			var tr_img := TextureRect.new()
			tr_img.name = "PortraitImg"
			tr_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr_img.clip_contents = true
			tr_img.position = Vector2(4, 4)
			tr_img.size = Vector2(228, 228)
			tr_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr_img.texture = ptex
			p_frame.add_child(tr_img)

	_label(dossier, tr("ДОСЬЕ КОМАНДИРА   ·   %s") % tr(SIDES[cfac]).to_upper(), Vector2(284, 28), 420, 22, 12, ccol, "mono")
	var nm := _label(dossier, str(cur.get("name", selected_co)), Vector2(284, 54), 420, 60, 30, PAPER, "headline")
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var rl := _label(dossier, str(cur.get("role", "")), Vector2(284, 118), 420, 144, 16, MUTED, "body")
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rl.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	var rule := ColorRect.new()
	rule.color = Color("#34474e")
	rule.position = Vector2(26, 286)
	rule.size = Vector2(678, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dossier.add_child(rule)

	_label(dossier, "ЛИЧНОЕ ДЕЛО", Vector2(26, 300), 300, 22, 12, GOLD, "mono")
	var bio := _label(dossier, str(CO_BIOS.get(selected_co, "")), Vector2(26, 326), 678, 136, 16, PAPER, "body")
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.vertical_alignment = VERTICAL_ALIGNMENT_TOP
