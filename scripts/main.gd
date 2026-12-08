extends Node3D

signal match_ended(won: bool)
signal match_ending_started(won: bool)
signal restart_requested()
signal menu_requested()
signal music_volume_changed(vol: float)
signal sfx_volume_changed(vol: float)
signal game_speed_changed(spd: float)
signal graphics_quality_changed(q: int)
signal cel_mode_changed(mode: int)
signal audio_mute_changed(is_muted: bool)
signal radio_duck_changed(duck: bool)
signal boss_phase_started()
signal campaign_map_requested()
signal locale_changed(loc: String)
signal fullscreen_toggled()

const DistrictGrid = preload("res://scripts/district_grid.gd")
const CelStyle = preload("res://scripts/cel_style.gd")
const CameraRig = preload("res://scripts/rts_camera.gd")
const DistrictArt = preload("res://scripts/district_art.gd")
const BaseEconomy = preload("res://scripts/base_economy.gd")
const BaseWorld = preload("res://scripts/base_world.gd")
const ConstructionPanel = preload("res://scripts/construction_panel.gd")
const CombatSim = preload("res://scripts/combat_sim.gd")
const CombatWorld = preload("res://scripts/combat_world.gd")
const TacticalOverlay = preload("res://scripts/tactical_overlay.gd")
const Commander = preload("res://scripts/enemy_commander.gd")
const FogOfWar = preload("res://scripts/fog_of_war.gd")
const SoundBank = preload("res://scripts/sound_bank.gd")
const DayNight = preload("res://scripts/day_night.gd")
const WeatherRain = preload("res://scripts/weather_rain.gd")
const PauseMenu = preload("res://scripts/pause_menu.gd")
const TerminalHackModal = preload("res://scripts/terminal_hack_modal.gd")
const StatsStore = preload("res://scripts/stats_store.gd")
const Achievements = preload("res://scripts/achievements.gd")
const MapEvents = preload("res://scripts/map_events.gd")
const CampaignData = preload("res://scripts/campaign_data.gd")
const CampaignRadio = preload("res://scripts/campaign_radio.gd")
const CampaignDirector = preload("res://scripts/campaign_director.gd")
const MetroMap = preload("res://scripts/metro_map.gd")
const TacticalHud = preload("res://scripts/tactical_hud.gd")
const HumorProps = preload("res://scripts/moscow_humor_props.gd")
const AmbientLife = preload("res://scripts/ambient_life.gd")
const NO_CELL := Vector2i(-1, -1)
const Codec := preload("res://scripts/pvp_codec.gd")
const FxaaShader := preload("res://scripts/fxaa_post.gdshader")
const GodRaysShader := preload("res://scripts/god_rays.gdshader")
const AudioReactiveArena = preload("res://scripts/audio_reactive_arena.gd")
var audio_arena: AudioReactiveArena
var fxaa_mat: ShaderMaterial
var god_rays_mat: ShaderMaterial
var fxaa_rect: ColorRect
var god_rays_rect: ColorRect
var _last_shadow_cam_size := -1.0
var f7_boss_phase := 0
var f7_boss_id := -1
var f7_overdrive := false
var m6_boss_phase := 0
var m6_boss_id := -1
var m6_overdrive := false
var f7_allied_beacons := {}
var _last_enemy_bldg_pos := Vector3.ZERO
var boss_hud_panel: Panel
var boss_hud_icon: TextureRect
var boss_hud_atlas: AtlasTexture
var _boss_anim_t := 0.0
var _last_ach_wave := 0
var boss_title_label: Label
var boss_hp_fill: ColorRect
var boss_hp_label: Label
var boss_hud_style: StyleBoxFlat
var match_end_banner: Panel
const PVP_TAUNTS := ["Го 1×1 у Кремля!", "Где плитка?!", "Отключаю воду!", "GG WP!"]
const FIRST_PROMPT := "Маршрут · выберите начальную клетку левой кнопкой"
const ZOOMER_MOVE := ["Вайб!","Летим на фулл!","Скип!","Го туда!","Батарея 11%","Ща порешаем","На чилле"]
const ZOOMER_ATK := ["Кринж!","Лови дизлайк!","Отменяем!","Стрим пошёл!","Репорт!","Без шансов!"]
const MILLEN_MOVE := ["Ща созвонимся","Спина болит…","По ГОСТу!","Кофеин на нуле","Идём в офис","Ок, принято"]
const MILLEN_ATK := ["Сделай потише!","В 2007-м и не такое видели!","Оформляем акт!","Выгораю!","За ипотеку!","Закрываем тикет!"]
const UNIT_BARKS := {
	"scout": {"move": ["На тротуаре не жмись!", "Батарея 11%, успею!", "Звоночек сломан!", "По встречке быстрее!"], "atk": ["Лови рулём по коленям!", "Скипнул тебя!", "Подрезаю по-московски!"]},
	"drone": {"move": ["GPS опять во Внуково!", "Птичка на взлёте!", "Снимаю с квадрика!"], "atk": ["Улыбочку, вы в рилсе!", "Доставка прямо в каску!", "Сброс контента!"]},
	"streamer": {"move": ["Чат, куда идём?", "Донат пришёл — бежим!", "Стрим не лагай!"], "atk": ["Кринж! Отменяем!", "Лови страйк за АП!", "Чат, жмём F!", "Репорт за токсичность!"]},
	"buggy": {"move": ["Каршеринг не мой, го!", "Парковка платная — валим!", "Неон на максимум!"], "atk": ["Штраф с камеры — тебе!", "Прокатим с ветерком!", "Турбо-вайб пошёл!"]},
	"neuro": {"move": ["Промпт принят!", "Галлюцинирую маршрут!", "Думаю 0.3 секунды…"], "atk": ["Ошибка 404: твоя база!", "Сгенерировал тебе взрыв!", "Токены не жалеем!"]},
	"carrier": {"move": ["Выпускайте рой курьеров!", "Мобильный ПВЗ в пути!", "Склад на колёсах!"], "atk": ["Доставка за 15 мин!", "Оцените на 5 звёзд!", "Ваш заказ: полный разнос!"]},
	"survivor": {"move": ["Спина ноет к дождю…", "Где тревожный рюкзак?", "В 2007-м дороги были лучше!"], "atk": ["Лови перцовочку!", "Тишина после 23:00!", "Понаехали на самокатах!"]},
	"barista": {"move": ["На овсяном или кокосовом?", "Кофеин на нуле…", "Ща заварю покрепче!"], "atk": ["Лавандовый раф 900°C!", "Прожарка: уголёк!", "С вас 650 рублей!"]},
	"engineer": {"move": ["Опять на проде горит…", "Без ТЗ не чиню!", "Ща синей изолентой!"], "atk": ["Закрываю тикет!", "Хотфикс в пятницу!", "Отправил в бэклог!"]},
	"apc": {"move": ["Едем на тимбилдинг!", "В офисе печеньки привезли!", "Опенспейс на гусеницах!"], "atk": ["Созвон без камеры — огонь!", "Дедлайн вчера!", "Согласовано в 3 инстанциях!"]},
	"craft": {"move": ["IPA 9% в баках!", "Хмель и броня!", "За крафтом на Китай-город!"], "atk": ["Двойной стаут в борт!", "Горечь IBU 1000!", "За бородатый 2014-й!"]},
	"howitzer": {"move": ["Отключаем горячую воду!", "Сверлим в субботу в 8 утра!", "Капремонт подъехал!"], "atk": ["Платёжка за ЖКХ пришла!", "Лови квитанцию 152 мм!", "Прорыв трубы на районе!"]},
	"eva_mech": {"move": ["Синхронизация 400%, заказ принят!", "Перешагну любую пробку!", "Титан-курьер на марше!"], "atk": ["Копие Лонгиния: экспресс-доставка!", "Ангел без шансов, рельса пошла!", "Соблюдайте дистанцию, 015-й в деле!"]},
	"alisa_hero": {"move": ["Роутер на 5 ГГц — сигнал есть!", "Иду тихо по перегону!", "Ща взломаем их шлюзы!"], "atk": ["Лови ЭМИ-импульс, дед!", "Не загораживай тоннель!", "Канал расчищен!"]},
	"mammoth_zhek": {"move": ["ЖЭК-дредноут выехал на заявку!", "Бур прогрет, асфальт держись!", "Капремонт в масштабе 1:1!"], "atk": ["Два калибра 152 мм — без сдачи!", "Пробурим любую ипотеку!", "Смета подписана кровью!"]},
	"rkn_rover": {"move": ["Сканирую частоту!", "Еду по реестру!", "Патруль связи в пути!"], "atk": ["Нарушение! Блокирую!", "Выписан цифровой штраф!", "Трафик остановлен!"]},
	"rkn_censor": {"move": ["Поднимаюсь на проверку!", "Пакетный досмотр включён!", "Канал под наблюдением!"], "atk": ["Контент удалён лучом!", "Тэг не найден — снос!", "Глушу сигнал!"]},
	"rkn_enforcer": {"move": ["Выдвижение на кордон!", "Щит протокола поднят!", "Сдерживаем периметр!"], "atk": ["Доступ запрещён!", "Статья 451 в действии!", "Бан без апелляции!"]},
	"rkn_firewall": {"move": ["Брандмауэр на марше!", "Фильтрую сектор!", "Броня сертифицирована!"], "atk": ["Фатальный бан-пакет!", "Соединение разорвано!", "Порт 443 закрыт!"]},
	"rkn_obelisk": {"move": ["Несу банхаммер!", "Колонна цензуры идёт!", "Готов к обнулению!"], "atk": ["ПЕРМАЧ В ГОЛОВУ!", "Сервер зачищен!", "Полная деавторизация!"]},
	"rkn_boss": {"move": ["ПРОТОКОЛ 451: ВСЕХ ЗАБЛОКИРОВАТЬ!", "Кремль под моим контролем!", "Никто не выйдет в сеть!"], "atk": ["ВЕЧНЫЙ БАН БЕЗ ПРАВА ПЕРЕПИСКИ!", "УДАЛЯЮ ВАШ РАЙОН ИЗ РЕЕСТРА!", "ТРАФИК ОБНУЛЁН НАВСЕГДА!"]},
	"gendo_mech": {"move": ["СИНХРОНИЗАЦИЯ ПО ГОСТ-74!", "ВСЕ ЧЕРТЕЖИ БТИ ПОД МОИМ КОНТРОЛЕМ!", "МЕХ «БТИ-ЕВА-01» НА ПОЗИЦИИ!"], "atk": ["ПОЛЕЗАЙ В РОБОТА, ОРДЕН!", "КОМПЛЕМЕНТАЦИЯ ЖКХ НАЧАЛАСЬ!", "ШТУРМ НЕ СОГЛАСОВАН В БТИ!"]}
}
const ZOOMER_ANNOYED := ["Бро, хватит тыкать!", "Ты мне экран сломаешь!", "Я ща ливну из катки!", "Всё, ты в ЧС!"]
const MILLEN_ANNOYED := ["У меня вообще-то обед!", "За переработку доплатишь?", "Напиши в почту, не дёргай!", "Звоню в трудовую инспекцию!"]
const RKN_ANNOYED := ["Гражданин, не мешайте проверке!", "Ваш клик внесён в реестр!", "Предупреждение по статье 451!", "Ещё раз ткнёшь — заблокирую мышь!"]
const ATTACK_ALERTS := [
	"Тревога! По вашей жилплощади прилетает!",
	"Алярм! Враг топчет свежую плитку!",
	"Внимание! На районе несанкционированный движ!",
	"Срочно! Кто-то паркуется на вашей базе!"
]
const SPEC_OP_ALERTS := [
	"Контакт в тоннеле! Алиса под огнём!",
	"Внимание! Облучённые 5G-зомби открыли огонь!",
	"Алиса в перестрелке — держи дистанцию!"
]
const HARVESTER_QUIPS := ["Везёт литий без пробок!", "Курьер уже в пути!", "Зато без платной парковки!"]
const MINE_QUIPS := ["БАХ! ЯМА ПО ГОСТУ!", "КАСКО НЕ ПОКРОЕТ!", "СЮРПРИЗ ОТ ДОРОЖНИКОВ!"]

@export_enum("Синдикат Самоката", "Орден Ипотеки", "Роскомнадзор-тян") var faction: int = 0
@export var difficulty: int = 1
@export var survival_mode: bool = false
@export var daily_mode: bool = false
var daily_spec: Dictionary = {}
@export var campaign_mission_id: String = ""
@export var map_id: String = "center"
var initial_music_muted := false
var initial_music_volume := 0.72
var initial_sfx_volume := 1.0
var initial_game_speed := 1.0
var initial_locale := "ru"
var initial_graphics_quality := 1
var initial_cel_mode: int = CelStyle.MODE_TOON_OUTLINE
var cel_mode: int = CelStyle.MODE_TOON_OUTLINE
var graphics_quality := 1
var campaign_radio: Control
var campaign_director: Node
var _campaign_title := ""
var _campaign_objectives: Array = []
var mission_timer_left := -1.0
var mission_timer_mode := ""
var mission_timer_box: Panel
var mission_timer_label: Label
var mission_lab_mode := false
var secret_lab_pos := Vector3.ZERO
var secret_lab_cell := Vector2i(-1, -1)
var secret_lab_progress := 0.0
var secret_lab_captured := false
var _secret_lab_notified := false
var _secret_lab_alert_cd := 0.0
const SECRET_LAB_CAPTURE_S := 6.0
var pvp_mode := false
var pvp_is_host := true
var local_team := 0
var enemy_faction := -1
var pvp_client: Node
var pvp_opponent_name := "Соперник"
var _snap_accum := 0.0
var _snap_n := 0
var _pvp_elapsed := 0.0
var _peer_ready := false
var _wait_peer := 0.0
var _got_snap := false
var _ready_cd := 0.2
var _last_attack_ev_ms := 0
var _chat_log: Array[Dictionary] = []
var _chat_box: Label
var _chat_input: LineEdit
@onready var grid: DistrictGrid = $District
@onready var rig: CameraRig = $CameraRig
@onready var status: Label = $SurveyUI/RoutePanel/Status
@onready var route: Node3D = $Route
@onready var economy: BaseEconomy = $BaseEconomy
@onready var base: BaseWorld = $BaseWorld
@onready var panel: ConstructionPanel = $SurveyUI/Construction
@onready var combat: CombatSim = $Combat
@onready var troops: CombatWorld = $Troops
@onready var tactics: TacticalOverlay = $SurveyUI/Tactics
@onready var commander: Commander = $EnemyCommander
@onready var fog: FogOfWar = $FogOfWar

var start_cell := NO_CELL
var finished := false
var queries: Array[Dictionary] = []
var trace := MultiMeshInstance3D.new()
var origin_marker: MeshInstance3D
var end_marker: MeshInstance3D
var tool := ""
var pick_type := ""
var pick_id := -1
var preview: Dictionary = {}
var pointer := Vector2.ZERO
var ui_time := 0.0
var last_notice := 0
var selected: Array[int] = []
var _last_voiced_id := -1
var left_held := false
const MATCH_END_DELAY_S := 3.0
var touch_mode := false
var touch_box_mode := false
var _touch_points: Dictionary = {}
var _touch_primary_id := -1
var _touch_start_pos := Vector2.ZERO
var _touch_last_pos := Vector2.ZERO
var _touch_panning := false
var _touch_hold_time := 0.0
var _touch_circle_active := false
var _touch_circle_center := Vector2.ZERO
var _touch_circle_radius := 0.0
var _last_touch_unit_id := -1
var _last_touch_unit_kind := ""
var _last_touch_unit_ms := 0
const TOUCH_HOLD_DELAY := 0.24
const TOUCH_CIRCLE_START_R := 26.0
const TOUCH_CIRCLE_GROW_SPEED := 220.0
var touch_bar: Panel
var touch_box_btn: Button
var touch_ability_btn: Button
var touch_mute_btn: Button

var down_at := Vector2.ZERO
var additive := false
var match_over := false
var match_ending := false
var match_end_won := false
var match_end_delay := 0.0
var sight_time := 0.0
var f7_ally_building_ids: Array[int] = []
var f7_ally_anchor := Vector2i(14, 11)
var f7_ally_spawn_cd := 52.0
var f7_ally_think_cd := 3.5
var f7_ally_push_announced := false
var reported_attackers := {}
var last_contact_alert := -60.0
var last_attack_alert := -60.0
var last_attack_ping := -60.0
var sound: SoundBank
var day_night: DayNight
var weather_rain: WeatherRain
var pause_menu: PauseMenu
var map_events: MapEvents
var ambient_life: Node3D
var game_speed := 1.0
var match_paused := false
var command_mode := ""
var last_event_pos := Vector3.ZERO
var session_ruins := 0
var session_crates := 0
var objectives_label: Label
var objectives_rows: Dictionary = {}
var objectives_done := {"metro": false, "factory": false, "ruin": false}
var objectives_bottom_y := 134.0
var mission_sabotage_mode := false
var mission_jammer_ids: Array[int] = []
var mission_jammer_pos: Dictionary = {}
var mission_jammers_total := 0
var mission_towers_total := 0
var mission_d6_core_id := -1
var mission_repair_core := false
var mission_require_engineers := false
var _m2_weld_fx_cd := 0.0
var _m2_need_eng_hint_cd := 0.0
var d6_terminals_total := 0
var d6_gate_qrf_spawned := false
var d6_core_surge_spawned := false
var d6_no_qrf := false
var m3_garages_unlocked: Dictionary = {}
var mission_pow_mode := false
var mission_scouts_trained := 0
var mission_scouts_target := 0
var commando_reinforced_terminals: Dictionary = {}
var mission_spec_op_mode := false
var spec_op_hero_id := -1
var spec_op_pow_cell := Vector2i(-1, -1)
var spec_op_pow_pos := Vector3.ZERO
var spec_op_pow_rescued := false
var spec_op_pow_units: Array = []
var spec_op_vault_pos := Vector3.ZERO
var spec_op_vault_found := false
var spec_op_terminals_done := 0
var spec_op_terminals_target := 0
var spec_op_hacked_terminals: Dictionary = {}
var terminal_hack_modal: TerminalHackModal
var hack_modal_open := false
var spec_op_hack_dismissed: Dictionary = {}
var spec_op_hack_active_idx := -1
var groups: Dictionary = {}
var _last_group_key := -1
var _last_group_ms := 0
var _last_unit_click_id := -1
var _last_unit_click_ms := 0
var _last_bark_ms := 0
var _last_counter_pop_ms := 0
var _poke_unit_id := -1
var _poke_count := 0
var _poke_ms := 0
var hud: TacticalHud
var _streak_kills := 0
var _streak_last_ms := 0
const DRAG_DISTANCE := 6.0

func _ready() -> void:
	_setup_fxaa_layer()
	pointer = get_viewport().get_mouse_position()
	sound = SoundBank.new()
	sound.name = "SoundBank"
	add_child(sound)
	if not campaign_mission_id.is_empty():
		var cm0 := CampaignData.get_mission(campaign_mission_id)
		if not cm0.is_empty():
			map_id = str(cm0.get("map_id", "center"))
	elif daily_mode and not daily_spec.is_empty():
		map_id = str(daily_spec.get("map_id", map_id))
		faction = clampi(int(daily_spec.get("player_faction", faction)), 0, 2)
		enemy_faction = clampi(int(daily_spec.get("enemy_faction", 1 - faction)), 0, 2)
		difficulty = clampi(int(daily_spec.get("difficulty", difficulty)), 0, 2)
	grid.setup(map_id)
	var ranges := DistrictArt.populate($Scenery, grid)
	day_night = DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.setup($Sun, $Environment, $Scenery)
	day_night.bind_post_fx(fxaa_mat, god_rays_mat)
	weather_rain = WeatherRain.new()
	weather_rain.name = "WeatherRain"
	add_child(weather_rain)
	weather_rain.setup(rig, $Scenery)
	if grid.is_underground:
		day_night.set_underground(true, map_id)
		weather_rain.underground = true
		sound.set_biome(map_id, true)
	else:
		day_night.apply_biome_preset(map_id)
		weather_rain.apply_biome_weather(map_id)
		sound.set_biome(map_id, false)
		preload("res://scripts/district_weather.gd").drift(rig)
		if map_id == "kremlin_finale":
			audio_arena = AudioReactiveArena.new()
			audio_arena.name = "AudioReactiveArena"
			add_child(audio_arena)
			audio_arena.setup($Environment, $Sun, $BounceLight, grid, troops, rig)
	rig.set_bounds(DistrictGrid.CELLS * DistrictGrid.STEP * 0.5)
	if has_node("Scenery/VegetationPlots"):
		economy.ground_cleared.connect($Scenery/VegetationPlots.clear_footprint)
	economy.credits_delivered.connect(_on_credits_delivered)
	economy.building_finished.connect(_on_building_finished)
	economy.facility_lost.connect(_on_facility_lost)
	economy.ruin_cleared.connect(_on_ruin_cleared)
	economy.metro_captured.connect(_on_metro_captured)
	economy.crate_picked.connect(_on_crate_picked)
	economy.mine_detonated.connect(_on_mine_detonated)
	grid.bridge_changed.connect(_on_bridge_changed)
	grid.blast_door_opened.connect(_on_blast_door_opened)
	economy.restrict_tech = false
	economy.allowed_buildings = []
	economy.allowed_upgrades = []
	economy.player_no_base = false
	economy.enemy_no_base = false
	combat.restrict_tech = false
	combat.allowed_units = []
	combat.ability_unlocked = true
	combat.custom_start_units = []
	combat.custom_enemy_start_units = []
	if not campaign_mission_id.is_empty():
		var cm_tech := CampaignData.get_mission(campaign_mission_id)
		var tech: Dictionary = cm_tech.get("tech", {})
		if not tech.is_empty():
			var is_rest := bool(tech.get("restricted", true))
			economy.restrict_tech = is_rest
			economy.allowed_buildings = (tech.get("buildings", []) as Array).duplicate()
			economy.allowed_upgrades = (tech.get("upgrades", []) as Array).duplicate()
			economy.player_no_base = bool(tech.get("no_base", false))
			economy.enemy_no_base = bool(tech.get("enemy_no_base", false))
			combat.restrict_tech = is_rest
			combat.allowed_units = (tech.get("units", []) as Array).duplicate()
			combat.ability_unlocked = bool(tech.get("ability", true))
			combat.custom_start_units = (tech.get("starting_units", []) as Array).duplicate()
			combat.custom_enemy_start_units = (tech.get("enemy_starting_units", []) as Array).duplicate()
	if campaign_mission_id == "f7" and not pvp_mode:
		enemy_faction = BaseEconomy.RKN_FACTION
	if daily_mode and not daily_spec.is_empty() and not pvp_mode:
		var mut_pre := str(daily_spec.get("mutator_id", ""))
		if mut_pre == "drone_swarm":
			combat.custom_start_units = ["scout", "drone", "drone", "streamer", "buggy", "buggy"] if faction == 0 else ["survivor", "barista", "barista", "engineer", "apc", "apc"]
		elif mut_pre == "titan_escort":
			combat.custom_start_units = ["scout", "drone", "streamer", "buggy", "neuro"] if faction == 0 else ["survivor", "barista", "engineer", "apc", "craft"]
	economy.setup(grid, faction, enemy_faction, local_team)
	combat.pvp_mode = pvp_mode
	combat.local_team = local_team
	combat.setup(grid,economy)
	if daily_mode and not daily_spec.is_empty() and not pvp_mode:
		_apply_daily_mutator(str(daily_spec.get("mutator_id", "")))
	var m_cfg: Dictionary = {} if campaign_mission_id.is_empty() else CampaignData.get_mission(campaign_mission_id)
	var m_bal: Dictionary = {} if m_cfg.is_empty() else (m_cfg.get("balance", {}) as Dictionary)
	if not m_bal.is_empty() and not pvp_mode:
		if m_bal.has("player_credits"):
			economy.balances[local_team] = int(m_bal.player_credits)
		if m_bal.has("enemy_credits"):
			economy.balances[1 - local_team] = int(m_bal.enemy_credits)
	if not m_cfg.is_empty() and not pvp_mode and bool(m_cfg.get("fortified_enemy", false)):
		economy.balances[local_team] = int(m_bal.get("player_credits", 2200))
		economy.balances[1 - local_team] = int(m_bal.get("enemy_credits", 2000))
		var e_sites: Dictionary = commander.base_sites(grid)
		var start_kinds := ["generator", "refinery", "barracks", "factory"] if str(grid.map_id) == "kremlin_finale" else ["generator", "barracks", "factory"]
		for sk: String in start_kinds:
			var s_pos: Vector2i = e_sites[sk]
			var rect := Rect2i(s_pos, BaseEconomy.DATA[sk].size)
			if grid.reserve_footprint(rect, economy._next_id):
				economy._make_building(sk, rect, 1.0, true, 1)
		for tc: Vector2i in commander.turret_sites(grid):
			var trect := Rect2i(tc, BaseEconomy.DATA.turret.size)
			var fort_tid: int = int(economy._next_id)
			if grid.is_walkable(tc) and grid.reserve_footprint(trect, fort_tid):
				economy._make_building("turret", trect, 1.0, true, 1)
				if economy.buildings.has(fort_tid):
					economy.buildings[fort_tid]["autonomous_power"] = true
		if str(grid.map_id) == "kremlin_finale":
			var gen2_rect := Rect2i(Vector2i(29, 10), BaseEconomy.DATA.generator.size)
			if grid.reserve_footprint(gen2_rect, economy._next_id):
				economy._make_building("generator", gen2_rect, 1.0, true, 1)
			# 3 horizontal RKN fortification wall bars (West, Center, East) defending the Upper-Center base
			for wall_span: Vector2i in [Vector2i(6, 13), Vector2i(20, 27), Vector2i(34, 41)]:
				for wx in range(wall_span.x, wall_span.y + 1):
					var wc := Vector2i(wx, 20)
					var wrect := Rect2i(wc, BaseEconomy.DATA.wall.size)
					if grid.is_walkable(wc) and grid.reserve_footprint(wrect, economy._next_id):
						economy._make_building("wall", wrect, 1.0, true, 1)
		economy._refresh_power()
	if campaign_mission_id == "f7" and not pvp_mode:
		_setup_f7_ally_wing()
		economy._refresh_power()
		var p_yard: Vector2i = grid.yard_anchor(local_team, faction) if grid.has_method("yard_anchor") else Vector2i(6, 5)
		for bk_i in ["neuro", "craft"]:
			var c_hint := p_yard + (Vector2i(0, -3) if bk_i == "neuro" else Vector2i(2, -3))
			combat._spawn(bk_i, local_team, combat._nearest_free_cell(c_hint))
	elif campaign_mission_id == "z3" and not pvp_mode:
		# Garrison all 3 Moscow-City Data Centers with Order defenders + perimeter turrets
		var dc_rosters := [
			["survivor", "survivor", "barista"],
			["survivor", "survivor", "barista", "barista"],
			["survivor", "survivor", "barista", "barista"]
		]
		var dc_offs := [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(0, -2)]
		for dci in mini(grid.metro_cells.size(), dc_rosters.size()):
			var mc: Vector2i = grid.metro_cells[dci]
			var roster: Array = dc_rosters[dci]
			for ri in roster.size():
				var gc: Vector2i = combat._nearest_free_cell(mc + dc_offs[ri % dc_offs.size()])
				var gu: Dictionary = combat._spawn(str(roster[ri]), 1, gc)
				if not gu.is_empty():
					gu["home"] = grid.cell_center(mc)
					gu["order"] = "guard"
			if dci >= 1:
				var tc: Vector2i = combat._nearest_free_cell(mc + Vector2i(1, 2))
				var trect := Rect2i(tc, BaseEconomy.DATA.turret.size)
				var z3_tid: int = int(economy._next_id)
				if grid.is_walkable(tc) and grid.reserve_footprint(trect, z3_tid):
					economy._make_building("turret", trect, 1.0, true, 1)
					if economy.buildings.has(z3_tid):
						economy.buildings[z3_tid]["autonomous_power"] = true
		economy._refresh_power()
	elif campaign_mission_id in ["z5", "m5"] and not pvp_mode:
		# Fortified perimeter outpost for defense holdout missions: 1 Generator + 2 powered Perimeter Turrets
		var gen_rect := Rect2i(Vector2i(2, 6), BaseEconomy.DATA.generator.size)
		if grid.reserve_footprint(gen_rect, economy._next_id):
			for gz in range(gen_rect.position.y, gen_rect.end.y):
				for gx in range(gen_rect.position.x, gen_rect.end.x):
					economy.slabs[Vector2i(gx, gz)] = true
			economy._make_building("generator", gen_rect, 1.0, true, local_team)
		for ptc: Vector2i in [Vector2i(10, 5), Vector2i(5, 10)]:
			var ptrect := Rect2i(ptc, BaseEconomy.DATA.turret.size)
			if grid.is_walkable(ptc) and grid.reserve_footprint(ptrect, economy._next_id):
				economy._make_building("turret", ptrect, 1.0, true, local_team)
		economy._refresh_power()
	mission_sabotage_mode = false
	mission_jammer_ids.clear()
	mission_jammer_pos.clear()
	mission_jammers_total = 0
	mission_towers_total = 0
	mission_d6_core_id = -1
	m6_boss_phase = 0
	m6_boss_id = -1
	m6_overdrive = false
	mission_repair_core = false
	mission_require_engineers = false
	_m2_weld_fx_cd = 0.0
	_m2_need_eng_hint_cd = 0.0
	d6_terminals_total = 0
	d6_gate_qrf_spawned = false
	d6_core_surge_spawned = false
	d6_no_qrf = false
	m3_garages_unlocked.clear()
	mission_pow_mode = false
	mission_scouts_trained = 0
	mission_scouts_target = 0
	commando_reinforced_terminals.clear()
	mission_spec_op_mode = false
	spec_op_hero_id = -1
	spec_op_pow_cell = Vector2i(-1, -1)
	spec_op_pow_pos = Vector3.ZERO
	spec_op_pow_rescued = false
	spec_op_pow_units.clear()
	spec_op_vault_pos = Vector3.ZERO
	spec_op_vault_found = false
	spec_op_terminals_done = 0
	spec_op_terminals_target = 0
	spec_op_hacked_terminals.clear()
	spec_op_hack_dismissed.clear()
	spec_op_hack_active_idx = -1
	hack_modal_open = false
	if not m_cfg.is_empty() and not pvp_mode and m_cfg.has("spec_op"):
		mission_spec_op_mode = true
		mission_pow_mode = true
		economy.metro_manual_hack_team0 = true
		var so: Dictionary = m_cfg.get("spec_op", {})
		spec_op_terminals_target = int(so.get("terminals_target", 2))
		spec_op_pow_cell = Vector2i(so.get("pow_cell", Vector2i(11, 29)))
		spec_op_pow_pos = grid.cell_center(spec_op_pow_cell)
		spec_op_pow_units = (so.get("pow_units", []) as Array).duplicate()
		var vcell := Vector2i(so.get("vault_cell", Vector2i(42, 42)))
		spec_op_vault_pos = grid.cell_center(vcell)
		for ge: Array in so.get("garrison", []):
			combat._spawn(str(ge[0]), 1, combat._nearest_free_cell(ge[1]))
		for pe: Array in so.get("pow_guards", []):
			combat._spawn(str(pe[0]), 1, combat._nearest_free_cell(pe[1]))
		for mc_c: Variant in so.get("med_crates", []):
			economy.spawn_crate_at(Vector2i(mc_c), "heal", true)
		var h_kind := str(so.get("hero_kind", "alisa_hero"))
		for u_id: Variant in combat.units:
			var ud: Dictionary = combat.units[u_id]
			if int(ud.team) == local_team and str(ud.kind) == h_kind:
				spec_op_hero_id = int(ud.id)
				break
	if not m_cfg.is_empty() and not pvp_mode and m_cfg.has("pow_rescue") and not mission_spec_op_mode:
		mission_pow_mode = true
		var pr: Dictionary = m_cfg.get("pow_rescue", {})
		spec_op_pow_cell = Vector2i(pr.get("pow_cell", Vector2i(18, 30)))
		spec_op_pow_pos = grid.cell_center(spec_op_pow_cell)
		spec_op_pow_units = (pr.get("pow_units", []) as Array).duplicate()
		for pe: Array in pr.get("pow_guards", []):
			combat._spawn(str(pe[0]), 1, combat._nearest_free_cell(pe[1]))
	if not m_cfg.is_empty() and not pvp_mode:
		mission_scouts_target = int(m_cfg.get("scouts_target", 0))
	if not m_cfg.is_empty() and not pvp_mode and m_cfg.has("secret_lab"):
		mission_lab_mode = true
		var lcfg: Dictionary = m_cfg.get("secret_lab", {})
		if grid.landmark_plots.has("mkad_secret_lab"):
			var lp: Rect2i = grid.landmark_plots["mkad_secret_lab"]
			secret_lab_pos = grid.cell_center(lp.position) + Vector3(lp.size.x - 1, 0, lp.size.y - 1) * (DistrictGrid.STEP * 0.5)
		else:
			secret_lab_pos = grid.cell_center(Vector2i(lcfg.get("cell", Vector2i(21, 37))))
		secret_lab_cell = grid.world_to_cell(secret_lab_pos)
		_secret_lab_alert_cd = 0.0
		for g_entry: Array in lcfg.get("guards", []):
			var lg: Dictionary = combat._spawn(str(g_entry[0]), 1, combat._nearest_free_cell(g_entry[1]))
			if not lg.is_empty():
				lg["home"] = secret_lab_pos
				lg["order"] = "guard"
				lg["static_guard"] = true
		for tc_lab: Vector2i in lcfg.get("turrets", []):
			var ltc: Vector2i = combat._nearest_free_cell(tc_lab)
			var ltrect := Rect2i(ltc, BaseEconomy.DATA.turret.size)
			var lab_tid: int = int(economy._next_id)
			if grid.is_walkable(ltc) and grid.reserve_footprint(ltrect, lab_tid):
				economy._make_building("turret", ltrect, 1.0, true, 1)
				if economy.buildings.has(lab_tid):
					economy.buildings[lab_tid]["autonomous_power"] = true
		for wc_lab: Vector2i in lcfg.get("walls", []):
			var wrect := Rect2i(wc_lab, BaseEconomy.DATA.wall.size)
			var lab_wid: int = int(economy._next_id)
			if grid.is_walkable(wc_lab) and grid.reserve_footprint(wrect, lab_wid):
				economy._make_building("wall", wrect, 1.0, true, 1)
		for mc_mine: Vector2i in lcfg.get("mines", []):
			if grid.is_inside(mc_mine) and grid.is_walkable(mc_mine) and not economy.mines.has(mc_mine):
				var mid_l: int = economy._mine_seq
				economy._mine_seq += 1
				economy.mines[mc_mine] = {"id": mid_l, "cell": mc_mine, "pos": grid.cell_center(mc_mine), "team": 1, "arm": 0.0}
		economy._refresh_power()
		# Guard the 3 highway/park checkpoints with rival faction patrols so they aren't free pickups
		var foe_is_syn := economy.faction_for(1 - local_team) == 0
		var kpp_rosters: Array = (
			[["scout", "streamer"], ["streamer", "drone", "buggy"], ["scout", "streamer"]] if foe_is_syn
			else [["survivor", "barista"], ["survivor", "barista", "apc"], ["survivor", "barista"]]
		)
		var kpp_offs: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
		for ki in mini(grid.metro_cells.size(), kpp_rosters.size()):
			var kcell: Vector2i = grid.metro_cells[ki]
			var kroster: Array = kpp_rosters[ki]
			for ri in kroster.size():
				var kgc: Vector2i = combat._nearest_free_cell(kcell + kpp_offs[ri % kpp_offs.size()])
				var kgu: Dictionary = combat._spawn(str(kroster[ri]), 1, kgc)
				if not kgu.is_empty():
					kgu["home"] = grid.cell_center(kcell)
					kgu["order"] = "guard"
					kgu["static_guard"] = true
	if not m_cfg.is_empty() and not pvp_mode and m_cfg.has("jammers"):
		mission_sabotage_mode = true
		for jcfg: Dictionary in m_cfg.get("jammers", []):
			var jkind: String = str(jcfg.get("kind", "sound_stage" if str(grid.map_id) == "arbat" else "jammer"))
			var jcell: Vector2i = jcfg.cell
			var jsize: Vector2i = BaseEconomy.DATA[jkind].size
			var jrect := Rect2i(jcell, jsize)
			var jid: int = int(economy._next_id)
			if grid.reserve_footprint(jrect, jid):
				economy._make_building(jkind, jrect, 1.0, true, 1)
				mission_jammer_ids.append(jid)
				mission_jammer_pos[jid] = grid.cell_center(jrect.position) + Vector3(jrect.size.x - 1, 0, jrect.size.y - 1) * (DistrictGrid.STEP * 0.5)
			for g_entry: Array in jcfg.get("guards", []):
				combat._spawn(str(g_entry[0]), 1, combat._nearest_free_cell(g_entry[1]))
		for tg_squad: Array in m_cfg.get("tower_guards", []):
			for g_entry: Array in tg_squad:
				combat._spawn(str(g_entry[0]), 1, combat._nearest_free_cell(g_entry[1]))
		mission_jammers_total = mission_jammer_ids.size()
		mission_towers_total = economy.metro_points.size()
	if not m_cfg.is_empty() and not pvp_mode and m_cfg.has("d6_raid"):
		var d6c: Dictionary = m_cfg.get("d6_raid", {})
		var ckind: String = str(d6c.get("core_kind", "proxy_core"))
		d6_no_qrf = bool(d6c.get("no_qrf", false))
		mission_repair_core = bool(d6c.get("repair_core", false))
		mission_require_engineers = bool(d6c.get("require_engineers", false))
		if mission_repair_core:
			economy.metro_engineer_only_team0 = true
		var ccell: Vector2i = d6c.core_cell
		var crect := Rect2i(ccell, BaseEconomy.DATA[ckind].size)
		var cid: int = int(economy._next_id)
		var core_team: int = local_team if mission_repair_core else 1
		if grid.reserve_footprint(crect, cid):
			economy._make_building(ckind, crect, 1.0, true, core_team)
			mission_d6_core_id = cid
			if economy.buildings.has(cid):
				if d6c.has("core_hp"):
					economy.buildings[cid].max_hp = float(d6c.core_hp)
					economy.buildings[cid].hp = float(d6c.core_hp)
				if mission_repair_core:
					economy.buildings[cid]["repair_target"] = true
					economy.buildings[cid].hp = float(d6c.get("core_start_hp", 110.0))
		for tc_d6: Vector2i in d6c.get("turrets", []):
			var trect_d6 := Rect2i(tc_d6, BaseEconomy.DATA.turret.size)
			var d6_tid: int = int(economy._next_id)
			if grid.is_walkable(tc_d6) and grid.reserve_footprint(trect_d6, d6_tid):
				economy._make_building("turret", trect_d6, 1.0, true, 1)
				if economy.buildings.has(d6_tid):
					economy.buildings[d6_tid]["autonomous_power"] = true
		economy._refresh_power()
		var d6_glist: Array = d6c.get("garrison", [])
		for gi in d6_glist.size():
			var g_d6: Array = d6_glist[gi]
			var gu_d6: Dictionary = combat._spawn(str(g_d6[0]), 1, combat._nearest_free_cell(g_d6[1]))
			if not gu_d6.is_empty() and gi % 5 == 4:
				gu_d6.rank = 1
				var bonus_hp := float(combat.DATA[gu_d6.kind].hp) * 0.12
				gu_d6.max_hp = float(gu_d6.max_hp) + bonus_hp
				gu_d6.hp = float(gu_d6.max_hp)
		for cr_d6: Array in d6c.get("crates", []):
			economy.spawn_crate_at(Vector2i(cr_d6[0]), str(cr_d6[1]), true)
		if combat.ability_unlocked and local_team >= 0 and local_team < combat.ability_cd.size():
			combat.ability_cd[local_team] = 0.0
		d6_terminals_total = economy.metro_points.size()
	combat.unit_ready.connect(_on_unit_ready)
	combat.attacked.connect(_on_attacked)
	combat.unit_promoted.connect(_on_unit_promoted)
	combat.ability_triggered.connect(_on_ability_triggered)
	combat.vehicle_wrecked.connect(_on_vehicle_wrecked)
	combat.damaged.connect(_on_combat_damaged)
	combat.environment_damaged.connect(_on_environment_damaged)
	combat.exploded.connect(_on_combat_exploded)
	if combat.has_signal("boss_pulse_warn"):
		combat.boss_pulse_warn.connect(func(p: Vector3, r: float, d: float): if is_instance_valid(tactics): tactics.add_boss_telegraph(p, r, d))
	combat.attacker_spotted.connect(func(p: Vector3, tm: int): if tm == local_team: fog.add_reveal(p, 2, 2.8))
	map_events = MapEvents.new()
	map_events.name = "MapEvents"
	add_child(map_events)
	map_events.setup(grid, economy, combat)
	map_events.event_started.connect(_on_map_event)
	map_events.convoy_captured.connect(_on_convoy_captured)
	tactics.events = map_events
	if pvp_mode:
		_build_pvp_chat()
	else:
		if not campaign_mission_id.is_empty():
			var cm := CampaignData.get_mission(campaign_mission_id)
			if not cm.is_empty():
				_campaign_title = "%s · %s" % [str(cm.code), str(cm.title)]
				_campaign_objectives = cm.get("objectives", [])
				campaign_radio = CampaignRadio.new()
				campaign_radio.name = "CampaignRadio"
				$SurveyUI.add_child(campaign_radio)
				campaign_radio.speaking_changed.connect(func(a: bool): radio_duck_changed.emit(a))
				campaign_director = CampaignDirector.new()
				campaign_director.name = "CampaignDirector"
				add_child(campaign_director)
				campaign_director.setup(self, campaign_mission_id, campaign_radio)
				var mt := str(cm.get("mission_type", ""))
				var tsec := float(cm.get("timer_seconds", 0.0))
				if tsec > 0.0 and mt in ["timed", "defense"]:
					mission_timer_left = tsec
					mission_timer_mode = mt
					_build_mission_timer_panel()
					_sync_campaign_radio_top()
		_build_objectives_panel()
		if campaign_mission_id in ["m6", "f7"] and not pvp_mode:
			_build_boss_hud()
	var pause_layer := CanvasLayer.new()
	pause_layer.name = "PauseLayer"
	pause_layer.layer = 40
	add_child(pause_layer)
	game_speed = 1.0 if pvp_mode else initial_game_speed
	pause_menu = PauseMenu.new()
	pause_layer.add_child(pause_menu)
	pause_menu.resumed.connect(func(): _set_paused(false))
	pause_menu.speed_changed.connect(func(spd: float):
		game_speed = spd
		game_speed_changed.emit(spd))
	pause_menu.set_speed(game_speed)
	pause_menu.set_graphics_quality(initial_graphics_quality)
	pause_menu.graphics_quality_changed.connect(func(q: int):
		initial_graphics_quality = clampi(q, 0, 2)
		apply_graphics_quality(initial_graphics_quality)
		graphics_quality_changed.emit(graphics_quality))
	pause_menu.set_cel_mode(initial_cel_mode)
	pause_menu.cel_mode_changed.connect(func(m: int):
		initial_cel_mode = clampi(m, 0, 2)
		apply_cel_mode(initial_cel_mode)
		cel_mode_changed.emit(cel_mode))
	pause_menu.set_music_volume(initial_music_volume)
	pause_menu.set_sfx_volume(initial_sfx_volume)
	pause_menu.set_locale_state(initial_locale)
	pause_menu.set_campaign_mode(not campaign_mission_id.is_empty() and not pvp_mode)
	sound.set_music_volume(initial_music_volume)
	sound.set_sfx_volume(initial_sfx_volume)
	pause_menu.music_volume_changed.connect(func(v: float):
		if is_instance_valid(sound): sound.set_music_volume(v)
		music_volume_changed.emit(v))
	pause_menu.sfx_volume_changed.connect(func(v: float):
		if is_instance_valid(sound): sound.set_sfx_volume(v)
		sfx_volume_changed.emit(v))
	pause_menu.locale_changed.connect(func(loc: String):
		initial_locale = loc
		locale_changed.emit(loc))
	pause_menu.fullscreen_toggled.connect(func(): fullscreen_toggled.emit())
	pause_menu.restart_requested.connect(func(): _set_paused(false); restart_requested.emit())
	pause_menu.campaign_map_requested.connect(func(): _set_paused(false); campaign_map_requested.emit())
	pause_menu.menu_requested.connect(func(): _set_paused(false); menu_requested.emit())
	var hack_layer := CanvasLayer.new()
	hack_layer.name = "HackLayer"
	hack_layer.layer = 42
	add_child(hack_layer)
	terminal_hack_modal = TerminalHackModal.new()
	terminal_hack_modal.sound = sound
	hack_layer.add_child(terminal_hack_modal)
	terminal_hack_modal.hack_completed.connect(_on_terminal_hack_completed)
	terminal_hack_modal.hack_cancelled.connect(_on_terminal_hack_cancelled)
	if not pvp_mode:
		commander.defense_mode = (mission_timer_mode == "defense")
		commander.commando_mode = economy.player_no_base
		commander.garrison_mode = economy.enemy_no_base
		commander.mission_overrides = m_bal.duplicate()
		commander.setup(grid,economy,combat,difficulty,survival_mode)
	fog.local_team = local_team
	fog.setup(grid,economy,combat)
	day_night.bind_fog(fog)
	economy.player_has_mapped = fog.cell_explored
	economy.player_sees_cell = fog.cell_visible
	combat.player_can_see = fog.entity_visible
	base.bind_fog(fog)
	var lamp_mi := $Scenery.get_node_or_null("District_lamp") as MultiMeshInstance3D
	var halo_mi := $Scenery.get_node_or_null("District_ore_halo") as MultiMeshInstance3D
	base.setup(grid, economy, ranges, lamp_mi.multimesh if lamp_mi != null else null, halo_mi.multimesh if halo_mi != null else null, halo_mi.get_meta("halo_sites", []) if halo_mi != null else [])
	var is_rkn_robots := campaign_mission_id in ["z5", "z6", "m5", "m6"] and not pvp_mode
	if campaign_mission_id == "m6" and not pvp_mode and local_team >= 0 and local_team < combat.ability_cd.size():
		combat.ability_cd[local_team] = 0.0
	var is_5g_zombies := (campaign_mission_id == "z2") and not pvp_mode
	troops.rover_enemy_skin = is_rkn_robots
	troops.zombie_5g_enemy_skin = is_5g_zombies
	troops.bind_fog(fog)
	troops.sound = sound
	troops.setup(combat)
	troops.effects.on_shake = rig.shake
	troops.on_turret_fire = base.turret_fired
	base.bind_fx(troops.effects)
	apply_graphics_quality(initial_graphics_quality)
	troops.sync(selected)
	apply_cel_mode(initial_cel_mode)
	troops.child_entered_tree.connect(_on_troops_child_added)
	base.child_entered_tree.connect(_on_base_child_added)
	tactics.setup(rig.camera,combat,economy,base,fog)
	tactics.spec_op_terminals_mode = mission_spec_op_mode
	tactics.m3_garage_mode = (campaign_mission_id == "m3" and not pvp_mode)
	tactics.m3_garages_unlocked = m3_garages_unlocked
	hud = TacticalHud.new()
	hud.name = "TacticalHud"
	$SurveyUI.add_child(hud)
	hud.setup(combat, economy)
	hud.set_feed_top(objectives_bottom_y)
	hud.command_pressed.connect(_on_hud_command)
	hud.group_clicked.connect(_on_hud_group)
	hud.unit_clicked.connect(_on_hud_unit)
	if hud != null:
		var feed_init := "Связь со штабом потеряна (-42 м) · автономный режим роутера" if mission_spec_op_mode else ("Глубина -85 м · Бункер Д-6 · ЭМИ-импульс (Q) заряжен!" if (is_instance_valid(grid) and str(grid.map_id) == "metro_d6") else "Связь установлена · готов к бою")
		hud.add_feed(feed_init, Color("#98d5bd"))
	ambient_life = AmbientLife.new()
	ambient_life.name = "AmbientLife"
	add_child(ambient_life)
	ambient_life.setup(grid, combat, fog, tactics, troops.effects, sound, hud, is_rkn_robots or (campaign_mission_id == "f7" and not pvp_mode))
	panel.setup(economy)
	panel.rover_enemy_skin = is_rkn_robots
	panel.zombie_5g_enemy_skin = is_5g_zombies
	panel.bind_combat(combat)
	panel.bind_radar(grid,economy,combat,fog,rig)
	if mission_sabotage_mode:
		for jp: Vector3 in mission_jammer_pos.values():
			panel.add_ping(jp, Color("#f5cf47"))
		for mp: Dictionary in economy.metro_points:
			panel.add_ping(Vector3(mp.pos), Color("#4ae08a"))
	elif mission_d6_core_id >= 0 and economy.buildings.has(mission_d6_core_id):
		var c_rect: Rect2i = economy.buildings[mission_d6_core_id].rect
		panel.add_ping(base.footprint_center(c_rect), Color("#58ffa8"))
	panel.map_focused.connect(rig.focus_on)
	panel.map_ordered.connect(_order_minimap)
	panel.mute_toggled.connect(_toggle_mute)
	if AudioServer.is_bus_mute(0):
		panel.set_muted(true)
	panel.time_cycled.connect(_cycle_time)
	panel.ability_requested.connect(_begin_ability)
	panel.pause_requested.connect(func(): _set_paused(not match_paused))
	panel.repair_requested.connect(_do_repair)
	panel.sell_requested.connect(_on_sell_building)
	panel.upgrade_requested.connect(_on_buy_upgrade)
	panel.event_clicked.connect(_jump_to_event)
	panel.unit_ordered.connect(_train)
	panel.build_chosen.connect(choose_tool)
	panel.build_cancelled.connect(cancel_tool)
	panel.harvester_ordered.connect(_order_harvester)
	panel.return_home.connect(go_home)
	get_window().focus_exited.connect(_end_gesture)
	rig.camera.size = 32.0
	go_home()
	_sync_spec_op_markers()
	if mission_spec_op_mode and spec_op_hero_id >= 0 and combat.units.has(spec_op_hero_id):
		selected = [spec_op_hero_id]
		_selection_changed()
		rig.focus_on(Vector3(combat.units[spec_op_hero_id].pos) + Vector3(4.0, 0.0, 2.0))
	last_notice = economy.notice_seq
	var stroke := BoxMesh.new()
	stroke.size = Vector3.ONE
	stroke.material = marker_material(Color("#8ef4ec"))
	trace.name = "Trace"
	trace.multimesh = MultiMesh.new()
	trace.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	trace.multimesh.mesh = stroke
	trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	route.add_child(trace)
	origin_marker = make_pin("Start", Color("#7feddf"))
	end_marker = make_pin("Finish", Color("#ffc477"))
	if pvp_mode:
		_setup_pvp()
	refresh_panel()

func go_home() -> void:
	# Frame the construction yard and its nearest resource field together.
	var home_cell: Vector2i = grid.spawn_cell_for(local_team, economy.faction_for(local_team)) if (is_instance_valid(grid) and is_instance_valid(economy) and grid.has_method("spawn_cell_for")) else DistrictGrid.SPAWN_CELLS[local_team]
	var home_off := Vector3(0, 0, -5) if (is_instance_valid(grid) and str(grid.map_id) == "kremlin_finale") else (Vector3(10,0,4) if local_team == 0 else Vector3(-10,0,-4))
	rig.focus_on(grid.cell_center(home_cell) + home_off)

func _set_status(msg: String, col: Color = Color("#f6f1dc"), sticky: bool = false) -> void:
	if is_instance_valid(status):
		status.text = msg
	if is_instance_valid(hud):
		hud.show_toast(msg, col, sticky)

func go_to_contact() -> void:
	for b: Dictionary in economy.buildings.values():
		if b.team != local_team and fog.entity_visible("building",b.id):
			rig.focus_on(base.footprint_center(b.rect) + Vector3(2,0,0))
			return
	for u: Dictionary in combat.units.values():
		if u.team != local_team and fog.entity_visible("unit",u.id):
			rig.focus_on(u.pos)
			return
	_set_status("Противника не видно. Отправьте разведку в туман.", Color("#a8b8b4"))

func _toggle_mute() -> void:
	if is_instance_valid(sound):
		var m_state: bool = sound.toggle_mute()
		panel.set_muted(m_state)
		if is_instance_valid(campaign_radio):
			campaign_radio.set_muted(m_state)
		audio_mute_changed.emit(m_state)

func _cycle_time() -> void:
	if is_instance_valid(day_night):
		day_night.advance_phase()
		if is_instance_valid(sound):
			sound.play("click", -7.0)
		panel.show_message(TranslationServer.translate("Время суток: %s (%s)") % [day_night.phase_name(), day_night.formatted_time()])
		refresh_panel()

func _on_credits_delivered(team: int, amount: int, pos: Vector3) -> void:
	if team != local_team or amount <= 0:
		return
	tactics.add_popup(pos, "+%d" % amount, Color("#88f5c8"))
	var is_passive_drip := false
	if amount <= 15 and is_instance_valid(economy):
		for mp: Dictionary in economy.metro_points:
			if pos.distance_squared_to(Vector3(mp.pos)) <= 4.0:
				is_passive_drip = true
				break
	if not is_passive_drip and is_instance_valid(sound):
		sound.play("cash", -11.0, 1.0, 0.45)

func _jammers_destroyed() -> int:
	var done := 0
	for jid: int in mission_jammer_ids:
		if not economy.buildings.has(jid):
			done += 1
	return done

func _towers_owned_by_local() -> int:
	var owned := 0
	for mp: Dictionary in economy.metro_points:
		if int(mp.owner) == local_team:
			owned += 1
	return owned

func _on_facility_lost(bid: int) -> void:
	if not mission_sabotage_mode or not (bid in mission_jammer_ids):
		return
	var done_n: int = _jammers_destroyed()
	objectives_done["jammers"] = done_n >= mission_jammers_total
	var jpos: Vector3 = mission_jammer_pos.get(bid, Vector3.ZERO)
	economy.deliver(local_team, 100, jpos)
	if is_instance_valid(troops) and is_instance_valid(troops.effects):
		troops.effects.spawn_emp_dome(jpos, 6.2)
	var is_arbat_j := is_instance_valid(grid) and str(grid.map_id) == "arbat"
	if is_instance_valid(tactics):
		tactics.add_popup(jpos + Vector3.UP * 1.4, ("САУНД-СЦЕНА %d/%d · +100 КР." if is_arbat_j else "ГЛУШИЛКА %d/%d · +100 КР.") % [done_n, mission_jammers_total], Color("#88f5c8"))
	if is_instance_valid(campaign_director):
		campaign_director.on_jammer_destroyed(done_n, mission_jammers_total)
	if is_instance_valid(hud):
		hud.add_feed(("Саунд-сцена вырублена (%d/%d) · +100 кр." if is_arbat_j else "Глушилка связи уничтожена (%d/%d) · +100 кр.") % [done_n, mission_jammers_total], Color("#88f5c8"), "kill")
	if done_n >= mission_jammers_total:
		panel.show_message("Все саунд-сцены вырублены! На Арбате идеальная тишина — победа!" if is_arbat_j else "Все глушилки уничтожены! Связь восстановлена — победа!")
	else:
		panel.show_message(("Саунд-сцена вырублена (%d/%d) · +100 кр.! Следующая отмечена на радаре." if is_arbat_j else "Глушилка уничтожена (%d/%d) · +100 кр.! Следующая цель отмечена на радаре.") % [done_n, mission_jammers_total])
		for next_jid: int in mission_jammer_ids:
			if economy.buildings.has(next_jid):
				var next_p: Vector3 = Vector3(mission_jammer_pos.get(next_jid, Vector3.ZERO))
				last_event_pos = next_p
				panel.add_ping(next_p, Color("#f5cf47"))
				if is_instance_valid(tactics):
					tactics.add_edge_alert(next_p, Color("#f5cf47"), "!")
				break
	_refresh_objectives()
	_check_outcome()

func _on_building_finished(team: int, kind: String) -> void:
	if team == local_team and not pvp_mode and objectives_rows.has(kind) and not bool(objectives_done.get(kind, false)):
		objectives_done[kind] = true
		economy.deliver(0, 150, grid.cell_center(DistrictGrid.SPAWN_CELLS[0]))
		panel.show_message(TranslationServer.translate("Задача выполнена: %s (+150 кр.)!") % BaseEconomy.building_title(kind, economy.faction_for(team)))
		if is_instance_valid(campaign_director):
			if kind == "barracks":
				campaign_director.on_barracks_built()
			elif kind == "factory":
				campaign_director.on_factory_built()
		_refresh_objectives()
		_check_outcome()
	if team == local_team and is_instance_valid(sound):
		sound.play("ready", -5.0)
		sound.play_alert_voice("building")

func _on_unit_ready(team: int, kind: String) -> void:
	if team != local_team:
		return
	if mission_sabotage_mode and not pvp_mode and kind == "scout" and mission_scouts_target > 0:
		mission_scouts_trained += 1
		if mission_scouts_trained >= mission_scouts_target and not bool(objectives_done.get("scouts", false)):
			objectives_done["scouts"] = true
			economy.deliver(local_team, 100, grid.cell_center(DistrictGrid.SPAWN_CELLS[local_team]))
			panel.show_message(TranslationServer.translate("Задача выполнена: %d самокатчиков готовы (+100 кр.)!") % mission_scouts_target)
			if is_instance_valid(hud):
				hud.add_feed(TranslationServer.translate("Отряд самокатчиков собран (%d/%d) · +100 кр.") % [mission_scouts_target, mission_scouts_target], Color("#88f5c8"), "kill")
		_refresh_objectives()
		_check_outcome()
	if kind in ["eva_mech", "mammoth_zhek"]:
		if is_instance_valid(sound): sound.play("uber_deploy", -2.5)
		var utitle: String = str(combat.DATA[kind].title)
		panel.show_message(TranslationServer.translate("На поле боя вышел убер-юнит: %s!") % utitle)
		if is_instance_valid(hud):
			hud.add_feed(TranslationServer.translate("УБЕР-ЮНИТ НА ПОЛЕ: %s!") % utitle, Color("#ffd95e"), "uber")
			hud.show_toast(TranslationServer.translate("УБЕР-ЮНИТ: %s готов к бою!") % utitle, Color("#ffd95e"))
	elif is_instance_valid(sound):
		sound.play("ready", -6.0, 1.08)
		sound.play_unit_voice("ready", economy.faction_for(team))

func _bark(attack: bool) -> void:
	if selected.is_empty(): return
	var now := Time.get_ticks_msec()
	if now - _last_bark_ms < 10000: return
	var u: Dictionary = combat.units.get(selected[0], {})
	if u.is_empty(): return
	if ((now / 17 + int(u.id)) % 10) >= 5: return
	_last_bark_ms = now
	var kind_key := str(u.get("kind", ""))
	var by_kind: Dictionary = UNIT_BARKS.get(kind_key, {})
	var pool: Array = by_kind.get("atk" if attack else "move", [])
	var uf := int(u.get("faction", 0))
	if pool.is_empty():
		pool = (ZOOMER_ATK if attack else ZOOMER_MOVE) if uf == 0 else (MILLEN_ATK if attack else MILLEN_MOVE)
	var phrase: String = str(pool[int(now / 7 + int(u.id)) % pool.size()])
	var col := Color("#ff66a3") if uf == 2 else (Color("#6ec8ff") if uf == 0 else Color("#ffd28a"))
	tactics.add_popup(Vector3(u.pos) + Vector3.UP * 0.4, phrase, col)
	if is_instance_valid(sound):
		sound.play_unit_voice("attack" if attack else "move", int(u.faction))

func _on_attacked(team: int, pos: Vector3) -> void:
	if team != local_team:
		return
	var near_base := false
	if not economy.player_no_base:
		for b: Dictionary in economy.buildings.values():
			if int(b.team) == local_team:
				var bp: Vector3 = base.footprint_center(b.rect)
				if bp.distance_to(pos) <= 16.0:
					near_base = true
					break
	last_event_pos = pos
	tactics.add_edge_alert(pos, Color("#ff5a45"), "!")
	if commander.elapsed - last_attack_ping >= 2.0:
		last_attack_ping = commander.elapsed
		panel.add_ping(pos, Color("#ff6f52"))
	if not near_base and not economy.player_no_base:
		return
	if commander.elapsed - last_attack_alert >= 14.0:
		last_attack_alert = commander.elapsed
		var apool := SPEC_OP_ALERTS if mission_spec_op_mode else ATTACK_ALERTS
		var alert_idx := int(commander.elapsed) % apool.size()
		panel.show_message(apool[alert_idx])
		if is_instance_valid(hud):
			hud.add_feed(apool[alert_idx], Color("#ff7c68"), "alert")
		if is_instance_valid(campaign_director):
			campaign_director.on_base_attacked()
		if is_instance_valid(sound):
			sound.play("alert", -7.0)
			if near_base:
				sound.play_alert_voice("attack")

func _order_minimap(point: Vector3) -> void:
	if selected.is_empty():
		return
	var cell := grid.world_to_cell(point)
	var exploring := grid.is_inside(cell) and not fog.cell_visible(cell)
	if not grid.is_walkable(cell):
		cell = _scouting_approach(cell)
	if _cmd_move(selected, cell):
		var dest := grid.cell_center(cell)
		troops.order_marker(dest, false)
		panel.add_ping(dest, Color("#7ef2cc"))
		if is_instance_valid(sound):
			sound.play("order", -6.0)
		_bark(false)
		status.text = TranslationServer.translate("Отряд направлен по карте · [%d, %d]") % [cell.x, cell.y]

func _sync_group_badges() -> void:
	var badges: Dictionary = {}
	for n in range(1, 6):
		var ids: Array = groups.get(n, [])
		for i in range(ids.size() - 1, -1, -1):
			var uid: int = int(ids[i])
			if not combat.units.has(uid) or combat.units[uid].team != local_team:
				ids.remove_at(i)
			else:
				badges[uid] = n
		groups[n] = ids
	tactics.unit_groups = badges

func _handle_group_key(num: int, assign: bool) -> void:
	if assign:
		if selected.is_empty():
			return
		groups[num] = selected.duplicate()
		_sync_group_badges()
		if is_instance_valid(sound): sound.play("click", -6.0)
		panel.show_message(TranslationServer.translate("Группа %d сохранена (%d)") % [num, selected.size()])
		return
	_sync_group_badges()
	var ids: Array = groups.get(num, [])
	if ids.is_empty():
		return
	selected.clear()
	for uid in ids:
		selected.append(int(uid))
	_selection_changed()
	if is_instance_valid(sound): sound.play("click", -8.0)
	var now := Time.get_ticks_msec()
	if _last_group_key == num and now - _last_group_ms < 450:
		var center := Vector3.ZERO
		for uid in selected:
			center += Vector3(combat.units[uid].pos)
		rig.glide_to(center / float(selected.size()))
	_last_group_key = num
	_last_group_ms = now

func _train(kind: String) -> void:
	if _cmd_train(kind):
		if is_instance_valid(sound): sound.play("click", -6.0)
		panel.show_message(TranslationServer.translate("Заказ принят · %s") % combat.DATA[kind].title)
	else:
		panel.show_message(combat.train_reason(kind, local_team))
	refresh_panel()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if not touch_mode:
			_enable_touch_mode()
		if st.pressed:
			_touch_points[st.index] = st.position
			if _touch_points.size() >= 2:
				_touch_primary_id = -1
				_touch_panning = false
				_cancel_touch_circle()
				_end_gesture()
		else:
			_touch_points.erase(st.index)
			if st.index == _touch_primary_id:
				var end_pos := st.position
				if _touch_circle_active:
					_finish_touch_circle()
				elif touch_box_mode and down_at.distance_to(end_pos) >= DRAG_DISTANCE:
					_select_box(Rect2(down_at, end_pos - down_at).abs(), false)
					_set_touch_box_mode(false)
				elif not _touch_panning and _touch_start_pos.distance_to(end_pos) < 16.0:
					_smart_touch_tap(end_pos)
				_touch_primary_id = -1
				_touch_panning = false
				_touch_hold_time = 0.0
				_end_gesture()
				get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touch_points.has(sd.index):
			_touch_points[sd.index] = sd.position
		if _touch_points.size() == 1 and sd.index == _touch_primary_id:
			pointer = sd.position
			if is_instance_valid(tactics):
				tactics.pointer_pos = pointer
			if _touch_circle_active:
				_touch_circle_center = sd.position
				if is_instance_valid(tactics):
					tactics.circle_center = _touch_circle_center
					tactics.queue_redraw()
			elif touch_box_mode:
				tactics.boxing = down_at.distance_to(pointer) >= DRAG_DISTANCE
				tactics.box = Rect2(down_at, pointer - down_at).abs()
			else:
				if not _touch_panning and _touch_start_pos.distance_to(sd.position) >= 14.0:
					_touch_panning = true
					_touch_hold_time = 0.0
				if _touch_panning:
					rig.touch_pan_delta(_touch_last_pos, sd.position)
			_touch_last_pos = sd.position
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		if touch_mode and event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		pointer = event.position
		if is_instance_valid(tactics):
			tactics.pointer_pos = pointer
	if left_held and event is InputEventMouseMotion:
		tactics.boxing = down_at.distance_to(pointer) >= DRAG_DISTANCE
		tactics.box = Rect2(down_at,pointer-down_at).abs()
	if left_held and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if not event.canceled:
			if down_at.distance_to(pointer) >= DRAG_DISTANCE:
				_select_box(Rect2(down_at,pointer-down_at).abs(),additive)
			else:
				_queue_ray("inspect",pointer,additive)
		_end_gesture()
		get_viewport().set_input_as_handled()
		return
	if not tool.is_empty() and (event.is_action_pressed("route_clear") or event.is_action_pressed("ui_cancel")):
		cancel_tool()
		get_viewport().set_input_as_handled()

func _end_gesture() -> void:
	left_held = false
	tactics.boxing = false

func choose_tool(kind: String) -> void:
	if not BaseEconomy.DATA.has(kind):
		return
	if economy.player_no_base or not economy.is_building_allowed(kind):
		return
	if tool == kind:
		cancel_tool()
		return
	reset_route()
	_end_gesture()
	selected.clear()
	pick_type = ""
	pick_id = -1
	tool = kind
	base.begin_preview(kind)
	_set_status(TranslationServer.translate("%s · ЛКМ на карте для размещения, ПКМ — отмена") % BaseEconomy.DATA[kind].title, Color("#88f5c8"), true)
	update_preview()
	refresh_panel()

func cancel_tool() -> void:
	tool = ""
	preview.clear()
	base.end_preview()
	if is_instance_valid(tactics):
		tactics.build_range_rad = 0.0
		tactics.queue_redraw()
	queries.clear()
	if is_instance_valid(hud):
		hud.clear_sticky_toast()
	status.text = "ЛКМ или рамка — выбор. ПКМ по земле — движение, по врагу — атака."
	refresh_panel()

func _order_harvester() -> void:
	_cmd_harvester()
	refresh_panel()

func refresh_panel() -> void:
	if grid.is_underground:
		var m_names := {"metro_komsomolskaya": "КОМСОМОЛЬСКАЯ", "metro_mayakovskaya": "МАЯКОВСКАЯ", "metro_d6": "МЕТРО-2 · БУНКЕР Д-6", "metro_gost74": "МЕТРО-2 · АРХИВ ГОСТ-74"}
		$SurveyUI/Header/Area.text = String(TranslationServer.translate("МЕТРО   /   ")) + String(TranslationServer.translate(str(m_names.get(map_id, "ПОДЗЕМКА"))))
	elif map_id in grid.BIOME_MAPS:
		$SurveyUI/Header/Area.text = _campaign_title if not _campaign_title.is_empty() else map_id.to_upper()
	elif map_id == "patriki":
		var map_pos := (rig.focus + Vector2.ONE * grid.HALF_WORLD) / grid.STEP
		var quarter := "ПАТРИАРШИЕ ПРУДЫ"
		if map_pos.x >= 26.0 and map_pos.x <= 31.0 and map_pos.y >= 14.0 and map_pos.y <= 18.5:
			quarter = "ПАВИЛЬОН 5G"
		elif map_pos.x >= 17.5 and map_pos.x <= 30.5 and map_pos.y >= 18.5 and map_pos.y <= 29.5:
			quarter = "ПАТРИАРШИЙ ПРУД"
		elif map_pos.x >= 13.5 and map_pos.x <= 18.5 and map_pos.y >= 27.5 and map_pos.y <= 32.0:
			quarter = "СКВЕР КРЫЛОВА"
		elif map_pos.y < 14.5:
			quarter = "МАЛАЯ БРОННАЯ"
		elif map_pos.y > 32.5:
			quarter = "БОЛЬШАЯ БРОННАЯ"
		elif map_pos.x < 14.5:
			quarter = "СПИРИДОНОВКА"
		$SurveyUI/Header/Area.text = String(TranslationServer.translate("ПАТРИКИ   /   ")) + String(TranslationServer.translate(quarter))
	else:
		var map_pos := (rig.focus + Vector2.ONE*grid.HALF_WORLD)/grid.STEP
		var quarter := "ТВЕРСКОЙ"
		if absf(map_pos.y-grid.plan.river_z(map_pos.x)) < 2.2:
			quarter = "МОСКВА-РЕКА"
		elif map_pos.y > grid.plan.river_z(map_pos.x):
			quarter = "ЗАМОСКВОРЕЧЬЕ" if map_pos.x >= 20.0 else "ФАБРИЧНАЯ НАБЕРЕЖНАЯ"
		elif grid.plan.SQUARE.grow(2.0).has_point(map_pos):
			quarter = "КРАСНАЯ ПЛОЩАДЬ"
		elif map_pos.x >= 29 and map_pos.y >= 18:
			quarter = "ЗАРЯДЬЕ"
		elif grid.plan.PLOTS.kremlin.has_point(Vector2i(map_pos)):
			quarter = "КРЕМЛЬ"
		elif map_pos.x < 14:
			quarter = "АРБАТ"
		$SurveyUI/Header/Area.text = String(TranslationServer.translate("МОСКВА   /   ")) + String(TranslationServer.translate(quarter))
	if is_instance_valid(day_night):
		panel.set_clock(day_night.formatted_time(), DayNight.current_night, day_night.phase_name())
	if is_instance_valid(sound) and is_instance_valid(weather_rain):
		sound.set_environment(weather_rain.rain_amount, DayNight.current_night)
	if is_instance_valid(day_night) and is_instance_valid(weather_rain):
		day_night.set_weather_rain(weather_rain.rain_amount)
	_refresh_objectives()
	panel.set_selection(selected)
	tactics.selected = selected
	tactics.pick_type = pick_type
	tactics.pick_id = pick_id
	tactics.command_mode = command_mode
	tactics.pointer_pos = pointer
	if is_instance_valid(sound):
		sound.camera_focus = rig.focus
	panel.refresh(tool, pick_id, pick_type, preview)
	if is_instance_valid(hud):
		hud.sync_state(selected, groups, command_mode, last_event_pos != Vector3.ZERO)
	ui_time = 0.12

func preview_anchor(cell: Vector2i, kind: String) -> Vector2i:
	var size: Vector2i = BaseEconomy.DATA[kind].size
	return cell - Vector2i(floori((size.x - 1) * 0.5), floori((size.y - 1) * 0.5))

func update_preview() -> void:
	if command_mode == "ability":
		var covered_ab := get_viewport().gui_get_hovered_control() != null
		var ab_pos := rig.ground_at(pointer)
		var fac_ab := int(economy.faction)
		var rad := 11.5 if fac_ab == 0 else (11.0 if fac_ab == 2 else 8.5)
		var col := Color("#4affdf") if fac_ab == 0 else (Color("#ff3d8b") if fac_ab == 2 else Color("#ff8a52"))
		base.show_ability_ring(ab_pos, rad, col, not covered_ab)
		return
	base.show_ability_ring(Vector3.ZERO, 1.0, Color.WHITE, false)
	if tool.is_empty():
		if is_instance_valid(tactics) and tactics.build_range_rad > 0.0:
			tactics.build_range_rad = 0.0
			tactics.queue_redraw()
		return
	var covered := get_viewport().gui_get_hovered_control() != null
	var cell := grid.world_to_cell(rig.ground_at(pointer))
	if covered or not grid.is_inside(cell):
		preview = {}
		base.show_preview(NO_CELL,false,false)
		if is_instance_valid(tactics):
			tactics.build_range_rad = 0.0
			tactics.queue_redraw()
		return
	var anchor := preview_anchor(cell,tool)
	preview = _assess_site(anchor)
	base.show_preview(anchor,preview.ok,true)
	if is_instance_valid(tactics):
		if tool == "turret":
			var ts: Vector2i = BaseEconomy.DATA.turret.size
			tactics.build_range_pos = grid.cell_center(anchor) + Vector3(ts.x - 1, 0, ts.y - 1) * (DistrictGrid.STEP * 0.5)
			tactics.build_range_rad = 11.0
			tactics.build_range_ok = bool(preview.ok)
		else:
			tactics.build_range_rad = 0.0
		tactics.queue_redraw()

func _assess_site(anchor: Vector2i) -> Dictionary:
	var size: Vector2i = BaseEconomy.DATA[tool].size
	if not fog.rect_visible(Rect2i(anchor,size)):
		return {"ok":false,"reason":"Для стройки нужен обзор всей площадки"}
	return economy.assess(tool,anchor,local_team)

func marker_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

func make_pin(title: String, color: Color) -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.10
	disc.radial_segments = 8
	disc.material = marker_material(color)
	var pin := MeshInstance3D.new()
	pin.name = title
	pin.mesh = disc
	pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pin.hide()
	route.add_child(pin)
	return pin

func _unhandled_input(event: InputEvent) -> void:
	if hack_modal_open:
		if event.is_action_pressed("ui_cancel") and is_instance_valid(terminal_hack_modal):
			terminal_hack_modal.close_modal(true)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _touch_points.size() == 1:
			_touch_primary_id = st.index
			_touch_start_pos = st.position
			_touch_last_pos = st.position
			_touch_panning = false
			_touch_hold_time = 0.0
			_cancel_touch_circle()
			pointer = st.position
			if touch_box_mode:
				down_at = st.position
			get_viewport().set_input_as_handled()
		return
	if touch_mode and event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event.keycode == KEY_P or event.keycode == KEY_PAUSE) and not pvp_mode and not hack_modal_open:
			_set_paused(not match_paused)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_M:
			_toggle_master_mute()
			get_viewport().set_input_as_handled()
			return
	if match_paused:
		if event.is_action_pressed("ui_cancel"):
			_set_paused(false)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			_handle_group_key(event.keycode - KEY_0, event.ctrl_pressed)
			get_viewport().set_input_as_handled()
			return
		if pvp_mode and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
			_focus_chat()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_X and not selected.is_empty():
			_cmd_stop(selected)
			if is_instance_valid(sound): sound.play("click", -7.0)
			_set_status("Отряд остановлен")
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_TAB:
			panel.set_tab("troops" if panel.tab == "build" else "build")
			if is_instance_valid(sound): sound.play("click", -8.0)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_T:
			_cycle_time()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_A and not selected.is_empty():
			command_mode = "attack_move"
			_set_status("Атака-движение · ЛКМ или ПКМ по точке на карте (Esc — отмена)", Color("#ff9852"), true)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_H and not selected.is_empty():
			_cmd_hold(selected)
			if is_instance_valid(sound): sound.play("click", -7.0)
			_set_status("Отряд удерживает позицию (огонь без погони)", Color("#ffcf72"))
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_Q:
			_begin_ability()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_SPACE:
			_jump_to_event()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F1 or event.keycode == KEY_F2 or event.keycode == KEY_F3:
			_handle_army_hotkey(event.keycode)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("base_home"):
		go_home()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("combat_contact"):
		go_to_contact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if match_paused:
			_set_paused(false)
		elif not command_mode.is_empty():
			command_mode = ""
			if is_instance_valid(hud): hud.clear_sticky_toast()
			_set_status("Режим отменён", Color("#a8b8b4"))
		elif not selected.is_empty() or not pick_type.is_empty():
			_end_gesture()
			_clear_selection()
			reset_route()
			refresh_panel()
		else:
			_set_paused(true)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.is_action_pressed("route_clear"):
		if not command_mode.is_empty():
			if command_mode == "attack_move":
				_queue_ray("order", event.position)
			else:
				command_mode = ""
				if is_instance_valid(hud): hud.clear_sticky_toast()
				_set_status("Применение способности отменено", Color("#a8b8b4"))
			get_viewport().set_input_as_handled()
			return
		var harv_picked := pick_type == "harvester" and economy.harvesters.has(pick_id) and int(economy.harvesters[pick_id].get("team", 0)) == local_team
		var fac_picked: bool = pick_type == "building" and economy.buildings.has(pick_id) and int(economy.buildings[pick_id].get("team", 0)) == local_team and str(economy.buildings[pick_id].kind) in ["barracks", "factory"]
		if selected.is_empty() and not harv_picked and not fac_picked:
			_clear_selection()
			reset_route()
			refresh_panel()
		else:
			_queue_ray("order",event.position,event.shift_pressed)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.is_action_pressed("route_point"):
		if not command_mode.is_empty():
			_queue_ray("order", event.position)
		elif not tool.is_empty():
			_queue_ray("place",event.position)
		else:
			left_held = true
			down_at = event.position
			additive = event.shift_pressed
		get_viewport().set_input_as_handled()

func _queue_ray(action: String, pixel: Vector2, extend: bool = false) -> void:
	var ray_from := rig.camera.project_ray_origin(pixel)
	var ray_to := ray_from + rig.camera.project_ray_normal(pixel) * rig.camera.far
	var mask := 1 if action == "place" else 1 | 4 | 8
	queries.append({"ray":PhysicsRayQueryParameters3D.create(ray_from,ray_to,mask),
		"action":action,"tool":tool,"extend":extend,"pixel":pixel})

func _clear_selection() -> void:
	selected.clear()
	pick_type = ""
	pick_id = -1

func _is_controllable_unit(u: Dictionary) -> bool:
	return not u.is_empty() and int(u.team) == local_team and not bool(u.get("ally", false))

func _select_box(rect: Rect2, extend: bool) -> void:
	reset_route()
	if not extend:
		selected.clear()
	for u: Dictionary in combat.units.values():
		var center: Vector3 = u.pos + Vector3.UP*0.65
		if not _is_controllable_unit(u) or rig.camera.is_position_behind(center):
			continue
		var screen := rig.camera.unproject_position(center)
		if rect.has_point(screen) and not panel.get_global_rect().has_point(screen) and not selected.has(u.id):
			selected.append(u.id)
	_selection_changed()

func _selection_changed() -> void:
	pick_type = "unit" if not selected.is_empty() else ""
	pick_id = selected[0] if not selected.is_empty() else -1
	if pick_id >= 0 and pick_id != _last_voiced_id and _poke_count < 3 and is_instance_valid(sound) and is_instance_valid(combat):
		var sel_u: Dictionary = combat.units.get(pick_id, {})
		if not sel_u.is_empty():
			sound.play_unit_voice("select", int(sel_u.faction))
	_last_voiced_id = pick_id
	status.text = TranslationServer.translate("Отряд: %d · ПКМ по земле — движение, по противнику — фокус") % selected.size() if pick_id >= 0 else "Отряд не выбран"
	refresh_panel()

func _physics_process(delta: float) -> void:
	if is_instance_valid(sound):
		sound.camera_focus = rig.focus
	if god_rays_mat != null and is_instance_valid(rig):
		god_rays_mat.set_shader_parameter("cam_offset", rig.focus)
	_update_shadow_frustum(false)
	if pvp_mode or (not match_paused and not hack_modal_open):
		advance_match(delta * (1.0 if pvp_mode else game_speed))
	if match_over:
		return
	if not queries.is_empty() and (pvp_mode or (not match_paused and not hack_modal_open)):
		_handle_clicks()
	if touch_mode:
		_update_touch_circle(delta)
	base.show_pick(pick_type, pick_id)
	if economy.notice_seq != last_notice:
		panel.show_message(economy.notice)
		last_notice = economy.notice_seq
	update_preview()
	ui_time -= delta
	if ui_time <= 0.0:
		refresh_panel()
		if touch_mode:
			_refresh_touch_bar()

func advance_match(delta: float) -> void:
	if match_over:
		return
	if match_ending:
		match_end_delay -= delta
		fog.tick_reveals(delta)
		base.sync()
		troops.sync(selected)
		if is_instance_valid(ambient_life):
			ambient_life.advance(delta)
		if match_end_delay <= 0.0:
			_finish_match(match_end_won)
		return
	if pvp_mode:
		_advance_pvp(delta)
		return
	economy.advance(delta)
	commander.advance(delta)
	combat.advance(delta)
	if is_instance_valid(map_events) and not mission_spec_op_mode:
		map_events.advance(delta)
	if is_instance_valid(campaign_director):
		campaign_director.advance(delta)
	if mission_timer_left > 0.0:
		mission_timer_left = maxf(0.0, mission_timer_left - delta * _ostankino_hack_rate())
		_update_mission_timer_ui()
		if mission_timer_left <= 0.001:
			_trigger_match_end(mission_timer_mode == "defense")
			return
	fog.tick_reveals(delta)
	sight_time -= delta
	if sight_time <= 0.0:
		fog.refresh()
		_report_contact()
		sight_time = 0.12
	for i in range(selected.size()-1,-1,-1):
		if not combat.units.has(selected[i]) or combat.units[selected[i]].team != local_team:
			selected.remove_at(i)
	if pick_type != "" and not fog.entity_visible(pick_type,pick_id):
		pick_id = selected[0] if not selected.is_empty() else -1
		pick_type = "unit" if pick_id >= 0 else ""
	base.sync()
	troops.sync(selected)
	if f7_boss_phase == 1 and combat.units.has(f7_boss_id):
		var bu: Dictionary = combat.units[f7_boss_id]
		fog.upsert_reveal("f7_boss", Vector3(bu.pos), 9, 0.6)
		if not f7_overdrive and float(bu.hp) <= float(bu.max_hp) * 0.5:
			_trigger_f7_overdrive(bu)
		if boss_hud_atlas != null:
			_boss_anim_t += delta * (18.0 if f7_overdrive else 10.0)
			boss_hud_atlas.region.position.x = float(int(_boss_anim_t) % 8) * 64.0
		_update_boss_hud(float(bu.hp), float(bu.max_hp))
	if m6_boss_phase == 1 and combat.units.has(m6_boss_id):
		var m6bu: Dictionary = combat.units[m6_boss_id]
		fog.upsert_reveal("m6_boss", Vector3(m6bu.pos), 9, 0.6)
		if not m6_overdrive and float(m6bu.hp) <= float(m6bu.max_hp) * 0.5:
			_trigger_m6_overdrive(m6bu)
		_update_boss_hud(float(m6bu.hp), float(m6bu.max_hp))
	if is_instance_valid(ambient_life):
		ambient_life.advance(delta)
	if mission_spec_op_mode and not pvp_mode:
		_advance_spec_op(delta)
	elif mission_pow_mode and not pvp_mode:
		_advance_pow_rescue()
	if mission_lab_mode and not pvp_mode:
		_advance_secret_lab(delta)
	if campaign_mission_id == "f7" and not pvp_mode:
		_step_f7_ally_wing(delta)
	_check_outcome()

func _report_contact() -> void:
	if pvp_mode:
		return
	for id: int in reported_attackers.keys():
		if not combat.units.has(id):
			reported_attackers.erase(id)
	for unit: Dictionary in combat.units.values():
		if unit.team == 0 or unit.order != "assault" or reported_attackers.has(unit.id):
			continue
		if fog.entity_visible("unit",unit.id):
			reported_attackers[unit.id] = true
			panel.add_ping(unit.pos, Color("#ff8a65"))
			if commander.elapsed-last_contact_alert >= 14.0:
				var msg := "С той стороны МКАДа идут на разборки!" if int(commander.elapsed) % 2 == 0 else "Гости из-за реки без приглашения!"
				panel.show_message(msg)
				if is_instance_valid(sound): sound.play("alert", -7.0)
				last_contact_alert = commander.elapsed

func _all_primary_objectives_done() -> bool:
	if mission_sabotage_mode:
		objectives_done["jammers"] = _jammers_destroyed() >= mission_jammers_total
	var has_primary := false
	for k: String in objectives_rows:
		var row: Dictionary = objectives_rows[k]
		if not bool(row.get("primary", false)):
			continue
		has_primary = true
		if not bool(objectives_done.get(k, false)):
			return false
	return has_primary

func _sync_spec_op_markers() -> void:
	if is_instance_valid(tactics):
		tactics.spec_op_pow_active = mission_pow_mode and not spec_op_pow_rescued
		tactics.spec_op_pow_pos = spec_op_pow_pos
		tactics.spec_op_vault_active = mission_spec_op_mode and not spec_op_vault_found
		tactics.spec_op_vault_pos = spec_op_vault_pos
		tactics.secret_lab_active = mission_lab_mode and not secret_lab_captured
		tactics.secret_lab_pos = secret_lab_pos
		tactics.secret_lab_progress = secret_lab_progress
	if is_instance_valid(panel) and is_instance_valid(panel.radar):
		var mk: Array[Dictionary] = []
		if mission_pow_mode and not spec_op_pow_rescued:
			mk.append({"pos": spec_op_pow_pos, "color": Color("#4ae08a"), "pulse": false})
		if mission_spec_op_mode and not spec_op_vault_found:
			mk.append({"pos": spec_op_vault_pos, "color": Color("#ffd95e"), "pulse": true})
		elif mission_lab_mode and not secret_lab_captured:
			mk.append({"pos": secret_lab_pos, "color": Color("#52ff9a"), "pulse": true})
		panel.radar.spec_op_markers = mk
		panel.radar.queue_redraw()


func _advance_secret_lab(delta: float) -> void:
	if secret_lab_captured or not is_instance_valid(combat):
		return
	_secret_lab_alert_cd = maxf(0.0, _secret_lab_alert_cd - delta)
	var f_cnt := 0
	var assault_cnt := 0
	var e_cnt := 0
	for u: Dictionary in combat.units.values():
		var d: float = Vector3(u.pos).distance_to(secret_lab_pos)
		if int(u.team) == local_team:
			if d <= 9.2:
				f_cnt += 1
			if d <= 15.5:
				assault_cnt += 1
		elif d <= 10.5:
			e_cnt += 1
	if is_instance_valid(economy) and is_instance_valid(grid):
		for b: Dictionary in economy.buildings.values():
			if int(b.team) != local_team and str(b.kind) == "turret" and bool(b.get("ready", false)):
				var bpos: Vector3 = grid.cell_center(Rect2i(b.rect).position)
				if bpos.distance_to(secret_lab_pos) <= 13.0:
					e_cnt += 1
	if assault_cnt > 0 and _secret_lab_alert_cd <= 0.0:
		_dispatch_secret_lab_defense()
	if f_cnt > 0 and e_cnt == 0:
		var is_vdnh := is_instance_valid(grid) and str(grid.map_id) == "vdnh_park"
		if not _secret_lab_notified:
			_secret_lab_notified = true
			if is_instance_valid(panel):
				panel.show_message("Начат перехват подстанции «Космос-66»! Удержите периметр 6 с!" if is_vdnh else "Начат захват секретной лаборатории БД-14! Удержите периметр 6 с!")
		secret_lab_progress = minf(1.0, secret_lab_progress + delta / SECRET_LAB_CAPTURE_S)
		if secret_lab_progress >= 1.0 - 0.0001:
			secret_lab_captured = true
			objectives_done["primary_goal"] = true
			if is_instance_valid(troops) and is_instance_valid(troops.effects):
				troops.effects.spawn_crate_pickup(secret_lab_pos, "rank")
				troops.effects.spawn_emp_dome(secret_lab_pos, 6.5)
			if is_instance_valid(tactics):
				tactics.add_popup(secret_lab_pos + Vector3.UP * 2.4, "ПОДСТАНЦИЯ «КОСМОС-66» ОТКЛЮЧЕНА!" if is_vdnh else "СЕКРЕТНАЯ ЛАБА ЗАХВАЧЕНА!", Color("#52ff9a"))
			if is_instance_valid(hud):
				hud.add_feed("Подстанция «Космос-66» обесточена! Майнинг-ферма погасла!" if is_vdnh else "Секретная лаборатория БД-14 захвачена! Флешка расшифрована!", Color("#52ff9a"), "uber")
			if is_instance_valid(sound):
				sound.play("ready", -4.0)
			_sync_spec_op_markers()
			_refresh_objectives()
			_trigger_match_end(true)
			return
	elif f_cnt == 0:
		secret_lab_progress = maxf(0.0, secret_lab_progress - delta * 0.14)
		if secret_lab_progress <= 0.01:
			_secret_lab_notified = false
	if is_instance_valid(tactics):
		tactics.secret_lab_progress = secret_lab_progress
		tactics.secret_lab_contested = (f_cnt > 0 and e_cnt > 0)


func _dispatch_secret_lab_defense() -> void:
	var is_vdnh := is_instance_valid(grid) and str(grid.map_id) == "vdnh_park"
	_secret_lab_alert_cd = 28.0 if is_vdnh else 24.0
	var enemy_team := 1 - local_team
	var rally_cap := 7 if is_vdnh else 9
	var rally_ids: Array = []
	for uid: Variant in combat.units:
		var u: Dictionary = combat.units[uid]
		if int(u.team) != enemy_team:
			continue
		if is_vdnh and bool(u.get("static_guard", false)):
			continue
		if Vector3(u.pos).distance_to(secret_lab_pos) > 10.5:
			rally_ids.append(uid)
			if rally_ids.size() >= rally_cap:
				break
	# Dispatch a QRF counter-attack squad from enemy base if enemy still has buildings
	var enemy_alive := false
	if is_instance_valid(economy):
		for b: Dictionary in economy.buildings.values():
			if int(b.team) == enemy_team:
				enemy_alive = true
				break
	if enemy_alive and is_instance_valid(grid):
		var base_c: Vector2i = grid.SPAWN_CELLS[enemy_team]
		var qrf_kinds: Array[String] = ["craft", "apc", "survivor", "barista"]
		if economy.faction_for(enemy_team) == 0:
			qrf_kinds = ["neuro", "buggy", "streamer", "drone"]
		var qrf_offs: Array[Vector2i] = [Vector2i(-3, -2), Vector2i(-2, -3), Vector2i(-4, -1), Vector2i(-1, -4)]
		for qi in qrf_kinds.size():
			var sc: Vector2i = combat._nearest_free_cell(base_c + qrf_offs[qi])
			var qu: Dictionary = combat._spawn(qrf_kinds[qi], enemy_team, sc)
			if not qu.is_empty():
				rally_ids.append(qu.id)
	if not rally_ids.is_empty():
		combat.command_attack_move(rally_ids, secret_lab_cell, false, enemy_team)
	if is_instance_valid(hud):
		hud.add_feed("ТРЕВОГА У «КОСМОСА»! Синдикат бросил резерв к подстанции!" if is_vdnh else "ТРЕВОГА У БД-14! Орден выслал отряд отбить лабораторию!", Color("#ff6858"), "alert")
	if is_instance_valid(panel):
		panel.show_message("Внимание! Синдикат бросил силы на защиту подстанции «Космос-66»!" if is_vdnh else "Внимание! Противник бросил войска на защиту лаборатории БД-14!")
	if is_instance_valid(tactics):
		tactics.add_popup(secret_lab_pos + Vector3.UP * 3.0, "ПОДКРЕПЛЕНИЕ СИНДИКАТА!" if is_vdnh else "ПОДКРЕПЛЕНИЕ ОРДЕНА!", Color("#ff6858"))
	if is_instance_valid(sound):
		sound.play("alert", -4.0)


func _advance_spec_op(delta: float) -> void:
	if is_instance_valid(economy) and is_instance_valid(combat) and not hack_modal_open:
		for m: Dictionary in economy.metro_points:
			var midx: int = int(m.idx)
			if int(m.owner) == local_team or spec_op_hacked_terminals.has(midx):
				continue
			var mpos := Vector3(m.pos)
			var nearest_f := INF
			var enemy_near := false
			for u: Dictionary in combat.units.values():
				var d := Vector3(u.pos).distance_to(mpos)
				if int(u.team) == local_team:
					if d < nearest_f:
						nearest_f = d
				elif d <= 6.2:
					enemy_near = true
			if nearest_f > 7.5:
				spec_op_hack_dismissed.erase(midx)
				m.progress = maxf(0.0, float(m.progress) - delta * 0.35)
				if float(m.progress) <= 0.001:
					m.capturing_team = -1
			elif nearest_f <= 5.2 and not enemy_near:
				if not spec_op_hack_dismissed.has(midx):
					m.capturing_team = local_team
					m.progress = minf(1.0, float(m.progress) + delta / 0.85)
					if float(m.progress) >= 1.0 - 0.0001:
						_open_terminal_hack(midx)
						return
			else:
				m.progress = maxf(0.0, float(m.progress) - delta * 0.25)
	_advance_pow_rescue()
	if not spec_op_vault_found and spec_op_hero_id >= 0 and combat.units.has(spec_op_hero_id):
		var hero: Dictionary = combat.units[spec_op_hero_id]
		if Vector3(hero.pos).distance_to(spec_op_vault_pos) <= 4.8:
			spec_op_vault_found = true
			objectives_done["vault"] = true
			if is_instance_valid(troops) and is_instance_valid(troops.effects):
				troops.effects.spawn_crate_pickup(spec_op_vault_pos, "rank")
				troops.effects.spawn_emp_dome(spec_op_vault_pos, 5.5)
			if is_instance_valid(tactics):
				tactics.add_popup(spec_op_vault_pos + Vector3.UP * 2.2, "ФЛЕШКА «ЕВА-015» НАЙДЕНА!", Color("#ffd95e"))
			if is_instance_valid(hud):
				hud.add_feed("Найден учёный с зашифрованной флешкой «ЕВА-015»!", Color("#ffd95e"), "uber")
			if is_instance_valid(campaign_director):
				campaign_director.on_vault_found()
			_sync_spec_op_markers()
			_refresh_objectives()
			_trigger_match_end(true)
			return
	if spec_op_hero_id >= 0 and not combat.units.has(spec_op_hero_id):
		panel.show_message("Алиса выведена из строя! Спецоперация провалена.")
		_trigger_match_end(false)


func _advance_pow_rescue() -> void:
	if not spec_op_pow_rescued and is_instance_valid(combat):
		var friendly_near := false
		var enemy_near := false
		for u: Dictionary in combat.units.values():
			var d := Vector3(u.pos).distance_to(spec_op_pow_pos)
			if int(u.team) == local_team and d <= 5.5:
				friendly_near = true
			elif int(u.team) != local_team and d <= 6.5:
				enemy_near = true
		if friendly_near and not enemy_near:
			spec_op_pow_rescued = true
			objectives_done["pows"] = true
			if is_instance_valid(grid) and str(grid.map_id) in ["metro_komsomolskaya", "metro_mayakovskaya"]:
				MetroMap.animate_pow_cage_open($Scenery)
			var offsets := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
			for pi in spec_op_pow_units.size():
				var pkind := str(spec_op_pow_units[pi])
				var pcell := combat._nearest_free_cell(spec_op_pow_cell + offsets[pi % offsets.size()])
				combat._spawn(pkind, local_team, pcell)
			if spec_op_hero_id >= 0 and combat.units.has(spec_op_hero_id):
				var hu: Dictionary = combat.units[spec_op_hero_id]
				hu.hp = minf(float(hu.max_hp), float(hu.hp) + float(hu.max_hp) * 0.35)
			else:
				for fu: Dictionary in combat.units.values():
					if int(fu.team) == local_team and float(fu.hp) > 0.0:
						fu.hp = minf(float(fu.max_hp), float(fu.hp) + float(fu.max_hp) * 0.30)
			if is_instance_valid(troops) and is_instance_valid(troops.effects):
				troops.effects.spawn_crate_pickup(spec_op_pow_pos, "heal")
			var is_mayak_pow := is_instance_valid(grid) and str(grid.map_id) == "metro_mayakovskaya"
			if is_instance_valid(tactics):
				tactics.add_popup(spec_op_pow_pos + Vector3.UP * 2.0, ("СЛЕСАРИ ВЫРУЧЕНЫ (+%d)!" if is_mayak_pow else "ПЛЕННЫЕ ОСВОБОЖДЕНЫ (+%d)") % spec_op_pow_units.size(), Color("#4ae08a"))
			if is_instance_valid(hud):
				hud.add_feed(("Бригада слесарей освобождена (+%d)" if is_mayak_pow else "Пленные освобождены (+%d)") % spec_op_pow_units.size(), Color("#88f5c8"), "kill")
			if is_instance_valid(sound):
				sound.play("ready", -4.0)
			if is_instance_valid(campaign_director):
				campaign_director.on_pow_rescued()
			_sync_spec_op_markers()
			_refresh_objectives()


func _check_outcome() -> void:
	if mission_spec_op_mode and not pvp_mode:
		if spec_op_vault_found:
			_trigger_match_end(true)
		elif spec_op_hero_id >= 0 and not combat.units.has(spec_op_hero_id):
			_trigger_match_end(false)
		return
	var player := false
	var opponent := false
	for b: Dictionary in economy.buildings.values():
		if bool(b.get("repair_target", false)):
			continue
		if b.team == local_team:
			player = true
		else:
			opponent = true
		if player and opponent:
			break
	if economy.player_no_base and not player:
		for u: Dictionary in combat.units.values():
			if int(u.team) == local_team:
				player = true
				break
	if mission_sabotage_mode and not pvp_mode:
		if not player:
			_trigger_match_end(false)
			return
		if _all_primary_objectives_done():
			_trigger_match_end(true)
		return
	if mission_lab_mode and not pvp_mode and secret_lab_captured:
		_trigger_match_end(true)
		return
	if mission_d6_core_id >= 0 and not pvp_mode:
		if mission_require_engineers:
			var eng_alive := 0
			for eu: Dictionary in combat.units.values():
				if int(eu.team) == local_team and str(eu.kind) == "engineer" and float(eu.hp) > 0.0:
					eng_alive += 1
			if eng_alive <= 0:
				if is_instance_valid(hud):
					hud.add_feed("Все механики выбыли — чинить станцию некому!", Color("#ff6e5e"), "alert")
				_set_status("Все механики выбыли — поражение!", Color("#ff6e5e"))
				_trigger_match_end(false)
				return
		if not player:
			_trigger_match_end(false)
			return
		if mission_repair_core:
			if economy.buildings.has(mission_d6_core_id):
				var rcb: Dictionary = economy.buildings[mission_d6_core_id]
				if float(rcb.hp) >= float(rcb.max_hp) - 0.5:
					var fpos: Vector3 = base.footprint_center(rcb.rect) if is_instance_valid(base) else grid.cell_center((rcb.rect as Rect2i).position)
					if is_instance_valid(troops) and is_instance_valid(troops.effects):
						troops.effects.spawn_crate_pickup(fpos, "heal")
					if is_instance_valid(tactics):
						tactics.add_popup(fpos + Vector3.UP * 2.5, "ФИДЕР ВОССТАНОВЛЕН!", Color("#4ae08a"))
					objectives_done["primary_goal"] = true
					_refresh_objectives()
					_trigger_match_end(true)
			return
		var core_done := not economy.buildings.has(mission_d6_core_id) or int(economy.buildings[mission_d6_core_id].team) == local_team
		if campaign_mission_id == "m6":
			if m6_boss_phase == 0 and core_done:
				_start_m6_boss_phase()
				return
			if m6_boss_phase == 1:
				if combat.units.has(m6_boss_id):
					return
				m6_boss_phase = 2
				m6_overdrive = false
				if is_instance_valid(boss_hud_panel):
					boss_hud_panel.hide()
				_sync_campaign_radio_top()
				objectives_done["m6_boss"] = true
				_refresh_objectives()
				if is_instance_valid(hud):
					hud.add_feed("Боевой мех «БТИ-ЕВА-01» уничтожен!", Color("#6ef0ba"), "uber")
					hud.show_toast("ГЕНДО-БТИ-01 ПОВЕРЖЕН!", Color("#6ef0ba"))
				if is_instance_valid(campaign_radio):
					campaign_radio.enqueue("gennady", "К-контур мех-блока… о-от-каз… Иг-горь… моя форма БТИ… БЗЗЗТ!", 5.0, "mosadmin", {"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg"})
					if not core_done:
						campaign_radio.enqueue("galina", "Жестянка дымится! Добиваем или захватываем рубильник ГОСТ-74 — пора закрывать Лубянку!", 5.2, "normal")
				if not core_done:
					return
		if core_done:
			objectives_done["primary_goal"] = true
			_refresh_objectives()
			_trigger_match_end(true)
			return
		return
	if campaign_mission_id == "f7" and not pvp_mode:
		var player_own := false
		for pb: Dictionary in economy.buildings.values():
			if int(pb.team) == local_team and not bool(pb.get("ally", false)):
				player_own = true
				break
		if not player_own:
			_trigger_match_end(false)
			return
		if not f7_ally_building_ids.is_empty():
			var ally_alive := false
			for abid in f7_ally_building_ids:
				if economy.buildings.has(abid):
					ally_alive = true
					break
			if not ally_alive:
				var ally_name := "Ордена" if faction == 0 else "Синдиката"
				if is_instance_valid(hud):
					hud.add_feed(TranslationServer.translate("База союзников (%s) уничтожена! Единый фронт пал.") % ally_name, Color("#ff6e5e"), "alert")
				_set_status("База союзников уничтожена — поражение!", Color("#ff6e5e"))
				_trigger_match_end(false)
				return
		if f7_boss_phase == 0:
			var enemy_has_yard := false
			var enemy_has_core := false
			for eb: Dictionary in economy.buildings.values():
				if int(eb.team) != local_team:
					var ek := str(eb.kind)
					if ek == "yard":
						enemy_has_yard = true
						enemy_has_core = true
					elif ek in ["factory", "barracks", "refinery"]:
						enemy_has_core = true
			if not enemy_has_yard and enemy_has_core:
				if is_instance_valid(fog) and not fog.reveal_enemy_buildings:
					fog.reveal_enemy_buildings = true
					fog.refresh()
					if is_instance_valid(hud):
						hud.add_feed("Цитадель пала — оставшиеся здания РКН подсвечены на карте!", Color("#ffd84d"), "info")
				return
			if not enemy_has_core and opponent:
				for eb_id in economy.buildings.keys().duplicate():
					var eb_rem: Dictionary = economy.buildings[eb_id]
					if int(eb_rem.team) != local_team:
						var ep: Vector3 = Vector3(eb_rem.get("pos", grid.cell_center(eb_rem.rect.position)))
						_last_enemy_bldg_pos = ep
						if is_instance_valid(troops) and is_instance_valid(troops.effects):
							troops.effects.burst(ep, false)
						economy.remove_building(eb_id)
				if is_instance_valid(base):
					base.sync()
				opponent = false
			if opponent:
				return
			_start_f7_boss_phase()
			return
		if f7_boss_phase == 1:
			if combat.units.has(f7_boss_id):
				return
			f7_boss_phase = 2
			f7_overdrive = false
			objectives_done["boss"] = true
			if is_instance_valid(boss_hud_panel):
				boss_hud_panel.hide()
			_sync_campaign_radio_top()
			if is_instance_valid(audio_arena):
				audio_arena.set_overdrive(false)
				audio_arena.set_boss_phase(false)
			if is_instance_valid(weather_rain):
				weather_rain.forced_rain = 0.0
				weather_rain.rain_amount = 0.0
			if is_instance_valid(day_night):
				day_night.trigger_golden_dawn()
			_refresh_objectives()
			if is_instance_valid(campaign_radio):
				campaign_radio.enqueue("mosadmin", "ОШИБКА 404… КОНТРОЛЬ НЕ НАЙДЕН… ПРОТОКОЛ КАПРЕМОНТА… АННУЛИРОВАН… ОЦЕНИТЕ КАЧЕСТВО ОБСЛУЖИВАНИЯ…", 4.5, "mosadmin")
				if faction == 0:
					campaign_radio.enqueue("max", "Роскомнадзор-тян отключена! Тучи расступаются — над Москвой снова свободный рассвет!", 5.2, "normal")
					campaign_radio.enqueue("igor", "Подтверждаю, молодёжь: небо чистое, штрафы аннулированы. С победой!", 4.8, "normal")
				else:
					campaign_radio.enqueue("igor", "Отстояли столицу! Тучи расходятся — связь и свет возвращаются в район.", 5.2, "normal")
					campaign_radio.enqueue("max", "Слышали Коменданта? Блокировки сняты — Москва снова в эфире!", 4.8, "normal")
			_trigger_match_end(true)
			return
	if player and opponent:
		return
	if pvp_mode:
		_ev("end", [local_team if player else 1 - local_team])
		_finish_match(player)
		return
	_trigger_match_end(player)

func build_mission_summary(won: bool) -> Dictionary:
	var cm: Dictionary = {} if campaign_mission_id.is_empty() else CampaignData.get_mission(campaign_mission_id)
	var elapsed_s: float = float(commander.elapsed) if is_instance_valid(commander) else 0.0
	var kills: int = int(combat.match_stats.get("kills_%d" % local_team, 0))
	var losses: int = int(combat.match_stats.get("losses_%d" % local_team, 0))
	var jam_done: int = _jammers_destroyed()
	var twr_done: int = _towers_owned_by_local()
	var par_s: float = float(cm.get("star_par_seconds", 420.0))
	var max_l: int = int(cm.get("star_max_losses", 6))
	var sec_total := 0
	var sec_count := 0
	for k: String in objectives_rows:
		var row: Dictionary = objectives_rows[k]
		if bool(row.get("primary", false)):
			continue
		sec_total += 1
		if bool(objectives_done.get(k, false)):
			sec_count += 1
	var sec_done: bool = (sec_total > 0 and sec_count >= sec_total) if mission_sabotage_mode else (sec_count > 0)
	var mastery_done: bool = won and elapsed_s <= par_s and losses <= max_l
	var stars := 0
	if won:
		stars = 1 + (1 if sec_done else 0) + (1 if mastery_done else 0)
	var par_min: int = floori(par_s / 60.0)
	var par_sec: int = roundi(par_s) % 60
	var sec_label := (TranslationServer.translate("Все доп. задания выполнены (%d/%d)") % [sec_count, sec_total]) if mission_sabotage_mode else (TranslationServer.translate("Доп. задача района (%d/%d)") % [sec_count, sec_total])
	var criteria: Array[Dictionary] = [
		{"label": "Основные цели миссии выполнены", "done": won},
		{"label": sec_label, "done": won and sec_done},
		{"label": TranslationServer.translate("Уложиться в %d:%02d и потери не более %d") % [par_min, par_sec, max_l], "done": mastery_done}
	]
	var next_id: String = CampaignData.next_mission_id(campaign_mission_id) if won and not campaign_mission_id.is_empty() else ""
	return {
		"mission_id": campaign_mission_id,
		"code": str(cm.get("code", "")),
		"title": str(cm.get("title", "Миссия")),
		"location": str(cm.get("location", "")),
		"won": won,
		"faction": economy.faction_for(local_team),
		"elapsed_s": elapsed_s,
		"kills": kills,
		"losses": losses,
		"delivered": int(economy.unloaded_total),
		"ruins": int(session_ruins),
		"crates": int(session_crates),
		"sabotage": mission_sabotage_mode,
		"jammers_destroyed": jam_done,
		"jammers_total": mission_jammers_total,
		"towers_captured": twr_done,
		"towers_total": mission_towers_total,
		"par_seconds": par_s,
		"max_losses": max_l,
		"stars": stars,
		"star_criteria": criteria,
		"next_id": next_id
	}

func _setup_fxaa_layer() -> void:
	var fxaa_layer := CanvasLayer.new()
	fxaa_layer.name = "FXAALayer"
	fxaa_layer.layer = 0
	var rect := ColorRect.new()
	rect.name = "FXAARect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fxaa_mat = ShaderMaterial.new()
	fxaa_mat.shader = FxaaShader
	rect.material = fxaa_mat
	fxaa_rect = rect
	fxaa_layer.add_child(rect)
	var rays_rect := ColorRect.new()
	rays_rect.name = "GodRaysRect"
	rays_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rays_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	god_rays_mat = ShaderMaterial.new()
	god_rays_mat.shader = GodRaysShader
	rays_rect.material = god_rays_mat
	god_rays_rect = rays_rect
	fxaa_layer.add_child(rays_rect)
	add_child(fxaa_layer)


func _update_shadow_frustum(force: bool = false) -> void:
	if not is_instance_valid($Sun) or not is_instance_valid(rig) or not is_instance_valid(rig.camera):
		return
	var csz: float = rig.camera.size
	if not force and absf(csz - _last_shadow_cam_size) < 0.25:
		return
	_last_shadow_cam_size = csz
	var q_mult: float = 0.88 if graphics_quality <= 0 else (1.0 if graphics_quality == 1 else 1.04)
	$Sun.directional_shadow_max_distance = clampf((75.0 + csz * 0.56) * q_mult, 78.0, 120.0)


func apply_graphics_quality(q: int) -> void:
	graphics_quality = clampi(q, 0, 2)
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_DISABLED if graphics_quality <= 1 else (Viewport.MSAA_2X if OS.has_feature("web") else Viewport.MSAA_4X)
	if is_instance_valid(fxaa_rect):
		fxaa_rect.visible = (graphics_quality >= 1)
	if fxaa_mat != null:
		fxaa_mat.set_shader_parameter("sharpen_strength", 0.30 if graphics_quality >= 2 else 0.24)
	var is_ug: bool = is_instance_valid(grid) and grid.is_underground
	if is_instance_valid(god_rays_rect):
		god_rays_rect.visible = (graphics_quality >= 1) and not touch_mode and not is_ug
	if is_instance_valid($Environment) and $Environment.environment != null:
		$Environment.environment.glow_enabled = (graphics_quality >= 2) or (graphics_quality == 1 and not OS.has_feature("web"))
	if is_instance_valid(day_night):
		day_night.sync_post_bloom()
	if is_instance_valid($Sun):
		if graphics_quality >= 2 and not OS.has_feature("web") and not is_ug:
			$Sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			$Sun.directional_shadow_split_1 = 0.38
			$Sun.directional_shadow_blend_splits = true
		else:
			$Sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_update_shadow_frustum(true)
	if is_instance_valid(weather_rain):
		weather_rain.set_quality(graphics_quality)
	if is_instance_valid(troops) and is_instance_valid(troops.effects):
		troops.effects.quality_level = graphics_quality
	if is_instance_valid(pause_menu):
		pause_menu.set_graphics_quality(graphics_quality)


func _show_match_end_banner(won: bool) -> void:
	if not is_instance_valid($SurveyUI) or is_instance_valid(match_end_banner):
		return
	var banner := Panel.new()
	banner.name = "MatchEndBanner"
	banner.anchor_left = 0.5
	banner.anchor_right = 0.5
	banner.anchor_top = 0.22
	banner.anchor_bottom = 0.22
	banner.offset_left = -280.0
	banner.offset_right = 280.0
	banner.offset_top = 0.0
	banner.offset_bottom = 142.0
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.pivot_offset = Vector2(280.0, 71.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.045, 0.068, 0.095, 0.94)
	st.set_corner_radius_all(6)
	st.set_border_width_all(1)
	st.border_width_top = 3
	st.border_width_bottom = 3
	st.border_color = Color("#ffd84d") if won else Color("#ff5252")
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.70)
	st.shadow_size = 16
	banner.add_theme_stylebox_override("panel", st)

	var kicker := Label.new()
	kicker.position = Vector2(18, 14)
	kicker.size = Vector2(524, 18)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kicker.text = "ОПЕРАЦИЯ ЗАВЕРШЕНА · ОСНОВНЫЕ ЗАДАЧИ ВЫПОЛНЕНЫ" if won else "СИГНАЛ ПОТЕРЯН · ОПЕРАЦИЯ ПРОВАЛЕНА"
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", Color("#ffd84d") if won else Color("#ff8a7a"))
	banner.add_child(kicker)

	var title := Label.new()
	title.position = Vector2(18, 36)
	title.size = Vector2(524, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = "ПОБЕДА!" if won else "ПОРАЖЕНИЕ"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.92))
	title.add_theme_color_override("font_color", Color("#fff4c2") if won else Color("#ff7366"))
	banner.add_child(title)

	var sub := Label.new()
	sub.position = Vector2(18, 92)
	sub.size = Vector2(524, 34)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var summary := build_mission_summary(won)
	var m_code := str(summary.get("code", ""))
	var m_title := str(summary.get("title", ""))
	if not m_code.is_empty():
		var stars := int(summary.get("stars", 0))
		sub.text = (TranslationServer.translate("%s · %s  ·  Рейтинг: %d/3") % [m_code, m_title, stars]) if won else (TranslationServer.translate("%s · %s  ·  Перегруппировка...") % [m_code, m_title])
	else:
		sub.text = "Сопротивление района подавлено · Формируем сводку..." if won else "Силы потеряны · Формируем сводку..."
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("#d8efe4") if won else Color("#f0c6c2"))
	banner.add_child(sub)

	banner.modulate.a = 0.0
	banner.scale = Vector2(0.86, 0.86)
	$SurveyUI.add_child(banner)
	match_end_banner = banner
	var tw := banner.create_tween()
	tw.set_parallel(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _trigger_match_end(won: bool) -> void:
	if match_over or match_ending:
		return
	match_ending = true
	match_end_won = won
	match_end_delay = MATCH_END_DELAY_S
	if won and objectives_rows.has("primary_goal"):
		objectives_done["primary_goal"] = true
		_refresh_objectives()
	_show_match_end_banner(won)
	radio_duck_changed.emit(true)
	match_ending_started.emit(won)
	if match_ending_started.get_connections().is_empty() and is_instance_valid(sound):
		sound.play("victory" if won else "defeat", -1.5 if won else -2.0, 1.0, 0.5)
	if is_instance_valid(hud):
		hud.add_feed("ПОБЕДА! Основные задачи выполнены!" if won else "ПОРАЖЕНИЕ · Операция провалена", Color("#ffd84d") if won else Color("#ff6e5e"), "uber" if won else "alert")
	if is_instance_valid(panel):
		panel.show_message("ПОБЕДА! Миссия выполнена!" if won else "Поражение. Формируем сводку...")
	if is_instance_valid(status):
		status.text = "Победа! Завершаем операцию..." if won else "Поражение. Формируем сводку..."

func _build_boss_hud() -> void:
	if is_instance_valid(boss_hud_panel):
		return
	boss_hud_panel = Panel.new()
	boss_hud_panel.name = "BossHudPanel"
	boss_hud_panel.anchor_left = 0.5
	boss_hud_panel.anchor_right = 0.5
	boss_hud_panel.offset_left = -254.0
	boss_hud_panel.offset_right = 254.0
	boss_hud_panel.offset_top = 14.0
	boss_hud_panel.offset_bottom = 72.0
	boss_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud_style = StyleBoxFlat.new()
	boss_hud_style.bg_color = Color(0.055, 0.068, 0.11, 0.92)
	boss_hud_style.set_corner_radius_all(5)
	boss_hud_style.set_border_width_all(2)
	boss_hud_style.border_color = Color("#ff3558")
	boss_hud_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	boss_hud_style.shadow_size = 6
	boss_hud_panel.add_theme_stylebox_override("panel", boss_hud_style)

	boss_hud_icon = TextureRect.new()
	boss_hud_icon.name = "BossHudIcon"
	boss_hud_icon.position = Vector2(8, 7)
	boss_hud_icon.size = Vector2(44, 44)
	boss_hud_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boss_hud_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	boss_hud_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/textures/ui_rkn_boss_anim.png"):
		var boss_sheet := load("res://assets/textures/ui_rkn_boss_anim.png") as Texture2D
		if boss_sheet != null:
			boss_hud_atlas = AtlasTexture.new()
			boss_hud_atlas.atlas = boss_sheet
			boss_hud_atlas.region = Rect2(0, 0, 64, 64)
			boss_hud_icon.texture = boss_hud_atlas
	boss_hud_panel.add_child(boss_hud_icon)

	boss_title_label = Label.new()
	boss_title_label.position = Vector2(58, 6)
	boss_title_label.size = Vector2(436, 18)
	boss_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_title_label.text = "РОСКОМНАДЗОР-ТЯН · ФИНАЛЬНЫЙ БОСС"
	boss_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_title_label.add_theme_font_size_override("font_size", 12)
	boss_title_label.add_theme_color_override("font_color", Color("#ff8ca6"))
	boss_hud_panel.add_child(boss_title_label)

	var track := ColorRect.new()
	track.position = Vector2(58, 28)
	track.size = Vector2(436, 18)
	track.color = Color("#131a26")
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud_panel.add_child(track)

	boss_hp_fill = ColorRect.new()
	boss_hp_fill.position = Vector2(58, 28)
	boss_hp_fill.size = Vector2(436, 18)
	boss_hp_fill.color = Color("#ff3558")
	boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud_panel.add_child(boss_hp_fill)

	boss_hp_label = Label.new()
	boss_hp_label.position = Vector2(58, 28)
	boss_hp_label.size = Vector2(436, 18)
	boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_hp_label.text = "6500 / 6500"
	boss_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hp_label.add_theme_font_size_override("font_size", 11)
	boss_hp_label.add_theme_color_override("font_color", Color("#ffffff"))
	boss_hud_panel.add_child(boss_hp_label)

	boss_hud_panel.hide()
	$SurveyUI.add_child(boss_hud_panel)
	_build_touch_bar()
	if DisplayServer.is_touchscreen_available():
		_enable_touch_mode()

func _sync_campaign_radio_top() -> void:
	if not is_instance_valid(campaign_radio):
		return
	var top_y := 16.0
	if is_instance_valid(mission_timer_box) and mission_timer_box.visible:
		top_y = maxf(top_y, 64.0)
	if is_instance_valid(boss_hud_panel) and boss_hud_panel.visible:
		top_y = maxf(top_y, 82.0)
	campaign_radio.top_offset = top_y
	campaign_radio._layout_card()

func _enable_touch_mode() -> void:
	touch_mode = true
	if is_instance_valid(touch_bar):
		touch_bar.show()
	var obj_p := $SurveyUI.get_node_or_null("ObjectivesPanel") as Control
	if is_instance_valid(obj_p):
		obj_p.scale = Vector2(0.86, 0.86)
	# Mobile WebGL2 60fps boost: disable heavy post-FX god rays & refresh adaptive shadow range
	if god_rays_mat != null:
		god_rays_mat.set_shader_parameter("ray_intensity", 0.0)
	if is_instance_valid(god_rays_rect):
		god_rays_rect.visible = false
	_update_shadow_frustum(true)
	_refresh_touch_bar()

func _toggle_master_mute() -> void:
	var muted := not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, muted)
	if is_instance_valid(panel):
		panel.set_muted(muted or (is_instance_valid(sound) and sound.muted))
	if is_instance_valid(touch_mute_btn):
		touch_mute_btn.text = "ТИХО" if muted else "ЗВУК"
		touch_mute_btn.modulate = Color("#ff8a65") if muted else Color.WHITE
	_set_status("Звук выключен (M — вернуть)" if muted else "Звук включён", Color("#a8b8b4"))

func _set_touch_box_mode(active: bool) -> void:
	touch_box_mode = active
	if is_instance_valid(touch_box_btn):
		touch_box_btn.modulate = Color("#58ffe6") if active else Color.WHITE
	if active:
		_set_status("Режим рамки · проведите пальцем по отряду", Color("#58ffe6"))

func _refresh_touch_bar() -> void:
	if is_instance_valid(touch_ability_btn) and is_instance_valid(combat):
		touch_ability_btn.visible = combat.ability_unlocked
		var f_loc: int = economy.faction_for(local_team)
		var base_t := "ЭМИ" if f_loc == 0 else ("451" if f_loc == 2 else "УДАР")
		var cd_val := float(combat.ability_cd[local_team]) if (local_team >= 0 and local_team < combat.ability_cd.size()) else 0.0
		if cd_val <= 0.1:
			touch_ability_btn.text = base_t + "!"
			touch_ability_btn.modulate = Color("#58ffe6") if f_loc == 0 else (Color("#ff4588") if f_loc == 2 else Color("#ffbe42"))
		else:
			touch_ability_btn.text = TranslationServer.translate("%s %dс") % [base_t, ceili(cd_val)]
			touch_ability_btn.modulate = Color(0.68, 0.74, 0.78, 0.85)

func _build_touch_bar() -> void:
	if is_instance_valid(touch_bar):
		return
	touch_bar = Panel.new()
	touch_bar.name = "TouchActionBar"
	touch_bar.anchor_left = 0.0
	touch_bar.anchor_right = 0.0
	touch_bar.anchor_top = 1.0
	touch_bar.anchor_bottom = 1.0
	touch_bar.offset_left = 12.0
	touch_bar.offset_right = 610.0
	touch_bar.offset_top = -90.0
	touch_bar.offset_bottom = -42.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.08, 0.11, 0.88)
	st.set_corner_radius_all(6)
	st.set_border_width_all(1)
	st.border_color = Color(0.45, 0.85, 0.78, 0.45)
	touch_bar.add_theme_stylebox_override("panel", st)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 4.0
	hbox.offset_right = -4.0
	hbox.offset_top = 4.0
	hbox.offset_bottom = -4.0
	hbox.add_theme_constant_override("separation", 4)
	touch_bar.add_child(hbox)

	var specs: Array = [
		["РАМКА", func() -> void: _set_touch_box_mode(not touch_box_mode)],
		["АРМИЯ", func() -> void: _handle_army_hotkey(KEY_F1)],
		["АТАКА", _touch_attack_move],
		["СТОП", _touch_stop],
		["ЭМИ", _begin_ability],
		["СТРОЙКА", func() -> void: if is_instance_valid(panel): panel.visible = not panel.visible],
		["ЗВУК", _toggle_master_mute],
		["ДОМОЙ", go_home],
		["МЕНЮ", func() -> void: _set_paused(not match_paused)]
	]
	for sp: Array in specs:
		var b := Button.new()
		b.text = str(sp[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(sp[1])
		hbox.add_child(b)
		if str(sp[0]) == "РАМКА":
			touch_box_btn = b
		elif str(sp[0]) == "ЭМИ":
			touch_ability_btn = b
		elif str(sp[0]) == "ЗВУК":
			touch_mute_btn = b

	touch_bar.hide()
	$SurveyUI.add_child(touch_bar)

func _touch_attack_move() -> void:
	if not selected.is_empty():
		command_mode = "attack_move"
		_set_status("Атака-движение · тапните по цели на карте", Color("#ff9852"), true)

func _touch_stop() -> void:
	if not selected.is_empty():
		_cmd_stop(selected)
		_set_status("Отряд остановлен")

func _cancel_touch_circle() -> void:
	_touch_circle_active = false
	_touch_circle_radius = 0.0
	_touch_hold_time = 0.0
	if is_instance_valid(tactics):
		tactics.circle_selecting = false
		tactics.circle_radius = 0.0
		tactics.circle_count = 0
		tactics.queue_redraw()

func _finish_touch_circle() -> void:
	_touch_circle_active = false
	_touch_circle_radius = 0.0
	_touch_hold_time = 0.0
	if is_instance_valid(tactics):
		tactics.circle_selecting = false
		tactics.circle_radius = 0.0
		tactics.circle_count = 0
		tactics.queue_redraw()
	_selection_changed()

func _select_circle(center: Vector2, radius: float) -> bool:
	var added := false
	var r2 := radius * radius
	var panel_rect := panel.get_global_rect() if is_instance_valid(panel) else Rect2()
	for u: Dictionary in combat.units.values():
		if not _is_controllable_unit(u):
			continue
		var uid := int(u.id)
		if selected.has(uid):
			continue
		var wp: Vector3 = Vector3(u.pos) + Vector3.UP * 0.65
		if rig.camera.is_position_behind(wp):
			continue
		var scr := rig.camera.unproject_position(wp)
		if scr.distance_squared_to(center) <= r2 and not panel_rect.has_point(scr):
			selected.append(uid)
			added = true
	return added

func _update_touch_circle(delta: float) -> void:
	var can_hold := _touch_primary_id >= 0 and _touch_points.size() == 1 and not _touch_panning and not touch_box_mode and tool.is_empty() and command_mode.is_empty() and not match_paused and not hack_modal_open
	if not can_hold:
		if _touch_circle_active:
			_cancel_touch_circle()
		return
	_touch_hold_time += delta
	if _touch_hold_time < TOUCH_HOLD_DELAY:
		return
	var vp := get_viewport().get_visible_rect().size
	var max_r := maxf(140.0, minf(vp.x, vp.y) * 0.48)
	if not _touch_circle_active:
		_touch_circle_active = true
		_touch_circle_center = _touch_last_pos
		_touch_circle_radius = TOUCH_CIRCLE_START_R
		reset_route()
		selected.clear()
		if is_instance_valid(sound):
			sound.play("click", -10.0)
	_touch_circle_radius = minf(_touch_circle_radius + TOUCH_CIRCLE_GROW_SPEED * delta, max_r)
	if _select_circle(_touch_circle_center, _touch_circle_radius):
		pick_type = "unit"
		pick_id = selected[0]
		if is_instance_valid(sound):
			sound.play("click", -11.0, 1.12, 0.09)
		status.text = TranslationServer.translate("Выделение областью: %d юн.") % selected.size()
	if is_instance_valid(tactics):
		tactics.circle_selecting = true
		tactics.circle_center = _touch_circle_center
		tactics.circle_radius = _touch_circle_radius
		tactics.circle_count = selected.size()
		tactics.queue_redraw()

func _select_same_kind_on_screen(unit_kind: String) -> void:
	reset_route()
	selected.clear()
	var rect := get_viewport().get_visible_rect()
	var panel_rect := panel.get_global_rect() if is_instance_valid(panel) else Rect2()
	for u: Dictionary in combat.units.values():
		if _is_controllable_unit(u) and str(u.kind) == unit_kind:
			var center: Vector3 = Vector3(u.pos) + Vector3.UP * 0.65
			if not rig.camera.is_position_behind(center):
				var scr := rig.camera.unproject_position(center)
				if rect.has_point(scr) and not panel_rect.has_point(scr) and not selected.has(int(u.id)):
					selected.append(int(u.id))
	if is_instance_valid(sound):
		sound.play("click", -7.0, 1.15)
	_selection_changed()
	if not selected.is_empty():
		var title := str(combat.DATA.get(unit_kind, {}).get("title", unit_kind))
		status.text = TranslationServer.translate("Выбраны все «%s» на экране (%d)") % [title, selected.size()]

func _find_friendly_unit_at_screen(pos: Vector2, tolerance_px: float = 38.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d := tolerance_px
	for u: Dictionary in combat.units.values():
		if not _is_controllable_unit(u):
			continue
		var wp := Vector3(u.pos) + Vector3.UP * 0.65
		if rig.camera.is_position_behind(wp):
			continue
		var d := rig.camera.unproject_position(wp).distance_to(pos)
		if d <= best_d:
			best_d = d
			best = u
	return best

func _smart_touch_tap(pos: Vector2) -> void:
	if not command_mode.is_empty():
		_queue_ray("order", pos)
		return
	if not tool.is_empty():
		_queue_ray("place", pos)
		return
	var tapped_u := _find_friendly_unit_at_screen(pos, 38.0)
	if not tapped_u.is_empty():
		var uid := int(tapped_u.id)
		var ukind := str(tapped_u.kind)
		var now := Time.get_ticks_msec()
		var is_dbl := (now - _last_touch_unit_ms) < 420 and (_last_touch_unit_id == uid or _last_touch_unit_kind == ukind)
		_last_touch_unit_id = uid
		_last_touch_unit_kind = ukind
		_last_touch_unit_ms = now
		if is_dbl:
			_select_same_kind_on_screen(ukind)
			return
		reset_route()
		selected.clear()
		selected.append(uid)
		if is_instance_valid(sound):
			sound.play("click", -8.0)
		_selection_changed()
		return
	if not selected.is_empty():
		# 1-tap orders the selected squad to move/attack/capture!
		_queue_ray("order", pos, false)
		return
	_queue_ray("inspect", pos, false)

func _update_boss_hud(hp: float, max_hp: float) -> void:
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	if m6_boss_phase == 1 and f7_boss_phase != 1:
		if is_instance_valid(boss_hp_fill):
			boss_hp_fill.size.x = 436.0 * ratio
			boss_hp_fill.color = Color("#ff6e42") if m6_overdrive else Color("#52e88a")
		if is_instance_valid(boss_hp_label):
			boss_hp_label.text = "%d / %d" % [maxi(0, roundi(hp)), roundi(max_hp)]
		if boss_hud_style != null:
			boss_hud_style.border_color = Color("#ff5a36") if m6_overdrive else Color("#6cff5e")
		return
	if is_instance_valid(boss_hp_fill):
		boss_hp_fill.size.x = 436.0 * ratio
		var pulse: float = audio_arena.current_energy.x if is_instance_valid(audio_arena) else 0.0
		boss_hp_fill.color = Color("#ff3558").lerp(Color("#34f5d8"), clampf(pulse * 0.45, 0.0, 0.55))
	if is_instance_valid(boss_hp_label):
		boss_hp_label.text = "%d / %d" % [maxi(0, roundi(hp)), roundi(max_hp)]
	if boss_hud_style != null and is_instance_valid(audio_arena):
		var e: Vector4 = audio_arena.current_energy
		boss_hud_style.border_color = Color("#ff3558").lerp(Color("#34f5d8"), clampf(e.w * 0.65 + e.z * 0.35, 0.0, 1.0))

func _add_m6_boss_objective_row() -> void:
	if objectives_rows.has("m6_boss"):
		return
	var box := $SurveyUI.get_node_or_null("ObjectivesPanel") as Panel
	if not is_instance_valid(box):
		return
	var idx := objectives_rows.size()
	box.size.y = maxf(box.size.y, 40.0 + float(idx + 1) * 21.0)
	objectives_bottom_y = 24.0 + box.size.y + 8.0
	var y := 30.0 + float(idx) * 21.0
	objectives_done["m6_boss"] = false
	var chk := Control.new()
	chk.position = Vector2(12.0, y + 2.0)
	chk.size = Vector2(14, 14)
	chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chk.draw.connect(_draw_objective_check.bind(chk, "m6_boss"))
	box.add_child(chk)
	var lbl := Label.new()
	lbl.position = Vector2(32.0, y)
	lbl.size = Vector2(308.0, 18.0)
	lbl.clip_text = true
	lbl.text = "Осн.: Уничтожить мех ГЕНДО-БТИ-01"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("#ffe68a"))
	box.add_child(lbl)
	objectives_rows["m6_boss"] = {"check": chk, "label": lbl, "primary": true}
	if is_instance_valid(hud):
		hud.set_feed_top(objectives_bottom_y)
	_refresh_objectives()

func _start_m6_boss_phase() -> void:
	if m6_boss_phase != 0:
		return
	var spawn_cell: Vector2i = combat._nearest_free_cell(Vector2i(39, 39))
	var boss_u: Dictionary = combat._spawn("gendo_mech", 1, spawn_cell)
	if boss_u.is_empty():
		m6_boss_phase = 2
		return
	var boss_hp := 2000.0 if difficulty <= 0 else (3200.0 if difficulty >= 2 else 2600.0)
	boss_u.hp = boss_hp
	boss_u.max_hp = boss_hp
	m6_boss_phase = 1
	m6_boss_id = int(boss_u.id)
	m6_overdrive = false
	boss_u.order = "guard"
	var boss_pos := Vector3(boss_u.pos)
	fog.add_reveal(boss_pos, 12, 8.0)
	fog.refresh()
	rig.glide_to(boss_pos)
	rig.shake(0.95, boss_pos)
	troops.sync(selected)
	troops.effects.burst(boss_pos, true)
	troops.effects.spawn_emp_sparks(boss_pos + Vector3.UP * 1.8)
	if is_instance_valid(sound):
		sound.play("uber_deploy", 0.0, 0.78)
		sound.play("thunder", -4.0, 0.90)
		sound.play("rkn_siren", -1.0, 1.05, 0.35)
	if is_instance_valid(boss_hud_icon) and ResourceLoader.exists("res://assets/campaign/portraits/gennady_robot.jpg"):
		boss_hud_icon.texture = load("res://assets/campaign/portraits/gennady_robot.jpg") as Texture2D
	if is_instance_valid(boss_title_label):
		boss_title_label.text = "ГЕНДО-БТИ-01 · МЕХ «БТИ-ЕВА-01»"
		boss_title_label.add_theme_color_override("font_color", Color("#a8f26b"))
	_update_boss_hud(boss_hp, boss_hp)
	if is_instance_valid(boss_hud_panel):
		boss_hud_panel.show()
	_sync_campaign_radio_top()
	_add_m6_boss_objective_row()
	if is_instance_valid(hud):
		hud.add_feed("ТРЕВОГА АРХИВА: ГЕНДО-БТИ-01 в боевом мехе «БТИ-ЕВА-01»!", Color("#a8f26b"), "uber")
		hud.show_toast("БОСС M6: МЕХ «БТИ-ЕВА-01» (ГЕНДО)!", Color("#a8f26b"))
	panel.show_message("Гермозал вскрыт — рубильник ГОСТ-74 охраняет ГЕНДО-БТИ-01 в мехе «БТИ-ЕВА-01»!")
	if is_instance_valid(campaign_radio):
		campaign_radio.enqueue("gennady", "Шлюз пробит? Очень кстати: добро пожаловать на испытания меха «БТИ-ЕВА-01», Игорь! Комплементация ЖКХ по ГОСТ-74 начинается!", 6.6, "mosadmin", {"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg"})
		campaign_radio.enqueue("dimon", "Вот это махина с очками! Все стволы и Осадный ЖЭК на робота — разнесём предателя вместе с бронёй!", 5.8, "alarm")

func _trigger_m6_overdrive(bu: Dictionary) -> void:
	if m6_overdrive:
		return
	m6_overdrive = true
	var bpos := Vector3(bu.pos)
	if is_instance_valid(boss_title_label):
		boss_title_label.text = "ГЕНДО-БТИ-01 · РЕЖИМ БЕРСЕРК-ГОСТ!"
		boss_title_label.add_theme_color_override("font_color", Color("#ff9852"))
	if boss_hud_style != null:
		boss_hud_style.border_color = Color("#ff5a36")
	rig.shake(1.0, bpos)
	troops.effects.burst(bpos, true)
	troops.effects.spawn_emp_sparks(bpos + Vector3.UP * 1.9)
	if is_instance_valid(sound):
		sound.play("rkn_siren", 0.0, 1.12, 0.35)
		sound.play("ban_hammer", -2.0, 0.95, 0.25)
	if is_instance_valid(hud):
		hud.add_feed("БТИ-ЕВА-01 в ярости! Лимиты ГОСТ-74 сняты!", Color("#ff9852"), "uber")
	if is_instance_valid(campaign_radio):
		campaign_radio.enqueue("gennady", "СИНХРОНИЗАЦИЯ 400%! СНИМАЮ ЛИМИТЫ БТИ — УНИЧТОЖИТЬ ОРДЕН!", 5.2, "mosadmin", {"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg"})

func _add_boss_objective_row() -> void:
	if objectives_rows.has("boss"):
		return
	var box := $SurveyUI.get_node_or_null("ObjectivesPanel") as Panel
	if not is_instance_valid(box):
		return
	if objectives_rows.has("primary_goal"):
		objectives_done["primary_goal"] = true
	var idx := objectives_rows.size()
	box.size.y = maxf(box.size.y, 40.0 + float(idx + 1) * 21.0)
	objectives_bottom_y = 24.0 + box.size.y + 8.0
	var y := 30.0 + float(idx) * 21.0
	objectives_done["boss"] = false
	var chk := Control.new()
	chk.position = Vector2(12.0, y + 2.0)
	chk.size = Vector2(14, 14)
	chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chk.draw.connect(_draw_objective_check.bind(chk, "boss"))
	box.add_child(chk)
	var lbl := Label.new()
	lbl.position = Vector2(32.0, y)
	lbl.size = Vector2(308.0, 18.0)
	lbl.clip_text = true
	lbl.text = "Осн.: Одолеть гигантскую Роскомнадзор-тян"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("#ffe68a"))
	box.add_child(lbl)
	objectives_rows["boss"] = {"check": chk, "label": lbl, "primary": true}
	if is_instance_valid(hud):
		hud.set_feed_top(objectives_bottom_y)
	_refresh_objectives()

func _start_f7_boss_phase() -> void:
	if f7_boss_phase != 0:
		return
	var origin_p := grid.cell_center(Vector2i(24, 7)) if str(grid.map_id) == "kremlin_finale" else _last_enemy_bldg_pos
	if origin_p == Vector3.ZERO and (grid.landmark_plots as Dictionary).has("ai_citadel"):
		var plot: Rect2i = grid.landmark_plots["ai_citadel"]
		origin_p = (grid.cell_center(plot.position) + grid.cell_center(plot.end - Vector2i.ONE)) * 0.5
	if origin_p == Vector3.ZERO:
		origin_p = grid.cell_center(Vector2i(24, 7))
	var spawn_cell: Vector2i = combat._nearest_free_cell(grid.world_to_cell(origin_p))
	var boss_u: Dictionary = combat._spawn("rkn_boss", 1 - local_team, spawn_cell)
	if boss_u.is_empty():
		_trigger_match_end(true)
		return
	var boss_hp := 5000.0 if difficulty <= 0 else (7600.0 if difficulty >= 2 else 6500.0)
	boss_u.hp = boss_hp
	boss_u.max_hp = boss_hp
	f7_boss_phase = 1
	f7_boss_id = int(boss_u.id)
	boss_u.order = "assault"
	var boss_pos := Vector3(boss_u.pos)
	fog.add_reveal(boss_pos, 12, 8.0)
	fog.refresh()
	rig.glide_to(boss_pos)
	rig.shake(1.0)
	troops.sync(selected)
	troops.effects.burst(boss_pos, true)
	troops.effects.spawn_emp_sparks(boss_pos + Vector3.UP * 2.0)
	if is_instance_valid(sound):
		sound.play("uber_deploy", 0.0, 0.72)
		sound.play("thunder", -4.0, 0.85)
		sound.play("rkn_siren", 0.0, 1.0, 0.4)
		sound.play("ban_hammer", -1.5, 0.92, 0.2)
	if is_instance_valid(boss_hud_icon) and boss_hud_atlas != null:
		boss_hud_icon.texture = boss_hud_atlas
	if is_instance_valid(boss_title_label):
		boss_title_label.text = "РОСКОМНАДЗОР-ТЯН · ФИНАЛЬНЫЙ БОСС"
		boss_title_label.add_theme_color_override("font_color", Color("#ff8ca6"))
	if boss_hud_style != null:
		boss_hud_style.border_color = Color("#ff3558")
	_update_boss_hud(float(boss_u.hp), float(boss_u.max_hp))
	if is_instance_valid(boss_hud_panel):
		boss_hud_panel.show()
	_sync_campaign_radio_top()
	_add_boss_objective_row()
	if is_instance_valid(hud):
		hud.add_feed("ФАЗА 2: Появилась гигантская Роскомнадзор-тян!", Color("#ff6884"), "uber")
		hud.show_toast("ФИНАЛЬНЫЙ БОСС: Роскомнадзор-тян!", Color("#ff6884"))
	panel.show_message("База уничтожена — на арену выходит гигантская Роскомнадзор-тян!")
	if is_instance_valid(campaign_radio):
		campaign_radio.enqueue("mosadmin", "Снос парковок не освобождает от квитанции! Активирую протокол: ГИГА-БЛОКИРОВКА! Прошу не расходиться.", 6.8, "mosadmin")
		var ally_spk := "igor" if faction == 0 else "max"
		var ally_line := "Вот это махина! Все стволы на центр площади — прикрываем союзников!" if faction == 0 else "Главная цель на площади! Все стволы в центр — жмём вместе с Орденом!"
		campaign_radio.enqueue(ally_spk, ally_line, 5.8, "alarm")
	# Redirect all autonomous allied combat units immediately onto the boss
	var rally_allies: Array[int] = []
	for uid in combat.units:
		var au: Dictionary = combat.units[uid]
		if int(au.team) == local_team and bool(au.get("ally", false)) and str(au.kind) != "engineer" and not selected.has(int(uid)):
			rally_allies.append(int(uid))
	if not rally_allies.is_empty():
		combat.command_target(rally_allies, "unit", f7_boss_id, local_team)
	if is_instance_valid(audio_arena):
		audio_arena.set_boss_phase(true)
	boss_phase_started.emit()

func _trigger_f7_overdrive(bu: Dictionary) -> void:
	if f7_overdrive:
		return
	f7_overdrive = true
	var bpos := Vector3(bu.pos)
	if is_instance_valid(audio_arena):
		audio_arena.set_overdrive(true)
	if is_instance_valid(boss_title_label):
		boss_title_label.text = "РОСКОМНАДЗОР-ТЯН · ОВЕРДРАЙВ 451!"
		boss_title_label.add_theme_color_override("font_color", Color("#ff52a8"))
	rig.shake(1.1)
	troops.effects.burst(bpos, true)
	troops.effects.spawn_emp_sparks(bpos + Vector3.UP * 2.5)
	if is_instance_valid(sound):
		sound.play("thunder", -2.0, 0.72)
		sound.play("uber_deploy", -2.0, 0.85)
		sound.play("rkn_siren", 0.5, 1.12, 0.4)
		sound.play("orbital_emp", -1.0, 0.96, 0.2)
	# Allied Final Reserve Drop: Syndicate EVA-015 + Order Mammoth-ZHEK + instant EMP!
	var drop_anchor := Vector2i(23, 33) if str(grid.map_id) == "kremlin_finale" else Vector2i(13, 24)
	if str(grid.map_id) != "kremlin_finale":
		for b: Dictionary in economy.buildings.values():
			if int(b.team) == local_team and str(b.kind) == "yard":
				drop_anchor = Vector2i(b.rect.end) + Vector2i(1, 1)
				break
	var reserve_ids: Array[int] = []
	for uk: String in ["eva_mech", "mammoth_zhek"]:
		var sc: Vector2i = combat._nearest_free_cell(drop_anchor)
		if grid.is_walkable(sc):
			var au: Dictionary = combat._spawn(uk, local_team, sc)
			if not au.is_empty():
				reserve_ids.append(int(au.id))
				troops.effects.spawn_emp_sparks(Vector3(au.pos) + Vector3.UP * 1.2)
		drop_anchor += Vector2i(2, 0)
	if not reserve_ids.is_empty():
		combat.command_attack_move(reserve_ids, combat._nearest_free_cell(grid.world_to_cell(bpos)), false, local_team)
	if local_team >= 0 and local_team < combat.ability_cd.size():
		combat.ability_cd[local_team] = 0.0
	troops.sync(selected)
	var q_name := "EMP (Q)" if faction == 0 else "Артудар (Q)"
	if is_instance_valid(hud):
		hud.add_feed(TranslationServer.translate("ОВЕРДРАЙВ БОССА (50%%)! Союзный резерв ЕВА-015 + Мамонт-ЖЭК и %s готовы!") % q_name, Color("#ff52a8"), "uber")
		hud.show_toast("ОВЕРДРАЙВ 451! СОЮЗНЫЙ РЕЗЕРВ ПРИБЫЛ!", Color("#ff52a8"))
	panel.show_message(TranslationServer.translate("Босс в овердрайве! Прибыли ЕВА-015 и Мамонт-ЖЭК, %s перезаряжен!") % q_name)
	if is_instance_valid(campaign_radio):
		campaign_radio.enqueue("mosadmin", "Износ корпуса критический. Включаю вечный капремонт! Дыхание на Красной площади временно приостановлено.", 6.0, "mosadmin")
		campaign_radio.enqueue("rila", "Хватит с меня её регламентов! Сбрасываю последний резерв — жмите до конца, ребята!", 6.2, "normal")


func _find_ally_footprint(anchor: Vector2i, sz: Vector2i) -> Vector2i:
	for r in range(0, 10):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dz) != r:
					continue
				var c := anchor + Vector2i(dx, dz)
				var rect := Rect2i(c, sz)
				if not grid.is_inside(c) or not grid.is_inside(rect.end - Vector2i.ONE):
					continue
				var ok := true
				for y in range(rect.position.y, rect.end.y):
					for x in range(rect.position.x, rect.end.x):
						if not grid.is_walkable(Vector2i(x, y)):
							ok = false
							break
					if not ok:
						break
				if ok:
					return c
	return Vector2i(-1, -1)


func _setup_f7_ally_wing() -> void:
	f7_ally_building_ids.clear()
	f7_ally_spawn_cd = 52.0
	f7_ally_think_cd = 3.5
	f7_ally_push_announced = false
	var ally_f: int = 1 - faction
	# Opposite southern corner base: Order (ally_f == 1) at Bottom-Left (7, 40), Syndicate (ally_f == 0) at Bottom-Right (38, 40)
	var base_anchor: Vector2i = Vector2i(7, 40) if ally_f == 1 else Vector2i(38, 40)
	f7_ally_anchor = base_anchor + Vector2i(1, -3)
	var plans := [
		["yard", base_anchor],
		["generator", base_anchor + Vector2i(-2, 3)],
		["factory", base_anchor + Vector2i(4, 1)],
		["barracks", base_anchor + Vector2i(-2, 0)],
		["turret", base_anchor + Vector2i(0, -2)],
		["turret", base_anchor + Vector2i(3, -2)]
	] if ally_f == 1 else [
		["yard", base_anchor],
		["generator", base_anchor + Vector2i(3, 3)],
		["factory", base_anchor + Vector2i(-4, 1)],
		["barracks", base_anchor + Vector2i(3, 0)],
		["turret", base_anchor + Vector2i(-1, -2)],
		["turret", base_anchor + Vector2i(2, -2)]
	]
	for item: Array in plans:
		var kind := str(item[0])
		var sz: Vector2i = BaseEconomy.DATA[kind].size
		var c := _find_ally_footprint(Vector2i(item[1]), sz)
		if c.x < 0:
			continue
		var rect := Rect2i(c, sz)
		var bid: int = economy._next_id
		if grid.reserve_footprint(rect, bid):
			economy._make_building(kind, rect, 1.0, true, local_team)
			var b: Dictionary = economy.buildings.get(bid, {})
			if not b.is_empty():
				b["faction"] = ally_f
				b["ally"] = true
				f7_ally_building_ids.append(bid)
				if kind == "factory":
					f7_ally_anchor = c + Vector2i(1, -2)
	economy._refresh_power()
	var squad := ["craft", "craft", "apc", "barista", "barista", "engineer"] if ally_f == 1 else ["neuro", "neuro", "buggy", "drone", "streamer", "scout"]
	for i in squad.size():
		var sc: Vector2i = combat._nearest_free_cell(f7_ally_anchor + Vector2i((i % 3) * 2 - 2, -(i / 3) * 2))
		if grid.is_walkable(sc):
			var au: Dictionary = combat._spawn(str(squad[i]), local_team, sc)
			if not au.is_empty():
				au["ally"] = true


func _step_f7_ally_wing(delta: float) -> void:
	var ally_f: int = 1 - faction
	# Check surviving allied production buildings
	var spawn_origin := f7_ally_anchor
	var outpost_alive := false
	for bid in f7_ally_building_ids:
		if economy.buildings.has(bid):
			var ab: Dictionary = economy.buildings[bid]
			if str(ab.kind) in ["factory", "barracks"] and int(ab.team) == local_team:
				outpost_alive = true
				spawn_origin = Vector2i(ab.rect.end) + Vector2i(1, 0)
				break
	# Gather live allied units
	var ally_ids: Array[int] = []
	for uid in combat.units:
		var u: Dictionary = combat.units[uid]
		if int(u.team) == local_team and bool(u.get("ally", false)):
			ally_ids.append(int(uid))
	# Periodic reinforcements while allied outpost stands
	if outpost_alive:
		f7_ally_spawn_cd -= delta
		if f7_ally_spawn_cd <= 0.0:
			f7_ally_spawn_cd = 26.0
			if ally_ids.size() < 10:
				var pair := ["craft", "apc", "barista"] if ally_f == 1 else ["neuro", "buggy", "drone"]
				var spawned := 0
				for pk: String in pair:
					if ally_ids.size() + spawned >= 10:
						break
					var sc: Vector2i = combat._nearest_free_cell(spawn_origin + Vector2i((spawned % 2) * 2, -(spawned / 2) * 2))
					if grid.is_walkable(sc):
						var nu: Dictionary = combat._spawn(pk, local_team, sc)
						if not nu.is_empty():
							nu["ally"] = true
							ally_ids.append(int(nu.id))
							spawned += 1
				if spawned > 0 and is_instance_valid(hud):
					var who := "Орден" if ally_f == 1 else "Синдикат"
					hud.add_feed(TranslationServer.translate("Союзник (%s) вывел ударную группу на фланг!") % who, Color("#4ef2a1"), "info")
	# Autonomous Allied Wing tactics (allies act actively and independently, never player-controlled)
	f7_ally_think_cd -= delta
	if f7_ally_think_cd > 0.0 or ally_ids.is_empty():
		return
	f7_ally_think_cd = 2.5
	var active_combat_allies: Array[int] = []
	for aid in ally_ids:
		var au: Dictionary = combat.units[aid]
		if str(au.kind) == "engineer":
			if str(au.order) == "guard" and str(au.job) == "idle":
				var rep_t := ""
				var rep_id := -1
				for b: Dictionary in economy.buildings.values():
					if int(b.team) == local_team and float(b.hp) < float(b.max_hp) * 0.90:
						rep_t = "building"
						rep_id = int(b.id)
						break
				if rep_id < 0:
					for fv: Dictionary in combat.units.values():
						if int(fv.team) == local_team and int(fv.id) != aid and str(combat.DATA[fv.kind].facility) == "factory" and float(fv.hp) < float(fv.max_hp) * 0.85:
							rep_t = "unit"
							rep_id = int(fv.id)
							break
				if rep_id >= 0:
					combat.command_target([aid], rep_t, rep_id, local_team)
			continue
		# Rally idle/guarding allies, OR all non-fighting allies in Phase 2 to focus the boss
		var is_idle: bool = (str(au.order) == "guard" and str(au.job) == "idle") or (str(au.job) == "idle")
		if is_idle or (f7_boss_phase == 1 and str(au.job) != "attack"):
			active_combat_allies.append(aid)
	if active_combat_allies.is_empty():
		return
	var goal_cell := Vector2i(-1, -1)
	# 1. Defend allied base first if RKN units are close
	var home_pos := grid.cell_center(f7_ally_anchor)
	for eu: Dictionary in combat.units.values():
		if int(eu.team) != local_team and Vector3(eu.pos).distance_to(home_pos) < 26.0:
			goal_cell = grid.world_to_cell(Vector3(eu.pos))
			break
	# 1b. Help defend player base if enemy breaks into it
	if goal_cell.x < 0:
		var player_home: Vector3 = grid.cell_center(grid.spawn_cell_for(local_team, faction) if grid.has_method("spawn_cell_for") else DistrictGrid.SPAWN_CELLS[local_team])
		for eu: Dictionary in combat.units.values():
			if int(eu.team) != local_team and Vector3(eu.pos).distance_to(player_home) < 18.0:
				goal_cell = grid.world_to_cell(Vector3(eu.pos))
				break
	# 2. Attack F7 boss directly in Phase 2
	if goal_cell.x < 0 and f7_boss_phase == 1 and combat.units.has(f7_boss_id):
		combat.command_target(active_combat_allies, "unit", f7_boss_id, local_team)
		return
	# 3. Help capture nearest uncaptured Kremlin beacon
	if goal_cell.x < 0:
		var best_d := 1e9
		for mp: Dictionary in economy.metro_points:
			if int(mp.owner) != local_team:
				var d := Vector3(mp.pos).distance_to(home_pos)
				if d < best_d:
					best_d = d
					goal_cell = Vector2i(mp.cell)
	# 4. Otherwise assault nearest RKN turret / wall / Citadel building on ally's flank
	if goal_cell.x < 0:
		var best_eb_d := 1e9
		for eb: Dictionary in economy.buildings.values():
			if int(eb.team) != local_team:
				var ebp: Vector3 = grid.cell_center(Vector2i(eb.rect.position))
				var ed := ebp.distance_to(home_pos)
				if ed < best_eb_d:
					best_eb_d = ed
					goal_cell = Vector2i(eb.rect.position)
	if goal_cell.x >= 0:
		combat.command_attack_move(active_combat_allies, goal_cell, false, local_team)
		if not f7_ally_push_announced and commander.elapsed > 15.0:
			f7_ally_push_announced = true
			if is_instance_valid(campaign_radio):
				var spk := "dimon" if faction == 0 else "serega"
				var txt := "Выдвигаемся на фланг! Вы берите центр, а мы прижмём их у маяка!" if faction == 0 else "Стримеры и багги на фланге! Заходим к маяку, Орден — прикрывайте!"
				campaign_radio.enqueue(spk, txt, 5.2, "normal")

func _finish_match(won: bool) -> void:
	if match_over:
		return
	match_over = true
	queries.clear()
	_end_gesture()
	# Wind and weapon tails must die with the match: processing is disabled on the
	# next line, so no later fade can stop them.
	if is_instance_valid(sound): sound.silence()
	if is_instance_valid(match_end_banner):
		match_end_banner.hide()
	$SurveyUI.hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	match_ended.emit(won)

func _handle_clicks() -> void:
	var clicks := queries.duplicate()
	queries.clear()
	var space := get_world_3d().direct_space_state
	for click: Dictionary in clicks:
		if click.tool != tool:
			continue
		var hit := space.intersect_ray(click.ray)
		if click.action in ["inspect", "order"] and not hit.is_empty() and hit.collider.get_meta("pick_type","") == "building":
			# Building pick boxes include air above low roofs and loading aprons.
			# Give a directly sighted mobile unit priority when clicking on or beside it.
			var ray: PhysicsRayQueryParameters3D = click.ray
			ray.collision_mask = 4
			var mobile_hit := space.intersect_ray(ray)
			if not mobile_hit.is_empty():
				var mobile: CollisionObject3D = mobile_hit.collider
				var aim := rig.camera.unproject_position(mobile.global_position + Vector3.UP*0.65)
				var px_tol := 24.0 if click.action == "order" else 10.0
				if aim.distance_to(click.pixel) <= px_tol:
					hit = mobile_hit
		if hit.is_empty():
			status.text = "За границей района · выберите клетку на карте"
		elif click.action == "place":
			_place(grid.world_to_cell(hit.position))
		elif click.action == "order":
			_issue_order(hit, click.ray, click.extend, click.pixel)
		else:
			_inspect(hit,click.extend)
	refresh_panel()

func _record(kind: String, id: int) -> Dictionary:
	match kind:
		"unit": return combat.units.get(id,{})
		"building": return economy.buildings.get(id,{})
		"harvester": return economy.harvesters.get(id,{})
	return {}

func _inspect(hit: Dictionary, extend: bool) -> void:
	var collider: CollisionObject3D = hit.collider
	if not collider.has_meta("pick_type"):
		if is_instance_valid(ambient_life) and not extend and ambient_life.try_click(hit.position):
			return
		if not extend:
			_clear_selection()
			choose_cell(grid.world_to_cell(hit.position))
		return
	var kind: String = collider.get_meta("pick_type")
	var id: int = collider.get_meta("pick_id")
	var actor := _record(kind,id)
	if actor.is_empty() or not fog.entity_visible(kind,id):
		return
	reset_route()
	if kind == "unit" and _is_controllable_unit(actor):
		var now := Time.get_ticks_msec()
		var double_click := _last_unit_click_id == id and (now - _last_unit_click_ms) < 400
		_last_unit_click_id = id
		_last_unit_click_ms = now
		if double_click:
			if not extend:
				selected.clear()
			var rect := get_viewport().get_visible_rect()
			for u: Dictionary in combat.units.values():
				if _is_controllable_unit(u) and u.kind == actor.kind:
					var center: Vector3 = Vector3(u.pos) + Vector3.UP * 0.65
					if not rig.camera.is_position_behind(center):
						var scr := rig.camera.unproject_position(center)
						if rect.has_point(scr) and not panel.get_global_rect().has_point(scr) and not selected.has(u.id):
							selected.append(u.id)
		else:
			if not extend:
				selected.clear()
			if extend and selected.has(id):
				selected.erase(id)
			elif not selected.has(id):
				selected.append(id)
			if not extend:
				if _poke_unit_id == id and (now - _poke_ms) < 3500:
					_poke_count += 1
				else:
					_poke_unit_id = id
					_poke_count = 1
				_poke_ms = now
				if _poke_count >= 3:
					var uf_p := int(actor.get("faction", 0))
					var apool := RKN_ANNOYED if uf_p == 2 else (ZOOMER_ANNOYED if uf_p == 0 else MILLEN_ANNOYED)
					var aphrase: String = apool[(_poke_count - 3) % apool.size()]
					var acol := Color("#ff66a3") if uf_p == 2 else (Color("#6ec8ff") if uf_p == 0 else Color("#ffd28a"))
					tactics.add_popup(Vector3(actor.pos) + Vector3.UP * 0.6, aphrase, acol)
					troops.emote_unit(id, "angry")
					if is_instance_valid(sound):
						sound.play_unit_voice("poke", int(actor.get("faction", 0)))
		if is_instance_valid(sound): sound.play("click", -8.0)
		_selection_changed()
	else:
		_clear_selection()
		pick_type = kind
		pick_id = id
		if bool(actor.get("ally", false)):
			status.text = "Союзный отряд · действует самостоятельно" if kind == "unit" else "Союзная база · защищайте её от РКН!"
		elif kind == "harvester" and actor.get("team", 0) == local_team:
			var now_h := Time.get_ticks_msec()
			if now_h - _last_bark_ms >= 10000:
				_last_bark_ms = now_h
				var hphrase: String = str(HARVESTER_QUIPS[int(id + now_h / 100) % HARVESTER_QUIPS.size()])
				tactics.add_popup(Vector3(actor.pos) + Vector3.UP * 0.5, hphrase, Color("#ffe38a"))
			status.text = "Харвестер выбран · ПКМ по старому дому — реновация (+лом)"
		else:
			status.text = "Объект противника · характеристики справа" if actor.get("team",0) == 1 else "Объект базы · состояние показано справа"

func _build_mission_timer_panel() -> void:
	var box := Panel.new()
	box.name = "MissionTimerPanel"
	box.size = Vector2(340, 42)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.09, 0.11, 0.92)
	var is_def := mission_timer_mode == "defense"
	st.set_corner_radius_all(4)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.border_width_right = 3
	st.border_color = Color("#4ef2e0") if is_def else Color("#ffbe5c")
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	st.shadow_size = 4
	box.add_theme_stylebox_override("panel", st)
	$SurveyUI.add_child(box)
	mission_timer_box = box
	var lbl := Label.new()
	lbl.position = Vector2(10, 6)
	lbl.size = Vector2(320, 30)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color("#b8fff4") if is_def else Color("#ffe49e"))
	box.add_child(lbl)
	mission_timer_label = lbl
	_update_mission_timer_ui()

func _ostankino_hack_rate() -> float:
	if mission_timer_mode != "defense" or not is_instance_valid(grid) or not (str(grid.map_id) in ["ostankino", "msu_hills"]) or not is_instance_valid(economy):
		return 1.0
	var owned := 0
	for m: Dictionary in economy.metro_points:
		if int(m.owner) == local_team:
			owned += 1
	match owned:
		0: return 1.0
		1: return 1.20
		2: return 1.45
		_: return 1.75


func _update_mission_timer_ui() -> void:
	if is_instance_valid(mission_timer_box):
		var vw := get_viewport().get_visible_rect().size.x
		mission_timer_box.position = Vector2(maxf(320.0, vw * 0.5 - 170.0), 14.0)
	if is_instance_valid(mission_timer_label):
		var total_s := ceili(maxf(0.0, mission_timer_left))
		var mm := total_s / 60
		var ss := total_s % 60
		if mission_timer_mode == "defense":
			if is_instance_valid(grid) and str(grid.map_id) == "ostankino":
				var hrate := _ostankino_hack_rate()
				mission_timer_label.text = (TranslationServer.translate("ВЗЛОМ ЭФИРА · %02d:%02d (×%.2f)") % [mm, ss, hrate]) if hrate > 1.01 else (TranslationServer.translate("ВЗЛОМ ЭФИРА · %02d:%02d") % [mm, ss])
				mission_timer_label.add_theme_color_override("font_color", Color("#72ffa8") if hrate > 1.01 else Color("#f6eed9"))
			elif is_instance_valid(grid) and str(grid.map_id) == "msu_hills":
				var mrate := _ostankino_hack_rate()
				mission_timer_label.text = (TranslationServer.translate("МГУ · 999 ТРЛН · %02d:%02d (×%.2f)") % [mm, ss, mrate]) if mrate > 1.01 else (TranslationServer.translate("МГУ · 999 ТРЛН · %02d:%02d") % [mm, ss])
				mission_timer_label.add_theme_color_override("font_color", Color("#ffd873") if mrate > 1.01 else Color("#f6eed9"))
			else:
				mission_timer_label.text = TranslationServer.translate("ОБОРОНА ПОЗИЦИЙ · %02d:%02d") % [mm, ss]
		elif mission_lab_mode:
			mission_timer_label.text = TranslationServer.translate("ЗАЧИСТКА ЛАБЫ · %02d:%02d") % [mm, ss]
			if total_s <= 60:
				mission_timer_label.add_theme_color_override("font_color", Color("#ff7966"))
		else:
			mission_timer_label.text = TranslationServer.translate("ДЕДЛАЙН МИССИИ · %02d:%02d") % [mm, ss]
			if total_s <= 60:
				mission_timer_label.add_theme_color_override("font_color", Color("#ff7966"))

func _primary_hud_text() -> String:
	if campaign_mission_id.is_empty():
		return "Осн.: Удержать базу от волн" if survival_mode else "Осн.: Уничтожить базу противника"
	var cm := CampaignData.get_mission(campaign_mission_id)
	match str(cm.get("mission_type", "skirmish")):
		"commando":
			if mission_d6_core_id >= 0:
				if campaign_mission_id == "m2":
					return "Осн.: Починить главный фидер механиком"
				return "Осн.: Снять защиту Рубильника ГОСТ-74" if campaign_mission_id == "m6" else "Осн.: Уничтожить Прокси-ядро Д-6"
			return "Осн.: Прорваться и уничтожить штаб"
		"timed":
			return "Осн.: Захватить лабу или снести базу" if mission_lab_mode else "Осн.: Уничтожить базу до конца таймера"
		"defense":
			return "Осн.: Удержать позиции до конца таймера"
		"finale":
			return "Осн.: Уничтожить цитадель у Кремля"
		_:
			return "Осн.: Уничтожить базу противника"

func _build_objectives_panel() -> void:
	var base_rows: Array = _campaign_objectives if not _campaign_objectives.is_empty() else [["metro", "Захватить метро (+150)"], ["factory", "Построить завод (+150)"], ["ruin", "Снести дом харвестером (+120)"]]
	var has_explicit_primary := false
	for br_v: Variant in base_rows:
		var br := br_v as Array
		if br.size() >= 3 and bool(br[2]):
			has_explicit_primary = true
			break
	var rows: Array = []
	if not has_explicit_primary:
		rows.append(["primary_goal", _primary_hud_text(), true])
	for br_v: Variant in base_rows:
		var br := br_v as Array
		var txt: String = str(br[1]) if br.size() >= 2 else ""
		var is_p: bool = (br.size() >= 3 and bool(br[2])) or txt.begins_with("Осн.")
		if not is_p and not txt.begins_with("Доп."):
			txt = String(TranslationServer.translate("Доп.: ")) + String(TranslationServer.translate(txt))
		else:
			txt = String(TranslationServer.translate(txt))
		rows.append([str(br[0]), txt, is_p])
	var box := Panel.new()
	box.name = "ObjectivesPanel"
	box.position = Vector2(24, 24)
	box.size = Vector2(348, maxi(84, 38 + rows.size() * 21))
	objectives_bottom_y = 24.0 + box.size.y + 8.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.066, 0.095, 0.106, 0.90)
	st.set_corner_radius_all(4)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.border_color = Color("#f5cf47")
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	st.shadow_size = 4
	box.add_theme_stylebox_override("panel", st)
	$SurveyUI.add_child(box)
	objectives_label = Label.new()
	objectives_label.position = Vector2(12, 8)
	objectives_label.size = Vector2(226, 18)
	objectives_label.clip_text = true
	objectives_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objectives_label.add_theme_font_size_override("font_size", 12)
	objectives_label.add_theme_color_override("font_color", Color("#f6eed9"))
	box.add_child(objectives_label)
	var opt_hint := Label.new()
	opt_hint.name = "OptionalHint"
	opt_hint.position = Vector2(238, 9)
	opt_hint.size = Vector2(102, 16)
	opt_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	opt_hint.text = "Доп. = рейтинг"
	opt_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opt_hint.add_theme_font_size_override("font_size", 10)
	opt_hint.add_theme_color_override("font_color", Color("#89c9a6"))
	box.add_child(opt_hint)
	objectives_rows.clear()
	for idx in rows.size():
		var r_arr: Array = rows[idx]
		var key: String = str(r_arr[0])
		if not objectives_done.has(key):
			objectives_done[key] = false
		var title: String = str(r_arr[1])
		var is_primary: bool = bool(r_arr[2])
		var y: float = 30.0 + float(idx) * 21.0
		var chk := Control.new()
		chk.position = Vector2(12.0, y + 2.0)
		chk.size = Vector2(14, 14)
		chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chk.draw.connect(_draw_objective_check.bind(chk, key))
		box.add_child(chk)
		var lbl := Label.new()
		lbl.position = Vector2(32.0, y)
		lbl.size = Vector2(308.0, 18.0)
		lbl.clip_text = true
		lbl.text = title
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 11 if title.length() > 38 else 12)
		lbl.add_theme_color_override("font_color", Color("#ffe68a") if is_primary else Color("#aef5c8"))
		box.add_child(lbl)
		objectives_rows[key] = {"check": chk, "label": lbl, "primary": is_primary}
	_refresh_objectives()

func _draw_objective_check(ctrl: Control, key: String) -> void:
	var done: bool = bool(objectives_done.get(key, false))
	var is_primary: bool = bool((objectives_rows.get(key, {}) as Dictionary).get("primary", false))
	var r := Rect2(1.0, 1.0, 12.0, 12.0)
	if is_primary:
		if done:
			ctrl.draw_rect(r, Color(0.32, 0.25, 0.04, 0.95), true)
			ctrl.draw_rect(r, Color("#ffd84d"), false, 1.4)
			ctrl.draw_polyline(PackedVector2Array([Vector2(3.2, 7.2), Vector2(5.9, 10.1), Vector2(10.8, 4.0)]), Color("#fff4b8"), 2.0, true)
		else:
			ctrl.draw_rect(r, Color(0.20, 0.16, 0.03, 0.88), true)
			ctrl.draw_rect(r, Color("#f5cf47"), false, 1.4)
			ctrl.draw_circle(Vector2(7.0, 7.0), 1.8, Color("#ffe68a"))
	else:
		if done:
			ctrl.draw_rect(r, Color(0.09, 0.31, 0.19, 0.95), true)
			ctrl.draw_rect(r, Color("#5cf09a"), false, 1.4)
			ctrl.draw_polyline(PackedVector2Array([Vector2(3.2, 7.2), Vector2(5.9, 10.1), Vector2(10.8, 4.0)]), Color("#c4ffdc"), 2.0, true)
		else:
			ctrl.draw_rect(r, Color(0.04, 0.17, 0.10, 0.88), true)
			ctrl.draw_rect(r, Color("#4ae08a"), false, 1.3)

func refresh_locale_ui() -> void:
	if is_instance_valid(pause_menu):
		pause_menu.set_locale_state(TranslationServer.get_locale())
	if is_instance_valid(panel):
		panel.sync_catalog()
		panel._refresh_building_labels()
	refresh_panel()
	_refresh_objectives()
	_update_mission_timer_ui()
	if is_instance_valid(tactics):
		tactics.queue_redraw()
	if is_instance_valid(terminal_hack_modal):
		terminal_hack_modal.queue_redraw()


func _refresh_objectives() -> void:
	if not is_instance_valid(objectives_label): return
	if not _campaign_title.is_empty():
		objectives_label.text = _campaign_title
	else:
		if daily_mode and not daily_spec.is_empty():
			objectives_label.text = TranslationServer.translate("СВОДКА ДНЯ · %s") % TranslationServer.translate(str(daily_spec.get("mutator_title", "")))
		else:
			objectives_label.text = (TranslationServer.translate("ВЫЖИВАНИЕ · ВОЛНА #%d") % commander.waves_sent) if survival_mode else "ЗАДАЧИ РАЙОНА"
		if survival_mode and commander.waves_sent > _last_ach_wave:
			_last_ach_wave = commander.waves_sent
			_check_live_achievements()
	for key: String in objectives_rows:
		var row: Dictionary = objectives_rows[key]
		var done: bool = bool(objectives_done.get(key, false))
		var is_primary: bool = bool(row.get("primary", false))
		(row.check as Control).queue_redraw()
		var lbl := row.label as Label
		if key == "jammers" and mission_sabotage_mode:
			var j_lbl := "Осн.: Вырубить саунд-сцены (%d/%d)" if (is_instance_valid(grid) and str(grid.map_id) == "arbat") else "Осн.: Уничтожить глушилки (%d/%d)"
			lbl.text = j_lbl % [_jammers_destroyed(), mission_jammers_total]
		elif key == "scouts" and mission_scouts_target > 0:
			var spref := "Осн.: " if is_primary else "Доп.: "
			lbl.text = TranslationServer.translate("%sНанять самокатчиков (%d/%d)") % [spref, mini(mission_scouts_trained, mission_scouts_target), mission_scouts_target]
		elif key == "towers_5g" and mission_sabotage_mode:
			lbl.text = TranslationServer.translate("Доп.: Захватить вышки 5G (%d/%d)") % [_towers_owned_by_local(), mission_towers_total]
		elif key == "terminals" and mission_spec_op_mode:
			lbl.text = TranslationServer.translate("Доп.: Взломать гермотерминалы (%d/%d)") % [mini(spec_op_terminals_done, spec_op_terminals_target), spec_op_terminals_target]
		elif key == "d6_all_terminals" and mission_d6_core_id >= 0:
			var t_lbl := "Доп.: Починить все 3 аварийных узла (%d/%d)" if mission_repair_core else ("Доп.: Взломать все пульты ГОСТ-74 (%d/%d)" if campaign_mission_id == "m6" else "Доп.: Взломать все узлы Д-6 (%d/%d)")
			lbl.text = TranslationServer.translate(t_lbl) % [_towers_owned_by_local(), d6_terminals_total]
		if is_primary:
			lbl.add_theme_color_override("font_color", Color("#d4ba58") if done else Color("#ffe68a"))
		else:
			lbl.add_theme_color_override("font_color", Color("#6fc492") if done else Color("#aef5c8"))

func _on_buy_upgrade(key: String) -> void:
	if _cmd_upgrade(key):
		if is_instance_valid(sound): sound.play("ready", -5.0)
		refresh_panel()

func _handle_army_hotkey(key: int) -> void:
	if key == KEY_F3:
		for h: Dictionary in economy.harvesters.values():
			if int(h.team) == local_team:
				_clear_selection()
				pick_type = "harvester"
				pick_id = int(h.id)
				rig.focus_on(Vector3(h.pos))
				if is_instance_valid(sound): sound.play("click", -8.0)
				refresh_panel()
				return
		_set_status("Нет активных харвестеров", Color("#a8b8b4"))
		return
	var rect := get_viewport().get_visible_rect()
	selected.clear()
	for u: Dictionary in combat.units.values():
		if not _is_controllable_unit(u): continue
		if key == KEY_F1:
			var center := Vector3(u.pos) + Vector3.UP * 0.65
			if rig.camera.is_position_behind(center): continue
			var scr := rig.camera.unproject_position(center)
			if not rect.has_point(scr) or panel.get_global_rect().has_point(scr): continue
		selected.append(int(u.id))
	if not selected.is_empty() and is_instance_valid(sound):
		sound.play("click", -8.0)
	_selection_changed()

func _on_map_event(title: String, pos: Vector3, col: Color) -> void:
	last_event_pos = pos
	panel.show_message(title)
	if pos != Vector3.ZERO:
		panel.add_ping(pos, col)
		tactics.add_popup(pos, title.split("·")[0].strip_edges(), col)
	if is_instance_valid(sound): sound.play("alert", -5.0)

func _on_convoy_captured(team: int, pos: Vector3) -> void:
	last_event_pos = pos
	panel.add_ping(pos, Color("#ffd95e"))
	tactics.add_popup(pos, "КОНВОЙ +300!" if team == 0 else "ВРАГ ПЕРЕХВАТИЛ КОНВОЙ", Color("#ffd95e") if team == 0 else Color("#ff8a65"))
	panel.show_message("Вы перехватили конвой с литием (+300 кр.)!" if team == 0 else "Противник перехватил конвой с литием!")
	if is_instance_valid(sound): sound.play("cash" if team == 0 else "alert", -8.0 if team == 0 else -5.0, 1.0, 0.45)

func _on_bridge_changed(_idx: int, broken: bool, center: Vector3) -> void:
	last_event_pos = center
	panel.add_ping(center, Color("#ff6842") if broken else Color("#89e7c2"))
	if broken:
		if is_instance_valid(troops) and is_instance_valid(troops.effects):
			troops.effects.burst(center + Vector3.UP * 0.4, true)
			troops.effects.spawn_building_collapse(center, Vector2(5.0, 6.2), Color("#4a4743"))
		if is_instance_valid(rig): rig.shake(1.1, center)
		if is_instance_valid(sound): sound.play_burst(true)
		tactics.add_popup(center, "МОСТ ОБРУШЕН!", Color("#ff6842"))
		panel.show_message("Мост закрыли на «ремонт до вторника» · 45 с (инженер ускорит 5×)")
	else:
		tactics.add_popup(center, "МОСТ ОТКРЫТ", Color("#89e7c2"))
		panel.show_message("Мост открыт! Пробки 9 баллов рассосались!")

func _on_mine_detonated(pos: Vector3, _team: int) -> void:
	if is_instance_valid(rig): rig.shake(0.75, pos)
	var idx := absi(int(round(pos.x + pos.z))) % MINE_QUIPS.size()
	tactics.add_popup(pos, MINE_QUIPS[idx], Color("#ff9852"))

func _apply_daily_mutator(mut_id: String) -> void:
	match mut_id:
		"lithium_boom":
			economy.balances[0] = 2400
			economy.balances[1] = 2400
			for cell: Variant in economy.ore_left.keys():
				economy.ore_left[cell] = int(economy.ore_left[cell]) * 2
		"blitz_motors":
			for tm in 2:
				economy.upgrades[tm]["speed"] = true
				economy.upgrades[tm]["weapon"] = true
		"drone_swarm":
			combat.ability_cd[local_team] = 3.0
		"iron_gost":
			for tm in 2:
				economy.upgrades[tm]["armor"] = true
				combat._on_upgrade_done(tm, "armor")
			var placed := 0
			for tc: Vector2i in commander.turret_sites(grid):
				if placed >= 2:
					break
				var trect := Rect2i(tc, BaseEconomy.DATA.turret.size)
				var tid: int = int(economy._next_id)
				if grid.is_walkable(tc) and grid.reserve_footprint(trect, tid):
					economy._make_building("turret", trect, 1.0, true, 1)
					if economy.buildings.has(tid):
						economy.buildings[tid]["autonomous_power"] = true
					placed += 1
		"crisis":
			economy.balances[0] = 650
			economy.balances[1] = 650
			economy._crate_timer = 22.0
		"titan_escort":
			economy.balances[0] = 1750
			economy.balances[1] = 1750
	economy._notify(TranslationServer.translate("СВОДКА ДНЯ · %s") % TranslationServer.translate(str(daily_spec.get("mutator_title", ""))))


func _check_live_achievements() -> void:
	var w := int(commander.waves_sent) if (survival_mode and is_instance_valid(commander)) else 0
	var newly := Achievements.evaluate_all(w)
	for ach: Dictionary in newly:
		if is_instance_valid(economy):
			economy._notify(TranslationServer.translate("ДОСТИЖЕНИЕ ОТКРЫТО · %s") % TranslationServer.translate(str(ach.title)))


func _on_crate_picked(_cid: int, team: int, reward_text: String, pos: Vector3) -> void:
	if team == local_team:
		session_crates += 1
		StatsStore.add_counter("crates_picked", 1)
		_check_live_achievements()
		last_event_pos = pos
		tactics.add_popup(pos, reward_text, Color("#ffd95e"))
		var ckind := "credits"
		if "Шаурма" in reward_text:
			ckind = "heal"
		elif "Повышение" in reward_text:
			ckind = "rank"
		if is_instance_valid(troops) and is_instance_valid(troops.effects):
			troops.effects.spawn_crate_pickup(pos, ckind)
		if is_instance_valid(sound):
			sound.play("cash", -8.0, 1.0, 0.45)
			sound.play_alert_voice("crate")

func _on_ruin_cleared(ruin_idx: int, rect: Rect2i, center: Vector3, team: int) -> void:
	DistrictArt.hide_ruin($Scenery, ruin_idx)
	if has_node("Scenery/VegetationPlots"):
		$Scenery/VegetationPlots.clear_footprint(rect)
	if is_instance_valid(troops) and is_instance_valid(troops.effects):
		troops.effects.burst(center + Vector3.UP * 0.5, true)
		troops.effects.spawn_building_collapse(center, Vector2(rect.size) * float(grid.STEP))
	if is_instance_valid(rig):
		rig.shake(0.85, center)
	if is_instance_valid(sound):
		sound.play_burst(true)
	if team == local_team:
		session_ruins += 1
		StatsStore.add_counter("ruins_cleared", 1)
		_check_live_achievements()
		if not pvp_mode and not objectives_done.ruin:
			objectives_done.ruin = true
			economy.deliver(0, 120, center)
			panel.show_message("Задача выполнена: Реновация квартала (+120 кр.)!")
			if is_instance_valid(campaign_director):
				campaign_director.on_ruin_cleared()
	refresh_panel()

func _ruin_from_click(hit_pos: Vector3, ray: PhysicsRayQueryParameters3D) -> int:
	if ray != null:
		var dir := ray.to - ray.from
		if absf(dir.y) > 0.0001:
			var t := (1.4 - ray.from.y) / dir.y
			if t > 0.0:
				var mid_cell := grid.world_to_cell(ray.from + dir * t)
				var mid_idx: int = grid.ruin_at(mid_cell)
				if mid_idx >= 0:
					return mid_idx
	return grid.ruin_at(grid.world_to_cell(hit_pos))

func _sync_ui_lock_state() -> void:
	var any_lock := match_paused or hack_modal_open
	if is_instance_valid(day_night):
		day_night.paused = any_lock
	if is_instance_valid(fog):
		fog.paused = any_lock
	if is_instance_valid(rig):
		rig.input_locked = any_lock
		if any_lock:
			rig.end_drag()
	var train_anim := get_node_or_null("Scenery/District_metro_train_car")
	if train_anim != null and "paused" in train_anim:
		train_anim.set("paused", any_lock)

func _set_paused(p: bool) -> void:
	match_paused = p
	if is_instance_valid(pause_menu):
		pause_menu.visible = p
	_sync_ui_lock_state()

func _set_hack_open(open: bool) -> void:
	hack_modal_open = open
	if open:
		left_held = false
		_end_gesture()
	_sync_ui_lock_state()

func _open_terminal_hack(idx: int) -> void:
	if not is_instance_valid(terminal_hack_modal) or hack_modal_open or spec_op_hacked_terminals.has(idx):
		return
	spec_op_hack_active_idx = idx
	var door_title := ""
	if is_instance_valid(grid):
		for d: Dictionary in grid.blast_doors:
			if int(d.get("terminal_idx", -1)) == idx:
				door_title = str(d.get("name", ""))
				break
	if door_title.is_empty():
		door_title = "Шлюз «Лаборатория ЕВА-015»" if idx == 2 else TranslationServer.translate("Терминал #%d") % (idx + 1)
	_set_hack_open(true)
	terminal_hack_modal.open_terminal(idx, door_title)

func _on_terminal_hack_completed(idx: int) -> void:
	spec_op_hack_active_idx = -1
	spec_op_hack_dismissed.erase(idx)
	_set_hack_open(false)
	if is_instance_valid(economy):
		economy.complete_metro_hack(idx, local_team)
		if idx == 2 and idx < economy.metro_points.size():
			var tpos := Vector3(economy.metro_points[idx].pos)
			MetroMap.animate_vault_gate_open($Scenery)
			if is_instance_valid(troops) and is_instance_valid(troops.effects):
				troops.effects.spawn_emp_dome(tpos, 4.5)
				troops.effects.spawn_crate_pickup(tpos, "rank")
			if is_instance_valid(tactics):
				tactics.add_popup(tpos + Vector3.UP * 3.1, "РАЗДОЛБАНО КЛЮЧОМ! ШЛЮЗ ОТКРЫТ!", Color("#ffd95e"))
			if is_instance_valid(rig):
				rig.shake(0.95, tpos)
			if is_instance_valid(sound):
				sound.play("explosion", -5.0)
			if is_instance_valid(fog):
				fog.add_reveal(tpos, 14, 18.0)
			if is_instance_valid(campaign_director):
				campaign_director.on_terminal_2_smashed()

func _on_terminal_hack_cancelled(idx: int) -> void:
	spec_op_hack_active_idx = -1
	spec_op_hack_dismissed[idx] = true
	if is_instance_valid(economy) and idx >= 0 and idx < economy.metro_points.size():
		economy.metro_points[idx].progress = 0.0
		economy.metro_points[idx].capturing_team = -1
	_set_hack_open(false)
	_set_status("Взлом прерван", Color("#ffd95e"))

func _begin_ability() -> void:
	if not combat.ability_unlocked:
		panel.show_message("Суперспособность откроется в 6-й миссии")
		return
	if not combat.can_use_ability(local_team):
		panel.show_message(TranslationServer.translate("Способность перезаряжается (%d с)") % ceili(float(combat.ability_cd[local_team])))
		return
	cancel_tool()
	command_mode = "ability"
	var ab_col := Color("#4affdf") if economy.faction == 0 else Color("#ff9852")
	_set_status(TranslationServer.translate("%s · нажмите ЛКМ по цели на карте (ПКМ/Esc — отмена)") % combat.ability_title(local_team), ab_col, true)

func _on_sell_building(bid: int) -> void:
	if _cmd_sell(bid) > 0:
		if is_instance_valid(sound): sound.play("cash", -9.0, 1.0, 0.45)
		_clear_selection()
		base.sync()
		refresh_panel()

func _jump_to_event() -> void:
	if last_event_pos != Vector3.ZERO:
		rig.glide_to(last_event_pos)
		if is_instance_valid(sound): sound.play("click", -8.0)

func _on_metro_captured(idx: int, owner: int, pos: Vector3) -> void:
	last_event_pos = pos
	var mine: bool = owner == local_team
	var mid_m: String = str(grid.map_id) if is_instance_valid(grid) else ""
	var is_5g: bool = mid_m == "patriki"
	var is_dc: bool = mid_m == "moscow_city"
	var is_mkad: bool = mid_m == "mkad_highway"
	var is_ost: bool = mid_m == "ostankino"
	var is_msu: bool = mid_m == "msu_hills"
	var is_d6_m: bool = mid_m == "metro_d6"
	var is_gost_m: bool = mid_m == "metro_gost74"
	var is_mayak_m: bool = mid_m == "metro_mayakovskaya"
	var is_krem: bool = mid_m == "kremlin_finale"
	var is_arbat: bool = mid_m == "arbat"
	var is_zil: bool = mid_m == "zil_factory"
	var is_vdnh: bool = mid_m == "vdnh_park"
	panel.add_ping(pos, Color("#89e7c2") if mine else Color("#ff8a65"))
	if not mission_spec_op_mode:
		var mayak_pop := "УЗЕЛ ПОЧИНЕН · ШЛЮЗ ОТКРЫТ" if idx < 2 else "УЗЕЛ ПОЧИНЕН!"
		var pop_gain := "ВЫШКА 5G +5/с" if is_5g else ("ДАТА-ЦЕНТР +12/с" if is_dc else ("КПП МКАД +5/с" if is_mkad else ("РЕТРАНСЛЯТОР +5/с · УСКОРЕНИЕ!" if (is_ost or is_msu) else ("УЗЕЛ Д-6 · ШЛЮЗ ОТКРЫТ" if is_d6_m else ("ПУЛЬТ ГОСТ-74 · ШЛЮЗ ОТКРЫТ" if is_gost_m else (mayak_pop if is_mayak_m else ("МАЯК КРЕМЛЯ +5/с · СОЮЗ!" if is_krem else ("ЭЛЕКТРОЩИТОК +5/с" if is_arbat else ("ДИСПЕТЧЕРСКАЯ +5/с" if is_zil else ("ЭЛЕКТРОУЗЕЛ +5/с" if is_vdnh else "МЕТРО +5/с"))))))))))
		var pop_lost := "ВЫШКА 5G ПОТЕРЯНА" if is_5g else ("ДАТА-ЦЕНТР ПОТЕРЯН" if is_dc else ("КПП МКАД ПОТЕРЯН" if is_mkad else ("РЕТРАНСЛЯТОР ПОТЕРЯН" if (is_ost or is_msu) else ("УЗЕЛ Д-6 ПОТЕРЯН" if is_d6_m else ("ПУЛЬТ ГОСТ-74 ПОТЕРЯН" if is_gost_m else ("МАЯК КРЕМЛЯ ПОТЕРЯН" if is_krem else ("ЭЛЕКТРОЩИТОК ПОТЕРЯН" if is_arbat else ("ДИСПЕТЧЕРСКАЯ ПОТЕРЯНА" if is_zil else ("ЭЛЕКТРОУЗЕЛ ПОТЕРЯН" if is_vdnh else "МЕТРО ПОТЕРЯНО")))))))))
		tactics.add_popup(pos + Vector3.UP * 1.5, pop_gain if mine else pop_lost, Color("#89e7c2") if mine else Color("#ff8a65"))
	if is_ost or is_msu:
		_update_mission_timer_ui()
	if mid_m == "metro_mayakovskaya" and mine:
		var steam_n := $Scenery.get_node_or_null("MayakSteamVents/Steam_%d" % idx)
		if is_instance_valid(steam_n):
			steam_n.visible = false
	if is_instance_valid(sound): sound.play("ready" if mine else "alert", -6.0)
	if grid.is_underground:
		grid.unlock_doors_for_terminal(idx)
		if mine and _towers_owned_by_local() >= economy.metro_points.size():
			for bd: Dictionary in grid.blast_doors:
				if bool(bd.get("require_all_terminals", false)) and not bool(bd.open):
					grid.open_blast_door(int(bd.idx))
	if mission_spec_op_mode and not pvp_mode:
		if mine and not spec_op_hacked_terminals.has(idx):
			spec_op_hacked_terminals[idx] = true
			var prev_done := spec_op_terminals_done
			spec_op_terminals_done = mini(spec_op_terminals_target, spec_op_hacked_terminals.size())
			for u: Dictionary in combat.units.values():
				if int(u.team) == local_team and float(u.hp) > 0.0:
					u.hp = minf(float(u.max_hp), float(u.hp) + float(u.max_hp) * 0.35)
			objectives_done["terminals"] = spec_op_terminals_done >= spec_op_terminals_target
			tactics.add_popup(pos + Vector3.UP * 2.4, TranslationServer.translate("ТЕРМИНАЛ %d/%d · +35%% ХП") % [spec_op_terminals_done, spec_op_terminals_target], Color("#4ef2e0"))
			if prev_done < spec_op_terminals_done:
				panel.show_message(TranslationServer.translate("Терминал %d/%d открыт") % [spec_op_terminals_done, spec_op_terminals_target])
			_refresh_objectives()
		return
	if mine and economy.player_no_base and not pvp_mode:
		if not commando_reinforced_terminals.has(idx):
			commando_reinforced_terminals[idx] = true
			for u: Dictionary in combat.units.values():
				if int(u.team) == local_team and float(u.hp) > 0.0:
					u.hp = minf(float(u.max_hp), float(u.hp) + float(u.max_hp) * 0.45)
			if local_team >= 0 and local_team < combat.ability_cd.size():
				combat.ability_cd[local_team] = 0.0
			var mc: Vector2i = grid.metro_cells[idx] if idx >= 0 and idx < grid.metro_cells.size() else grid.world_to_cell(pos)
			var is_syn := economy.faction_for(local_team) == 0
			var desired_pair: Array = (
				(["buggy", "drone"] if idx == 0 else (["neuro", "drone"] if idx == 1 else ["neuro", "buggy"])) if is_syn
				else (["apc", "barista"] if idx == 0 else (["craft", "engineer"] if idx == 1 else ["craft", "apc"]))
			)
			var fallback_k := "streamer" if is_syn else "barista"
			if not combat.is_unit_allowed(fallback_k):
				fallback_k = "scout" if is_syn else "survivor"
			var offs := [Vector2i(1, 0), Vector2i(-1, 0)]
			for pi in 2:
				var want_k: String = str(desired_pair[pi])
				var pick_k: String = want_k if combat.is_unit_allowed(want_k) else fallback_k
				combat._spawn(pick_k, local_team, combat._nearest_free_cell(mc + offs[pi]))
			tactics.add_popup(pos + Vector3.UP * 2.4, "УЗЕЛ ПОЧИНЕН · +2 ПОДКРЕПЛЕНИЕ · +35% ХП!" if mission_repair_core else "+2 ПОДКРЕПЛЕНИЕ · +45% ХП · Q ГОТОВ!", Color("#4ef2e0"))
			panel.show_message("Аварийный узел починен! Подкрепление (+2) и ремонт отряда!" if mission_repair_core else "Терминал взят! Подкрепление (+2), +45% ХП и Q перезаряжен!")
	if mission_sabotage_mode and not pvp_mode:
		if mine:
			var twr_owned := _towers_owned_by_local()
			if objectives_rows.has("towers_5g") and twr_owned >= mission_towers_total and not bool(objectives_done.get("towers_5g", false)):
				objectives_done["towers_5g"] = true
				economy.deliver(0, 150, pos)
				panel.show_message("Доп. задание выполнено: обе вышки 5G захвачены (+150 кр.)!")
				if is_instance_valid(campaign_director):
					campaign_director.on_metro_captured()
			elif objectives_rows.has("metro") and not bool(objectives_done.get("metro", false)):
				objectives_done["metro"] = true
				economy.deliver(0, 150, pos)
				panel.show_message("Доп. задание выполнено: электрощиток на Арбате перекрыт (+150 кр.)!")
				if is_instance_valid(campaign_director):
					campaign_director.on_metro_captured()
		_refresh_objectives()
		return
	if mine and not pvp_mode and mission_d6_core_id >= 0:
		if _towers_owned_by_local() >= d6_terminals_total and not bool(objectives_done.get("d6_all_terminals", false)):
			objectives_done["d6_all_terminals"] = true
			economy.deliver(0, 150, pos)
			var done_msg := "Все 3 аварийных узла починены (+150 кр.)! Гермозатвор к главному фидеру открыт!" if mission_repair_core else ("Доп. задание выполнено: все пульты ГОСТ-74 взломаны (+150 кр.)!" if campaign_mission_id == "m6" else ("Доп. задание выполнено: все гермоузлы Маяковской захвачены (+150 кр.)!" if d6_no_qrf else "Доп. задание выполнено: все узлы Д-6 захвачены (+150 кр.)!"))
			panel.show_message(done_msg)
		_refresh_objectives()
	if mine and campaign_mission_id == "m3" and not pvp_mode and not m3_garages_unlocked.has(idx):
		m3_garages_unlocked[idx] = true
		var unlocked_cnt: int = m3_garages_unlocked.size()
		var total_garages: int = maxi(1, grid.metro_cells.size())
		var mc_m3: Vector2i = grid.metro_cells[idx] if idx >= 0 and idx < grid.metro_cells.size() else grid.world_to_cell(pos)
		for m3_off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
			combat._spawn("apc", local_team, combat._nearest_free_cell(mc_m3 + m3_off))
		tactics.add_popup(pos + Vector3.UP * 2.4, TranslationServer.translate("ГАРАЖ БТИ %d/%d · +2 БТР!") % [unlocked_cnt, total_garages], Color("#ffb347"))
		panel.show_message(TranslationServer.translate("Гараж БТИ (%d/%d) вскрыт: +2 Офисных БТР в строю!") % [unlocked_cnt, total_garages])
		troops.sync(selected)
	if mine and campaign_mission_id == "f7" and not pvp_mode and not f7_allied_beacons.has(idx):
		f7_allied_beacons[idx] = true
		var bcnt := f7_allied_beacons.size()
		var mc_f7: Vector2i = grid.metro_cells[idx] if idx >= 0 and idx < grid.metro_cells.size() else grid.world_to_cell(pos)
		if bcnt == 1:
			if faction == 0:
				for uk_1: String in ["apc", "craft"]:
					var sc_1: Vector2i = combat._nearest_free_cell(mc_f7 + (Vector2i(1, 0) if uk_1 == "apc" else Vector2i(-1, 0)))
					combat._spawn(uk_1, local_team, sc_1)
				tactics.add_popup(pos + Vector3.UP * 2.5, "КОЛОННА ОРДЕНА ПРИБЫЛА!", Color("#ffb347"))
				panel.show_message("Маяк 1/3 взят! Колонна Ордена (Игорь и Галина) вышла на подмогу!")
				if is_instance_valid(campaign_radio):
					campaign_radio.enqueue("igor", "Чуть задержались в пробке на набережной. Мужики на площади — плечом к плечу, молодёжь!", 5.5, "normal")
			else:
				for uk_1: String in ["buggy", "neuro"]:
					var sc_1: Vector2i = combat._nearest_free_cell(mc_f7 + (Vector2i(1, 0) if uk_1 == "buggy" else Vector2i(-1, 0)))
					combat._spawn(uk_1, local_team, sc_1)
				tactics.add_popup(pos + Vector3.UP * 2.5, "КОЛОННА СИНДИКАТА ПРИБЫЛА!", Color("#4ef2e0"))
				panel.show_message("Маяк 1/3 взят! Колонна Синдиката (Макс и Алиса) вышла на подмогу!")
				if is_instance_valid(campaign_radio):
					campaign_radio.enqueue("max", "Немного постояли на Моховой, но самокаты пролезли! Синдикат на площади — жмём вместе, Игорь!", 5.5, "normal")
			if is_instance_valid(sound): sound.play("uber_deploy", -3.0, 1.0)
		elif bcnt == 2:
			if faction == 0:
				for uk_2: String in ["buggy", "neuro"]:
					var sc_2: Vector2i = combat._nearest_free_cell(mc_f7 + (Vector2i(1, 0) if uk_2 == "buggy" else Vector2i(-1, 0)))
					combat._spawn(uk_2, local_team, sc_2)
				if local_team >= 0 and local_team < combat.ability_cd.size():
					combat.ability_cd[local_team] = 0.0
				tactics.add_popup(pos + Vector3.UP * 2.5, "УДАРНАЯ ГРУППА + EMP ГОТОВ!", Color("#4ef2e0"))
				panel.show_message("Маяк 2/3 взят! Ударная группа Алисы и Серёги прибыла, EMP (Q) перезаряжен!")
				if is_instance_valid(campaign_radio):
					campaign_radio.enqueue("alisa", "Глушилка снесена, подкрепление на площади, заряд ЭМИ полный!", 5.5, "normal")
			else:
				for uk_2: String in ["apc", "craft"]:
					var sc_2: Vector2i = combat._nearest_free_cell(mc_f7 + (Vector2i(1, 0) if uk_2 == "apc" else Vector2i(-1, 0)))
					combat._spawn(uk_2, local_team, sc_2)
				if local_team >= 0 and local_team < combat.ability_cd.size():
					combat.ability_cd[local_team] = 0.0
				tactics.add_popup(pos + Vector3.UP * 2.5, "БРОНЕГРУППА + АРТУДАР ГОТОВ!", Color("#ffb347"))
				panel.show_message("Маяк 2/3 взят! Бронегруппа Галины и Димона прибыла, Артудар (Q) перезаряжен!")
				if is_instance_valid(campaign_radio):
					campaign_radio.enqueue("galina", "Глушилка снята, броня на брусчатке, а артудар заряжен по полной. Работаем, мужики!", 5.5, "normal")
			if is_instance_valid(sound): sound.play("uber_deploy", -3.0, 1.08)
		else:
			economy.deliver(local_team, 500, pos)
			if local_team >= 0 and local_team < combat.ability_cd.size():
				combat.ability_cd[local_team] = 0.0
			for eb_id in economy.buildings.keys():
				var eb: Dictionary = economy.buildings[eb_id]
				if int(eb.team) != local_team:
					eb.hp = maxf(1.0, float(eb.hp) * 0.75)
			if f7_boss_phase == 1 and combat.units.has(f7_boss_id):
				var bu3: Dictionary = combat.units[f7_boss_id]
				bu3.hp = maxf(1.0, float(bu3.hp) - 450.0)
			tactics.add_popup(pos + Vector3.UP * 2.6, "СВОБОДНЫЙ ЭФИР · +500 КР!", Color("#ffd84d"))
			panel.show_message("Все 3 маяка взяты! Протокол «Свободный Эфир»: +500 кр. и сбой щитов РКН!")
			if is_instance_valid(campaign_radio):
				campaign_radio.enqueue("lena", "Три из трёх! Костя перекинул кремлёвский ток на нас — любуйтесь, как у неё щиты посыпались!", 5.8, "normal")
			if is_instance_valid(sound): sound.play("emp", -2.0, 0.92)
		troops.sync(selected)
	if mine and not pvp_mode and not objectives_done.metro:
		objectives_done.metro = true
		economy.deliver(0, 150, pos)
		panel.show_message("Задача выполнена: Дата-центр захвачен (+150 кр.)!" if is_dc else ("Задача выполнена: КПП МКАД захвачен (+150 кр.)!" if is_mkad else ("Задача выполнена: Ретранслятор захвачен (+150 кр.)!" if is_ost else ("Задача выполнена: Смотровая МГУ взята (+150 кр.)!" if is_msu else ("Задача выполнена: Терминал Д-6 отключён (+150 кр.)!" if is_d6_m else ("Задача выполнена: Маяк Красной площади захвачен (+150 кр.)!" if is_krem else ("Задача выполнена: Гараж БТИ взят (+150 кр. и +2 БТР)!" if is_zil else ("Задача выполнена: Электроузел у фонтана взят (+150 кр.)!" if is_vdnh else "Задача выполнена: Станция метро захвачена (+150 кр.)!"))))))))
		if is_instance_valid(campaign_director):
			campaign_director.on_metro_captured()
		_refresh_objectives()


func _on_blast_door_opened(idx: int, center: Vector3, title: String) -> void:
	var is_laser: bool = is_instance_valid(grid) and idx >= 0 and idx < grid.blast_doors.size() and bool(grid.blast_doors[idx].get("is_laser", false))
	if is_laser:
		MetroMap.animate_vault_gate_open($Scenery)
	else:
		MetroMap.animate_door_open($Scenery, idx)
	last_event_pos = center
	panel.add_ping(center, Color("#6ef0ba"))
	tactics.add_popup(center + Vector3.UP * 2.0, "ЛАЗЕРНЫЙ ШЛЮЗ ОТКРЫТ!" if is_laser else "ГЕРМОДВЕРЬ ОТКРЫТА!", Color("#6ef0ba"))
	panel.show_message((TranslationServer.translate("%s открыт! Проход к лаборатории свободен.") % title) if is_laser else (TranslationServer.translate("%s открыта! Проход по тоннелю свободен.") % title))
	if is_instance_valid(rig): rig.shake(0.75, center)
	if is_instance_valid(sound): sound.play("build", -4.0)
	if not is_laser and is_instance_valid(campaign_director):
		campaign_director.on_door_opened_idx(idx)
	if mission_d6_core_id >= 0 and not pvp_mode and not d6_no_qrf and not d6_gate_qrf_spawned and (is_laser or idx == grid.blast_doors.size() - 1):
		d6_gate_qrf_spawned = true
		if campaign_mission_id == "m6" and is_laser:
			_start_m6_boss_phase()
			return
		var qrf_kinds: Array = ["apc", "survivor"] if economy.faction_for(local_team) == 0 else ["buggy", "streamer"]
		var qrf_ids: Array[int] = []
		for qi in qrf_kinds.size():
			var qc := combat._nearest_free_cell(Vector2i(39 + qi, 37))
			var qu: Dictionary = combat._spawn(str(qrf_kinds[qi]), 1, qc)
			if not qu.is_empty():
				qrf_ids.append(int(qu.id))
		if not qrf_ids.is_empty():
			combat.launch_wave(qrf_ids, grid.world_to_cell(center), "balanced")
		panel.show_message("ТРЕВОГА БУНКЕРА · Охрана ядра пошла на перехват!")
		if is_instance_valid(sound): sound.play("alert", -5.5)

func _on_unit_promoted(unit_id: int, rank: int, pos: Vector3) -> void:
	var u: Dictionary = combat.units.get(unit_id, {})
	var u_fac: int = int(u.get("faction", economy.faction))
	var titles: PackedStringArray = PackedStringArray(["", "МИКРО-БЛОГЕР I", "ТОП-СТРИМЕР II", "ЛЕГЕНДА ТИКТОКА III"]) if u_fac == 0 else PackedStringArray(["", "МИДЛ I", "СЕНЬОР II", "ТИМЛИД С ИПОТЕКОЙ III"])
	tactics.add_popup(pos, titles[clampi(rank, 0, 3)], Color("#ffd95e"))
	if is_instance_valid(hud) and not u.is_empty() and int(u.team) == local_team:
		hud.add_feed("%s — %s" % [str(combat.DATA[u.kind].title), titles[clampi(rank, 0, 3)]], Color("#ffd95e"), "rank")
	troops.emote_unit(unit_id, "promote")
	if is_instance_valid(troops) and is_instance_valid(troops.effects):
		troops.effects.spawn_promotion(pos)
	if is_instance_valid(sound): sound.play("promotion", -4.5)

func _on_vehicle_wrecked(pos: Vector3, _yaw: float, heavy: bool) -> void:
	if not heavy:
		return
	if fog != null and not fog.world_visible(pos):
		return
	var toss_quips := ["БАШНЯ НА ОРБИТУ!", "КАСКО НЕ ПОКРОЕТ!", "УЛЕТЕЛ В РЕНОВАЦИЮ!"]
	var idx := absi(int(round(pos.x + pos.z))) % toss_quips.size()
	tactics.add_popup(pos + Vector3.UP * 1.1, toss_quips[idx], Color("#ffd95e"))

func _on_combat_damaged(target_type: String, target_id: int, pos: Vector3, amount: float, team: int, _is_infantry: bool, killed: bool, _hit_dir: Vector3) -> void:
	if killed and target_type == "unit" and team == local_team and mission_require_engineers and not pvp_mode:
		var eng_left := 0
		for eu_d: Dictionary in combat.units.values():
			if int(eu_d.team) == local_team and str(eu_d.kind) == "engineer" and int(eu_d.id) != target_id and float(eu_d.hp) > 0.0:
				eng_left += 1
		if eng_left == 1:
			if is_instance_valid(hud):
				hud.add_feed("Осторожно! Остался последний механик — берегите его!", Color("#ff9852"), "alert")
			_set_status("Осторожно! Остался последний механик!", Color("#ff9852"))
	if target_type == "building" and team != local_team:
		_last_enemy_bldg_pos = pos
		if target_id == mission_d6_core_id and not killed and not pvp_mode and not d6_no_qrf and not d6_core_surge_spawned and economy.buildings.has(mission_d6_core_id):
			var cb: Dictionary = economy.buildings[mission_d6_core_id]
			if float(cb.hp) <= float(cb.max_hp) * 0.45:
				d6_core_surge_spawned = true
				if campaign_mission_id == "m6" and m6_boss_phase == 0:
					_start_m6_boss_phase()
				var surge_kinds: Array = (["rkn_rover", "rkn_censor"] if campaign_mission_id == "m6" else (["survivor", "barista"] if economy.faction_for(local_team) == 0 else ["scout", "streamer"]))
				var s_ids: Array[int] = []
				for si in surge_kinds.size():
					var sc := combat._nearest_free_cell(Vector2i(45 - si, 44))
					var su: Dictionary = combat._spawn(str(surge_kinds[si]), 1, sc)
					if not su.is_empty():
						s_ids.append(int(su.id))
				if not s_ids.is_empty():
					combat.launch_wave(s_ids, Vector2i(39, 39), "balanced")
				tactics.add_popup(pos + Vector3.UP * 2.4, "АВАРИЙНЫЙ ПРОТОКОЛ!", Color("#ff5e78"))
				panel.show_message("Внимание! Аварийный протокол ядра выпустил резервных боевых дроидов!")
				if is_instance_valid(sound): sound.play("alert", -5.0)
	if target_type == "building" and is_instance_valid(base):
		base.trigger_building_hit(target_id, clampf(amount / 45.0, 0.4, 1.0))
	elif target_type == "harvester" and is_instance_valid(base):
		base.trigger_harvester_hit(target_id, clampf(amount / 40.0, 0.4, 1.0))
	if fog == null or fog.world_visible(pos):
		tactics.add_damage_popup(pos, amount, amount >= 45.0 or killed or combat.last_counter_mult >= 1.25, team == local_team)
		if team != local_team and combat.last_counter_mult >= 1.25:
			var now_cp := Time.get_ticks_msec()
			if now_cp - _last_counter_pop_ms >= 2600:
				_last_counter_pop_ms = now_cp
				var c_lbl := "ПРОБИТИЕ!" if (target_type == "building" or not _is_infantry) else "КОНТР!"
				tactics.add_popup(pos + Vector3.UP * 1.45, c_lbl, Color("#ffdf5a"))
	if team == local_team and (target_type == "building" or amount >= 22.0 or killed):
		tactics.flash_vignette(0.72 if target_type == "building" else 0.42)
	if killed:
		if team != local_team and (fog == null or fog.world_visible(pos)):
			var now_ms := Time.get_ticks_msec()
			if now_ms - _streak_last_ms <= 3500:
				_streak_kills += 1
			else:
				_streak_kills = 1
			_streak_last_ms = now_ms
			if _streak_kills == 2:
				tactics.add_popup(pos + Vector3.UP * 1.8, "ДВОЙНОЙ ФРАГ!", Color("#ffd85e"))
			elif _streak_kills == 3:
				tactics.add_popup(pos + Vector3.UP * 1.9, "МЯСОРУБКА ×3!", Color("#ff9852"))
				if is_instance_valid(sound): sound.play("streak", -5.0, 1.0, 0.25)
			elif _streak_kills >= 4:
				tactics.add_popup(pos + Vector3.UP * 2.0, TranslationServer.translate("ТОТАЛЬНАЯ РЕНОВАЦИЯ ×%d!") % _streak_kills, Color("#ff6842"))
				if is_instance_valid(sound): sound.play("streak", -4.5, 1.0 + minf(0.25, float(_streak_kills - 3) * 0.06), 0.25)
				if is_instance_valid(hud):
					hud.add_feed(TranslationServer.translate("Серия фрагов ×%d!") % _streak_kills, Color("#ffd85e"), "streak")
		if is_instance_valid(hud):
			if target_type != "unit":
				var kind_title := "Харвестер" if target_type == "harvester" else "Постройка"
				if target_type == "building" and economy.buildings.has(target_id):
					kind_title = str(BaseEconomy.DATA[economy.buildings[target_id].kind].title)
				hud.add_feed(TranslationServer.translate("%s (%s) уничтожено") % [kind_title, "ваше" if team == local_team else "враг"], Color("#ff8765") if team == local_team else Color("#7ef2cc"), "kill")
			elif combat.units.has(target_id):
				var ku: Dictionary = combat.units[target_id]
				var kd: Dictionary = combat.DATA[ku.kind]
				var k_title := str(kd.title)
				if troops.zombie_5g_enemy_skin and team != local_team:
					k_title = "Пиро-зомби Ордена (5G)" if str(ku.kind) == "barista" else "Зомби Ордена (5G)"
				if bool(kd.get("uber", false)) or str(kd.facility) == "factory":
					hud.add_feed(TranslationServer.translate("%s (%s) уничтожен") % [k_title, "ваш" if team == local_team else "враг"], Color("#ff8765") if team == local_team else Color("#7ef2cc"), "kill")

func _on_combat_exploded(pos: Vector3, heavy: bool) -> void:
	if not has_node("Scenery"):
		return
	if has_node("Scenery/VegetationPlots"):
		var cleared: int = $Scenery/VegetationPlots.blast_radius(pos, 5.2 if heavy else 2.6)
		if cleared > 0:
			if is_instance_valid(troops) and is_instance_valid(troops.effects):
				troops.effects.spawn_foliage_blast(pos, mini(cleared, 3))
			if is_instance_valid(sound):
				sound.play("wood_shatter", -5.5, 1.0, 0.18)
	var props := HumorProps.blast_props_near($Scenery, pos, 7.5 if heavy else 4.2, 85.0 if heavy else 42.0)
	if is_instance_valid(ambient_life):
		ambient_life.on_explosion(pos, heavy)
	for p: Dictionary in props:
		var pp: Vector3 = p.pos
		if is_instance_valid(troops) and is_instance_valid(troops.effects):
			troops.effects.burst(pp + Vector3.UP * 0.4, bool(p.heavy))
		if is_instance_valid(sound):
			sound.play("ruin_collapse", -4.5, 1.15, 0.20)
		if fog == null or fog.world_visible(pp):
			tactics.add_popup(pp + Vector3.UP * 1.4, TranslationServer.translate("%s СНЕСЕНО!") % str(p.title), Color("#ffaa55"))
		if is_instance_valid(hud):
			hud.add_feed(TranslationServer.translate("%s снесено взрывом!") % str(p.title), Color("#ffaa55"), "blast")

func _on_hud_command(cmd: String) -> void:
	match cmd:
		"attack_move":
			if not selected.is_empty():
				command_mode = "attack_move"
				_set_status("Атака-движение · ЛКМ или ПКМ по точке на карте (Esc — отмена)", Color("#ff9852"), true)
				refresh_panel()
		"hold":
			if not selected.is_empty():
				_cmd_hold(selected)
				if is_instance_valid(sound): sound.play("click", -7.0)
				_set_status("Отряд удерживает позицию", Color("#ffcf72"))
		"stop":
			if not selected.is_empty():
				_cmd_stop(selected)
				if is_instance_valid(sound): sound.play("click", -7.0)
				_set_status("Отряд остановлен")
		"select_screen":
			_handle_army_hotkey(KEY_F1)
		"select_all":
			_handle_army_hotkey(KEY_F2)
		"select_harv":
			_handle_army_hotkey(KEY_F3)
		"jump_event":
			_jump_to_event()

func _on_hud_group(num: int, focus_cam: bool) -> void:
	_handle_group_key(num, false)
	if focus_cam and not selected.is_empty():
		var center := Vector3.ZERO
		for uid in selected:
			center += Vector3(combat.units[uid].pos)
		rig.glide_to(center / float(selected.size()))

func _on_hud_unit(uid: int, filter_kind: bool) -> void:
	var u: Dictionary = combat.units.get(uid, {})
	if not _is_controllable_unit(u):
		return
	if filter_kind:
		selected.clear()
		for other: Dictionary in combat.units.values():
			if _is_controllable_unit(other) and str(other.kind) == str(u.kind):
				selected.append(int(other.id))
	else:
		if selected.size() == 1 and int(selected[0]) == uid:
			rig.glide_to(Vector3(u.pos))
		else:
			selected.assign([uid])
			rig.glide_to(Vector3(u.pos))
	if is_instance_valid(sound): sound.play("click", -8.0)
	_selection_changed()

func _on_environment_damaged(ruin_idx: int, rect: Rect2i, center: Vector3, destroyed: bool) -> void:
	if destroyed:
		DistrictArt.hide_ruin($Scenery, ruin_idx)
		if has_node("Scenery/VegetationPlots"):
			$Scenery/VegetationPlots.clear_footprint(rect)
		if is_instance_valid(troops) and is_instance_valid(troops.effects):
			troops.effects.burst(center + Vector3.UP * 0.5, true)
			troops.effects.spawn_building_collapse(center, Vector2(rect.size) * float(grid.STEP))
		if is_instance_valid(rig):
			rig.shake(0.85, center)
		if is_instance_valid(sound):
			sound.play("ruin_collapse", -2.5, 1.0, 0.25)
			sound.notify_combat(0.5)
		if fog == null or fog.world_visible(center):
			tactics.add_popup(center + Vector3.UP * 1.5, "ЗДАНИЕ ОБРУШЕНО!", Color("#ff9852"))
		if is_instance_valid(hud):
			hud.add_feed("Квартал обрушен артогнём!", Color("#ff9852"), "collapse")
		refresh_panel()
	else:
		if is_instance_valid(troops) and is_instance_valid(troops.effects) and (fog == null or fog.world_visible(center)):
			troops.effects.spawn_rubble_chip(center)
			if is_instance_valid(sound):
				sound.play("hit_armor", -7.5 + sound.atten_for(center), 0.68, 0.14)

func _on_ability_triggered(kind: String, pos: Vector3, team: int) -> void:
	last_event_pos = pos
	var is_rkn_ab := is_instance_valid(economy) and economy.faction_for(team) == 2
	panel.add_ping(pos, Color("#ff3d8b") if (kind == "emp" and is_rkn_ab) else (Color("#4affdf") if kind == "emp" else Color("#ff9852")))
	if kind == "emp":
		if is_rkn_ab:
			if team == local_team:
				fog.add_reveal(pos, 6, 10.0)
				panel.show_message("Протокол 451 активирован: вражеская техника заблокирована и поражена!")
			else:
				panel.show_message("Враг активировал Блокировку 451! Техника и турели под ударом!")
				if is_instance_valid(hud):
					hud.add_feed("Враг применил Блокировку 451!", Color("#ff68a8"), "alert")
			if is_instance_valid(troops) and is_instance_valid(troops.effects):
				troops.effects.spawn_emp_dome(pos, 11.0, Color("#ff3d8b"))
			if is_instance_valid(rig): rig.shake(0.85, pos)
			tactics.add_popup(pos, "БЛОКИРОВКА 451!", Color("#ff4d94"))
		else:
			if team == local_team:
				fog.add_reveal(pos, 6, 10.0)
				panel.show_message("EMP-дроны отключили врагу Wi-Fi и технику!")
			else:
				panel.show_message("Враг применил EMP-дроны! Техника и турели под угрозой!")
				if is_instance_valid(hud):
					hud.add_feed("Враг применил EMP-дроны!", Color("#ff7c68"), "alert")
			if is_instance_valid(troops) and is_instance_valid(troops.effects):
				troops.effects.spawn_emp_dome(pos, 11.5)
			if is_instance_valid(rig): rig.shake(0.85, pos)
			tactics.add_popup(pos, "ВАЙ-ФАЙ ЛЁГ! (EMP)", Color("#4affdf"))
		if is_instance_valid(sound): sound.play("emp", -3.5)
	else:
		if team == local_team:
			panel.show_message("Артудар ЖКХ: плановое отключение вражеской базы!")
		else:
			panel.show_message("ТРЕВОГА: Вражеский артудар ЖКХ по позициям!")
			if is_instance_valid(hud):
				hud.add_feed("ТРЕВОГА: Вражеский артудар ЖКХ!", Color("#ff7c68"), "alert")
		if is_instance_valid(troops) and is_instance_valid(troops.effects):
			troops.effects.spawn_artillery_beacon(pos)
		tactics.add_popup(pos, "ПЛАТЁЖКА ЖКХ!", Color("#ff9852"))
		if is_instance_valid(rig): rig.shake(0.95, pos)
		if is_instance_valid(sound): sound.play("alert", -4.0)

func _actor_title(kind: String, actor: Dictionary) -> String:
	var k: String = str(actor.get("kind", ""))
	if kind == "unit" and combat.DATA.has(k):
		return str(combat.DATA[k].title)
	if kind == "building" and BaseEconomy.DATA.has(k):
		if k == "jammer" and is_instance_valid(grid) and str(grid.map_id) == "arbat":
			return "Саунд-сцена"
		return BaseEconomy.building_title(k, int(actor.get("faction", 0)))
	if kind == "harvester":
		return "Харвестер"
	return "Цель"

func _find_enemy_near(world_pos: Vector3, max_unit_r: float = 2.2, screen_pos: Vector2 = Vector2(-1.0, -1.0)) -> Dictionary:
	var best_score := INF
	var best := {}
	var has_screen := screen_pos.x >= 0.0 and is_instance_valid(rig) and is_instance_valid(rig.camera)
	for u: Dictionary in combat.units.values():
		var uid: int = int(u.id)
		if int(u.team) == local_team or not fog.entity_visible("unit", uid):
			continue
		var up: Vector3 = Vector3(u.pos)
		var d: float = Vector2(up.x - world_pos.x, up.z - world_pos.z).length()
		var scr_d := INF
		if has_screen and not rig.camera.is_position_behind(up + Vector3.UP * 0.75):
			scr_d = rig.camera.unproject_position(up + Vector3.UP * 0.75).distance_to(screen_pos)
		if d <= max_unit_r or scr_d <= 34.0:
			var sc: float = minf(d, scr_d * 0.055)
			if sc < best_score:
				best_score = sc
				best = {"kind": "unit", "id": uid, "actor": u, "pos": up}
	for h: Dictionary in economy.harvesters.values():
		var hid: int = int(h.id)
		if int(h.team) == local_team or not fog.entity_visible("harvester", hid):
			continue
		var hp: Vector3 = Vector3(h.pos)
		var d: float = Vector2(hp.x - world_pos.x, hp.z - world_pos.z).length()
		var scr_d := INF
		if has_screen and not rig.camera.is_position_behind(hp + Vector3.UP * 0.85):
			scr_d = rig.camera.unproject_position(hp + Vector3.UP * 0.85).distance_to(screen_pos)
		if d <= max_unit_r + 0.35 or scr_d <= 36.0:
			var sc: float = minf(d, scr_d * 0.055) + 0.10
			if sc < best_score:
				best_score = sc
				best = {"kind": "harvester", "id": hid, "actor": h, "pos": hp}
	for b: Dictionary in economy.buildings.values():
		var bid: int = int(b.id)
		if int(b.team) == local_team or not fog.entity_visible("building", bid):
			continue
		var bp: Vector3 = combat._motion.target_position(b)
		var sep: float = combat._motion.separation(world_pos, b)
		var scr_d := INF
		if has_screen and not rig.camera.is_position_behind(bp + Vector3.UP * 1.1):
			scr_d = rig.camera.unproject_position(bp + Vector3.UP * 1.1).distance_to(screen_pos)
		if sep <= 1.05 or scr_d <= 42.0:
			var sc: float = minf(sep, scr_d * 0.055) + 0.35
			if sc < best_score:
				best_score = sc
				best = {"kind": "building", "id": bid, "actor": b, "pos": bp}
	return best

func _issue_order(hit: Dictionary, ray: PhysicsRayQueryParameters3D = null, queue_wp: bool = false, screen_pos: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if command_mode == "ability":
		command_mode = ""
		if is_instance_valid(hud): hud.clear_sticky_toast()
		if _cmd_ability(hit.position):
			troops.order_marker(hit.position, true)
			_set_status(TranslationServer.translate("%s применена!") % combat.ability_title(local_team), Color("#4affdf"))
			refresh_panel()
		return
	if selected.is_empty():
		if pick_type == "building" and economy.buildings.has(pick_id) and int(economy.buildings[pick_id].get("team", 0)) == local_team:
			var rcell := grid.world_to_cell(hit.position)
			if _cmd_rally(pick_id, rcell):
				troops.order_marker(grid.cell_center(rcell), false)
				if is_instance_valid(sound): sound.play("order", -7.0)
				_set_status(TranslationServer.translate("Точка сбора установлена · [%d, %d]") % [rcell.x, rcell.y], Color("#66b8ff"))
			else:
				_set_status("Выберите проходимую клетку для точки сбора", Color("#ff8765"))
			return
		if pick_type == "harvester" and economy.harvesters.has(pick_id) and int(economy.harvesters[pick_id].get("team", 0)) == local_team:
			var ruin_idx := _ruin_from_click(hit.position, ray)
			if ruin_idx >= 0:
				if _cmd_h_demo(pick_id, ruin_idx):
					troops.order_marker(grid.ruin_center(ruin_idx), true)
					if is_instance_valid(sound): sound.play("order", -6.0)
					_set_status("Реновация пошла! Жильцов расселим в Новую Москву", Color("#ffd95e"))
				else:
					_set_status("К этой постройке нет проезда для харвестера", Color("#ff8765"))
				return
			var target_cell := grid.world_to_cell(hit.position)
			if grid.kind_at(target_cell) == grid.Tile.LITHIUM and _cmd_h_mine(pick_id, target_cell):
				troops.order_marker(grid.cell_center(target_cell), false)
				if is_instance_valid(sound): sound.play("order", -6.0)
				_set_status("Харвестер направлен на добычу лития", Color("#88f5c8"))
			else:
				_set_status("ПКМ по старому дому — снести под застройку, по литию — добывать", Color("#a8b8b4"))
		return
	var collider: CollisionObject3D = hit.collider
	var target_kind := ""
	var target_id := -1
	var actor := {}
	if collider.has_meta("pick_type"):
		target_kind = str(collider.get_meta("pick_type"))
		target_id = int(collider.get_meta("pick_id"))
		actor = _record(target_kind, target_id)
		# Prefer an enemy overlapping a friendly building apron or right under the cursor
		if not actor.is_empty() and int(actor.get("team", 0)) == local_team:
			var over_enemy := _find_enemy_near(hit.position, 2.2, screen_pos)
			if not over_enemy.is_empty():
				target_kind = str(over_enemy.kind)
				target_id = int(over_enemy.id)
				actor = over_enemy.actor
	else:
		var snap_r := 1.85 if command_mode == "attack_move" else 2.2
		var near_enemy := _find_enemy_near(hit.position, snap_r, screen_pos)
		if not near_enemy.is_empty():
			target_kind = str(near_enemy.kind)
			target_id = int(near_enemy.id)
			actor = near_enemy.actor
	if not target_kind.is_empty() and not actor.is_empty() and fog.entity_visible(target_kind, target_id):
		var enemy: bool = int(actor.get("team", 0)) != local_team
		var mark_pos: Vector3 = combat._motion.target_position(actor)
		if _cmd_target(selected, target_kind, target_id):
			command_mode = ""
			if is_instance_valid(hud): hud.clear_sticky_toast()
			troops.order_marker(mark_pos, enemy)
			if is_instance_valid(sound): sound.play("attack_order" if enemy else "order", -5.0 if enemy else -6.0)
			_bark(enemy)
			if enemy:
				_set_status(TranslationServer.translate("Атака цели: %s") % _actor_title(target_kind, actor), Color("#ff795e"))
			else:
				_set_status("Сеньор-инженер пошёл фиксить баги", Color("#6ef0ba"))
			return
		elif enemy:
			status.text = "Для атаки этого бойца выберите вооружённый отряд"
			return
		# Clicked on a friendly unit/building with combat units selected: treat click as a ground move order.
	if mission_spec_op_mode and not hack_modal_open and is_instance_valid(economy):
		for m: Dictionary in economy.metro_points:
			var midx: int = int(m.idx)
			if int(m.owner) == local_team or spec_op_hacked_terminals.has(midx):
				continue
			var mpos := Vector3(m.pos)
			if hit.position.distance_to(mpos) <= 3.2:
				spec_op_hack_dismissed.erase(midx)
				var friendly_close := false
				var enemy_close := false
				for u: Dictionary in combat.units.values():
					var ud := Vector3(u.pos).distance_to(mpos)
					if int(u.team) == local_team and ud <= 5.5:
						friendly_close = true
					elif int(u.team) != local_team and ud <= 6.2:
						enemy_close = true
				if friendly_close and not enemy_close:
					_open_terminal_hack(midx)
					return
				var approach_cell: Vector2i = _scouting_approach(Vector2i(m.cell))
				if approach_cell != NO_CELL and _cmd_move(selected, approach_cell, queue_wp):
					command_mode = ""
					if is_instance_valid(hud): hud.clear_sticky_toast()
					troops.order_marker(mpos, false)
					if is_instance_valid(sound): sound.play("order", -6.0)
					_bark(false)
					return
	var cell := grid.world_to_cell(hit.position)
	var exploring := grid.is_inside(cell) and not fog.cell_visible(cell)
	if grid.is_inside(cell) and not grid.is_walkable(cell):
		var snapped := _nearest_walkable_approach(cell, 4)
		if snapped != NO_CELL:
			cell = snapped
	var is_amove := command_mode == "attack_move"
	command_mode = ""
	if is_instance_valid(hud): hud.clear_sticky_toast()
	var moved: bool = _cmd_amove(selected, cell, queue_wp) if is_amove else _cmd_move(selected, cell, queue_wp)
	if moved:
		troops.order_marker(grid.cell_center(cell), is_amove)
		if is_instance_valid(sound): sound.play("attack_order" if is_amove else "order", -7.0)
		_bark(is_amove)
		status.text = TranslationServer.translate("Добавлена точка маршрута [%d, %d]") % [cell.x, cell.y] if queue_wp else (TranslationServer.translate("Атака-движение · [%d, %d]") % [cell.x, cell.y] if is_amove else ("Отряд ушёл ловить сеть в туман" if exploring else TranslationServer.translate("Отряд движется · клетка [%d, %d]") % [cell.x,cell.y]))
	else:
		_set_status("Выберите другую точку для разведки" if exploring else "До этой клетки нет прохода", Color("#ff8765"))

func _nearest_walkable_approach(goal: Vector2i, max_radius: int = 4) -> Vector2i:
	var start_cell := NO_CELL
	for uid: int in selected:
		var u: Dictionary = combat.units.get(uid, {})
		if not u.is_empty():
			var uc: Vector2i = grid.world_to_cell(Vector3(u.pos))
			if grid.is_walkable(uc):
				start_cell = uc
				break
	for radius in range(1, max_radius + 1):
		var cands: Array[Vector2i] = []
		for z in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				if maxi(absi(x), absi(z)) != radius:
					continue
				var cand := goal + Vector2i(x, z)
				if grid.is_walkable(cand):
					cands.append(cand)
		if cands.is_empty():
			continue
		cands.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var sa := Vector2(a - goal).length_squared()
			var sb := Vector2(b - goal).length_squared()
			if start_cell != NO_CELL:
				sa += Vector2(a - start_cell).length_squared() * 0.08
				sb += Vector2(b - start_cell).length_squared() * 0.08
			return sa < sb)
		var sw: Vector3 = grid.cell_center(start_cell) if start_cell != NO_CELL else Vector3.ZERO
		for cand: Vector2i in cands:
			if start_cell == NO_CELL or not grid.find_path(sw, grid.cell_center(cand)).is_empty():
				return cand
	return NO_CELL

func _scouting_approach(goal: Vector2i) -> Vector2i:
	return _nearest_walkable_approach(goal, 4)

func _place(cell: Vector2i) -> void:
	var anchor := preview_anchor(cell,tool)
	var check := _assess_site(anchor)
	if not check.ok:
		_set_status(check.reason, Color("#ff8765"), true)
		return
	var kind := tool
	if not _cmd_place(kind,anchor):
		_set_status(economy.notice, Color("#ff8765"), true)
		return
	if is_instance_valid(sound): sound.play("slab" if kind == "slab" else "build", -6.5 if kind == "slab" else -5.0)
	base.sync()
	if kind in ["slab", "wall", "mine"]:
		_set_status(TranslationServer.translate("%s размещена · можно продолжать установку или ПКМ для отмены") % BaseEconomy.DATA[kind].title, Color("#88f5c8"), true)
	else:
		cancel_tool()
		for b: Dictionary in economy.buildings.values():
			if b.rect.position == anchor and b.kind == kind:
				pick_id = b.id
				pick_type = "building"
				break
		_set_status(TranslationServer.translate("Начато строительство · %s") % BaseEconomy.DATA[kind].title, Color("#88f5c8"))

func reset_route() -> void:
	queries.clear()
	start_cell = NO_CELL
	finished = false
	trace.multimesh.instance_count = 0
	origin_marker.hide()
	end_marker.hide()
	status.text = FIRST_PROMPT

func choose_cell(cell: Vector2i) -> void:
	if not fog.cell_visible(cell):
		status.text = "Для осмотра местности нужен обзор"
		return
	if not grid.is_inside(cell) or not grid.is_walkable(cell):
		var names := {
			"kremlin": "Московский Кремль · парковка строго по пропускам с 1485 года",
			"basil": "Собор Василия Блаженного · ловит 5G, благодать и три автобуса туристов",
			"gum": "ГУМ · пломбир за 150 кр., лития по талонам не завезли",
			"mausoleum": "Мавзолей · открыто до 13:00, далее перерыв на вечность",
			"vysotka": "Сталинская высотка · студия от 90 млн кр., вид на пробки включён",
			"pavilion": "Павильон у Патриарших · 5G-вышка в плену глушилки ТСЖ",
			"krylov": "Памятник Крылову · басня о лебеде, самокате и ипотеке",
			"cafe_row": "Малая Бронная · лавандовый раф по цене половины аренды",
			"mid_tower": "Высотка МИДа · в лифтах бережно хранится 1998 год",
			"arbat_stage": "Сцена Старого Арбата · штраф за каждый децибел после 23:00",
			"city_fed": "Башня «Федерация» · майнинг-ферма и йога на 92-м этаже",
			"city_evo": "Башня «Эволюция» · закручена строго по спирали выгорания",
			"city_mercury": "Башня «Меркурий» · золотой фасад на годовых бонусах",
			"city_datacenter": "Дата-центр Сити · кулеры гудят громче совести и ипотеки",
			"zil_tower40": "Долгострой «ЗИЛ-40» · сдача ключей перенесена в вечность",
			"zil_crane": "Башенный кран ЗИЛа · исправно поднимает цены на бетон",
			"zil_hall": "Цех ЗИЛа · святилище каршерингов и синей изоленты",
			"mkad_ikea": "Гипермаркет у МКАДа · выход строго через лабиринт штор и тефтели",
			"mkad_secret_lab": "Секретная лаборатория БД-14 · здесь расшифровывают флешку учёного",
			"mkad_warehouse": "Склад-терминал МКАДа · три тысячи палет и ни одной накладной",
			"vdnh_arch": "Арка ВДНХ · вход по QR-коду с позапрошлого лета",
			"vdnh_fountain": "Фонтан «Дружба тарифов» · бьёт прямо в сердце кошелька",
			"vdnh_rocket": "Ракета «Восток» · прогревает двигатели на случай новых квитанций",
			"ostankino_tower": "Останкинская башня · раздаёт Wi-Fi, ток-шоу и лёгкую тревогу",
			"ostankino_studio": "Телецентр Останкино · прямой эфир отложен по техническим причинам",
			"msu_main": "Главное здание МГУ · шпиль достаёт до пробок на Садовом",
			"msu_overlook": "Смотровая Воробьёвых гор · панорамный вид на горящий дедлайн",
			"kremlin_spasskaya": "Спасская башня · куранты отбивают время до конца спринта",
			"kremlin_basil": "Собор на площади · туристов всё ещё больше, чем юнитов",
			"ai_citadel": "Цитадель Роскомнадзор-тян · сердце вечного капремонта и блокировок"
		}
		var info_msg := "Проезд закрыт · выберите соседнюю улицу"
		if grid.kind_at(cell) == grid.Tile.WATER:
			if map_id == "patriki":
				info_msg = "Патриарший пруд · лебеди на месте, самокатам вход воспрещён"
			elif map_id == "ostankino":
				info_msg = "Останкинский пруд · вброд не пройти, ищите мост"
			else:
				info_msg = "Москва-река · вброд только после корпоратива, ищите мост"
		else:
			for id: String in grid.landmark_plots:
				if grid.landmark_plots[id].has_point(cell):
					info_msg = str(names.get(id, "Ориентир района · проезд закрыт"))
					break
		_set_status(info_msg, Color("#ffd95e"))
		return
	if start_cell == NO_CELL or finished:
		start_cell = cell
		finished = false
		end_marker.hide()
		trace.multimesh.instance_count = 0
		origin_marker.position = grid.cell_center(cell) + Vector3.UP * 0.17
		origin_marker.show()
		status.text = TranslationServer.translate("Старт [%d, %d] · теперь укажите конечную клетку") % [cell.x, cell.y]
		return
	if cell == start_cell:
		status.text = "Начало и конец совпадают · выберите другую клетку"
		return
	var path := grid.find_path(grid.cell_center(start_cell), grid.cell_center(cell))
	for point in path:
		if not fog.cell_visible(grid.world_to_cell(point)):
			status.text = "Часть маршрута за пределами обзора"
			return
	if path.size() < 2:
		status.text = "Между этими клетками нет прохода · выберите другую цель"
		return
	var distance := draw_route(path)
	end_marker.position = path[-1] + Vector3.UP * 0.17
	end_marker.show()
	finished = true
	status.text = TranslationServer.translate("Маршрут %.1f м  ·  %d клеток  ·  ЛКМ — начать новый") % [distance, path.size()]

func draw_route(path: PackedVector3Array) -> float:
	var total := 0.0
	trace.multimesh.instance_count = path.size() - 1
	for i in range(path.size() - 1):
		var delta := path[i + 1] - path[i]
		var length := delta.length()
		total += length
		var basis := Basis(Vector3.UP, atan2(delta.x, delta.z))
		basis *= Basis.from_scale(Vector3(0.15, 0.05, length + 0.04))
		var mid := (path[i + 1] + path[i]) * 0.5 + Vector3.UP * 0.15
		trace.multimesh.set_instance_transform(i, Transform3D(basis, mid))
	return total


# ================================================================ PvP
func _is_guest() -> bool:
	return pvp_mode and not pvp_is_host


func _send_cmd(d: Dictionary) -> void:
	if is_instance_valid(pvp_client):
		pvp_client.send_cmd({"d": Codec.enc(d)})


func _ev(name_: String, args: Array) -> void:
	if is_instance_valid(pvp_client):
		pvp_client.send_ev({"d": Codec.enc({"s": name_, "a": args})})


func _cmd_move(ids: Array, cell: Vector2i, queue_wp: bool = false) -> bool:
	if _is_guest():
		if ids.is_empty() or not grid.is_walkable(cell):
			return false
		_send_cmd({"a": "move", "ids": ids.duplicate(), "cell": cell, "q": queue_wp})
		return true
	return combat.command_move(ids, cell, queue_wp, local_team)


func _cmd_amove(ids: Array, cell: Vector2i, queue_wp: bool = false) -> bool:
	if _is_guest():
		if ids.is_empty() or not grid.is_walkable(cell):
			return false
		_send_cmd({"a": "amove", "ids": ids.duplicate(), "cell": cell, "q": queue_wp})
		return true
	return combat.command_attack_move(ids, cell, queue_wp, local_team)


func _cmd_target(ids: Array, kind: String, id: int) -> bool:
	if _is_guest():
		if ids.is_empty() or _record(kind, id).is_empty():
			return false
		_send_cmd({"a": "target", "ids": ids.duplicate(), "k": kind, "id": id})
		return true
	var ok_t: bool = combat.command_target(ids, kind, id, local_team)
	if not ok_t and kind == "building" and economy.buildings.has(id) and bool(economy.buildings[id].get("repair_target", false)):
		_set_status("Только механик (Сеньор-инженер) может починить главный фидер!", Color("#ffd95e"))
	return ok_t


func _cmd_stop(ids: Array) -> void:
	if _is_guest():
		_send_cmd({"a": "stop", "ids": ids.duplicate()})
	else:
		combat.command_stop(ids, local_team)


func _cmd_hold(ids: Array) -> void:
	if _is_guest():
		_send_cmd({"a": "hold", "ids": ids.duplicate()})
	else:
		combat.command_hold(ids, local_team)


func _cmd_rally(bid: int, cell: Vector2i) -> bool:
	if _is_guest():
		var b: Dictionary = economy.buildings.get(bid, {})
		if b.is_empty() or int(b.team) != local_team or not grid.is_walkable(cell):
			return false
		_send_cmd({"a": "rally", "b": bid, "cell": cell})
		return true
	return combat.set_rally(bid, cell, local_team)


func _cmd_ability(pos: Vector3) -> bool:
	if _is_guest():
		if not combat.can_use_ability(local_team):
			return false
		combat.ability_cd[local_team] = combat.ability_cooldown_max(local_team)
		_send_cmd({"a": "ability", "pos": pos})
		return true
	return combat.use_ability(pos, local_team)


func _cmd_train(kind: String) -> bool:
	if _is_guest():
		if not combat.train_reason(kind, local_team).is_empty():
			return false
		_send_cmd({"a": "train", "k": kind})
		return true
	return combat.train(kind, local_team)


func _cmd_harvester() -> bool:
	if _is_guest():
		_send_cmd({"a": "harv"})
		return true
	return economy.order_harvester(local_team)


func _cmd_upgrade(key: String) -> bool:
	if _is_guest():
		if int(economy.balances[local_team]) < int(economy.UPGRADES[key].cost) or economy.upgrades[local_team].has(key):
			return false
		_send_cmd({"a": "upgrade", "k": key})
		return true
	return economy.buy_upgrade(key, local_team)


func _cmd_place(kind: String, anchor: Vector2i) -> bool:
	if _is_guest():
		if not bool(economy.assess(kind, anchor, local_team).ok):
			return false
		_send_cmd({"a": "place", "k": kind, "at": anchor})
		return true
	return economy.place(kind, anchor, local_team)


func _do_repair(bid: int) -> void:
	if _is_guest():
		_send_cmd({"a": "repair", "id": bid})
	else:
		economy.toggle_repair(bid, local_team)
	refresh_panel()


func _cmd_sell(bid: int) -> int:
	if _is_guest():
		_send_cmd({"a": "sell", "id": bid})
		return 1
	return economy.sell_building(bid, local_team)


func _cmd_h_mine(hid: int, cell: Vector2i) -> bool:
	if _is_guest():
		_send_cmd({"a": "hmine", "id": hid, "cell": cell})
		return true
	return economy.command_harvester_mine(hid, cell)


func _cmd_h_demo(hid: int, idx: int) -> bool:
	if _is_guest():
		_send_cmd({"a": "hdemo", "id": hid, "idx": idx})
		return true
	return economy.command_harvester_demolish(hid, idx)


func _setup_pvp() -> void:
	status.text = TranslationServer.translate("PvP 1×1 · соперник: %s") % pvp_opponent_name
	if not is_instance_valid(pvp_client):
		return
	pvp_client.cmd_received.connect(_on_pvp_cmd)
	pvp_client.snap_received.connect(_on_pvp_snap)
	pvp_client.ev_received.connect(_on_pvp_ev)
	pvp_client.chat_received.connect(_on_pvp_chat)
	pvp_client.peer_left.connect(_on_pvp_peer_left)
	pvp_client.disconnected.connect(_on_pvp_disconnected)
	if not pvp_is_host:
		base.interpolate_remote = true
		troops.interpolate_remote = true
		_send_cmd({"a": "ready"})
		return
	combat.fired.connect(func(o: Vector3, t: Vector3, w: String, f: int) -> void: _ev("fired", [o, t, w, f]))
	combat.exploded.connect(func(p: Vector3, h: bool) -> void: _ev("exploded", [p, h]))
	combat.unit_ready.connect(func(tm: int, k: String) -> void: if tm != local_team: _ev("unit_ready", [tm, k]))
	combat.unit_promoted.connect(func(uid: int, rk: int, p: Vector3) -> void: _ev("promoted", [uid, rk, p]))
	combat.ability_triggered.connect(func(k: String, p: Vector3, tm: int) -> void: _ev("ability", [k, p, tm]))
	combat.vehicle_wrecked.connect(func(p: Vector3, y: float, h: bool) -> void: _ev("wreck", [p, y, h]))
	combat.building_collapsed.connect(func(c: Vector3, e: Vector2) -> void: _ev("collapse", [c, e]))
	combat.infantry_blasted.connect(func(p: Vector3, d: Vector3, f: int) -> void: _ev("blasted", [p, d, f]))
	combat.artillery_incoming.connect(func(p: Vector3) -> void: _ev("shell", [p]))
	combat.attacked.connect(func(tm: int, p: Vector3) -> void:
		var now_ms: int = Time.get_ticks_msec()
		if tm != local_team and now_ms - _last_attack_ev_ms > 1200:
			_last_attack_ev_ms = now_ms
			_ev("attacked", [tm, p]))
	combat.attacker_spotted.connect(func(p: Vector3, tm: int) -> void: if tm != local_team: _ev("spotted", [p, tm]))
	economy.ruin_cleared.connect(func(i: int, r: Rect2i, c: Vector3, tm: int) -> void: _ev("ruin", [i, r, c, tm]))
	economy.metro_captured.connect(func(i: int, o: int, p: Vector3) -> void: _ev("metro", [i, o, p]))
	economy.crate_picked.connect(func(cid: int, tm: int, txt: String, p: Vector3) -> void: _ev("crate", [cid, tm, txt, p]))
	economy.credits_delivered.connect(func(tm: int, amt: int, p: Vector3) -> void: if tm != local_team: _ev("credits", [tm, amt, p]))
	economy.building_finished.connect(func(tm: int, k: String) -> void: if tm != local_team: _ev("built", [tm, k]))
	economy.mine_detonated.connect(func(p: Vector3, tm: int) -> void: _ev("mine", [p, tm]))
	economy.team_notice.connect(func(tm: int, txt: String) -> void: if tm != local_team: _ev("notice", [txt]))


func _advance_pvp(delta: float) -> void:
	_pvp_elapsed += delta
	commander.elapsed += delta
	if pvp_is_host:
		if not _peer_ready:
			_wait_peer += delta
			status.text = "PvP · ждём загрузку соперника…"
			if _wait_peer > 25.0:
				_peer_ready = true
			base.sync()
			troops.sync(selected)
			return
		economy.advance(delta)
		combat.advance(delta)
		if economy.metro_engineer_only_team0 and not match_over:
			_m2_weld_fx_cd -= delta
			_m2_need_eng_hint_cd = maxf(0.0, _m2_need_eng_hint_cd - delta)
			var any_need_eng := false
			for mp_r: Dictionary in economy.metro_points:
				if bool(mp_r.get("needs_engineer", false)):
					any_need_eng = true
				if _m2_weld_fx_cd <= 0.0 and int(mp_r.owner) != local_team and int(mp_r.capturing_team) == local_team and float(mp_r.progress) > 0.01:
					var mpos_r: Vector3 = Vector3(mp_r.pos)
					for eu_r: Dictionary in combat.units.values():
						if int(eu_r.team) == local_team and str(eu_r.kind) == "engineer" and Vector3(eu_r.pos).distance_squared_to(mpos_r) <= 27.0:
							var dv_r: Vector3 = mpos_r - Vector3(eu_r.pos)
							if dv_r.x * dv_r.x + dv_r.z * dv_r.z > 0.04:
								eu_r.yaw = atan2(dv_r.x, dv_r.z)
							combat.fired.emit(Vector3(eu_r.pos) + Vector3.UP * 0.87, mpos_r + Vector3.UP * 1.15, "repair", economy.color_for(local_team))
			if _m2_weld_fx_cd <= 0.0:
				_m2_weld_fx_cd = 0.50
			if any_need_eng and _m2_need_eng_hint_cd <= 0.0:
				_set_status("Подведите Сеньор-инженера — только механик починит этот узел!", Color("#ffd95e"))
				_m2_need_eng_hint_cd = 12.0
	else:
		economy.guest_extrapolate(delta)
		combat.guest_extrapolate(delta)
		if not _got_snap:
			_ready_cd -= delta
			if _ready_cd <= 0.0:
				_ready_cd = 0.5
				_send_cmd({"a": "ready"})
	fog.tick_reveals(delta)
	sight_time -= delta
	if sight_time <= 0.0:
		fog.refresh()
		sight_time = 0.12
	for i in range(selected.size() - 1, -1, -1):
		if not combat.units.has(selected[i]) or combat.units[selected[i]].team != local_team:
			selected.remove_at(i)
	if pick_type != "" and not fog.entity_visible(pick_type, pick_id):
		pick_id = selected[0] if not selected.is_empty() else -1
		pick_type = "unit" if pick_id >= 0 else ""
	base.sync()
	troops.sync(selected)
	if is_instance_valid(ambient_life):
		ambient_life.advance(delta)
	if pvp_is_host:
		_check_outcome()
		_snap_accum += delta
		if _snap_accum >= 0.125 and not match_over:
			_snap_accum = 0.0
			_send_snapshot()


func _send_snapshot() -> void:
	_snap_n += 1
	var slow: bool = _snap_n % 4 == 1
	var br: Array = []
	for st: Dictionary in grid.bridge_state:
		br.append([float(st.hp), bool(st.broken), float(st.rebuild_cd)])
	var snap: Dictionary = {"eco": economy.export_snapshot(slow), "cmb": combat.export_snapshot(), "br": br,
		"rn": grid.demolished_ruins.keys(), "dt": 0.125}
	pvp_client.send_snap({"d": Codec.enc(snap)})


func _on_pvp_snap(msg: Dictionary) -> void:
	if pvp_is_host or match_over:
		return
	var s: Dictionary = Codec.dec(msg.get("d", {}))
	if not s.has("eco"):
		return
	_got_snap = true
	var dt: float = float(s.dt)
	economy.apply_snapshot(s.eco, dt)
	combat.apply_snapshot(s.cmb, dt)
	var br: Array = s.br
	for i in mini(br.size(), grid.bridge_state.size()):
		var st: Dictionary = grid.bridge_state[i]
		var want_broken: bool = bool(br[i][1])
		if want_broken and not bool(st.broken):
			st.hp = 1.0
			grid.damage_bridge(i, 1.0)
		elif not want_broken and bool(st.broken):
			grid.repair_bridge(i)
		st.hp = float(br[i][0])
		st.rebuild_cd = float(br[i][2])
	for idx_v: Variant in (s.rn as Array):
		var idx: int = int(idx_v)
		if not grid.demolished_ruins.has(idx):
			grid.demolish_ruin(idx)
			DistrictArt.hide_ruin($Scenery, idx)


func _on_pvp_cmd(msg: Dictionary) -> void:
	if not pvp_is_host or match_over:
		return
	var c: Dictionary = Codec.dec(msg.get("d", {}))
	var tm := 1
	var ids: Array = []
	for raw_id: Variant in (c.get("ids", []) as Array):
		ids.append(int(raw_id))
	match str(c.get("a", "")):
		"ready":
			_peer_ready = true
		"move":
			combat.command_move(ids, c.cell, bool(c.q), tm)
		"amove":
			combat.command_attack_move(ids, c.cell, bool(c.q), tm)
		"target":
			combat.command_target(ids, str(c.k), int(c.id), tm)
		"stop":
			combat.command_stop(ids, tm)
		"hold":
			combat.command_hold(ids, tm)
		"rally":
			combat.set_rally(int(c.b), c.cell, tm)
		"ability":
			combat.use_ability(c.pos, tm)
		"train":
			combat.train(str(c.k), tm)
		"harv":
			economy.order_harvester(tm)
		"upgrade":
			economy.buy_upgrade(str(c.k), tm)
		"place":
			economy.place(str(c.k), c.at, tm)
			base.sync()
		"repair":
			economy.toggle_repair(int(c.id), tm)
		"sell":
			economy.sell_building(int(c.id), tm)
			base.sync()
		"hmine":
			var h1: Dictionary = economy.harvesters.get(int(c.id), {})
			if not h1.is_empty() and int(h1.team) == tm:
				economy.command_harvester_mine(int(c.id), c.cell)
		"hdemo":
			var h2: Dictionary = economy.harvesters.get(int(c.id), {})
			if not h2.is_empty() and int(h2.team) == tm:
				economy.command_harvester_demolish(int(c.id), int(c.idx))


func _on_pvp_ev(msg: Dictionary) -> void:
	if pvp_is_host:
		return
	var ev: Dictionary = Codec.dec(msg.get("d", {}))
	var a: Array = ev.get("a", [])
	match str(ev.get("s", "")):
		"fired":
			combat.fired.emit(a[0], a[1], str(a[2]), int(a[3]))
		"exploded":
			combat.exploded.emit(a[0], bool(a[1]))
		"unit_ready":
			combat.unit_ready.emit(int(a[0]), str(a[1]))
		"promoted":
			combat.unit_promoted.emit(int(a[0]), int(a[1]), a[2])
		"ability":
			combat.ability_triggered.emit(str(a[0]), a[1], int(a[2]))
		"wreck":
			combat.vehicle_wrecked.emit(a[0], float(a[1]), bool(a[2]))
		"collapse":
			combat.building_collapsed.emit(a[0], a[1])
		"blasted":
			combat.infantry_blasted.emit(a[0], a[1], int(a[2]))
		"shell":
			combat.artillery_incoming.emit(a[0])
		"attacked":
			combat.attacked.emit(int(a[0]), a[1])
		"spotted":
			combat.attacker_spotted.emit(a[0], int(a[1]))
		"ruin":
			economy.ruin_cleared.emit(int(a[0]), a[1], a[2], int(a[3]))
		"metro":
			economy.metro_captured.emit(int(a[0]), int(a[1]), a[2])
		"crate":
			economy.crate_picked.emit(int(a[0]), int(a[1]), str(a[2]), a[3])
		"credits":
			economy.credits_delivered.emit(int(a[0]), int(a[1]), a[2])
		"built":
			economy.building_finished.emit(int(a[0]), str(a[1]))
		"mine":
			economy.mine_detonated.emit(a[0], int(a[1]))
		"notice":
			economy._notify(str(a[0]))
		"end":
			if not match_over:
				_finish_match(int(a[0]) == local_team)


func _on_pvp_peer_left() -> void:
	if match_over:
		return
	panel.show_message("Соперник вышел из матча — техническая победа!")
	_finish_match(true)


func _on_pvp_disconnected(reason: String) -> void:
	if match_over:
		return
	panel.show_message(reason)
	_finish_match(false)


func _build_pvp_chat() -> void:
	var box := Panel.new()
	box.name = "PvpChatPanel"
	box.position = Vector2(24, 24)
	box.size = Vector2(300, 214)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.066, 0.095, 0.106, 0.88)
	st.border_width_left = 3
	st.border_color = Color("#98d5bd")
	box.add_theme_stylebox_override("panel", st)
	$SurveyUI.add_child(box)
	var head := Label.new()
	head.position = Vector2(12, 7)
	head.size = Vector2(276, 18)
	head.text = TranslationServer.translate("PvP 1×1 · против: %s") % pvp_opponent_name
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", Color("#98d5bd"))
	box.add_child(head)
	_chat_box = Label.new()
	_chat_box.position = Vector2(12, 28)
	_chat_box.size = Vector2(276, 104)
	_chat_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_box.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_chat_box.clip_text = true
	_chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_box.add_theme_font_size_override("font_size", 11)
	_chat_box.add_theme_color_override("font_color", Color("#e8e4d3"))
	_chat_box.text = "Enter — написать · кнопки ниже — быстрые фразы"
	box.add_child(_chat_box)
	_chat_input = LineEdit.new()
	_chat_input.position = Vector2(12, 136)
	_chat_input.size = Vector2(276, 24)
	_chat_input.placeholder_text = "Enter — чат"
	_chat_input.max_length = 120
	_chat_input.add_theme_font_size_override("font_size", 12)
	_chat_input.text_submitted.connect(func(txt: String) -> void:
		_send_chat(txt)
		_chat_input.clear()
		_chat_input.release_focus())
	_chat_input.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			_chat_input.release_focus()
			_chat_input.accept_event())
	box.add_child(_chat_input)
	for i in PVP_TAUNTS.size():
		var b := Button.new()
		b.text = PVP_TAUNTS[i]
		b.position = Vector2(12 + (i % 2) * 140, 166 + (i / 2) * 22)
		b.size = Vector2(136, 20)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 10)
		var phrase: String = PVP_TAUNTS[i]
		b.pressed.connect(func() -> void: _send_chat(phrase))
		box.add_child(b)


func _send_chat(txt: String) -> void:
	var t: String = txt.strip_edges()
	if t.is_empty() or not is_instance_valid(pvp_client):
		return
	pvp_client.send_chat(t)


func _on_pvp_chat(from_team: int, text: String) -> void:
	var who: String = "Вы" if from_team == local_team else pvp_opponent_name
	_chat_log.append({"w": who, "x": text})
	while _chat_log.size() > 7:
		_chat_log.pop_front()
	if is_instance_valid(_chat_box):
		var lines := PackedStringArray()
		for e: Dictionary in _chat_log:
			lines.append("%s: %s" % [e.w, e.x])
		_chat_box.text = "\n".join(lines)
	if from_team != local_team:
		panel.show_message("%s: %s" % [pvp_opponent_name, text])
		if is_instance_valid(sound):
			sound.play("click", -6.0)


func _focus_chat() -> void:
	if is_instance_valid(_chat_input):
		_chat_input.grab_focus()


func apply_cel_mode(mode: int) -> void:
	cel_mode = clampi(mode, CelStyle.MODE_PBR, CelStyle.MODE_TOON_OUTLINE)
	CelStyle.apply_to_district(self, cel_mode)
	if is_instance_valid(pause_menu):
		pause_menu.set_cel_mode(cel_mode)


func _on_troops_child_added(ch: Node) -> void:
	if cel_mode != CelStyle.MODE_PBR and is_instance_valid(ch) and str(ch.name).begins_with("Unit_"):
		CelStyle.apply_to_node.call_deferred(ch, cel_mode, false)


func _on_base_child_added(ch: Node) -> void:
	if cel_mode != CelStyle.MODE_PBR and is_instance_valid(ch):
		var cname := str(ch.name)
		if cname.begins_with("Building_") or cname.begins_with("Harvester_"):
			CelStyle.apply_to_node.call_deferred(ch, cel_mode, true)
