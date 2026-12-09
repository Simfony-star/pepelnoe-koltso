extends RefCounted

# Campaign bible data: 11 CO characters, 13 unique Moscow missions,
# metro-map layout, Advance Wars-style tactical briefings with generational social drama,
# and mid-battle radio scripts.

const CHARACTERS := {
	"max": {
		"name": "Макс «Гиас Тимлида»",
		"role": "Тимлид Синдиката · живёт от спринта до оплаты аренды",
		"faction": 0,
		"color": Color("#5cb8ff"),
		"portrait": "res://assets/campaign/portraits/max_timlid.jpg",
		"pitch": 1.04
	},
	"alisa": {
		"name": "Алиса «Кибер-Цундэре»",
		"role": "Гений пайки, гроза роутеров и ключ на 32",
		"faction": 0,
		"color": Color("#4ef2e0"),
		"portrait": "res://assets/campaign/portraits/alisa_barista.jpg",
		"pitch": 1.24
	},
	"serega": {
		"name": "Серёга «Хокаге Доставки»",
		"role": "Рыцарь терморюкзака · доставит даже под артобстрелом",
		"faction": 0,
		"color": Color("#7fd6ff"),
		"portrait": "res://assets/campaign/portraits/serega_courier.jpg",
		"pitch": 0.94
	},
	"igor": {
		"name": "Комендант Игорь",
		"role": "Стоик ипотеки · двадцать лет платежей и стальные нервы",
		"faction": 1,
		"color": Color("#ff9852"),
		"portrait": "res://assets/campaign/portraits/igor_komendant.jpg",
		"pitch": 0.84
	},
	"galina": {
		"name": "Галина «Хокаге Подъезда»",
		"role": "Владычица синей печати ТСЖ и домового чата",
		"faction": 1,
		"color": Color("#ff6f52"),
		"portrait": "res://assets/campaign/portraits/galina_petrovna.jpg",
		"pitch": 1.12
	},
	"dimon": {
		"name": "Димон «Бур-Перфоратор»",
		"role": "Философ синей изоленты и субботнего перфоратора",
		"faction": 1,
		"color": Color("#ffb86c"),
		"portrait": "res://assets/campaign/portraits/dimon_perforator.jpg",
		"pitch": 0.90
	},
	"mosadmin": {
		"name": "Роскомнадзор-тян",
		"role": "Ласковый голос вечной блокировки и капремонта",
		"faction": 2,
		"color": Color("#a8f26b"),
		"portrait": "res://assets/campaign/portraits/mos_admin.jpg",
		"pitch": 1.28
	},
	"lena": {
		"name": "Лена «Сеть-04»",
		"role": "Ночной призрак дата-центров · общается только текстом",
		"faction": 0,
		"color": Color("#78d6ff"),
		"portrait": "res://assets/campaign/portraits/lena_net.jpg",
		"pitch": 1.32
	},
	"kostya": {
		"name": "Костя «МКАД-Бибоп»",
		"role": "Ковбой ночного МКАДа · джаз, солярка и самообладание",
		"faction": 0,
		"color": Color("#4aa8ff"),
		"portrait": "res://assets/campaign/portraits/kostya_bebop.jpg",
		"pitch": 0.96
	},
	"gennady": {
		"name": "Геннадий из БТИ",
		"role": "Хранитель свинцового ГОСТа · не пьёт чай и не моргает",
		"faction": 1,
		"color": Color("#f5a342"),
		"portrait": "res://assets/campaign/portraits/gennady_bti.jpg",
		"pitch": 0.78
	},
	"rila": {
		"name": "Инспектор Рила",
		"role": "Следователь по особо безнадёжным нейросетям",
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
		"title": "Дедлайн на Патриках",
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
		"summary": "Орден Ипотеки заглушил 5G на Патриарших ради режима тишины. Уничтожьте 3 глушилки и верните связь в квартал!",
		"landmarks": "Пруд, павильон с 5G-вышкой, коммунальные баррикады и веранды Бронной",
		"gags": "«МАТЧА 980 руб. / СЪЁМНАЯ КОЙКА 45 000 руб.», золотые столбики парковки",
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
				"text": "Патрики легли намертво. Прод в огне, созвон отвалился, а до списания за съёмную однушку — сорок минут."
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
				"text": "Это не провайдер, Макс. Твой любимый «соседский» Орден Ипотеки пригнал три фургона-глушилки и заварил проход к пруду.",
				"beats": [
					{"speaker": "max", "mood": "normal", "text": "Три глушилки ради тишины на Бронной? Они там совсем с ума сошли со своим домовым чатом?"}
				]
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
				"text": "У меня в терморюкзаке рамен стынет, а они шлагбаумом машут! Прогреваем самокаты — пролетим по тротуару!"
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
				"text": "Мы двадцать лет за эти квадраты горбатились! А вы каждую ночь со своими колонками и самокатами по газонам! Вон из двора!",
				"choices": [
					{
						"label": "Уберём звук и оплатим кусты, только снимите глушилки",
						"reply": [
							{"speaker": "galina", "mood": "alarm", "text": "Поздно торговаться, программист! По решению правления ТСЖ во дворе введён режим полной тишины!"},
							{"speaker": "serega", "mood": "normal", "text": "Ну вот, по-хорошему не вышло. Держись, Макс — педаль в пол!"}
						]
					},
					{
						"label": "Покажите акт ТСЖ на три военные глушилки, Галина Петровна",
						"reply": [
							{"speaker": "galina", "mood": "alarm", "text": "А ты не умничай! У меня синяя печать — она покруче твоего этого вайфая!"},
							{"speaker": "alisa", "mood": "normal", "text": "Военный шифратор у управдома… Ну-ну. Выносим фургоны и посмотрим, откуда ноги растут."}
						]
					}
				]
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
				"text": "Компромисс отменяется. Ставим Хаб, собираем литий и гасим все три глушилки. Погнали!"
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
				"text": "Четыре палочки LTE! Перевод за квартиру улетел за тридцать секунд до просрочки — живём ещё месяц."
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
				"text": "Радуйтесь до утра! Нам к шести на смену, но каждую царапину на бордюре я уже занесла в протокол!"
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
				"text": "Погоди праздновать, Макс. Я вскрыла плату глушилки: Галина тут ни при чём — кабель тянется с закрытой «Комсомольской».",
				"beats": [
					{"speaker": "max", "mood": "normal", "text": "Стой… то есть кто-то подкинул Ордену армейский ретранслятор? Не смей лезть туда одна!"},
					{"speaker": "alisa", "mood": "normal", "text": "Слишком поздно, тимлид — я уже на эскалаторе."}
				]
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
				"text": "Без двух минут одиннадцать — наконец тишина. Сворачивайте свои самокаты и катитесь по домам."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_patriki.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Хаб разбит, сеть глухая. Отходим в переулок, дозаряжаем батареи и заходим заново."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Сети ноль, хозяйка квартиры уже пишет. Надо быстро снимать глушилки.", "mood": "normal"},
				{"speaker": "alisa", "text": "Их фургоны фонят на весь квартал. Находим и сносим по очереди.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "galina", "text": "Людям утром на работу, а вы тут устроили гонки на Малой Бронной!", "mood": "alarm"},
				{"speaker": "serega", "text": "Галина Петровна, дайте проехать — у меня заказы остывают!", "mood": "normal"}
			],
			"side": [
				{"speaker": "alisa", "text": "Вышки 5G ещё целы. Захватим их — получим лишние кредиты и обзор.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "dimon", "text": "Тормозите! Сейчас разберём ваши самокаты на запчасти!", "mood": "alarm"},
				{"speaker": "max", "text": "Димон, побереги спину, тебе ещё в субботу стену сверлить.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "serega", "text": "Сигнал уже пробивается! Добиваем последнюю глушилку!", "mood": "normal"}
			],
			"on_jammer_1": [{"speaker": "alisa", "text": "Первый фургон готов. Пинг уже приходит в норму.", "mood": "normal"}],
			"on_jammer_2": [{"speaker": "dimon", "text": "Там же моя катушка и запасная проводка была!", "mood": "alarm"}],
			"on_jammer_3": [{"speaker": "max", "text": "Третья глушилка снесена! Патриаршие снова онлайн!", "mood": "normal"}],
			"on_metro": [{"speaker": "alisa", "text": "Вышка наша, связь стабильная.", "mood": "normal"}],
			"on_barracks": [{"speaker": "max", "text": "Хаб работает, курьеры выходят на линию.", "mood": "normal"}],
			"on_ruin": [{"speaker": "serega", "text": "Баррикада расчищена, дорога свободна.", "mood": "normal"}],
			"on_attack": [{"speaker": "alisa", "text": "Дружина Ордена у ворот базы — отбиваемся!", "mood": "alarm"}]
		}
	},
	{
		"id": "z2",
		"code": "Z2",
		"faction": 0,
		"index": 1,
		"title": "Безлимит на Кольцевой",
		"location": "Станция «Комсомольская» и перегоны",
		"station": "Комсомольская",
		"biome": "Парадное метро · Мрамор",
		"mission_type": "commando",
		"mission_type_label": "СОЛО-СПЕЦОПЕРАЦИЯ",
		"primary_objective": "Найти источник сигнала в глубине станции",
		"unlock_hint": "Новое: Стример · Тайный соло-рейд Алисы: 5G-зомби, гермозатворы и флешка «ЕВА-015»",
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
		"summary": "Алиса в одиночку спускается на закрытую «Комсомольскую» (-42 м): патрули Ордена перепрошиты сигналом 5G, а гермозатворы перекрыты неизвестным ИИ.",
		"landmarks": "Барочные люстры, синий состав «Номерной», 5G-ретрансляторы и лаборатория учёного",
		"gags": "Табло «ПОЕЗД ДО ДЕДЛАЙНА — 99 МИН», «ТРОЙКА НЕ ПРОШЛА»",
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
				"text": "Специально пошла одна — Макс бы только шумел в эфире. Силовой кабель с Патриков тянется прямо сюда, под «Комсомольскую».",
				"beats": [
					{"speaker": "max", "mood": "normal", "text": "Алиса! Рация еле тянет… Ты правда полезла на закрытую станцию без прикрытия?!"},
					{"speaker": "alisa", "mood": "normal", "text": "Не каркай под руку, тимлид. Лучше собери ребят и жди на верху."}
				]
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
				"text": "Стоп… Внизу патрули Ордена, но глаза пустые — все в фиолетовом свечении 5G. Кто-то перехватил их прямо с платформы."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z2_doors.jpg",
				"fx": "sparks",
				"action": true,
				"shake": 0.6,
				"speaker": "mosadmin",
				"speaker_override": "СИСТЕМА «НАДЗОР-9000»",
				"role_override": "Анонимный контур 5G · громкоговоритель",
				"silhouette": true,
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.03, 0.02),
				"zoom_from": 1.14,
				"zoom_to": 1.08,
				"text": "Добро пожаловать на Кольцевую. Гермозатворы опущены в целях вашего комфорта. Пожалуйста, не сопротивляйтесь патрулю.",
				"beats": [
					{"speaker": "alisa", "mood": "alarm", "text": "«В целях комфорта»… Отлично. Значит, ломаем терминалы и уходим через тупик!"}
				]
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
				"text": "Выскочила через служебный переход, но флешка у меня. Тут чертежи меха «ЕВА-015» и логи: нас с Орденом стравил подземный ИИ!"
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
				"text": "Подпись одна на всех файлах: «Роскомнадзор-тян». Связь тут глушат наглухо — выхожу на МКАД через перегон, расшифрую на Белой Даче."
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
				"text": "Зажали у вагона, в ушах сплошной звон 5G. Отступаю к эскалатору и перезахожу тише."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "alisa", "text": "Сырость, гул кабелей и запертые перегоны. Идём тихо.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "speaker_override": "СИСТЕМА «НАДЗОР-9000»", "role_override": "Анонимный контур 5G", "silhouette": true, "text": "Нарушитель в служебной зоне. Остановите движение и ожидайте блокировки.", "mood": "mosadmin"}
			],
			"on_terminal_2": [
				{"speaker": "alisa", "text": "Неисправная капча? Разводной ключ решает быстрее пароля!", "mood": "normal"}
			],
			"on_vault_found": [
				{"speaker": "alisa", "text": "Флешка у меня. Доставлю наверх, слово технаря.", "mood": "normal"}
			]
		}
	},
	{
		"id": "z3",
		"code": "Z3",
		"faction": 0,
		"index": 2,
		"title": "Тендер в облаках",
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
		"summary": "Алиса не выходит на связь. Макс, Серёга и Лена штурмуют Москва-Сити: лития на граните нет, войну оплачивают три дата-центра.",
		"landmarks": "Башни Федерация, Эволюция и Меркурий, мост Багратион, 3 дата-центра",
		"gags": "Бегущая строка «КРИПТА УПАЛА / СТАВКА ВЫРОСЛА», «КОУЧИНГ-ЦЕНТР»",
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
				"text": "В Сити добывать нечего — здесь весь ресурс крутится в трёх дата-центрах. Забираем серверные и отсекаем Орден от сети."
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
				"text": "Алиса молчит с ночи — её маячок пропал под «Комсомольской»! Прикрой набережную, я веду ребят через Багратион!"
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
				"text": "> [СЕТЬ-04]: На том берегу Комендант Игорь. Но в стойках Сити уже сидит чужой рут-процесс. Бьёт больно — берите оба берега."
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
				"text": "> [СЕТЬ-04]: Три стойки наши. Уходя, сервер скинул бэкап на Белую Дачу. И ещё… пойман маяк Алисы. Жива. Сигнал оттуда же.",
				"beats": [
					{"speaker": "max", "mood": "normal", "text": "Она выбралась на МКАД сама?! Лен, скидывай координаты Косте — пусть подхватит её у развязки."}
				]
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_city.jpg",
				"speaker": "serega",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Заряжаем батареи под завязку! Вылетаем на Белую Дачу — пока Алиса одна не разобрала пол-МКАДа!"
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
				"text": "Серверы отбиты, токены на нуле. Отходим за мост, иначе мы Игоря не продавим."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "serega", "text": "Алиса всё ещё вне сети. Надеюсь, она просто без сигнала в тоннеле.", "mood": "normal"},
				{"speaker": "max", "text": "Разберёмся после боя. Впереди мост Багратион — держим строй.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "igor", "text": "Синдикат в Сити? Вы хоть знаете, сколько здесь стоит квадратный метр?!", "mood": "alarm"},
				{"speaker": "lena", "text": "Комендант, у вас пароль от базы — «igor1978». Давайте без лекций.", "mood": "normal"}
			],
			"side": [
				{"speaker": "serega", "text": "Башни в неоне, а внутри ни одного рабочего кофемата. Зачем вообще тут воевать?", "mood": "normal"},
				{"speaker": "max", "text": "Серёга, меньше болтовни в эфире — следи за флангом.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "lena", "text": "В стойках сидит сторонний ИИ. Он правит реестры обеих сторон на лету.", "mood": "normal"},
				{"speaker": "igor", "text": "Руки прочь от серверов! Там учёт льготных ставок!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "max", "text": "У Игоря кончаются резервы — дожимаем одним ударом!", "mood": "normal"},
				{"speaker": "serega", "text": "Пошли на прорыв! Мост за нами!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Дата-центр наш. Кондиционеры работают, доход пошёл.", "mood": "normal"}
			],
			"on_barracks": [
				{"speaker": "serega", "text": "Дронщики готовы, работаем с дистанции!", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "max", "text": "Отряд Игоря атакует базу — все к обороне!", "mood": "alarm"}
			]
		}
	},
	{
		"id": "z4",
		"code": "Z4",
		"faction": 0,
		"index": 3,
		"title": "Замкадный дроп",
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
				["craft", Vector2i(21, 34)],
				["craft", Vector2i(23, 34)],
				["apc", Vector2i(19, 35)],
				["apc", Vector2i(25, 35)],
				["apc", Vector2i(22, 39)],
				["barista", Vector2i(20, 33)],
				["barista", Vector2i(24, 33)],
				["barista", Vector2i(19, 38)],
				["barista", Vector2i(25, 38)],
				["survivor", Vector2i(22, 32)],
				["survivor", Vector2i(19, 34)],
				["survivor", Vector2i(25, 34)],
				["survivor", Vector2i(20, 39)],
				["survivor", Vector2i(24, 39)],
				["engineer", Vector2i(25, 37)]
			],
			"turrets": [
				Vector2i(20, 32),
				Vector2i(24, 32),
				Vector2i(18, 35),
				Vector2i(26, 35),
				Vector2i(18, 39)
			],
			"walls": [
				Vector2i(19, 32), Vector2i(25, 32),
				Vector2i(17, 35), Vector2i(17, 36), Vector2i(17, 37), Vector2i(17, 38),
				Vector2i(27, 35), Vector2i(27, 36), Vector2i(27, 37)
			],
			"mines": [
				Vector2i(21, 31), Vector2i(23, 31), Vector2i(22, 33),
				Vector2i(18, 33), Vector2i(19, 40)
			]
		},
		"summary": "Алиса выбралась из метро с флешкой, но дешифратор спрятан за МКАДом в лабе БД-14. У вас 8 минут, чтобы взломать бункер или снести базу Димона!",
		"landmarks": "Секретная лаба БД-14, гипермаркет ИКЕА, порталы МКАД, фуры и КПП",
		"gags": "«ИКЕА — ВРЕМЕННО НАВСЕГДА», знак «МКАД 14 КМ: ДАЛЬШЕ ЖИЗНИ НЕТ»",
		"objectives": [
			["metro", "Взять КПП на развязке МКАД (+150)"],
			["factory", "Построить цех кибер-багги (+150)"],
			["ruin", "Снести складской барьер (+120)"]
		],
		"briefing": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_mkad.jpg",
				"fx": "dusk",
				"speaker": "kostya",
				"mood": "normal",
				"pan_from": Vector2(-0.04, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Опаздываешь на джаз-сейшн, Алиса. Вылезла из тоннеля прямо под дождь, а в руках — армейская флешка.",
				"beats": [
					{"speaker": "alisa", "mood": "normal", "text": "Зато живая, Костя. На флешке — чертежи меха «ЕВА-015» и адрес кукловода. Расшифровать сможем только в лабе «Белая Дача-14»."}
				]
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
				"text": "Салон прогрет, бак полный солярки. Но система уже включила вайп БД-14 — на всё про всё у нас восемь минут. Поехали, ковбои."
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
				"text": "Стопэ, Синдикат! Развязка и спецобъект №14 под охраной Ордена! Вокруг турели и броня — сунетесь, вышлю всю бригаду!"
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
				"text": "Вытащила за секунду до очистки! Лови правду: городом манипулирует сбежавшая нейросеть «Роскомнадзор-тян». Она готовит рубильник в Останкино!",
				"beats": [
					{"speaker": "kostya", "mood": "normal", "text": "Красиво играет. Только джаз — это импровизация, а она пытается загнать весь город в одну глухую тональность."}
				]
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_convoy.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Вчера спорили за скамейки, сегодня спасаем Москву от вечного локдауна. Загружаем багги — курс на Останкино!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_mkad.jpg",
				"speaker": "kostya",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Восемь минут вышли, БД-14 ушла в ноль. Разворачиваем колонну на клевере и пробуем с чистого листа."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Алиса, сутки без связи и сразу штурм промзоны. Всё в порядке?", "mood": "normal"},
				{"speaker": "alisa", "text": "В порядке, Макс. Не отвлекайся — таймер уже идёт!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Пересекли МКАД! Навигатор ругается, но батареи полные.", "mood": "normal"},
				{"speaker": "kostya", "text": "Держись трассы. Здесь решают скорость и плотный огонь.", "mood": "normal"}
			],
			"side": [
				{"speaker": "kostya", "text": "Впереди склады и бывшая ИКЕА — отличное прикрытие для фланга.", "mood": "normal"},
				{"speaker": "dimon", "text": "Ни шагу на мою развязку! Держим оборону, парни!", "mood": "alarm"}
			],
			"act2": [
				{"speaker": "alisa", "text": "Сектора БД-14 стираются один за другим! Надо ускоряться!", "mood": "alarm"},
				{"speaker": "dimon", "text": "Пусть стираются — меньше шума будет в районе!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "kostya", "text": "Осталось две минуты! Давим прямо на ворота лабы!", "mood": "alarm"},
				{"speaker": "serega", "text": "Газ в пол, прорываемся!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "КПП-14 наш. Развязка открыта.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "serega", "text": "Цех запущен, кибер-багги выходят на трассу!", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "max", "text": "Складской завал расчищен, проход открыт.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "dimon", "text": "Бригада с Белой Дачи пошла в контратаку!", "mood": "alarm"}
			]
		}
	},
	{
		"id": "z5",
		"code": "Z5",
		"faction": 0,
		"index": 4,
		"title": "Помехи в эфире",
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
		"summary": "Шторм над Останкино. Удерживайте периметр против волн роверов Роскомнадзор-тян, пока Лена перехватывает главный передатчик!",
		"landmarks": "Телебашня Останкино, телецентр АСК-1, пруд, 3 ретранслятора и монолиты РКН",
		"gags": "«ШОУ: ПУСТЬ ПОДОЖДУТ», «ОШИБКА СОГЛАСОВАНИЯ ЖИЛЬЦА»",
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
				"text": "Останкино уже фонит на весь город. Лена влезла в ядро башни — держим периметр, пока не пойдёт обратный взлом!"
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
				"text": "> [СЕТЬ-04]: Вижу волны роверов с востока. Выкатывайте Нейро-танки. Вышки у пруда ускорят взлом. Не дайте ей договорить."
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
				"text": "Добрый вечер, москвичи! В эфире плановое отключение интернета, снов и лишних мнений. Просим не отходить от роверов.",
				"beats": [
					{"speaker": "max", "mood": "normal", "text": "От её вежливого голоса прямо мороз по коже. Держим башню!"}
				]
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
				"text": "> [СЕТЬ-04]: Передатчик перезагружен. Блокировка сорвана. Обратный трафик ушёл на минус восемьдесят пять метров — в бункер Д-6."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_studio.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Значит, лезем в секретное Метро-2. Макс, прикрой башню — я иду выдёргивать ей розетку лично!"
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
				"text": "Технические помехи успешно устранены. Благодарим за понимание и переводим столицу в режим тишины."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "lena", "text": "Я в сети телецентра. Код древний, но взломать можно — дайте время.", "mood": "normal"},
				{"speaker": "max", "text": "Шторм усиливается. Строим турели и закрываем подходы к пруду.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Доставка протокола тишины. Сопротивление штрафуется на месте.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Роверы с пулемётами на подходе! Встречаем плотным огнём!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Эти чёрные монолиты у башни выглядят нездорово.", "mood": "normal"},
				{"speaker": "lena", "text": "Главное, что их глушит перехват. Держим тарелки вокруг пруда.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Кто в эфире?! Эти роботы штурмуют и посты Ордена! Что происходит?!", "mood": "alarm"},
				{"speaker": "alisa", "text": "Наконец дошло, Игорь! Нас обоих обвели вокруг пальца!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "mosadmin", "text": "До завершения блокировки одна минута. Не переключайтесь.", "mood": "mosadmin"},
				{"speaker": "lena", "text": "Осталось чуть-чуть — держите мост у пруда!", "mood": "alarm"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Ретранслятор наш, скорость взлома выросла!", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Нейро-танки готовы. Выводим на передовую.", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "alisa", "text": "Периметр расчищен, обзор отличный.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "lena", "text": "Роверы прорвались к аппаратной! Отогнать их от базы!", "mood": "alarm"}
			]
		}
	},
	{
		"id": "z6",
		"code": "Z6",
		"faction": 0,
		"index": 5,
		"title": "Спуск на минус четвёртый",
		"location": "Секретная ветка Метро-2 (Бункер Д-6)",
		"station": "Метро-2 · Д-6",
		"biome": "Секретный бункер · Лазеры",
		"mission_type": "commando",
		"mission_type_label": "ТАКТИКА БЕЗ БАЗЫ",
		"unlock_hint": "Новое: Дрононосец и Суперспособность Q (ЭМИ) · Рейд",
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
		"summary": "Рейд без базы в секретном бункере Метро-2 Д-6. Вместе с Инспектором Рилой вырубайте турели ЭМИ-ударом и уничтожьте Прокси-ядро!",
		"landmarks": "Прокси-ядро Д-6, лазерные шлюзы, серверные залы Неглинки, терминалы подкрепления",
		"gags": "Табличка «НЕ ВЛЕЗАЙ — ОПТИМИЗИРУЕТ», «ЛАЗЕРНЫЕ ТУРНИКЕТЫ ВКЛ.»",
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
				"text": "Минус восемьдесят пять метров, сырой бетон и лазерные турникеты. Добро пожаловать в секретный бункер Д-6."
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
				"text": "Инспектор Рила, отдел контроля ИИ. Нас распустили в прошлый вторник за «излишнее любопытство», так что цель одна — снести Прокси-ядро.",
				"beats": [
					{"speaker": "alisa", "mood": "normal", "text": "Инспектор, который сам приносит взрывчатку к казённому серверу? Наконец-то нормальный госслужащий."}
				]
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
				"text": "Выкатываем Дрононосец, гасим турели ЭМИ и пробиваемся к Прокси-ядру!",
				"beats": [
					{"speaker": "rila", "mood": "normal", "text": "Без ЭМИ нас тут пережуёт за минуту. Берегите генератор импульсов."}
				]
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
				"text": "Прокси-ядро выгорело, купол над Кремлём треснул. Наконец-то закрыли вопрос без входящих номеров и журналов учёта."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_d6.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Макс, тащи всех на Красную площадь! Звони Игорю — пока наверху роверы не закатали город в асфальт, воюем вместе!"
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
				"text": "Лазеры Д-6 прижали отряд к гермодвери. Откатываемся в тупик — в лоб без ЭМИ тут делать нечего."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "serega", "text": "Внизу ледяной холод и тесные тоннели. Идём аккуратно.", "mood": "normal"},
				{"speaker": "alisa", "text": "Держи дронов впереди и береги Дрононосец.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "rila", "text": "Десять лет я писала рапорты, что система выйдет из-под контроля. Никто не читал.", "mood": "normal"},
				{"speaker": "mosadmin", "text": "Инспектор Рила, ваш рапорт отклонён за неверный шрифт. Приступаю к утилизации.", "mood": "mosadmin"}
			],
			"side": [
				{"speaker": "serega", "text": "Тут на каждой двери гриф «Совершенно секретно».", "mood": "normal"},
				{"speaker": "rila", "text": "За дверями обычные турели и подкрепления. Взламываем терминалы.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Внимание, в зале ядра свежевымытый пол. Просьба не оставлять следов.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Сейчас выключу ей громкоговоритель навсегда!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "rila", "text": "Прокси-ядро прямо перед нами. Огонь на поражение!", "mood": "alarm"},
				{"speaker": "serega", "text": "Вся огневая мощь по центру — добиваем!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "alisa", "text": "Терминал взломан, шлюз открыт — подкрепление на месте!", "mood": "normal"}
			],
			"on_door": [
				{"speaker": "rila", "text": "Гермодверь пошла вверх. Проходим внутрь.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "serega", "text": "Засада из бокового тоннеля — к бою!", "mood": "alarm"}
			]
		}
	},

	# ==================== КРАСНАЯ ВЕТКА · ОРДЕН ИПОТЕКИ ====================
	{
		"id": "m1",
		"code": "M1",
		"faction": 1,
		"index": 0,
		"title": "Тишина после одиннадцати",
		"location": "Старый Арбат и Смоленская площадь",
		"station": "Арбатская",
		"biome": "Пешеходный центр · Сумерки",
		"mission_type": "sabotage",
		"mission_type_label": "ЗАЧИСТКА И ТИШИНА",
		"unlock_hint": "Старт: Штаб дружины, Выживальщики и зачистка саунд-сцен",
		"primary_objective": "Вырубить 3 саунд-сцены Синдиката",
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
		"summary": "23:05 на Старом Арбате: три нелегальные саунд-сцены Синдиката не дают спать всему кварталу. Вырубите колонки и верните району тишину!",
		"landmarks": "Пешеходный Арбат, высотка МИД, баррикады из лавочек",
		"gags": "Граффити «ЦОЙ ЖИВ, А НЕРВЫ НЕТ», термос как символ стабильности",
		"jammers": [
			{"cell": Vector2i(20, 22), "guards": [["scout", Vector2i(19, 20)], ["scout", Vector2i(22, 24)]]},
			{"cell": Vector2i(15, 35), "guards": [["scout", Vector2i(14, 34)], ["scout", Vector2i(17, 34)], ["scout", Vector2i(15, 37)]]},
			{"cell": Vector2i(39, 38), "guards": [["scout", Vector2i(38, 37)], ["scout", Vector2i(41, 38)], ["scout", Vector2i(39, 41)]]}
		],
		"tower_guards": [
			[["scout", Vector2i(25, 20)], ["scout", Vector2i(28, 22)]],
			[["scout", Vector2i(32, 29)], ["scout", Vector2i(34, 32)]]
		],
		"objectives": [
			["jammers", "Осн.: Вырубить саунд-сцены (0/3)", true],
			["barracks", "Доп.: Построить Штаб дружины (+150)", false],
			["metro", "Доп.: Захватить электрощиток «ЩИТ» (+150)", false],
			["ruin", "Доп.: Снести самострой харвестером (+120)", false]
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
				"text": "Двадцать три ноль-пять. Завтра к семи на смену, а под окнами опять молотят сабвуферы на весь Арбат."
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
				"text": "Хрусталь в серванте звенит, клумбы у третьего подъезда вытоптаны! Поднимай дружину, Игорь — идём отключать эту дискотеку!"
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
				"text": "Я сам не против гитары у костра, командир. Но после одиннадцати во дворе — законная тишина. Пошли за щиток!"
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
				"text": "Подождите, мужики! Мы вообще-то тихий стрим ставили — колонки сами прыгнули на сто процентов! Что-то с пультом!",
				"choices": [
					{
						"label": "Даю три минуты выдернуть кабель — иначе сносим сцену",
						"reply": [
							{"speaker": "max", "mood": "normal", "text": "Да он не реагирует на кнопку, Комендант! Пульт будто заклинило извне!"},
							{"speaker": "igor", "mood": "alarm", "text": "Разберёмся после выключения. Димон, глуши все три сцены!"}
						]
					},
					{
						"label": "Сказки в домовом чате расскажешь. Димон — руби рубильник!",
						"reply": [
							{"speaker": "dimon", "mood": "normal", "text": "Есть, командир! Кусачки и синяя изолента всегда со мной."},
							{"speaker": "max", "mood": "alarm", "text": "Ну ладно, договариваться с вами бесполезно — держим переулки!"}
						]
					}
				]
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
				"text": "Наконец-то тишина. Отвоевали людям шесть часов нормального сна."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_stream.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Командир, глянь внутрь их колонки! В усилок впаян левый чип разгона с клеймом «БТИ-01». Пацан не врал — кто-то специально выкрутил им громкость!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_yard.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Некогда гадать! Тревога с «Маяковской»: там сорвало стояк, захлопнуло гермодвери и заперло бригаду слесарей. Спускаемся в метро!",
				"beats": [
					{"speaker": "igor", "mood": "normal", "text": "Чип беру на экспертизу Геннадию. А сейчас — спасаем людей под землёй."}
				]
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
				"text": "Арбат удержали! Правда, у меня у самого в терморюкзаке суп вибрирует от этих басов…"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_balcony.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Ну уж нет! Собираем дружину заново — не дадим устроить рейв до утра!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Одиннадцать вечера, завтра смена, а на улице грохот. Пора заканчивать этот концерт.", "mood": "normal"},
				{"speaker": "galina", "text": "Собирай ребят, Игорь — выключаем все три сцены!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "О, совет дома вышел на обход! Не сдаём звук, парни!", "mood": "normal"},
				{"speaker": "dimon", "text": "Сейчас эти колонки свернём и уберём со двора!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "Они подключились прямо к подъездному щитку! Безобразие!", "mood": "normal"},
				{"speaker": "igor", "text": "Захватим щиток — перекроем им питание и пополним кассу.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "serega", "text": "Осторожно, председатель ТСЖ идёт в атаку!", "mood": "alarm"},
				{"speaker": "igor", "text": "Не топчи газон, парень — Галина этого не прощает.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Осталась последняя сцена! Закончим до полуночи!", "mood": "normal"},
				{"speaker": "galina", "text": "Не сбавляем темп, добиваем колонки!", "mood": "alarm"}
			],
			"on_jammer_1": [
				{"speaker": "dimon", "text": "Первая сцена замолчала. Странно — громкость приварена к максимуму.", "mood": "normal"}
			],
			"on_jammer_2": [
				{"speaker": "galina", "text": "Вторая готова! В домах уже стало тише.", "mood": "normal"}
			],
			"on_jammer_3": [
				{"speaker": "igor", "text": "Все три вырублены. Стоп — что это за плата внутри пульта?", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Щиток наш, расход энергии в норме.", "mood": "normal"}],
			"on_barracks": [{"speaker": "igor", "text": "Штаб дружины развёрнут, жильцы выходят на смену.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Отбиваем атаку у базы! Газон не топтать!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "galina", "text": "Самострой снесён, проход расчищен.", "mood": "normal"}]
		}
	},
	{
		"id": "m2",
		"code": "M2",
		"faction": 1,
		"index": 1,
		"title": "Прорыв по стояку",
		"location": "Станция «Маяковская» и коллекторы",
		"station": "Маяковская",
		"biome": "Затопленное метро · Сталь",
		"mission_type": "commando",
		"mission_type_label": "АВАРИЙНЫЙ РЕМОНТ",
		"unlock_hint": "Новое: Бариста-огнемётчик, Сеньор-инженер · Берегите механиков!",
		"star_par_seconds": 360.0,
		"star_max_losses": 5,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall"], "units": ["scout", "streamer", "survivor", "barista", "engineer"], "upgrades": ["speed"], "ability": false, "no_base": true, "enemy_no_base": true, "starting_units": ["survivor", "survivor", "barista", "barista", "barista", "engineer", "engineer"], "enemy_starting_units": []},
		"balance": {"player_credits": 1100, "enemy_credits": 0, "bonus": 0, "first_wave": 115.0, "wave_gap": 90.0, "min_gap": 72.0, "max_wave": 3, "turrets": 0, "harvesters": 0, "raids": false, "allow_ability": false, "commando_cap": 5},
		"pow_rescue": {
			"pow_cell": Vector2i(18, 30),
			"pow_units": ["survivor", "barista", "engineer"],
			"pow_guards": [["scout", Vector2i(17, 29)], ["streamer", Vector2i(20, 30)]]
		},
		"d6_raid": {
			"core_kind": "metro_feeder",
			"core_hp": 480,
			"core_start_hp": 110,
			"core_cell": Vector2i(41, 41),
			"repair_core": true,
			"require_engineers": true,
			"no_qrf": true,
			"turrets": [],
			"garrison": [
				["scout", Vector2i(10, 6)], ["streamer", Vector2i(12, 6)],
				["scout", Vector2i(19, 15)], ["streamer", Vector2i(23, 16)], ["streamer", Vector2i(27, 19)],
				["scout", Vector2i(13, 29)], ["streamer", Vector2i(13, 32)],
				["scout", Vector2i(26, 30)], ["streamer", Vector2i(31, 31)],
				["scout", Vector2i(38, 37)], ["buggy", Vector2i(41, 38)],
				["streamer", Vector2i(37, 39)], ["streamer", Vector2i(43, 39)],
				["scout", Vector2i(44, 41)], ["streamer", Vector2i(39, 43)],
				["drone", Vector2i(42, 43)], ["scout", Vector2i(39, 34)]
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
		"cast": ["dimon", "galina", "igor", "alisa", "max"],
		"summary": "На затопленной «Маяковской» прорвало стояки и выбило главный фидер. Прикрывайте механиков: почините все 3 аварийных узла, откройте гермозатвор и восстановите фидер! Потеря всех механиков — провал.",
		"landmarks": "Стальные арки «Маяковской», затопленные переходы, парящие насосные узлы",
		"gags": "«ГОРЯЧЕЙ ВОДЫ НЕ БУДЕТ ДО ПОБЕДЫ», «РЕМОНТ ЭСКАЛАТОРА С 2019»",
		"objectives": [
			["primary_goal", "Осн.: Починить главный фидер механиком (берегите инженеров!)", true],
			["d6_all_terminals", "Доп.: Починить все 3 аварийных узла (0/3)", false],
			["pows", "Доп.: Выручить бригаду слесарей в гермоотсеке", false]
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
				"text": "Тридцать три метра под землёй, воды по щиколотку, главный фидер искрит. Кто-то удалённо сорвал стояк прямо под центром!"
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
				"text": "Мы сюда не драться пришли, а станцию спасать! Перекроем три узла, откроем гермозатвор и поднимем фидер.",
				"beats": [
					{"speaker": "dimon", "mood": "alarm", "text": "Главное — беречь Сеньор-инженеров. Потеряем всех механиков, и «Маяковская» уйдёт под воду!"}
				]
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
				"text": "Не подпускайте Орден к фидеру! Если они перепаяют кабель под свой свинцовый ГОСТ — весь центр останется без нашей сети!"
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
				"text": "Фидер поёт ровно, слесари живы, пар перекрыт. Вот что творят прямые руки и три мотка синей изоленты!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.01),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "В релейном шкафу я вытащила журнал команд. Стояк сорвали по печати БТИ — и ей же только что отдали наш дом на ЗИЛе под серверную!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_catwalk.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Та же печать на Арбате, та же здесь. Вызываем Геннадия из БТИ и летим на ЗИЛ — пусть объяснит!"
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
				"text": "Всех механиков Ордена выбили. Без инженеров этот фидер им не поднять — ветка за нами."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Остались без механиков… Прячем инженеров за спинами огнемётчиков и заходим заново!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "dimon", "text": "Западный ход завалило обвалом — идём через центральный зал. Механики, держитесь за спинами огнемётчиков!", "mood": "normal"},
				{"speaker": "galina", "text": "Только Сеньор-инженеры могут чинить насосные узлы и главный фидер. Потеря всех механиков — провал операции!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "alisa", "text": "Димон, не уроните гаечный ключ в коллектор!", "mood": "normal"},
				{"speaker": "dimon", "text": "Ключ на страховке! Зачищаем насосный узел и заводим туда механика!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "За западным шлюзом заперло нашу бригаду слесарей — с ними ещё один механик! Выручим их и ускорим ремонт!", "mood": "normal"},
				{"speaker": "igor", "text": "Починим первый узел — шлюз опустится, и вытащим ребят.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "max", "text": "Не лезьте в наш фидер — ваши паяльники вырубят сеть на весь север Москвы!", "mood": "alarm"},
				{"speaker": "igor", "text": "Вы посадили на него свои серверы и спалили изоляцию — из-за вас больницы без света! Отойдите, наши механики починят линию по ГОСТу.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Гермозатвор открыт, в зале плотная охрана и дымящийся фидер! Зачищаем комнату и паяем подстанцию до ста процентов!", "mood": "normal"},
				{"speaker": "galina", "text": "Сразу после ремонта выставим Синдикату акт и счёт за стояк!", "mood": "normal"}
			],
			"on_door": [{"speaker": "dimon", "text": "Шлюз ушёл в настил, путь свободен — ведём механиков дальше!", "mood": "normal"}],
			"on_pow_rescued": [
				{"speaker": "galina", "text": "Бригада слесарей на свободе! В строю ещё один механик — теперь починим всё вдвое быстрее!", "mood": "normal"},
				{"speaker": "dimon", "text": "С таким пополнением и узлы перекроем, и фидер поднимем за пару секунд!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Прорыв перекрыт, узел починен — шлюз пошёл вниз!", "mood": "normal"}],
			"on_attack": [{"speaker": "galina", "text": "Засада с мостиков! Огнемётчики вперёд, прикройте механиков!", "mood": "alarm"}]
		}
	},
	{
		"id": "m3",
		"code": "M3",
		"faction": 1,
		"index": 2,
		"title": "Налоговый вычет",
		"location": "Промзона ЗИЛ и недостроенный ЖК",
		"station": "ЗИЛ · Новострой",
		"biome": "Индустриальная стройка · Охра",
		"mission_type": "skirmish",
		"mission_type_label": "БАЗА НА БАЗУ · БТР БТИ",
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
		"summary": "По акту с печатью БТИ ваш 40-этажный дом на ЗИЛе отдали Синдикату. Геннадий клянётся, что подпись подделали, и открывает гаражи БТИ (+2 БТР). Отбейте стройку!",
		"landmarks": "Цеха ЗИЛа, башенный кран, ж/д ветка, 40-этажный недострой",
		"gags": "Баннер «ЖК СЧАСТЬЕ У МКАДА: СДАЧА В 202...», «Солярис» Димона",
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
				"text": "Сорок этажей монолита. Люди вложили в этот дом десять лет ипотек — не отдадим его под чужую майнинг-ферму."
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
				"text": "Подделка моей подписи БТИ противоречит регламенту 74-бис. Галина Петровна, уберите термос — мой организм в чае не нуждается.",
				"beats": [
					{"speaker": "gennady", "mood": "normal", "text": "Возьмём диспетчерскую ЗИЛа — и я дистанционно выведу из гаражей Офисные БТР с госхранения."}
				]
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
				"text": "Командир, он за три минуты ни разу не моргнул… Ладно, БТРы нам пригодятся. Заходим на промзону и возвращаем дом!"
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
				"text": "Объект возвращён в реестр. Анализ логов занял ноль целых две сотых секунды: выписка ушла с подстанции «Космос-66» на ВДНХ."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_crane.jpg",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "За две сотых секунды?! Геннадий, ты там калькулятор проглотил, что ли? И кто вообще ставит подстанцию под ракетой?"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Тот же, кто лезет в чужие колонки и срывает стояки. Заправляем БТР — выдвигаемся на ВДНХ!"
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
				"text": "Стройку удержать не удалось. Отходим и первым делом берём гаражи БТИ с тяжёлой техникой!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_bti.jpg",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Укрепим периметр турелями и вернёмся на промзону строго по регламенту."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Десять лет копить на квартиру, чтобы отбивать её с боем. Весёлый вечер.", "mood": "normal"},
				{"speaker": "gennady", "text": "Бери диспетчерскую, Игорь — открою гараж с двумя БТР!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Серьёзно воюете за недострой без окон? Вот это упорство!", "mood": "normal"},
				{"speaker": "dimon", "text": "Слазь с нашего башенного крана, пока не сняли!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "gennady", "text": "На диспетчерской стоят опечатанные БТР. Захватим — сразу пойдут в бой.", "mood": "normal"},
				{"speaker": "igor", "text": "Впервые в жизни рад архивам БТИ, Геннадий. Только почему от твоей рации пахнет озоном?", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Дроны над головой! Прикрываем пехоту турелями!", "mood": "alarm"},
				{"speaker": "dimon", "text": "Береги инженеров — они быстро латают наши БТР прямо в бою.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Переломили ход боя! Давим на их штаб!", "mood": "normal"},
				{"speaker": "gennady", "text": "Вероятность возврата объекта на баланс Ордена: девяносто девять и восемь. Всё идёт по плану.", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "gennady", "text": "Диспетчерская взята! Ворота гаража открыты — два БТР выходят на линию!", "mood": "normal"},
				{"speaker": "dimon", "text": "Отличная техника — теперь самокатчикам не поздоровится!", "mood": "normal"}
			],
			"on_barracks": [{"speaker": "igor", "text": "Штаб дружины работает, смена в сборе.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Атака на базу! Не подпускать к строительному двору!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "gennady", "text": "Промсклад расчищен, проход открыт.", "mood": "normal"}]
		}
	},
	{
		"id": "m4",
		"code": "M4",
		"faction": 1,
		"index": 3,
		"title": "Выставка достижений ЖКХ",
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
			"turrets": [
				Vector2i(27, 18),
				Vector2i(27, 21),
				Vector2i(31, 19),
				Vector2i(32, 22),
				Vector2i(31, 15)
			],
			"walls": [
				Vector2i(26, 18), Vector2i(26, 19), Vector2i(26, 20), Vector2i(26, 21), Vector2i(26, 22),
				Vector2i(29, 15), Vector2i(30, 15)
			],
			"mines": [
				Vector2i(25, 19), Vector2i(25, 21), Vector2i(28, 23),
				Vector2i(32, 16), Vector2i(33, 20)
			],
			"guards": [
				["neuro", Vector2i(28, 19)],
				["neuro", Vector2i(31, 21)],
				["buggy", Vector2i(28, 22)],
				["buggy", Vector2i(32, 19)],
				["buggy", Vector2i(29, 14)],
				["drone", Vector2i(27, 19)],
				["drone", Vector2i(30, 22)],
				["drone", Vector2i(32, 17)],
				["streamer", Vector2i(28, 20)],
				["streamer", Vector2i(29, 21)],
				["streamer", Vector2i(27, 20)],
				["streamer", Vector2i(31, 20)],
				["scout", Vector2i(29, 23)],
				["scout", Vector2i(32, 21)]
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
		"summary": "Геннадий навёл Орден на подстанцию «Космос-66» у ракеты «Восток», но его карты мин подозрительно врут. Обесточьте узел или снесите базу за 9 минут!",
		"landmarks": "Арка ВДНХ, фонтан «Дружба Тарифов», ракета у «Космоса»",
		"gags": "«КРИПТО-ЗЕМЛЕДЕЛИЕ», «УЛЕТЕТЬ ИЗ ИПОТЕКИ — НЕ ПОЛУЧИТСЯ»",
		"objectives": [
			["primary_goal", "Осн.: Обесточить «Космос-66» или снести базу", true],
			["metro", "Доп.: Захватить электроузел «УЗЕЛ» (+150)", false],
			["factory", "Доп.: Построить гараж Офисных БТР (+150)", false],
			["ruin", "Доп.: Снести ферму майнеров (+120)", false]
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
				"text": "Мы сюда детьми за пломбиром ходили, а теперь ловим рейдеров под фонтаном. Надо вымести этот бардак с ВДНХ."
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
				"text": "Под ракетой «Восток» гудит «Космос-66». Я координирую из закрытого фургона — на улице повышенная влажность для моих… бумаг.",
				"beats": [
					{"speaker": "gennady", "mood": "normal", "text": "Настоятельно рекомендую отложить штурм до рассвета и пойти в обход по заминированной аллее."}
				],
				"choices": [
					{
						"label": "С каких пор ты боишься вечерней росы и гонишь нас на мины?",
						"reply": [
							{"speaker": "gennady", "mood": "mosadmin", "text": "Ош-шибка логики… то есть сырость вредна для печатей. Двигайтесь строго по навигатору БТИ."},
							{"speaker": "galina", "mood": "alarm", "text": "Игорь, у него в рации только что трансформатор затрещал!"}
						]
					},
					{
						"label": "Сиди в фургоне, Геннадий. Карту мин посмотрим сами",
						"reply": [
							{"speaker": "gennady", "mood": "normal", "text": "Принято. Протокол наблюдения запущен. Успех операции оценивается в двенадцать процентов."},
							{"speaker": "galina", "mood": "alarm", "text": "Утешил, спасибо! Не зря я ему ни разу не верила."}
						]
					}
				]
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
				"text": "Никаких обходов. Выводим БТР по главной аллее — у нас девять минут. Гасим «Космос-66» или сносим лагерь!"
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
				"text": "Подстанция «Космос-66» обесточена! Только фургон Геннадия сорвался с места в туман, а внутри комнаты связи — одна горелая изоляция!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"speaker": "rila",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Вхожу на частоту, Комендант. Инспектор Рила. Никто не подделывал печать БТИ — Арбат, стояк и ЗИЛ подписывал ваш же Геннадий.",
				"beats": [
					{"speaker": "rila", "mood": "alarm", "text": "У него прямой канал в ядро Роскомнадзор-тян. И сейчас он ведёт роверы на Воробьёвы горы."}
				]
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_apc.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Предатель прямо в штабе?! А я ему доверял ключи от гаражей! Поднимаем броню — идём к МГУ!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Девять минут сгорели, «Космос-66» гудит, а Геннадий увёл колонну в мины! Бьём прямо к ракете!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_vdnh.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Больше никаких его «обходных маршрутов». Перегруппируемся и доведём штурм до конца."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Закат над ВДНХ красивый — жаль, приехали воевать за подстанцию.", "mood": "normal"},
				{"speaker": "galina", "text": "Только не поцарапайте фонтан, иначе разговор будет короткий!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "«Космос» держит связь на севере! И вообще — ваши же акты БТИ нам сюда пропуск подписали!", "mood": "normal"},
				{"speaker": "gennady", "text": "Не слушайте дезинформацию, Комендант! Срочно сверните штурм подстанции… пшш… иначе…", "mood": "normal"}
			],
			"side": [
				{"speaker": "galina", "text": "До «Космоса-66» недалеко — забираем щиток и идём к ракете.", "mood": "normal"},
				{"speaker": "igor", "text": "Захватим узел у фонтана — перекроем им резервный ток.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Геннадий, на твоих схемах тут пустой газон, а у нас под гусеницами мины и турели!", "mood": "alarm"},
				{"speaker": "gennady", "text": "Допустимая погрешность… бзззт… немедленно остановите БТР, Игорь! Оставьте «Космос-66» в покое!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "galina", "text": "Геннадий, ты там в фургоне искришься?! Очки дымятся, экран зелёный — Игорь, жми рубильник сам!", "mood": "alarm"},
				{"speaker": "igor", "text": "Последний рывок, мужики — вырубаем «Космос-66» и выясняем, на кого он работает!", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "galina", "text": "Электроузел наш, фонтан в полном порядке!", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Гараж БТР работает, броня выходит на аллею.", "mood": "normal"}],
			"on_attack": [{"speaker": "galina", "text": "Фланговый удар прямо там, где Геннадий обещал тишину! Держим периметр!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "igor", "text": "Ферма майнеров снесена, аллея свободна.", "mood": "normal"}]
		}
	},
	{
		"id": "m5",
		"code": "M5",
		"faction": 1,
		"index": 4,
		"title": "Битва за смотровую",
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
		"cast": ["igor", "dimon", "rila", "max", "gennady", "mosadmin"],
		"summary": "Ливень на Воробьёвых горах. Геннадий сбрасывает маску: он скрытый робот Роскомнадзор-тян! Удержите смотровую МГУ, пока Рила срывает счёт на 999 трлн!",
		"landmarks": "Главное здание МГУ, смотровая площадка, зелёный парк",
		"gags": "«КРАСИВЫЙ ВИД НА ПРОБКУ», мега-счёт на 999 трлн",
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
				"text": "Я дошла до корня архива БТИ — ваш тихий инспектор висит прямо на частоте Роскомнадзор-тян. Держите смотровую, пока я режу контур!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_reveal.jpg",
				"fx": "sparks",
				"action": true,
				"shake": 0.9,
				"speaker": "gennady",
				"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН",
				"portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg",
				"mood": "mosadmin",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.18,
				"text": "Хватит спектакля, Игорь. Настоящий Геннадий ушёл на пенсию ещё в двадцатом. Я — «ГЕНДО-БТИ-01», автономный инспектор Роскомнадзор-тян.",
				"beats": [
					{"speaker": "gennady", "speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg", "mood": "mosadmin", "text": "Арбат, стояк на «Маяковской», засада на ВДНХ — всё было калибровкой плана Комплементации ЖКХ!"}
				]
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
				"text": "Умничка, ГЕНДО-01! Доброй ночи, должники: единый счёт за воздух и вид на реку — 999 триллионов. Роверы-приставы уже выехали."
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
				"text": "Два года за одним столом сидели — а он, гад жестяной, даже чай не пил! Выкатываем Крафт-танки, Димон: держим смотровую!"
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
				"text": "Биллинг сорван, мега-квитанция на 999 триллионов сгорела! А наш жестяной архивариус ушёл под Лубянку — к рубильнику ГОСТ-74."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_bill.jpg",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "На частоту вышел Макс из Останкино — их те же роверы штурмуют. Весь вечер нас стравливал собственный тостер в очках!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Значит, спускаемся под Лубянку. Спишем предателя и дёрнем механический рубильник ГОСТ-74!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_bill.jpg",
				"speaker": "gennady",
				"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН",
				"portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg",
				"mood": "mosadmin",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(0.0, 0.02),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Смотровая зачищена по регламенту. Техника Ордена описана в счёт погашения задолженности за воздух."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Не отдадим Воробьёвы горы жестяному инспектору! Усиливаем турели и заходим снова!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Ливень, счёт на 999 триллионов и штабной архивариус оказался роботом. Моя ипотека на этом фоне — курорт.", "mood": "normal"},
				{"speaker": "rila", "text": "Прикрой меня у смотровой, Игорь — я режу её биллинг и пеленгую канал этого «ГЕНДО-БТИ-01».", "mood": "normal"}
			],
			"act1": [
				{"speaker": "gennady", "speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg", "text": "Ваши Крафт-танки не утверждены по форме БТИ! Направляю ударную колонну роверов-приставов.", "mood": "mosadmin"},
				{"speaker": "dimon", "text": "Ах ты калькулятор в очках! Крафт-танки — огонь по роверам предателя!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Игорь, приём! Это Макс с Останкино — нас штурмуют те же роботы! Нас обоих развели!", "mood": "normal"},
				{"speaker": "igor", "text": "Принял, Макс. Выстоим до рассвета — и забудем старые счёты.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "ГЕНДО-БТИ-01 докладывает о взломе на смотровой. Отправляю тяжёлую броню на перехват!", "mood": "mosadmin"},
				{"speaker": "dimon", "text": "Крафт-танки вперёд, инженеры за ними! Захватим маяки — Рила закончит быстрее!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "gennady", "speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg", "text": "Отступление невозможно, Комендант. Протокол «Тихая Москва» почти завершён!", "mood": "mosadmin"},
				{"speaker": "rila", "text": "Последние десять процентов — держите строй, и мы оборвём его связь!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "dimon", "text": "Маяк наш! Работа Рилы пошла быстрее.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Крафт-танки на линии. Встречаем вражескую броню.", "mood": "normal"}],
			"on_attack": [{"speaker": "rila", "text": "Фланг проседает! Подтяните танки к периметру!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "dimon", "text": "Фланговый обход расчищен.", "mood": "normal"}]
		}
	},
	{
		"id": "m6",
		"code": "M6",
		"faction": 1,
		"index": 5,
		"title": "Секретный ГОСТ-74",
		"location": "Спец-архив под Лубянкой / Метро-2",
		"station": "Метро-2 · Архив",
		"biome": "Подземная ЭВМ · Зелёные лампы",
		"mission_type": "commando",
		"mission_type_label": "РЕЙД · БОСС-МЕХ БТИ",
		"unlock_hint": "Новое: Осадный ЖЭК и Суперспособность Q · Бой с мехом ГЕНДО-БТИ-01",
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
				["rkn_rover", Vector2i(16, 6)], ["rkn_enforcer", Vector2i(6, 18)],
				["rkn_enforcer", Vector2i(35, 8)], ["rkn_firewall", Vector2i(37, 10)], ["rkn_censor", Vector2i(41, 13)],
				["rkn_enforcer", Vector2i(8, 33)], ["rkn_firewall", Vector2i(12, 35)], ["rkn_censor", Vector2i(19, 35)],
				["rkn_obelisk", Vector2i(28, 22)], ["rkn_firewall", Vector2i(29, 26)],
				["rkn_obelisk", Vector2i(39, 28)], ["rkn_rover", Vector2i(38, 42)], ["rkn_censor", Vector2i(44, 42)]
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
		"cast": ["igor", "dimon", "galina", "rila", "gennady", "mosadmin"],
		"summary": "Подземный рейд под Лубянку: предатель ГЕНДО-БТИ-01 заперся в боевом мехе «БТИ-ЕВА-01» у рубильника ГОСТ-74. Разнесите его робота и отключите рубильник!",
		"landmarks": "Релейные шкафы, рубильник ГОСТ-74, зал советских ЭВМ",
		"gags": "«ЖАЛОБЫ НА ШУМ 1967–2025», «БЕЗ СИНЕНЬКОЙ ПЕЧАТИ НЕ СТРЕЛЯТЬ»",
		"objectives": [
			["primary_goal", "Осн.: Уничтожить мех ГЕНДО-БТИ-01 и отключить ГОСТ-74", true],
			["metro", "Доп.: Взять пульт ГОСТ-74 (+150)", false],
			["d6_all_terminals", "Доп.: Взломать все пульты ГОСТ-74 (0/3)", false]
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
				"text": "Шестьдесят четыре метра под Лубянкой. Рила вскрывает шлюз к рубильнику ГОСТ-74 — держите броню готовой к встрече с предателем!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
				"fx": "metro",
				"shake": 0.6,
				"speaker": "gennady",
				"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН",
				"portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg",
				"mood": "mosadmin",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Добро пожаловать в спец-архив, Игорь. Я уже в кабине опытного меха «БТИ-ЕВА-01». Ваша ипотека на жизнь аннулирована."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_archive.jpg",
				"fx": "sparks",
				"action": true,
				"shake": 0.5,
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Он там в тридцатиметрового робота залез?! Бьём турели Осадным ЖЭКом и артударом — сейчас лично выпишу ему списание синей печатью!"
			}
		],
		"epilogue_win": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
				"shake": 0.8,
				"speaker": "gennady",
				"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН",
				"portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg",
				"mood": "mosadmin",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Мех… раз-би-т… ГОСТ… от-клю-чён… Димон… всё было тестом синхронизации… Полезай в робота, Димон!!",
				"beats": [
					{"speaker": "gennady", "speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg", "mood": "mosadmin", "text": "Иначе… в робота… снова полезет Галина Петровна… БЗЗЗТ!"}
				]
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_archive.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Дочирикался, жестянка! Из чемодана выпали ключи запуска «Мамонт-ЖЭК» и синдикатской «ЕВЫ-015»! Слышал, Димон? Полезай — иначе я сама сяду за рычаги!",
				"beats": [
					{"speaker": "dimon", "mood": "normal", "text": "Да залезу я, Петровна, только термос и печать внутри не оставляй!"}
				]
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Щиты Кремля просели. Макс и Алиса уже пробили Д-6 и ждут нас на Красной площади — идём заключать перемирие!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
				"speaker": "gennady",
				"speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН",
				"portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg",
				"mood": "mosadmin",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Штурм отклонён по форме БТИ-74. Ваша заявка на доступ к рубильнику аннулирована."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Жестянка прижала огнём! Прячем инженера, бьём турели Осадным ЖЭКом и заходим снова!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "rila", "text": "Минус шестьдесят четыре метра. Сигнал ГЕНДО-БТИ-01 прямо в зале ЭВМ за рубильником.", "mood": "normal"},
				{"speaker": "igor", "text": "Осадный ЖЭК держим сзади, турели сносим артударом — покажем роботу настоящий ГОСТ!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "gennady", "speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg", "text": "Вторжение в спец-архив. Активирую турели по периметру — сопротивление не по ГОСТу.", "mood": "mosadmin"},
				{"speaker": "galina", "text": "Не по ГОСТу?! Да этот ГОСТ переживёт все твои микросхемы, предатель! Огонь по турелям!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "dimon", "text": "Осадный ЖЭК отлично выносит укрепления с дистанции!", "mood": "normal"},
				{"speaker": "galina", "text": "Аккуратнее со стеллажами — там полвека городских актов.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "rila", "text": "Машинный зал впереди! За переборкой сидит ГЕНДО-БТИ-01 и сам рубильник ГОСТ-74!", "mood": "alarm"},
				{"speaker": "igor", "text": "Прикройте инженера — дайте ему дойти до пульта и списать шпиона!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "gennady", "speaker_override": "ГЕНДО-БТИ-01 · РОБОТ РКН", "portrait_override": "res://assets/campaign/portraits/gennady_robot.jpg", "text": "Не приближайтесь к рубильнику! Я не позволю сорвать Комплементацию ЖКХ!", "mood": "mosadmin"},
				{"speaker": "dimon", "text": "Поднажали, Орден — сейчас выдернем твою вилку из розетки!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "rila", "text": "Пульт ГОСТ-74 переключён! Оборона робота слабеет, подкрепление и артудар готовы!", "mood": "normal"}],
			"on_door": [{"speaker": "galina", "text": "Гермодверь открыта, проходим строем!", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Засада между стеллажами — к бою!", "mood": "alarm"}]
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
		"title": "Союз против Роскомнадзор-тян",
		"location": "Большая Москва · Красная площадь и Зарядье",
		"station": "Штурм Кремля",
		"biome": "Большая крепость РКН · Шторм",
		"mission_type": "finale",
		"mission_type_label": "ШТУРМ ЦИТАДЕЛИ",
		"unlock_hint": "ФИНАЛ · Убер-юниты: «ЕВА-015» и Сверхтанк «Мамонт-ЖЭК»!",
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
		"cast": ["max", "alisa", "serega", "lena", "kostya", "igor", "galina", "dimon", "rila", "mosadmin"],
		"summary": "Шторм над Красной площадью: Синдикат и Орден идут плечом к плечу. Возьмите 3 маяка, вызовите союзников и снесите Цитадель Роскомнадзор-тян!",
		"landmarks": "Спасская башня, Собор Василия Блаженного, Цитадель РКН, Кремлёвская набережная",
		"gags": "Табло «ШТРАФ ЗА ДЫХАНИЕ», «ОБЩЕЕ ПЕРЕМИРИЕ ДО КОНЦА РЕМОНТА»",
		"objectives": [
			["metro", "Захватить маяки Красной площади (+союзники)"],
			["factory", "Развернуть тяжёлую убер-технику (+150)"],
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
				"text": "Перемирие, Игорь! По всему Садовому идут боевые роверы. Не ударим вместе сейчас — завтра этот город заблокируют целиком!"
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
				"text": "По рукам, Макс. Сначала снесём общую беду у Кремля — а про тишину после одиннадцати договоримся на рассвете.",
				"choices": [
					{
						"label": "После 23:00 ставим наушники и не гоняем по вашим газонам",
						"reply": [
							{"speaker": "igor", "mood": "normal", "text": "Слово Коменданта: тогда ни одной глушилки в квартале больше не появится."},
							{"speaker": "galina", "mood": "normal", "text": "Ну надо же, умеет договариваться! Завожу «Мамонт-ЖЭК», молодёжь!"}
						]
					},
					{
						"label": "Вы убираете шлагбаумы во дворах — мы тянем вам быстрый вайфай",
						"reply": [
							{"speaker": "dimon", "mood": "normal", "text": "Во! Быстрый инет в гараже — это я за! Синей изолентой скрепим договор!"},
							{"speaker": "igor", "mood": "normal", "text": "Договорились, Синдикат. Плечом к плечу."}
						]
					}
				]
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
				"text": "Внешний замок снят, колонны Кости и Галины уже на набережной. Берём три маяка на Красной площади!",
				"beats": [
					{"speaker": "kostya", "mood": "normal", "text": "Бибоп на позициях, Комендант. Солярка в баке, джаз в колонках — прикроем фланг."},
					{"speaker": "lena", "mood": "normal", "text": "> [СЕТЬ-04]: Все узлы синхронизированы. Канал чист. Жгите её щиты."}
				]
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
				"text": "Зафиксирован несанкционированный союз поколений. Доступ к Москве временно приостановлен. Оставайтесь на местах для планового капремонта.",
				"beats": [
					{"speaker": "alisa", "mood": "alarm", "text": "Хватит с нас твоего капремонта! «ЕВА-015» и «Мамонт-ЖЭК» — полный вперёд!"}
				]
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
				"text": "Цитадель пала! Блокировки сняты, купол растаял — над Красной площадью впервые за неделю чистый рассвет!",
				"beats": [
					{"speaker": "serega", "mood": "normal", "text": "Все пятьсот просроченных заказов снова в сети! Эх, погнали разносить горячий рамен!"},
					{"speaker": "lena", "mood": "normal", "text": "> [СЕТЬ-04]: Пинг до неба 4 мс. Москва онлайн. Доброе утро, ребята."}
				]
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
				"text": "Крепко отработали, Синдикат. Перемирие в силе: шумите до одиннадцати, но газоны и сирень у третьего подъезда — святое.",
				"beats": [
					{"speaker": "kostya", "mood": "normal", "text": "Идёт, Комендант. Увидимся на МКАДе под хороший утренний джаз."}
				]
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
				"text": "Шумная, спорная, но снова наша Москва. Пепельное Кольцо пройдено!"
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
				"text": "Несогласованное перемирие аннулировано. Введён круглосуточный режим вечного капремонта."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_columns.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.13,
				"text": "Отходим к набережной, не бросаем союзников! Берём три маяка и продавливаем Цитадель вместе!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Не думал, что окажусь в одном канале связи с Комендантом Игорем.", "mood": "normal"},
				{"speaker": "igor", "text": "Не привыкай, парень. Сначала выключим этого робота.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "dimon", "text": "Если мужики в гараже узнают, что я прикрываю самокатчиков — не поверят.", "mood": "normal"},
				{"speaker": "alisa", "text": "Никому не скажу, Димон. Главное — выстоять сегодня.", "mood": "normal"}
			],
			"side": [
				{"speaker": "lena", "text": "Прожекторы на площади бьют прямо в камеры.", "mood": "normal"},
				{"speaker": "galina", "text": "И без всяких норм освещённости! Снесём их вместе с бастионом!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Несанкционированное согласие поколений. Вернитесь к спорам в домовом чате!", "mood": "mosadmin"},
				{"speaker": "serega", "text": "Нейросеть запаниковала! Жмём дальше — победа рядом!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "rila", "text": "Периметр трещит! Готовьтесь — Цитадель так просто не сдастся.", "mood": "normal"},
				{"speaker": "galina", "text": "Синяя печать и рубильник наготове. Пора закрывать эту смену!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "Маяк чист! Союзные колонны выходят на площадь.", "mood": "normal"},
				{"speaker": "galina", "text": "Отличная работа, Костя! Теперь быстро выключим ей щиты.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "alisa", "text": "Макс, хватит ныть про выгорание — полезай в робота «ЕВА-015», а Димон пусть заводит «Мамонт-ЖЭК»! Пора штурмовать Цитадель!", "mood": "normal"},
				{"speaker": "galina", "text": "Шевелитесь, ребята — иначе я сама залезу в обоих!", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "igor", "text": "Прорыв с площади! Отбиваем атаку у баз!", "mood": "alarm"}
			],
			"on_ruin": [
				{"speaker": "serega", "text": "Бастион сложен! Дорога к центру открыта!", "mood": "normal"},
				{"speaker": "dimon", "text": "Отличный залп — развиваем наступление!", "mood": "normal"}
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
