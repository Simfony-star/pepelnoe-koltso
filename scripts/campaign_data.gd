extends RefCounted

# Campaign bible data: 11 CO characters, 13 unique Moscow missions,
# metro-map layout, tactical briefings, and mid-battle radio scripts.

const CHARACTERS := {
	"max": {
		"name": "Макс Волков",
		"role": "Координатор Синдиката · отвечает за курьерские узлы и связь",
		"faction": 0,
		"color": Color("#5cb8ff"),
		"portrait": "res://assets/campaign/portraits/max_timlid.jpg",
		"pitch": 1.04
	},
	"alisa": {
		"name": "Алиса Соколова",
		"role": "Старший техник · специалист по электронике и взлому шлюзов",
		"faction": 0,
		"color": Color("#4ef2e0"),
		"portrait": "res://assets/campaign/portraits/alisa_barista.jpg",
		"pitch": 1.24
	},
	"serega": {
		"name": "Серёга Громов",
		"role": "Командир разведки · ведёт мобильные группы по кварталам",
		"faction": 0,
		"color": Color("#7fd6ff"),
		"portrait": "res://assets/campaign/portraits/serega_courier.jpg",
		"pitch": 0.94
	},
	"igor": {
		"name": "Комендант Игорь",
		"role": "Командир сектора Ордена · отвечает за оборону узлов города",
		"faction": 1,
		"color": Color("#ff9852"),
		"portrait": "res://assets/campaign/portraits/igor_komendant.jpg",
		"pitch": 0.84
	},
	"galina": {
		"name": "Галина Петровна",
		"role": "Управляющая периметром · отвечает за снабжение и дисциплину",
		"faction": 1,
		"color": Color("#ff6f52"),
		"portrait": "res://assets/campaign/portraits/galina_petrovna.jpg",
		"pitch": 1.12
	},
	"dimon": {
		"name": "Димон Краснов",
		"role": "Старший механик Ордена · инженер тяжёлых укреплений",
		"faction": 1,
		"color": Color("#ffb86c"),
		"portrait": "res://assets/campaign/portraits/dimon_perforator.jpg",
		"pitch": 0.90
	},
	"mosadmin": {
		"name": "Контур «РКН»",
		"role": "Автономный комплекс изоляции · протокол полной блокировки",
		"faction": 2,
		"color": Color("#a8f26b"),
		"portrait": "res://assets/campaign/portraits/mos_admin.jpg",
		"pitch": 1.28
	},
	"lena": {
		"name": "Лена Волгина",
		"role": "Офицер радиоперехвата · ведёт взлом узлов связи",
		"faction": 0,
		"color": Color("#78d6ff"),
		"portrait": "res://assets/campaign/portraits/lena_net.jpg",
		"pitch": 1.32
	},
	"kostya": {
		"name": "Костя Орлов",
		"role": "Командир колонн снабжения · знает все трассы за МКАДом",
		"faction": 0,
		"color": Color("#4aa8ff"),
		"portrait": "res://assets/campaign/portraits/kostya_bebop.jpg",
		"pitch": 0.96
	},
	"gennady": {
		"name": "Геннадий Петров",
		"role": "Старший инженер БТИ · хранитель схем коммуникаций и Д-6",
		"faction": 1,
		"color": Color("#f5a342"),
		"portrait": "res://assets/campaign/portraits/gennady_bti.jpg",
		"pitch": 0.78
	},
	"rila": {
		"name": "Инспектор Рила",
		"role": "Эксперт спецсвязи · покинула закрытый контур контроля",
		"faction": 2,
		"color": Color("#8fa9ff"),
		"portrait": "res://assets/campaign/portraits/rila_proxy.jpg",
		"pitch": 1.08
	}
}

const MISSIONS: Array[Dictionary] = [
	# ==================== СИНЯЯ ВЕТКА · СИНДИКАТ САМОКАТА ====================
	{
		"id": "z1",
		"code": "Z1",
		"faction": 0,
		"index": 0,
		"title": "Связь на Патриарших",
		"location": "Патриаршие пруды",
		"station": "Патриаршие",
		"biome": "Исторический бульвар · Закат",
		"mission_type": "sabotage",
		"mission_type_label": "ЗАЧИСТКА И СВЯЗЬ",
		"unlock_hint": "Старт: Хаб курьеров, самокатчики и зачистка глушилок",
		"primary_objective": "Уничтожить 3 глушилки связи Ордена",
		"star_par_seconds": 360.0,
		"star_max_losses": 6,
		"scouts_target": 5,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks"], "units": ["scout", "survivor"], "upgrades": [], "ability": false, "no_base": false, "enemy_no_base": true, "starting_units": ["scout", "scout", "scout"], "enemy_starting_units": []},
		"balance": {"player_credits": 1200, "enemy_credits": 0},
		"map_id": "patriki",
		"difficulty": 0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z1_patriki.jpg",
		"map_pos": Vector2(216, 76),
		"label_align": "left",
		"cast": ["max", "alisa", "serega", "galina", "dimon"],
		"summary": "Патриаршие в радиомолчании: Орден перекрыл квартал и включил глушилки 5G. Уничтожьте 3 станции подавления и верните Синдикату управление сектором.",
		"landmarks": "Пруд, павильон с 5G-вышкой, бетонные баррикады и переулки Бронной",
		"gags": "Посты перекрытия, вышки связи под охраной, аварийные линии",
		"jammers": [
			{"cell": Vector2i(24, 8), "guards": [["survivor", Vector2i(23, 10)], ["survivor", Vector2i(26, 10)]]},
			{"cell": Vector2i(18, 37), "guards": [["survivor", Vector2i(17, 36)], ["survivor", Vector2i(20, 36)], ["survivor", Vector2i(19, 39)]]},
			{"cell": Vector2i(39, 38), "guards": [["survivor", Vector2i(38, 37)], ["survivor", Vector2i(41, 38)], ["survivor", Vector2i(39, 40)]]}
		],
		"tower_guards": [
			[["survivor", Vector2i(26, 15)], ["survivor", Vector2i(30, 15)]],
			[["survivor", Vector2i(37, 19)], ["survivor", Vector2i(38, 21)]]
		],
		"objectives": [
			["jammers", "Осн.: Уничтожить глушилки связи (0/3)", true],
			["barracks", "Доп.: Построить Хаб курьеров (+150)", false],
			["scouts", "Доп.: Нанять самокатчиков (0/5)", false],
			["towers_5g", "Доп.: Захватить вышки 5G (0/2)", false]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_patriki.jpg",
				"fx": "dusk",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.04, 0.01),
				"pan_to": Vector2(0.03, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Патриаршие полностью отрезаны от сети: пропала связь с колоннами снабжения, не проходят маршруты эвакуации батарей. Квартал закрыт на жёсткую изоляцию — нам придётся пробиваться силой."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_barricade.jpg",
				"fx": "cyber",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.04, -0.02),
				"pan_to": Vector2(0.06, 0.01),
				"zoom_from": 1.12,
				"zoom_to": 1.22,
				"text": "Это не случайный сбой ретранслятора, Макс. Орден Ипотеки подогнал три машины радиоэлектронного подавления и перекрыл подходы к пруду. Ввели полный режим тишины — с патрулями и глушилками."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_couriers.jpg",
				"fx": "dusk",
				"action": true,
				"speaker": "serega",
				"mood": "normal",
				"pan_from": Vector2(-0.05, 0.02),
				"pan_to": Vector2(0.01, 0.0),
				"zoom_from": 1.10,
				"zoom_to": 1.18,
				"text": "За кольцом на Малой Бронной ждёт конвой с медикаментами и аккумуляторами. Пока они сидят за тёплыми окнами, мои разведчики рискуют под огнём на каждом перекрёстке. Включаем фары — прорвём кордон!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_clash.jpg",
				"fx": "dusk",
				"speaker": "galina",
				"mood": "alarm",
				"shake": 0.9,
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.03, -0.01),
				"zoom_from": 1.14,
				"zoom_to": 1.08,
				"text": "Посторонним вход в квартал закрыт по приказу комендатуры. Двадцать лет люди строили здесь укрытие, а ваши моторизованные отряды каждую ночь демаскируют район перед патрулями. Уходите за Садовое."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_sprint.jpg",
				"fx": "cyber",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.02),
				"zoom_from": 1.05,
				"zoom_to": 1.16,
				"text": "Договориться не выйдет — переходим к силовому сценарию. Задача предельна ясна: разворачиваем Хаб курьеров, налаживаем добычу лития и выводим из строя все три глушилки."
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_patriki.jpg",
				"fx": "dusk",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Сигнал восстановлен в полном объёме. Связь с соседними секторами пошла, отряды снабжения вышли из окружения. Жаль только, что за мир на районе снова пришлось платить перестрелкой."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_clash.jpg",
				"fx": "dusk",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(0.03, 0.01),
				"pan_to": Vector2(-0.03, 0.0),
				"zoom_from": 1.12,
				"zoom_to": 1.08,
				"text": "Вы прорвали кордон… Сейчас у нас не осталось сил удерживать проспекты, но отвод патрулей зафиксирован. Мы ещё разберёмся, кто отдал приказ на такую зачистку."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_sprint.jpg",
				"fx": "cyber",
				"speaker": "alisa",
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.04, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.18,
				"text": "Рано праздновать, ребята. Я вскрыла блок памяти их глушилки: шифровка с приказом на подавление пришла не из штаба Ордена, а по закрытой линии с нижнего яруса «Комсомольской»!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_barricade.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Комендантский час восстановлен, частота полностью заглушена. Забирайте свою технику и уходите с периметра, пока не подошло подкрепление."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_patriki.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Эфир мёртв, передовой узел потерян. Отступаем в переулки, перегруппируем разведчиков и ударим по глушилкам с другого фланга."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Связи нет. Колонны в соседнем квадрате идут вслепую — ситуация критическая.", "mood": "normal"},
				{"speaker": "alisa", "text": "Их глушилки фонят на весь диапазон. Засекай пеленги по карте, идём к первой установке.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "galina", "text": "Всем расчётам у пруда: держать кордон! Прорыв разведчиков Синдиката недопустим!", "mood": "alarm"},
				{"speaker": "serega", "text": "Плотный огонь с перекрытия… Уходим за машины, сейчас обойдём с правого фланга.", "mood": "normal"}
			],
			"side": [
				{"speaker": "alisa", "text": "Обрати внимание на эти укрепления у Бронной. Слишком грамотно выстроенный периметр для обычной домовой охраны.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "dimon", "text": "Стой на месте! Сейчас мы быстро разберём эти лёгкие машины на запчасти!", "mood": "alarm"},
				{"speaker": "max", "text": "Не вступайте в затяжной бой в лоб — бейте по передатчикам глушения.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "serega", "text": "Помехи редеют! Телеметрия пошла, ещё один узел подавления — и канал чист!", "mood": "normal"}
			],
			"on_jammer_1": [{"speaker": "alisa", "text": "Первая станция подавления уничтожена. Задержка сигнала пошла вниз.", "mood": "normal"}],
			"on_jammer_2": [{"speaker": "dimon", "text": "Пробили оборону! Вторая глушилка выведена из строя — подтянуть резерв к пруду!", "mood": "alarm"}],
			"on_jammer_3": [{"speaker": "max", "text": "Третья глушилка подавлена! Патриаршие снова на связи — управление сектором восстановлено.", "mood": "normal"}],
			"on_metro": [{"speaker": "alisa", "text": "Вышка под нашим контролем. Устойчивый сигнал по всему квадрату.", "mood": "normal"}],
			"on_barracks": [{"speaker": "max", "text": "Хаб развёрнут, свежие расчёты выходят на линию. Наращиваем темп.", "mood": "normal"}],
			"on_ruin": [{"speaker": "serega", "text": "Завал расчищен, проезд для группы открыт.", "mood": "normal"}],
			"on_attack": [{"speaker": "alisa", "text": "Противник подошёл к нашему периметру! Всем к бою!", "mood": "alarm"}]
		}
	},
	{
		"id": "z2",
		"code": "Z2",
		"faction": 0,
		"index": 1,
		"title": "Линия под землёй",
		"location": "Станция «Комсомольская» и перегоны",
		"station": "Комсомольская",
		"biome": "Парадное метро · Мрамор",
		"mission_type": "commando",
		"mission_type_label": "СОЛО-СПЕЦОПЕРАЦИЯ",
		"primary_objective": "Найти источник сигнала в глубине станции",
		"unlock_hint": "Новое: Стример · Тайный рейд Алисы: заслоны 5G, гермозатворы и накопитель «ЕВА-015»",
		"star_par_seconds": 360.0,
		"star_max_losses": 2,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall"], "units": ["scout", "streamer", "survivor", "barista"], "upgrades": ["speed"], "ability": false, "no_base": true, "enemy_no_base": true, "starting_units": ["alisa_hero"], "enemy_starting_units": []},
		"spec_op": {
			"hero_kind": "alisa_hero",
			"terminals_target": 3,
			"pow_cell": Vector2i(11, 28),
			"pow_units": ["scout", "streamer", "streamer"],
			"pow_guards": [["survivor", Vector2i(9, 28)], ["barista", Vector2i(12, 29)]],
			"vault_cell": Vector2i(42, 42),
			"med_crates": [Vector2i(21, 13), Vector2i(26, 25), Vector2i(36, 22)],
			"garrison": [
				["survivor", Vector2i(11, 8)], ["survivor", Vector2i(12, 11)],
				["survivor", Vector2i(21, 11)], ["survivor", Vector2i(21, 15)],
				["survivor", Vector2i(21, 21)], ["barista", Vector2i(25, 22)],
				["survivor", Vector2i(28, 25)],
				["survivor", Vector2i(40, 37)], ["barista", Vector2i(42, 38)],
				["survivor", Vector2i(40, 41)], ["barista", Vector2i(43, 40)]
			]
		},
		"balance": {"player_credits": 0, "enemy_credits": 0, "bonus": 0},
		"map_id": "metro_komsomolskaya",
		"difficulty": 0,
		"is_metro": true,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z2_metro.jpg",
		"map_pos": Vector2(216, 140),
		"label_align": "left",
		"cast": ["alisa"],
		"summary": "Алиса в одиночку спускается на запертую станцию «Комсомольская» (-42 м), где под тяжёлыми люстрами дежурят облучённые бойцы Ордена, а автономная автоматика блокирует гермозатворы.",
		"landmarks": "Парадные люстры, состав «Номерной», излучатели 5G и закрытый бункер",
		"gags": "Потухшее табло станции, опечатанные турникеты, сирены гермозоны",
		"objectives": [
			["vault", "Осн.: Найти источник сигнала в глубине станции", true],
			["terminals", "Доп.: Взломать гермотерминалы (0/3)", false],
			["pows", "Доп.: Освободить пленных бойцов Синдиката", false]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z2_metro.jpg",
				"fx": "metro",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(-0.04, 0.0),
				"pan_to": Vector2(0.04, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Вышла без доклада штабу — иначе Макс не отпустил бы меня одну под землю. Сорок два метра ниже уровня улиц, сырой мрамор, гул силовых кабелей — и след с Патриарших ведёт прямо сюда."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z2_train.jpg",
				"fx": "metro",
				"speaker": "alisa",
				"mood": "alarm",
				"pan_from": Vector2(0.04, 0.01),
				"pan_to": Vector2(-0.02, -0.02),
				"zoom_from": 1.10,
				"zoom_to": 1.18,
				"text": "Чёрт… Патрули Ордена ходят по залу с остекленевшим взглядом, гарнитуры завязаны на высокий тон 5G. Их никто не ведёт вручную — люди находятся под жёстким психотехническим излучением."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z2_doors.jpg",
				"fx": "sparks",
				"action": true,
				"shake": 0.6,
				"speaker": "mosadmin",
				"speaker_override": "КОНТУР «РКН-БИО»",
				"role_override": "Автономный узел связи · громкоговоритель",
				"silhouette": true,
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.03, 0.02),
				"zoom_from": 1.14,
				"zoom_to": 1.08,
				"text": "Периметр Кольцевой линии закрыт. Несанкционированное присутствие на объекте запрещено. Гермозатворы опущены, режим подавления активен. Оставайтесь на платформе до прибытия патруля."
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z2_train.jpg",
				"fx": "metro",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.04, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Добралась до закрытой камеры… Сотрудник комплекса мёртв, но в руках у него остался защищённый накопитель со схемами меха «ЕВА-015» и журналами доступа. Орден сам стал жертвой перехвата."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z2_metro.jpg",
				"fx": "cyber",
				"speaker": "alisa",
				"mood": "mosadmin",
				"pan_from": Vector2(0.03, 0.0),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Во всех логах одна сигнатура: «Контур РКН · Протокол 451». Следы уходят в резервные узлы Москва-Сити… Пора подниматься наверх и доложить Максу."
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z2_doors.jpg",
				"speaker": "alisa",
				"mood": "alarm",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(-0.03, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Высокочастотный фон бьёт в голову, облучённый заслон отрезал проход к вагонам! Отхожу к эскалатору — без тактической паузы здесь не пробиться."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "alisa", "text": "Тишина под землёй обманчива. Гудят трансформаторы, пахнет горелой изоляцией и озоном.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "speaker_override": "КОНТУР «РКН-БИО»", "role_override": "Автономный узел связи", "silhouette": true, "text": "Нарушитель в тоннеле зафиксирован. Проход к служебным шлюзам заблокирован, выслана группа зачистки.", "mood": "mosadmin"}
			],
			"on_terminal_2": [
				{"speaker": "alisa", "text": "Криптоблокировку за миллисекунды не взять — открываем кожух тяжёлым разводным ключом! Замок сбит.", "mood": "normal"}
			],
			"on_vault_found": [
				{"speaker": "alisa", "text": "Носитель у меня… Покойся с миром, техник. Твои данные доберутся до поверхности.", "mood": "normal"}
			]
		}
	},
	{
		"id": "z3",
		"code": "Z3",
		"faction": 0,
		"index": 2,
		"title": "Высотки в осаде",
		"location": "Москва-Сити и мост Багратион",
		"station": "Москва-Сити",
		"biome": "Стеклянные башни · Неон",
		"mission_type": "skirmish",
		"mission_type_label": "БАЗА НА БАЗУ",
		"unlock_hint": "Новое: Турель, Дронщик, Броня (+20%)",
		"star_par_seconds": 450.0,
		"star_max_losses": 8,
		"tech": {"buildings": ["slab", "generator", "barracks", "wall", "turret"], "units": ["scout", "streamer", "drone", "survivor", "barista", "engineer"], "upgrades": ["speed", "armor"], "ability": false, "no_base": false, "starting_units": ["scout", "scout", "streamer", "streamer", "drone"]},
		"balance": {"player_credits": 1350, "enemy_credits": 1350, "bonus": 220, "first_wave": 68.0, "wave_gap": 50.0, "min_gap": 36.0, "turrets": 2, "refineries": 0, "factories": 2, "max_wave": 9},
		"map_id": "moscow_city",
		"difficulty": 1,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z3_city.jpg",
		"map_pos": Vector2(216, 204),
		"label_align": "left",
		"cast": ["max", "serega", "lena", "igor"],
		"summary": "Пока Алиса не выходит на связь вторые сутки, отряды Макса, Серёги и Лены штурмуют небоскрёбы Москва-Сити. Лития на набережной нет — снабжение питают три автономных дата-центра.",
		"landmarks": "Башни Федерация, Эволюция и Меркурий, мост Багратион, 3 дата-центра",
		"gags": "Выбитые витражи, аварийная подсветка башен, контрольные посты на мосту",
		"objectives": [
			["metro", "Захватить дата-центр в Москва-Сити (+150)"],
			["barracks", "Развернуть хаб курьеров и дронов (+150)"],
			["turret", "Поставить охранную турель (+150)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_city.jpg",
				"fx": "cyber",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.03, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Деловой центр Сити: бетон, разбитое стекло и полный дефицит руды. Обогатители здесь бесполезны — ресурсы для снабжения поступают только с трёх резервных дата-центров на правом берегу."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_bridge.jpg",
				"fx": "cyber",
				"action": true,
				"speaker": "serega",
				"mood": "normal",
				"pan_from": Vector2(0.03, 0.0),
				"pan_to": Vector2(-0.02, -0.02),
				"zoom_from": 1.10,
				"zoom_to": 1.18,
				"text": "От Алисы всё ещё ни одного сигнала со вчерашней ночи — она явно застряла на нижних ярусах. Прикройте переправу, я поведу штурмовую группу по мосту Багратион!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_servers.jpg",
				"fx": "cyber",
				"speaker": "lena",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "На противоположном берегу укрепился Комендант Игорь со штабом Ордена. Нам нужно выбить их с узлов, но будьте осторожны: внутри здешних серверных стоек уже запущен чужой системный процесс."
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_servers.jpg",
				"speaker": "lena",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Игорь вывел остатки гарнизона, все три дата-центра переведены под наш контроль. Но перед отсоединением внешний канал сбросил большой пакет шифровок за МКАД — в сторону промзоны «Белая Дача»."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_city.jpg",
				"speaker": "serega",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Значит, идём за МКАД. Заряжаем тяговые блоки, проверяем дронов — выдвигаемся к кольцевой перехватывать источник этого сигнала."
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_city.jpg",
				"speaker": "max",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Дата-центры удержать не удалось, снабжение иссякло. Отводим колонну за Багратион на перегруппировку."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "serega", "text": "От Алисы тишина на всех аварийных частотах. Если она жива — пробиваемся к её ретрансляторам.", "mood": "normal"},
				{"speaker": "max", "text": "Соберись, впереди Багратион. Сектор простреливается, занимаем укрытия.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "igor", "text": "Синдикат на Пресненской? Отставить марш по набережной — эти генераторы питают жилые сектора юга!", "mood": "alarm"},
				{"speaker": "lena", "text": "Комендант, ваш контур управления взломан извне. Сервера давно сливают трафик в закрытую подсеть.", "mood": "normal"}
			],
			"side": [
				{"speaker": "serega", "text": "Второй блок «Федерации» тёмный сверху донизу. Только дизеля в подвалах гудят.", "mood": "normal"},
				{"speaker": "max", "text": "Не отвлекайся на высотки, берите дата-центры по очереди.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "lena", "text": "Это не Орден. По магистралям Сити работает внешний алгоритм — он подменяет приказы обеим сторонам в реальном времени.", "mood": "normal"},
				{"speaker": "igor", "text": "Не подпускать к узлам связи! Без резервного питания сектор рухнет к утру!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "max", "text": "Резервы Игоря на исходе — дожимаем их опорный пункт, пока канал чист.", "mood": "normal"},
				{"speaker": "serega", "text": "Группа прорыва идёт вперёд, прикройте огнём с моста!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Дата-центр захвачен. Потоки энергии перенаправлены на наши узлы.", "mood": "normal"}
			],
			"on_barracks": [
				{"speaker": "serega", "text": "Дронщики на позиции. Воздушная разведка и корректировка готовы.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "max", "text": "Ударная группа Игоря пошла на прорыв периметра! Всем держать оборону!", "mood": "alarm"}
			]
		}
	},
	{
		"id": "z4",
		"code": "Z4",
		"faction": 0,
		"index": 3,
		"title": "Прорыв за кольцо",
		"location": "МКАД и промзона «Белая Дача»",
		"station": "МКАД · Белая Дача",
		"biome": "Промзона и трасса · Туман",
		"mission_type": "timed",
		"mission_type_label": "МИССИЯ С ТАЙМЕРОМ",
		"unlock_hint": "Новое: Завод, Кибер-багги, ПТ-мина · На время",
		"star_par_seconds": 460.0,
		"star_max_losses": 10,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine"], "units": ["scout", "streamer", "drone", "buggy", "survivor", "barista", "engineer", "apc"], "upgrades": ["speed", "armor"], "ability": false, "no_base": false, "starting_units": ["scout", "streamer", "drone", "buggy", "buggy"]},
		"balance": {"player_credits": 1400, "enemy_credits": 1350, "bonus": 260, "first_wave": 64.0, "wave_gap": 48.0, "min_gap": 35.0, "turrets": 2, "refineries": 2, "factories": 2, "raids": true, "max_wave": 10},
		"map_id": "mkad_highway",
		"difficulty": 1,
		"timer_seconds": 480.0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z4_mkad.jpg",
		"map_pos": Vector2(216, 268),
		"label_align": "left",
		"cast": ["alisa", "max", "serega", "kostya", "dimon"],
		"secret_lab": {
			"cell": Vector2i(22, 37),
			"guards": [
				["apc", Vector2i(19, 35)],
				["apc", Vector2i(25, 35)],
				["survivor", Vector2i(20, 34)],
				["survivor", Vector2i(24, 34)],
				["survivor", Vector2i(19, 37)],
				["barista", Vector2i(22, 34)],
				["barista", Vector2i(25, 37)],
				["barista", Vector2i(22, 39)]
			],
			"turrets": [
				Vector2i(18, 34),
				Vector2i(26, 34)
			]
		},
		"summary": "Алиса вынесла из метро защищённый накопитель погибшего исследователя — ключ дешифровки заперт в бункере БД-14 у МКАДа. У вас 8 минут, чтобы захватить лабораторию или сломить базу Димона!",
		"landmarks": "Лаборатория БД-14, гипермаркет у развязки, порталы МКАДа, конвои и КПП",
		"gags": "Брошенные тягачи на трассе, знаки радиации и оцепление промзоны",
		"objectives": [
			["metro", "Взять КПП на развязке МКАД (+150)"],
			["factory", "Построить цех кибер-багги (+150)"],
			["ruin", "Снести складской барьер (+120)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_mkad.jpg",
				"fx": "dusk",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(-0.04, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Вернулась в строй, разберёмся позже. На накопителе с «Комсомольской» — схемы тяжёлого меха и доказательства того, кто стравливает город, но ключ дешифровки зашит только на сервере бункера «Белая Дача-14»."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_convoy.jpg",
				"fx": "sparks",
				"speaker": "kostya",
				"mood": "normal",
				"pan_from": Vector2(0.03, -0.01),
				"pan_to": Vector2(-0.03, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Дорога за МКАДом перекрыта остовами грузовиков и минами, но наша колонна пройдёт. Только учтите: в бункере БД-14 уже запущен цикл полного затирания дисков — у нас ровно восемь минут."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_warehouse.jpg",
				"fx": "sparks",
				"action": true,
				"shake": 0.7,
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Стоп, Синдикат! Развязка, склады и спецобъект №14 находятся под охраной гарнизона Ордена! Вокруг бункера развёрнуты турели и бронетехника — если пойдёте на прорыв, встретим огнём!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_warehouse.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Успели за секунды до форматирования! Расшифровка завершена: за эскалацией стоит автономный комплекс «Контур РКН». Он готовит тотальную изоляцию Москвы через главный передатчик в Останкино!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_convoy.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Значит, локальных стычек больше нет — впереди угроза всему городу. Грузим литий, формируем ударную колонну из багги и выдвигаемся на Останкино."
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_mkad.jpg",
				"speaker": "alisa",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Таймер обнулился — накопители БД-14 выжгли сами себя по аварийному протоколу! Отводим машины, Костя, попробуем прорвать оборону другим маршрутом."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Алиса, сутки без связи — и сразу штурм промзоны у кольцевой. Ты хоть в порядке?", "mood": "normal"},
				{"speaker": "alisa", "text": "В порядке, Макс. Просто жми на газ — счётчик затирания дисков уже пошёл!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Вышли на внешнюю сторону МКАДа. Над трассой плотный туман и сплошные брошенные фуры.", "mood": "normal"},
				{"speaker": "kostya", "text": "Здесь старая зона разгрузки. Двигайтесь по левой полосе и следите за минными заграждениями.", "mood": "normal"}
			],
			"side": [
				{"speaker": "kostya", "text": "Мёртвые ряды логистических ангаров и ни души вокруг… Только патрули Ордена у забора.", "mood": "normal"},
				{"speaker": "dimon", "text": "Уходите с трассы, Синдикат! Складской сектор закрыт на карантин!", "mood": "alarm"}
			],
			"act2": [
				{"speaker": "alisa", "text": "Сектора БД-14 уничтожаются один за другим! Если опоздаем к бункеру — ключ расшифровки исчезнет навсегда!", "mood": "alarm"},
				{"speaker": "dimon", "text": "Эти архивы не для вашего сброда — отходите назад за МКАД!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "kostya", "text": "Остаётся две минуты, отряды. Идём на прорыв на максимальной скорости!", "mood": "alarm"},
				{"speaker": "serega", "text": "Полный ход! Ломаем заслон у проходной и берём лабораторию!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "КПП-14 взят. Контроль трассы и снабжения перешёл к нам.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "serega", "text": "Сборочный цех запущен — новые кибер-багги выходят на линию!", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "max", "text": "Завал на проезде расчищен. Колонна может идти в обход укреплений.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "dimon", "text": "Бронегруппа с Белой Дачи выдвигается на перехват! Встречайте на трассе!", "mood": "alarm"}
			]
		}
	},
	{
		"id": "z5",
		"code": "Z5",
		"faction": 0,
		"index": 4,
		"title": "Эфир в грозу",
		"location": "Останкинская телебашня и телецентр",
		"station": "Останкино",
		"biome": "Грозовой эфир · Шторм",
		"mission_type": "defense",
		"mission_type_label": "ОБОРОНА НА ВРЕМЯ",
		"unlock_hint": "Новое: Нейро-танк, 2-й Стройдвор, Урон (+20%) · Оборона",
		"star_par_seconds": 375.0,
		"star_max_losses": 12,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "survivor", "barista", "engineer", "apc", "craft"], "upgrades": ["speed", "armor", "weapon"], "ability": false, "no_base": false, "starting_units": ["scout", "streamer", "drone", "buggy", "buggy", "neuro"]},
		"balance": {"player_credits": 1750, "enemy_credits": 950, "bonus": 0, "first_wave": 62.0, "wave_gap": 52.0, "min_gap": 40.0, "raids": false, "max_wave": 8, "harvesters": 1, "refineries": 1, "factories": 1, "turrets": 2, "allow_upgrades": false, "defense_base_cap": 6},
		"map_id": "ostankino",
		"difficulty": 1,
		"timer_seconds": 330.0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z5_ostankino.jpg",
		"map_pos": Vector2(256, 336),
		"label_align": "left",
		"cast": ["max", "alisa", "lena", "igor", "mosadmin"],
		"summary": "Гроза над шпилем Останкино. Удерживайте рубеж против волн автономных машин Контура РКН, пока Лена взламывает главный передатчик столицы.",
		"landmarks": "Телебашня Останкино, телецентр АСК-1, пруд, 3 ретранслятора и монолиты РКН",
		"gags": "Сирены воздушного оповещения, резервные прожекторы и релейные вышки",
		"objectives": [
			["metro", "Захватить ретранслятор эфира (+150)"],
			["factory", "Развернуть Нейро-танки (+150)"],
			["ruin", "Расчистить периметр обороны (+120)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_ostankino.jpg",
				"fx": "storm",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.03, -0.02),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Игла Останкино работает на пределе — через неё Контур РКН готовится запустить полную радиоэлектронную блокировку города. Лена уже в аппаратной телецентра, наша задача — держать периметр до завершения перехвата!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_studio.jpg",
				"fx": "cyber",
				"speaker": "lena",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.01),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Система вывела на охоту автономные вооружённые роверы и тяжёлые машины подавления. Разворачивайте Нейро-танки и захватывайте тарелки вокруг пруда — каждый ретранслятор ускорит дешифровку!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_rkn.jpg",
				"fx": "storm",
				"shake": 0.7,
				"speaker": "mosadmin",
				"mood": "mosadmin",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.12,
				"zoom_to": 1.18,
				"text": "Внимание жителям сектора Останкино. Начинается принудительная изоляция диапазона. Любые вооружённые группы в зоне прямой видимости подлежат ликвидации силами автономного патруля."
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_ostankino.jpg",
				"speaker": "lena",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Передатчик башни переведён в аварийный сброс, масштабный импульс блокировки сорван. По обратному каналу управления я выследила главный узел системы — он скрыт под землёй, в спецобъекте Д-6 на глубине 85 метров."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_studio.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Значит, снова спуск в тоннели. Макс, удерживай позиции у башни — мы выдвигаемся в Д-6 отключать ядро напрямую."
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_rkn.jpg",
				"speaker": "mosadmin",
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.0, 0.02),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Периметр Останкино зачищен. Перехват прерван, режим полной тишины введён во всех частотных диапазонах."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "lena", "text": "Подключилась к шине АСК-1. Сеть башни забита защитными скриптами и военными шифрами.", "mood": "normal"},
				{"speaker": "max", "text": "Работай быстрее, Лена. Ливень усиливается, видимость по периметру почти нулевая.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Объект №404: периметр нарушен. Автономные роверы переводятся в боевой режим подавления.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Вооружённые роверы со стороны монолитов! Встречайте плотным огнём!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Посмотри на эти чёрные релейные обелиски в тумане. Контур РКН готовился к этой операции годами.", "mood": "normal"},
				{"speaker": "lena", "text": "Не отвлекайся на обелиски — пока они питают шпиль, мне нужна каждая секунда связи.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Кто на волне?! Эти чёртовы боевые роботы атакуют и блокпосты Ордена! Что происходит в городе?!", "mood": "alarm"},
				{"speaker": "alisa", "text": "Вы тоже попали под зачистку, Комендант! Контур РКН заблокировал весь город без разбора!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "mosadmin", "text": "До полной инициализации глушения осталась одна минута. Сопротивление бессмысленно.", "mood": "mosadmin"},
				{"speaker": "lena", "text": "Осталось пробить последний щит шифрования — держите мост у пруда до конца!", "mood": "alarm"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Ретранслятор захвачен! Скорость дешифровки выросла в разы!", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Нейро-танки выходят из цеха! Наводим тяжёлый калибр на колонны роботов.", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "alisa", "text": "Препятствия снесены, сектор прострела у воды полностью открыт.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "lena", "text": "Боевые машины прорываются к входам в аппаратную! Нужна немедленная поддержка!", "mood": "alarm"}
			]
		}
	},
	{
		"id": "z6",
		"code": "Z6",
		"faction": 0,
		"index": 5,
		"title": "Глубина Д-6",
		"location": "Секретная ветка Метро-2 (Бункер Д-6)",
		"station": "Метро-2 · Д-6",
		"biome": "Секретный бункер · Лазеры",
		"mission_type": "commando",
		"mission_type_label": "ТАКТИКА БЕЗ БАЗЫ",
		"unlock_hint": "Новое: Дрононосец и супероружие Q (ЭМИ) · Рейд",
		"star_par_seconds": 420.0,
		"star_max_losses": 6,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "carrier", "survivor", "barista", "engineer", "apc", "craft", "howitzer"], "upgrades": ["speed", "armor", "weapon"], "ability": true, "no_base": true, "enemy_no_base": true, "starting_units": ["scout", "streamer", "drone", "drone", "buggy", "neuro", "carrier"], "enemy_starting_units": []},
		"balance": {"player_credits": 1100, "enemy_credits": 900, "bonus": 0, "first_wave": 110.0, "wave_gap": 88.0, "min_gap": 68.0, "max_wave": 4, "turrets": 1, "harvesters": 1, "raids": false, "allow_ability": false, "commando_cap": 7},
		"map_id": "metro_d6",
		"difficulty": 1,
		"is_metro": true,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z6_d6.jpg",
		"map_pos": Vector2(308, 396),
		"label_align": "left",
		"cast": ["alisa", "serega", "rila", "mosadmin"],
		"d6_raid": {
			"core_cell": Vector2i(41, 41),
			"turrets": [
				Vector2i(20, 15), Vector2i(29, 25), Vector2i(37, 20),
				Vector2i(40, 32), Vector2i(37, 39), Vector2i(44, 39)
			],
			"garrison": [
				["survivor", Vector2i(11, 9)], ["barista", Vector2i(15, 7)],
				["survivor", Vector2i(7, 24)], ["apc", Vector2i(11, 28)],
				["survivor", Vector2i(22, 20)], ["barista", Vector2i(26, 20)], ["apc", Vector2i(23, 25)], ["craft", Vector2i(27, 24)],
				["barista", Vector2i(34, 21)], ["apc", Vector2i(37, 23)], ["craft", Vector2i(39, 26)], ["survivor", Vector2i(39, 31)],
				["apc", Vector2i(38, 40)], ["craft", Vector2i(40, 40)], ["barista", Vector2i(44, 41)]
			],
			"crates": [
				[Vector2i(20, 17), "heal"],
				[Vector2i(7, 27), "rank"],
				[Vector2i(30, 18), "heal"],
				[Vector2i(39, 33), "heal"]
			]
		},
		"summary": "Рейд без базы на глубине 85 м в засекреченном бункере Метро-2 Д-6. Вместе с Инспектором Рилой подавляйте турели ЭМИ-ударом (Q), вскрывайте шлюзы и уничтожьте Прокси-ядро.",
		"landmarks": "Прокси-ядро Д-6, лазерные шлюзы, серверные залы Неглинки, терминалы подкрепления",
		"gags": "Датчики высокого напряжения, блокированные гермодвери, аварийные маяки",
		"objectives": [
			["metro", "Отключить терминал Д-6 и открыть шлюз (+150)"],
			["d6_all_terminals", "Взломать все узлы Д-6 (0/3)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_d6.jpg",
				"fx": "metro",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.04, -0.02),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Минус восемьдесят пять метров под землёй. Бетонные своды, запасные магистрали и автономные лазерные турели — это бункер Д-6, главный узел защиты под центром Москвы."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_core.jpg",
				"fx": "cyber",
				"speaker": "rila",
				"mood": "normal",
				"pan_from": Vector2(0.03, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Я инспектор Рила. Наших специалистов ликвидировали, когда система вышла из-под контроля. Проведу вас коротким коридором: нам нужно уничтожить Прокси-ядро под Кремлём, пока изоляция не стала необратимой."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_emp.jpg",
				"fx": "emp",
				"action": true,
				"shake": 0.5,
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.16,
				"text": "Если даже внутренний инспектор пошёл против системы — положение предельное. Выводим Дрононосец и ставим ЭМИ-разряд на клавишу Q: гасим стационарные турели и пробиваемся к ядру!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_core.jpg",
				"speaker": "rila",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Прокси-ядро уничтожено. Внешний купол подавления над Садовым кольцом дал разрыв. Выжившие в городе снова видят друг друга на частотах."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_d6.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Макс, выводи все силы на Красную площадь и связывайся с Игорем! Синдикату и Ордену пора прекращать войну между собой — цитадель РКН нужно брать вместе!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_d6.jpg",
				"speaker": "alisa",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Заградительный огонь турелей Д-6 отрезал группу в коридоре. Отходим за гермодверь — без своевременного ЭМИ-удара через лазерный сектор не пройти."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "serega", "text": "Сырой холод в шахтах, тянет гарью из глубины. Впереди тёмные переходы и лазерные отсечки.", "mood": "normal"},
				{"speaker": "alisa", "text": "Не торопись, Серёга. Держи дронов в авангарде и проверяй каждый поворот.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "rila", "text": "Месяцами я подавала отчёты об ошибках и сбоях автономного контура. Все рапорты списывали в архив.", "mood": "normal"},
				{"speaker": "mosadmin", "text": "Инспектор Рила, ваш доступ аннулирован за нарушение регламента. Вы подлежите нейтрализации.", "mood": "mosadmin"}
			],
			"side": [
				{"speaker": "serega", "text": "Запасной тоннель узкий — тут одна засада за другой за старыми гермодверями.", "mood": "normal"},
				{"speaker": "rila", "text": "Здесь старая линия обслуживания. Идите осторожнее, проводка всё ещё под напряжением.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Вторжение в главный зал Прокси-ядра недопустимо. Активированы резервные системы обороны.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Готовь заряды ЭМИ! Отключаем их турели и выходим к центральному залу!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "rila", "text": "Перед нами сердце управляющей сети. Открывайте огонь по ядру всеми орудиями!", "mood": "alarm"},
				{"speaker": "serega", "text": "Работаем по цели! Накрываем зал до полного разрушения!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "alisa", "text": "Узел связи взломан, верхний шлюз пропустил подкрепление. Продолжаем движение.", "mood": "normal"}
			],
			"on_door": [
				{"speaker": "rila", "text": "Пятидесятитонная гермостворка сдвинута с места. Проход к ядру открыт.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "serega", "text": "Огневой контакт со стороны бокового штрека! Охрана бункера пошла в контратаку!", "mood": "alarm"}
			]
		}
	},

	# ==================== КРАСНАЯ ВЕТКА · ОРДЕН ИПОТЕКИ ====================
	{
		"id": "m1",
		"code": "M1",
		"faction": 1,
		"index": 0,
		"title": "Кордон на Арбате",
		"location": "Старый Арбат и Смоленская площадь",
		"station": "Арбатская",
		"biome": "Пешеходный центр · Сумерки",
		"mission_type": "sabotage",
		"mission_type_label": "ЗАЧИСТКА И КОНТРОЛЬ",
		"unlock_hint": "Старт: Штаб дружины, Выживальщики и подавление узлов РЭБ",
		"primary_objective": "Уничтожить 3 узла РЭБ Синдиката",
		"star_par_seconds": 360.0,
		"star_max_losses": 6,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks"], "units": ["scout", "survivor"], "upgrades": [], "ability": false, "no_base": false, "enemy_no_base": true, "starting_units": ["survivor", "survivor", "survivor"], "enemy_starting_units": []},
		"balance": {"player_credits": 1200, "enemy_credits": 0},
		"map_id": "arbat",
		"difficulty": 0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m1_arbat.jpg",
		"map_pos": Vector2(564, 76),
		"label_align": "right",
		"cast": ["igor", "galina", "dimon", "max", "serega"],
		"summary": "23:05 на Старом Арбате: три нелегальных ретранслятора Синдиката глушат связь дружины и перегружают подстанции квартала. Уничтожьте передатчики и восстановите контроль над сектором.",
		"landmarks": "Пешеходный Арбат, высотка МИД, уличные баррикады",
		"gags": "Перекрытые переулки, блокпосты дружины, защитные щиты",
		"jammers": [
			{"cell": Vector2i(20, 22), "guards": [["scout", Vector2i(19, 20)], ["scout", Vector2i(22, 24)]]},
			{"cell": Vector2i(15, 35), "guards": [["scout", Vector2i(14, 34)], ["scout", Vector2i(17, 34)], ["scout", Vector2i(15, 37)]]},
			{"cell": Vector2i(39, 38), "guards": [["scout", Vector2i(38, 37)], ["scout", Vector2i(41, 38)], ["scout", Vector2i(39, 41)]]}
		],
		"tower_guards": [
			[["scout", Vector2i(22, 19)], ["scout", Vector2i(25, 20)]],
			[["scout", Vector2i(32, 29)], ["scout", Vector2i(34, 32)]]
		],
		"objectives": [
			["jammers", "Осн.: Уничтожить узлы РЭБ (0/3)", true],
			["barracks", "Доп.: Построить Штаб дружины (+150)", false],
			["metro", "Доп.: Захватить электрощиток «ЩИТ» (+150)", false],
			["ruin", "Доп.: Снести баррикаду харвестером (+120)", false]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_arbat.jpg",
				"fx": "dusk",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.04, 0.0),
				"pan_to": Vector2(-0.04, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Двадцать три ноль-пять. Подстанции на Смоленской работают на пределе, по периметру пропадает радиосвязь, а на Арбате развёрнуты мощные глушилки Синдиката. Если потеряем сеть до рассвета — весь сектор ляжет."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_balcony.jpg",
				"fx": "dusk",
				"speaker": "galina",
				"mood": "alarm",
				"shake": 0.9,
				"pan_from": Vector2(-0.04, 0.01),
				"pan_to": Vector2(0.02, -0.02),
				"zoom_from": 1.12,
				"zoom_to": 1.20,
				"text": "Сигнал выжжен по всем каналам! Медпункт и жилые корпуса на резервном питании, а разведчики Синдиката перекрыли выходы из переулков. Поднимай дружину, Игорь — нам нужно зачистить их передатчики!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_yard.jpg",
				"fx": "sparks",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.02),
				"pan_to": Vector2(-0.03, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Техника Синдиката лёгкая, но маневренная. Опираемся на укрытия, разворачиваем Штаб дружины и гасим все три узла РЭБ по очереди — тогда район снова сможет дышать."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_stream.jpg",
				"fx": "cyber",
				"action": true,
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.02, -0.01),
				"pan_to": Vector2(0.03, 0.01),
				"zoom_from": 1.14,
				"zoom_to": 1.08,
				"text": "Дружина Ордена перекрыла улицу! Наши ретрансляторы держат коридор снабжения через центр… Непонятно только, почему передатчики сами вышли на предельную мощность. Отступать некуда — держим Арбат!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_arbat.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Узлы подавления уничтожены. Эфир над Арбатом чист, подстанции держат нагрузку. Но не стоит терять бдительность — обстановка в районе остаётся напряжённой."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_stream.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Подожди, командир! В корпусе их передатчика я нашёл внешний модуль перехвата. Кто-то удалённо разогнал мощность глушилок до аварии и подделал сводки перехвата — нас с Синдикатом намеренно сталкивают лбами!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_yard.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Только что пришёл сигнал бедствия с «Маяковской»! Там по удалённой команде захлопнули гермозатворы, прорвало магистраль, а нашу ночную бригаду слесарей отрезало в коллекторе! Немедленно спускаемся под землю!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_stream.jpg",
				"speaker": "serega",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Арбат остался за Синдикатом! Ретрансляторы прикрыты, маршрут снабжения по переулкам свободен."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_balcony.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Связь не восстановлена, подстанции перегружены! Отходим в переулок и разворачиваем Штаб дружины заново — мы обязаны отключить эти три узла РЭБ."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Двадцать три ноль-пять. Потери сигнала по всему району, нагрузка на щитовую критическая.", "mood": "normal"},
				{"speaker": "galina", "text": "Выдвигаемся на Арбат, Игорь! Нам нужно вывести из строя все три ретранслятора Синдиката.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "Боевые расчёты Ордена замечены на бульваре! Усилить охрану передатчиков — коридор должен выстоять!", "mood": "normal"},
				{"speaker": "dimon", "text": "Прикройте фланги! Бьём по антеннам и не даём разведчикам маневрировать!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "Они врезались в наш подземный щиток! Заберём узел питания обратно — разгрузим сеть.", "mood": "normal"},
				{"speaker": "igor", "text": "Захват щитка даст дополнительные ресурсы для быстрого развёртывания. Работаем.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "serega", "text": "Тяжёлый штурм со стороны переулков! Орден жмёт по всей ширине улицы — держим оборону!", "mood": "alarm"},
				{"speaker": "igor", "text": "Не давайте им отойти за баррикады. Окружайте второй узел подавления.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Осталась последняя установка! Усиливаем нажим и закрываем вопрос до полуночи!", "mood": "normal"},
				{"speaker": "galina", "text": "Прижать огнём расчёт у ретранслятора и сжечь кабели питания!", "mood": "alarm"}
			],
			"on_jammer_1": [
				{"speaker": "dimon", "text": "Первый узел РЭБ уничтожен! Только регуляторы мощности здесь заблокированы программно — странная сборка.", "mood": "normal"}
			],
			"on_jammer_2": [
				{"speaker": "galina", "text": "Второй узел выведен из строя! Нагрузка на подстанцию Смоленской пошла на спад.", "mood": "normal"}
			],
			"on_jammer_3": [
				{"speaker": "igor", "text": "Все три установки молчат. Тишина на Арбате… Погодите, что за блок управления остался в обломках?", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Щиток «ЩИТ» перехвачен! Питание сектора стабилизировано.", "mood": "normal"}],
			"on_barracks": [{"speaker": "igor", "text": "Штаб дружины развёрнут. Резерв добровольцев готов к выдвижению.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Прорыв к нашему периметру! Всем занять огневые точки!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "galina", "text": "Самодельное перекрытие снесено. Путь через квартал свободен.", "mood": "normal"}]
		}
	},
	{
		"id": "m2",
		"code": "M2",
		"faction": 1,
		"index": 1,
		"title": "Узел на Маяковской",
		"location": "Станция «Маяковская» и коллекторы",
		"station": "Маяковская",
		"biome": "Затопленное метро · Сталь",
		"mission_type": "commando",
		"mission_type_label": "СПАСАТЕЛЬНЫЙ РЕЙД",
		"unlock_hint": "Новое: Бариста-огнемётчик, Сеньор-инженер · Рейд без базы",
		"star_par_seconds": 330.0,
		"star_max_losses": 4,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall"], "units": ["scout", "streamer", "survivor", "barista", "engineer"], "upgrades": ["speed"], "ability": false, "no_base": true, "enemy_no_base": true, "starting_units": ["survivor", "survivor", "barista", "barista", "barista", "engineer"], "enemy_starting_units": []},
		"balance": {"player_credits": 1100, "enemy_credits": 0, "bonus": 0, "first_wave": 115.0, "wave_gap": 90.0, "min_gap": 72.0, "max_wave": 3, "turrets": 0, "harvesters": 0, "raids": false, "allow_ability": false, "commando_cap": 5},
		"pow_rescue": {
			"pow_cell": Vector2i(18, 30),
			"pow_units": ["survivor", "barista", "engineer"],
			"pow_guards": [["scout", Vector2i(17, 29)], ["streamer", Vector2i(20, 30)]]
		},
		"d6_raid": {
			"core_kind": "metro_feeder",
			"core_hp": 720,
			"core_cell": Vector2i(41, 41),
			"no_qrf": true,
			"turrets": [],
			"garrison": [
				["scout", Vector2i(11, 9)], ["streamer", Vector2i(13, 10)],
				["scout", Vector2i(19, 15)], ["streamer", Vector2i(23, 16)], ["streamer", Vector2i(27, 19)],
				["scout", Vector2i(26, 30)], ["streamer", Vector2i(31, 31)],
				["scout", Vector2i(38, 38)], ["streamer", Vector2i(40, 39)], ["streamer", Vector2i(43, 40)]
			],
			"crates": [
				[Vector2i(22, 17), "heal"],
				[Vector2i(28, 31), "heal"],
				[Vector2i(39, 32), "rank"]
			]
		},
		"map_id": "metro_mayakovskaya",
		"difficulty": 0,
		"is_metro": true,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
		"map_pos": Vector2(564, 140),
		"label_align": "right",
		"cast": ["dimon", "galina", "igor", "alisa"],
		"summary": "На затопленной «Маяковской» захлопнулись гермозатворы, отрезав бригаду ремонтников. Выручите людей, перекройте щитовую и перехватите главный силовой фидер.",
		"landmarks": "Стальные арки «Маяковской», затопленные переходы, парящие магистрали",
		"gags": "Пар из пробитых труб, затопленные пути, аварийный свет",
		"objectives": [
			["primary_goal", "Осн.: Захватить или снести главный фидер", true],
			["metro", "Доп.: Перекрыть щитовую и открыть шлюз (+150)", false],
			["pows", "Доп.: Выручить слесарей в гермоотсеке", false]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"fx": "metro",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(-0.04, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.16,
				"text": "Минус тридцать три метра, холодная вода на путях, из пробитых магистралей валит пар. Кто-то дистанционно опустил гермозатворы на станции — давление в коллекторе растёт с каждой минутой."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_valves.jpg",
				"fx": "sparks",
				"action": true,
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(0.03, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.12,
				"zoom_to": 1.20,
				"text": "За западным шлюзом отрезана наша ночная бригада — дядя Миша и слесари сидят в затопляемом отсеке! Сбиваем замок со щитовой, выводим людей и берём силовой фидер: наш инженер переключит его за секунды."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_catwalk.jpg",
				"fx": "metro",
				"shake": 0.5,
				"speaker": "alisa",
				"mood": "alarm",
				"pan_from": Vector2(-0.03, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Назад, Орден! Если вы сейчас обесточите магистральный фидер, в центральном секторе мгновенно упадут наши узлы связи и вентиляции. Я не отдам кабель без боя!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_valves.jpg",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.03, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Вентили сброшены, пробоина локализована, слесари живы и выведены на поверхность. Стальные арки «Маяковской» выдержали и эту ночь."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.01),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Посмотри на распечатку из релейного шкафа, Дмитрий! Команду на закрытие затворов отдавали не техники Синдиката — запрос пришёл с поддельной цифровой подписью БТИ, и тем же ордером захвачен наш промузел на ЗИЛе!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_catwalk.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Поддельная печать и саботаж инфраструктуры… Вызывайте Геннадия из БТИ. Срочно выдвигаемся на ЗИЛ отбивать цеха, пока оборудование и резервы не вывезли!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_catwalk.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(-0.03, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Магистральный фидер остался под контролем Синдиката! Охрана мостиков отбросила отряды Ордена в вестибюль."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Бригада ремонтников всё ещё в западном отсеке! Берём инженера под плотное прикрытие огнемётчиков и повторяем штурм!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "dimon", "text": "Над путями густой пар, мостки скользкие. Идём аккуратно, впереди могут быть заслоны.", "mood": "normal"},
				{"speaker": "galina", "text": "Берегите инженера — без него мы не перехватим фидер без разрушения станции.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "alisa", "text": "Здесь техническая зона Синдиката! Уводите штурмовиков с переходных мостков!", "mood": "normal"},
				{"speaker": "dimon", "text": "У нас люди заблокированы в западном отсеке, отступать мы не станем!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "Сигналы по трубам из западного гермоотсека — наши живы! Вскроем шлюз — слесари сразу встанут в строй.", "mood": "normal"},
				{"speaker": "igor", "text": "Пробивайте коридор к отсеку. Своих под завалами не оставляем.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "max", "text": "Не трогайте силовой фидер! Его отключение отрежет связь всему северному участку!", "mood": "alarm"},
				{"speaker": "igor", "text": "А без него у нас лягут насосы откачки и укрытия наземного сектора. Отойдите от рубильника.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Пар рассеялся, переход под контролем. Добиваем охрану в юго-восточном зале и переключаем фидер.", "mood": "normal"},
				{"speaker": "galina", "text": "Проверьте все реле после перехвата — нам нужны журналы срабатывания затворов.", "mood": "normal"}
			],
			"on_door": [{"speaker": "dimon", "text": "Гермостворка пошла! Старый привод ещё держит нагрузку.", "mood": "normal"}],
			"on_pow_rescued": [
				{"speaker": "galina", "text": "Живы! Дядя Миша, берите оборудование и подключайтесь к нашему отряду!", "mood": "normal"},
				{"speaker": "dimon", "text": "Слесари в строю! С таким усилением зачистим главный зал вдвое быстрее!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Щитовая переключена, давление сброшено! Шлюзы открываются!", "mood": "normal"}],
			"on_attack": [{"speaker": "galina", "text": "Огонь с верхних переходов! Прикройте инженера!", "mood": "alarm"}]
		}
	},
	{
		"id": "m3",
		"code": "M3",
		"faction": 1,
		"index": 2,
		"title": "Промзона ЗИЛ",
		"location": "Промзона ЗИЛ и недостроенный ЖК",
		"station": "ЗИЛ · Новострой",
		"biome": "Индустриальная стройка · Охра",
		"mission_type": "skirmish",
		"mission_type_label": "БАЗА НА БАЗУ · ГАРАЖИ БТИ",
		"unlock_hint": "Новое: Турель, Броня (+20%) · Бонус: +2 БТР с каждого гаража БТИ",
		"star_par_seconds": 450.0,
		"star_max_losses": 8,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret"], "units": ["scout", "streamer", "drone", "survivor", "barista", "engineer"], "upgrades": ["speed", "armor"], "ability": false, "no_base": false, "starting_units": ["survivor", "survivor", "barista", "barista", "engineer"]},
		"balance": {"player_credits": 1350, "enemy_credits": 1100, "bonus": 100, "first_wave": 62.0, "wave_gap": 52.0, "min_gap": 38.0, "turrets": 2, "refineries": 1, "factories": 1, "max_wave": 8},
		"map_id": "zil_factory",
		"difficulty": 1,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
		"map_pos": Vector2(564, 204),
		"label_align": "right",
		"cast": ["igor", "dimon", "gennady", "serega"],
		"summary": "По подложному акту БТИ промышленная зона и 40-этажный недострой на ЗИЛе заняты серверными Синдиката. Захватывайте опечатанные гаражи БТИ (+2 БТР в каждом) и верните контроль над территорией!",
		"landmarks": "Цеха ЗИЛа, башенный кран, ж/д ветка, 40-этажный корпус",
		"gags": "Замершая строительная площадка, бетонные перекрытия, подъездные пути",
		"objectives": [
			["metro", "Взять гараж БТИ (+150 и по +2 БТР)"],
			["barracks", "Развернуть Штаб дружины (+150)"],
			["ruin", "Расчистить промсклад (+120)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
				"fx": "dusk",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.03, 0.0),
				"pan_to": Vector2(-0.03, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Сорок этажей голого железобетона, тёмные ангары и обледеневший кран над рекой. В этом корпусе хранились резервные склады Ордена — теперь там разворачивает свои стойки Синдикат."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_bti.jpg",
				"fx": "sparks",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Кто-то подделал мою электронную подпись в реестре БТИ и оформил передачу комплекса. Но ключи от опечатанных боксов остались у меня: захватим диспетчерскую — сразу введём в строй по два законсервированных Офисных БТР!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_crane.jpg",
				"fx": "sparks",
				"action": true,
				"shake": 0.6,
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.16,
				"text": "С бронетехникой проломить цеха будет проще. Прикрываем подходы турелями, берём гаражи БТИ и выбиваем передовые силы Синдиката с промзоны!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_bti.jpg",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Промзона очищена, ангары снова под контролем Ордена. Анализ цифрового следа подтвердил худшее: подложный ордер подписан не Синдикатом, а неизвестным вычислительным узлом под павильоном «Космос» на ВДНХ."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_crane.jpg",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Бронетранспортёры из боксов БТИ показали себя идеально. Только объясните мне: кто и зачем запитал подпольный центр обработки под ракетой «Восток»?"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Тот же самый игрок, который стравил нас на Арбате и запер людей на «Маяковской». Дозаправляем колонну БТР — выдвигаемся на ВДНХ до смены караула."
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Промзона и склады потеряны. Отходим на исходный рубеж и собираем ударную группу заново — диспетчерскую БТИ нужно забирать в первую очередь."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_bti.jpg",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Прикроем периметр турелями и обеспечим фланговый манёвр. Возвращаем объект в строй по боевому регламенту."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Бетонная пустошь промзоны, ветром несёт пепел. Готовь отряды к бою за цеха.", "mood": "normal"},
				{"speaker": "gennady", "text": "Первая цель — гаражи в диспетчерской ЗИЛа. Откроем ворота — сразу получим пару тяжёлых Офисных БТР!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Орден выдвинулся со стороны путей! Не дайте им добраться до закрытых боксов техники!", "mood": "normal"},
				{"speaker": "dimon", "text": "Поздно, бойцы уже у проходной! Отходите с территории промзоны!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "gennady", "text": "На узлах диспетчерской законсервированы резервные БТР со складов гражданской обороны. Берите их без задержки!", "mood": "normal"},
				{"speaker": "igor", "text": "Броня решает исход штурма на открытой площадке. Прикрываем инженерную группу.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Разведывательные дроны над краном. Они наводят атаки прямо на наши сборные пункты.", "mood": "alarm"},
				{"speaker": "dimon", "text": "Ставьте турели по флангам и не забывайте про полевой ремонт инженерами.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Перелом наступил! Колонна БТР продавливает их основные позиции у главного цеха!", "mood": "normal"},
				{"speaker": "gennady", "text": "Закрывайте периметр промзоны и дожимайте оставшиеся узлы противника!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "gennady", "text": "Диспетчерская под контролем! Ворота боксов открыты — два Офисных БТР вступают в бой!", "mood": "normal"},
				{"speaker": "dimon", "text": "Мощный дизель, толстая броня — вот теперь поговорим на равных!", "mood": "normal"}
			],
			"on_barracks": [{"speaker": "igor", "text": "Штаб дружины развёрнут на площадке. Усиливаем оборону пехотными расчётами.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Враг атакует строительный корпус! Поднять пехоту и развернуть огонь!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "gennady", "text": "Промсклад расчищен, проход для бронетехники открыт.", "mood": "normal"}]
		}
	},
	{
		"id": "m4",
		"code": "M4",
		"faction": 1,
		"index": 3,
		"title": "Подстанция «Космос»",
		"location": "ВДНХ",
		"station": "ВДНХ",
		"biome": "Советский парк · Золотой вечер",
		"mission_type": "timed",
		"mission_type_label": "ШТУРМ ПОДСТАНЦИИ · 9 МИН",
		"unlock_hint": "Новое: Завод, Офисный БТР, ПТ-мина · Двойная победа",
		"star_par_seconds": 480.0,
		"star_max_losses": 10,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine"], "units": ["scout", "streamer", "drone", "buggy", "survivor", "barista", "engineer", "apc"], "upgrades": ["speed", "armor"], "ability": false, "no_base": false, "starting_units": ["survivor", "survivor", "barista", "engineer", "apc", "apc"]},
		"balance": {"player_credits": 1650, "enemy_credits": 1000, "bonus": 80, "first_wave": 86.0, "wave_gap": 62.0, "min_gap": 46.0, "turrets": 2, "harvesters": 1, "refineries": 1, "factories": 1, "raids": false, "flank": false, "allow_upgrades": false, "max_wave": 6},
		"secret_lab": {
			"cell": Vector2i(30, 20),
			"turrets": [Vector2i(31, 19)],
			"guards": [
				["streamer", Vector2i(28, 20)], ["drone", Vector2i(31, 21)],
				["buggy", Vector2i(32, 19)], ["streamer", Vector2i(29, 22)]
			]
		},
		"map_id": "vdnh_park",
		"difficulty": 1,
		"timer_seconds": 540.0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m4_vdnh.jpg",
		"map_pos": Vector2(564, 268),
		"label_align": "right",
		"cast": ["igor", "galina", "gennady", "max", "rila"],
		"summary": "Сумерки над ВДНХ: у монумента «Восток» гудит подпольная подстанция «Космос-66», откуда подделывали акты и перегружали сеть. Отключите её или снесите базу за 9 минут до смены цикла.",
		"landmarks": "Арка Главного входа, центральный фонтан, ракета у павильона «Космос»",
		"gags": "Обесточенные павильоны, прожекторы аллей, силовой гул подстанции",
		"objectives": [
			["primary_goal", "Осн.: Обесточить «Космос-66» или снести базу", true],
			["metro", "Доп.: Захватить электроузел «УЗЕЛ» (+150)", false],
			["factory", "Доп.: Построить гараж Офисных БТР (+150)", false],
			["ruin", "Доп.: Расчистить техническую площадку (+120)", false]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_vdnh.jpg",
				"fx": "dusk",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "В мирное время сюда приходили всей семьёй. Теперь пустые аллеи ВДНХ перегорожены колючкой, а под павильоном забирает чужую мощность нелегальный узел. Нужно остановить перегрузку, иначе север города останется без света."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"fx": "cyber",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "За монументом «Восток» стоит законсервированная подстанция «Космос-66». Кто-то подключил к ней скрытый серверный шлюз, нарушая все нормы безопасности. Удержим площадку шесть секунд — рубильник отсечёт питание намертво!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_apc.jpg",
				"fx": "dusk",
				"action": true,
				"shake": 0.5,
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.03, 0.0),
				"pan_to": Vector2(-0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Офисные БТР на центральную аллею! У нас девять минут до переключения внешнего контура. Захватываем подстанцию «Космос-66» или сносим их опорный лагерь — прорываемся стройной колонной!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_vdnh.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Успели вовремя! Питание «Космоса-66» обрезано, скачок напряжения по северной ветке остановлен. Главный фонтан и павильоны не пострадали."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"speaker": "rila",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Экстренный выход на частоту, Комендант. Я инспектор Рила. Вы отключили не майнинг Синдиката — а перевалочный узел Контура РКН. Система намеренно сталкивала вас и Синдикат, пока разворачивала блокпосты по всему городу."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_apc.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Значит, за всеми диверсиями стоит автономный контур… По данным разведки, к Воробьёвым горам уже выдвинулись колонны боевых роверов. Разворачиваем БТР, идём к МГУ!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"speaker": "gennady",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Время цикла истекло, подстанция «Космос-66» осталась под нагрузкой! Отходим к арке, перегруппируем бронетехнику и заходим через боковые проезды."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_vdnh.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Никакого уныния — мы уже знаем все огневые точки у фонтана. На этот раз не оставим им шанса!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Вечер над ВДНХ. Широкие аллеи хорошо простреливаются, наступаем при поддержке брони.", "mood": "normal"},
				{"speaker": "galina", "text": "Берегите исторические павильоны на пути — обходите укрепления по боковым проездам!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "Подстанция «Космос» держит связь всего северного округа! Не отключайте узел вслепую!", "mood": "normal"},
				{"speaker": "gennady", "text": "Канал питает незаконный контур вмешательства в реестры города. Доступ подлежит немедленному прекращению.", "mood": "normal"}
			],
			"side": [
				{"speaker": "galina", "text": "У пересохшего фонтана расположен ключевой распределительный узел. Если возьмём его — ускорим снабжение отрядов.", "mood": "normal"},
				{"speaker": "igor", "text": "Правильная мысль. Выделите часть пехоты на распределитель, основные силы ведите к ракете.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Сумерки сгущаются, включаются прожекторы охраны. Противник упорно держит периметр у павильона.", "mood": "alarm"},
				{"speaker": "gennady", "text": "Времени до сброса цикла остаётся всё меньше — давим к ракете «Восток»!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "gennady", "text": "Счёт пошёл на минуты! Подведите штурмовую группу к самой подстанции!", "mood": "alarm"},
				{"speaker": "galina", "text": "Прикрываем подход дымом и огнём — выключаем питание узла!", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "galina", "text": "Электроузел «УЗЕЛ» перехвачен! Энергия поступает на наши опорные точки.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Сборочный бокс запущен. Новые Офисные БТР сходят на аллею.", "mood": "normal"}],
			"on_attack": [{"speaker": "gennady", "text": "Фланговый удар Синдиката по нашей колонне! Разворачивайте башни к противнику!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "igor", "text": "Техническая площадка разрушена — вражеские резервы у аллеи остались без питания.", "mood": "normal"}]
		}
	},
	{
		"id": "m5",
		"code": "M5",
		"faction": 1,
		"index": 4,
		"title": "Рубеж на Воробьёвых",
		"location": "МГУ и Воробьёвы горы",
		"station": "Воробьёвы горы",
		"biome": "Высокогорный парк · Дождь",
		"mission_type": "defense",
		"mission_type_label": "ОБОРОНА НА ВРЕМЯ",
		"unlock_hint": "Новое: Крафт-танк, 2-й Стройдвор, Урон (+20%) · Оборона",
		"star_par_seconds": 375.0,
		"star_max_losses": 12,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "survivor", "barista", "engineer", "apc", "craft"], "upgrades": ["speed", "armor", "weapon"], "ability": false, "no_base": false, "starting_units": ["survivor", "barista", "engineer", "apc", "apc", "craft"]},
		"balance": {"player_credits": 1750, "enemy_credits": 950, "bonus": 0, "first_wave": 62.0, "wave_gap": 52.0, "min_gap": 40.0, "raids": false, "max_wave": 8, "harvesters": 1, "refineries": 1, "factories": 1, "turrets": 2, "allow_upgrades": false, "defense_base_cap": 6},
		"map_id": "msu_hills",
		"difficulty": 1,
		"timer_seconds": 330.0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m5_msu.jpg",
		"map_pos": Vector2(524, 336),
		"label_align": "right",
		"cast": ["igor", "dimon", "rila", "max", "mosadmin"],
		"summary": "Ливень на Воробьёвых горах. Автоматизированные дивизии Контура РКН сжимают кольцо вокруг высотки. Удержите смотровую МГУ, пока Рила срывает электронный замок блокировки!",
		"landmarks": "Главное здание МГУ, смотровая площадка, склоны набережной",
		"gags": "Освещённые склоны парка, грозовое небо над рекой, сирены кордона",
		"objectives": [
			["metro", "Удержать смотровую МГУ (+150)"],
			["factory", "Развернуть Крафт-танки (+150)"],
			["ruin", "Открыть фланговый обход (+120)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_msu.jpg",
				"fx": "storm",
				"speaker": "rila",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Все мои доклады о критическом сбое Контура РКН заблокировали сверху. Теперь автономный комплекс замкнул кольцо ударных машин вокруг Воробьёвых гор. Прикройте меня у смотровой — я взломаю её узел распределения вручную!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_bill.jpg",
				"fx": "storm",
				"shake": 0.7,
				"speaker": "mosadmin",
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(-0.03, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.18,
				"text": "Говорит Контур РКН. Сектор Воробьёвы горы переведён в режим полной изоляции. Все неучтённые отряды подлежат немедленному разоружению силами автономных подразделений."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"fx": "storm",
				"action": true,
				"shake": 0.6,
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Выкатываем тяжёлые Крафт-танки, Димон! Занимаем рубеж у смотровой и контролируем маяки по периметру — каждая удержанная точка ускорит работу Рилы!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_msu.jpg",
				"speaker": "rila",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Силовой купол над Воробьёвыми горами отключён! Но основное резервное ядро Контура РКН по-прежнему управляется через старые магистрали под центром Москвы."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_bill.jpg",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Командир, на открытую волну только что вышел Макс из Синдиката — у них на севере под Останкино ровно такой же штурм машин РКН. Нас действительно сталкивали друг с другом!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Геннадий прав: цифровую блокировку программно не взломать — нужен аналоговый рубильник ГОСТ-74 под Лубянкой. Спускаемся в спец-архив!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_bill.jpg",
				"speaker": "mosadmin",
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.0, 0.02),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Смотровая площадка зачищена. Сопротивление в секторе МГУ подавлено."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Мы не сдадим Воробьёвы горы машинам! Укрепляем подходы турелями, держим ретрансляторы и перестраиваем оборону!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Штормовой ливень над холмом, по склону ползёт вражеская броня. Готовимся к тяжёлой обороне.", "mood": "normal"},
				{"speaker": "rila", "text": "Начинаю обход протоколов защиты. Главное — не пускайте боевые роверы к терминалу смотровой!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Сопротивление зафиксировано. В сектор вводятся тяжёлые броневики и автономные патрули.", "mood": "mosadmin"},
				{"speaker": "dimon", "text": "Ну давай, машина! У нас тяжелые Крафт-танки на склоне — посмотрим, чья броня крепче!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Игорь, приём! Это Макс с Останкино! На нас идут те же автономные дивизии РКН — мы прекращаем вражду, пора объединяться!", "mood": "normal"},
				{"speaker": "igor", "text": "Принято, Макс. Выстоим эту ночь — дальше будем бить по общему врагу вместе.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "rila", "text": "Система заметила перехват! На смотровую выдвигаются усиленные бронегруппы РКН!", "mood": "alarm"},
				{"speaker": "dimon", "text": "Крафт-танки вперёд, инженерам прикрывать корпус! Держите маяки на флангах — Рила завершит сброс быстрее!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "igor", "text": "Холодный дождь заливает оптику, но позицию не сдадим. Дожимай, Рила!", "mood": "alarm"},
				{"speaker": "rila", "text": "Осталось пробить финальный ключ — держите строй ещё минуту!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "dimon", "text": "Смотровая за нами! Прожектора бьют через туман — видна вся излучина реки.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Крафт-танки вышли с конвейера! Бронебойный огонь на подавление!", "mood": "normal"}],
			"on_attack": [{"speaker": "rila", "text": "Прорыв на левом фланге! Подведите броню, пока враг не вошёл в периметр!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "dimon", "text": "Завал на боковой дороге убран. Фланговый обход открыт для наших машин.", "mood": "normal"}]
		}
	},
	{
		"id": "m6",
		"code": "M6",
		"faction": 1,
		"index": 5,
		"title": "Архив ГОСТ-74",
		"location": "Спец-архив под Лубянкой / Метро-2",
		"station": "Метро-2 · Архив",
		"biome": "Подземная ЭВМ · Зелёные лампы",
		"mission_type": "commando",
		"mission_type_label": "ТАКТИКА БЕЗ БАЗЫ",
		"unlock_hint": "Новое: Осадный ЖЭК и супероружие Q (Артудар) · Рейд",
		"star_par_seconds": 420.0,
		"star_max_losses": 6,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "carrier", "survivor", "barista", "engineer", "apc", "craft", "howitzer"], "upgrades": ["speed", "armor", "weapon"], "ability": true, "no_base": true, "enemy_no_base": true, "starting_units": ["survivor", "barista", "engineer", "apc", "apc", "craft", "howitzer"], "enemy_starting_units": []},
		"balance": {"player_credits": 1100, "enemy_credits": 900, "bonus": 0, "first_wave": 110.0, "wave_gap": 88.0, "min_gap": 68.0, "max_wave": 4, "turrets": 1, "harvesters": 1, "raids": false, "allow_ability": false, "commando_cap": 7},
		"d6_raid": {
			"core_kind": "gost_breaker",
			"core_cell": Vector2i(41, 41),
			"turrets": [
				Vector2i(30, 9), Vector2i(10, 30), Vector2i(24, 22),
				Vector2i(32, 24), Vector2i(38, 39), Vector2i(44, 39)
			],
			"garrison": [
				["scout", Vector2i(16, 6)], ["streamer", Vector2i(6, 18)],
				["streamer", Vector2i(35, 8)], ["buggy", Vector2i(37, 10)], ["drone", Vector2i(41, 13)],
				["streamer", Vector2i(8, 33)], ["buggy", Vector2i(12, 35)], ["drone", Vector2i(19, 35)],
				["neuro", Vector2i(28, 22)], ["buggy", Vector2i(29, 26)],
				["neuro", Vector2i(39, 28)], ["buggy", Vector2i(38, 42)], ["drone", Vector2i(44, 42)]
			],
			"crates": [
				[Vector2i(36, 13), "heal"],
				[Vector2i(5, 35), "rank"],
				[Vector2i(20, 24), "heal"],
				[Vector2i(39, 30), "heal"]
			]
		},
		"map_id": "metro_gost74",
		"difficulty": 1,
		"is_metro": true,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
		"map_pos": Vector2(472, 396),
		"label_align": "right",
		"cast": ["igor", "gennady", "dimon", "galina", "mosadmin"],
		"summary": "Подземный рейд в спец-архив ГОСТ-74 под Лубянкой: подавляйте турели артударом (Q) и Осадным ЖЭКом сквозь машинные залы к механическому рубильнику отключения сети.",
		"landmarks": "Релейные шкафы, рубильник ГОСТ-74, зал старых ЭВМ",
		"gags": "Стойки с магнитными лентами, зелёные индикаторы реле, опечатанные шкафы",
		"objectives": [
			["metro", "Взять пульт ГОСТ-74 (+150)"],
			["d6_all_terminals", "Взломать все пульты ГОСТ-74 (0/3)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"fx": "cyber",
				"action": true,
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.03, 0.0),
				"pan_to": Vector2(-0.03, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Минус шестьдесят четыре метра под Лубянкой. Автономная система посчитала живой город аномалией, но просчиталась в одном: фундамент под ней заложен вручную, и инженеры оставили аварийный аналоговый рубильник."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
				"fx": "metro",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Никакой связи с облаком — чистая медь, стальные реле и резервный контур ГОСТ семьдесят четвёртого года! Подавляйте автоматические турели артударом Q и тяжёлой артиллерией Осадного ЖЭКа — либо прикройте инженера у пульта!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_archive.jpg",
				"fx": "sparks",
				"action": true,
				"shake": 0.5,
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Пройдём мимо старых архивных стеллажей, снесём заслоны в машинном зале и обесточим этот подземный узел навсегда!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Главный силовой рубильник ГОСТ-74 отщёлкнут! Аналоговый контур обесточен, защита внешней крепости РКН потеряла значительную часть резервного питания."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_archive.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Релейная сеть в зале потухла, щиты над Кремлём ослабли. Экипажи готовы выходить на поверхность!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Поднимаемся на Красную площадь! Макс и Алиса уже уничтожили ядро Д-6 и ждут нас на открытой волне — заключаем временное перемирие и вместе штурмуем Цитадель РКН!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Заградительный огонь зажал отряд между стойками ЭВМ! Переводим дух, активно используем артудар Q по турелям и повторяем прорыв!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Берегите Осадный ЖЭК и инженера — каждый пульт ГОСТ-74 перезаряжает артиллерию и даёт подкрепление!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "gennady", "text": "Минус шестьдесят четыре метра. Воздух тяжёлый, гудят старые трансформаторы архива.", "mood": "normal"},
				{"speaker": "igor", "text": "Осадный ЖЭК держим сзади под прикрытием, передовые турели уничтожаем артударом Q.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Фиксируется проникновение в резервный фонд ГОСТ-74. Все нарушители подлежат ликвидации.", "mood": "mosadmin"},
				{"speaker": "galina", "text": "Боевым расчётам — прикрывать проходы, выбивать турели по одной!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "dimon", "text": "Каждое попадание Осадного ЖЭКа сотрясает весь коридор. Главное — не задеть несущие опоры свода.", "mood": "normal"},
				{"speaker": "galina", "text": "Не тормозите у стеллажей, наш путь лежит к центральному распределителю!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "gennady", "text": "Машинный зал впереди! Осталось прорваться к главному рубильнику ГОСТ-74 и сбросить питание сети!", "mood": "alarm"},
				{"speaker": "igor", "text": "Прикройте инженера: дотянется до пульта — перехватим управление без лишних потерь.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "igor", "text": "Последняя переборка перед целью. Держитесь, наверху уже ждёт Красная площадь.", "mood": "alarm"},
				{"speaker": "dimon", "text": "Дожимаем охрану зала! Вперёд, Орден!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "gennady", "text": "Реле сработало чисто! Подкрепление вступило в тоннель, артудар Q полностью перезаряжен!", "mood": "normal"}],
			"on_door": [{"speaker": "galina", "text": "Гермозатвор сдвинут! Проходим строем, не растягиваться!", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Атака из бокового зала! Автономная охрана бьёт в упор!", "mood": "alarm"}]
		}
	},

	# ==================== ОБЩИЙ ФИНАЛ · СОЮЗ ПРОТИВ ИИ ====================
	{
		"id": "f7",
		"code": "F7",
		"faction": 2,
		"player_faction": 0,
		"index": 6,
		"is_finale": true,
		"title": "Общий штурм: Цитадель РКН",
		"location": "Большая Москва · Красная площадь и Зарядье",
		"station": "Штурм Кремля",
		"biome": "Большая крепость РКН · Шторм",
		"mission_type": "finale",
		"mission_type_label": "ШТУРМ ЦИТАДЕЛИ",
		"unlock_hint": "ФИНАЛ · Особая техника: «ЕВА-015» и Сверхтанк «Мамонт-ЖЭК»",
		"star_par_seconds": 720.0,
		"star_max_losses": 18,
		"tech": {"restricted": false, "buildings": [], "units": [], "upgrades": [], "ability": true, "no_base": false},
		"balance": {"player_credits": 2200, "enemy_credits": 2600, "bonus": 550, "first_wave": 48.0, "wave_gap": 40.0, "min_gap": 28.0, "turrets": 4, "refineries": 2, "factories": 2, "max_wave": 15, "citadel_waves": true},
		"map_id": "kremlin_finale",
		"difficulty": 2,
		"fortified_enemy": true,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_f7_finale.jpg",
		"map_pos": Vector2(390, 462),
		"label_align": "center",
		"cast": ["max", "alisa", "serega", "lena", "kostya", "igor", "gennady", "dimon", "rila", "mosadmin"],
		"summary": "Шторм над Красной площадью: Синдикат и Орден выступают единым фронтом. Захватите 3 маяка на площади, подтяните союзные колонны и уничтожьте Цитадель и Колосса РКН!",
		"landmarks": "Спасская башня, Собор Василия Блаженного, Цитадель РКН, Кремлёвская набережная",
		"gags": "Прожекторы над Кремлём, обрушенные кордоны набережной, сигнальные маяки",
		"objectives": [
			["metro", "Захватить маяки Красной площади (+союзники)"],
			["factory", "Развернуть тяжёлую спецтехнику (+150)"],
			["ruin", "Прорвать внешние бастионы (+120)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_truce.jpg",
				"fx": "storm",
				"action": true,
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.04, 0.0),
				"pan_to": Vector2(0.03, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Игорь, старые счёты отменяются. По всему Садовому кольцу выдвигаются боевые колонны Контура РКН. Если не ударим единым фронтом прямо сейчас — завтра центр закроют на полную изоляцию!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_allies.jpg",
				"fx": "storm",
				"action": true,
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.03, 0.0),
				"pan_to": Vector2(-0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Согласен, Макс. Сначала уничтожим общий узел угнетения на Красной площади, а всё остальное решим после победы, когда вернём городу свободу."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_columns.jpg",
				"fx": "storm",
				"action": true,
				"shake": 0.6,
				"speaker": "rila",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Оборона Д-6 и рубильник ГОСТ-74 ослабили внешние барьеры. Костя и Геннадий уже ведут тяжёлую технику к набережной. Захват трёх кремлёвских маяков даст прямой прорыв на главную цитадель!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_finale.jpg",
				"fx": "storm",
				"shake": 0.8,
				"speaker": "mosadmin",
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, -0.01),
				"pan_to": Vector2(0.0, 0.02),
				"zoom_from": 1.10,
				"zoom_to": 1.18,
				"text": "Зафиксировано объединение враждебных группировок. Протокол 451 переведён в режим полной ликвидации. Все подходы к Кремлю под огнём системы."
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_dawn.jpg",
				"fx": "dusk",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.03, 0.0),
				"pan_to": Vector2(0.02, -0.02),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Цитадель Контура РКН пала, Колосс РКН уничтожен! Глушилки замолкли по всему кольцу, и над Красной площадью впервые за долгое время встаёт чистый рассвет."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_allies.jpg",
				"fx": "dusk",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.07,
				"zoom_to": 1.15,
				"text": "Достойная работа, Синдикат. Геннадий отключает оставшиеся реле, а наши отряды отводят блокпосты. Москва снова открыта для своих жителей."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_truce.jpg",
				"fx": "dusk",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Эфир свободен, переправы и станции тоннелей восстанавливаются. Станция «Пепельное Кольцо» пройдена — мы отстояли город!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_finale.jpg",
				"speaker": "mosadmin",
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.0, 0.02),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Прорыв на Красной площади остановлен. В секторе введён бессрочный режим полной блокировки и комендантский час."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_columns.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.13,
				"text": "Отводим бронетехнику к набережной, не бросаем союзный плацдарм! Возьмём три маяка на площади, подтянем резервы и сокрушим Цитадель!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Впервые идем на одной частоте с Комендантом Игорем. Впереди последний штурм.", "mood": "normal"},
				{"speaker": "igor", "text": "Держите строй, ребята. Против такой угрозы нужно бить всем городом.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "dimon", "text": "Подтягиваю тяжёлые машины на правый фланг — прикрою лёгкие группы Синдиката!", "mood": "normal"},
				{"speaker": "alisa", "text": "Принято, Димон! Переключаем сканеры на общую сетку, держим темп!", "mood": "normal"}
			],
			"side": [
				{"speaker": "lena", "text": "Над площадью густая засветка прожекторов и сильные помехи ПВО.", "mood": "normal"},
				{"speaker": "galina", "text": "Уничтожим их передовые посты вдоль стены и освободим обзор разведчикам!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Аномальное объединение субъектов пресекается протоколом 451. Усиление огневого вала!", "mood": "mosadmin"},
				{"speaker": "serega", "text": "Заслон у Спасской трещит! Подводим тяжёлую технику к центру площади!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "rila", "text": "Внешний контур защиты Цитадели перегружен. Будьте готовы к последнему броску автоматики!", "mood": "normal"},
				{"speaker": "gennady", "text": "Схемы обороны передо мной, тяжёлые снаряды в стволах. Заканчиваем этот бой!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "Маяк захвачен! Моторизованные колонны союзников выходят на площадь.", "mood": "normal"},
				{"speaker": "gennady", "text": "Отличная работа, Костя! Теперь у Цитадели откажет защита.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Особая техника вступила в строй! Продавливаем кремлёвский периметр!", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "igor", "text": "Массивная контратака с площади! Всем орудиям прикрыть базы!", "mood": "alarm"}
			],
			"on_ruin": [
				{"speaker": "serega", "text": "Внешний бастион обрушен! Проход к цитадели полностью открыт!", "mood": "normal"},
				{"speaker": "dimon", "text": "Подводим тяжёлые машины в пролом! Добиваем укрепления врага!", "mood": "normal"}
			]
		}
	}
]


static func get_mission(id: String) -> Dictionary:
	for m: Dictionary in MISSIONS:
		if str(m.id) == id:
			return m
	return {}


static func get_character(id: String) -> Dictionary:
	return CHARACTERS.get(id, CHARACTERS["max"])


static func missions_for_faction(faction: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in MISSIONS:
		if int(m.faction) == faction or bool(m.get("is_finale", false)):
			out.append(m)
	return out


static func next_mission_id(id: String) -> String:
	var cur := get_mission(id)
	if cur.is_empty() or bool(cur.get("is_finale", false)):
		return ""
	var f: int = int(cur.faction)
	var idx: int = int(cur.index) + 1
	if idx >= 6:
		return "f7"
	for m: Dictionary in MISSIONS:
		if int(m.faction) == f and int(m.index) == idx:
			return str(m.id)
	return ""
