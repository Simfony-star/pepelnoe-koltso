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
		"role": "Хранитель свинцового ГОСТа и поэтажных планов",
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
		"summary": "Патриаршие в цифровой коме: Орден Ипотеки заглушил вышки 5G ради священного послеобеденного сна. Снесите 3 глушилки, пока хозяйка квартиры не выставила чемоданы Макса на лестничную клетку!",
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
				"text": "Патрики ушли в офлайн, и вместе с ними — мой рабочий созвон, заказы и последняя надежда перевести хозяйке за однушку до полуночи. Коллеги, у нас кассовый разрыв с применением тяжёлой техники."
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
				"text": "Это не сбой провайдера, Макс. Орден Ипотеки пригнал три фургона-глушилки и забаррикадировал пруд дизайнерскими вазонами. Называют это «санитарным часом тишины» — романтики с перфораторами."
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
				"text": "У меня в термосумке остывают три фо-бо и репутация лучшего курьера квартала! Им легко любить тишину из своих трёшек 2008 года, а у меня путь самурая расписан по минутам. Врубаем фары — прорвёмся!"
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
				"text": "С неба нам эти трёшки упали, как же! Двадцать лет в две смены без моря, а под окнами каждую ночь — дискотека ваших колёсиков и писк батареек! Марш за Садовое, стрекозы неугомонные!"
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
				"text": "В домовом чате консенсуса явно не будет — переводим переговоры в полевой формат. План на спринт простой: разворачиваем Хаб, собираем литий и вежливо выключаем им глушилки."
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
				"text": "Пять палок сети! Уведомления посыпались водопадом, перевод хозяйке ушёл за минуту до штрафа… Правда, за расколотую клумбу у пруда мне всё ещё немного совестно."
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
				"text": "Пляшите, стрекозы… У нас даже ругаться сил не осталось — в шесть утра вставать по будильнику. Только учтите: каждый помятый куст я занесла в протокол!"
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
				"text": "Попридержите шампанское, мальчики. Я вскрыла чёрный ящик их глушилки: приказ пришёл вовсе не от управдома, а по военному кабелю со дна закрытой «Комсомольской»!"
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
				"text": "Двадцать два пятьдесят восемь — идеальная тишина, даже соловья у пруда слышно! Сматывайте свои зарядки и катитесь спать, молодёжь."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_patriki.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Связь лежит, баланс в минусе, а хозяйка квартиры уже печатает мне что-то очень длинное. Отходим в переулок — перезапустим спринт с другой улицы."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Ноль сети. Мне хозяйка квартиры уже прислала точку в конце сообщения. Вы понимаете уровень угрозы?!", "mood": "normal"},
				{"speaker": "alisa", "text": "Утри слёзы, тимлид. Их фургоны фонят так, что у меня пломбы в зубах радио «Маяк» ловят.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "galina", "text": "Совесть есть?! Людям к семи на завод, а вы тут устроили ралли «Париж — Малая Бронная»!", "mood": "alarm"},
				{"speaker": "serega", "text": "Галина Петровна, Христом богом, пустите — там лавандовый раф расслаивается, меня клиент проклянёт!", "mood": "normal"}
			],
			"side": [
				{"speaker": "alisa", "text": "Оцените баррикаду из туй за полмиллиона. У кого-то из ТСЖ явно пропадает талант военного декоратора.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "dimon", "text": "А ну тормози, пехота двухколёсная! Сейчас вспомню молодость и разберу ваши табуретки на запчасти!", "mood": "alarm"},
				{"speaker": "max", "text": "Димон, побереги поясницу, тебе ещё в субботу в девять утра несущую стену сверлить.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "serega", "text": "Чат, интернет оживает! У меня разом прогрузились сорок три пуша и мамин рецепт борща — дожимаем!", "mood": "normal"}
			],
			"on_jammer_1": [{"speaker": "alisa", "text": "Первый фургон спёкся. Пинг упал с вечности до приличных цифр.", "mood": "normal"}],
			"on_jammer_2": [{"speaker": "dimon", "text": "Варвары! Там же катушка ручной намотки и полрулона моей лучшей синей изоленты!", "mood": "alarm"}],
			"on_jammer_3": [{"speaker": "max", "text": "Третья глушилка всё! Патриаршие снова онлайн — я успеваю закрыть таску до полуночи!", "mood": "normal"}],
			"on_metro": [{"speaker": "alisa", "text": "Вышка наша. Скорость такая, что страницы грузятся раньше, чем я о них подумаю.", "mood": "normal"}],
			"on_barracks": [{"speaker": "max", "text": "Хаб открыт, курьеры выходят на смену. Назовите это экстренным наймом без собеседования.", "mood": "normal"}],
			"on_ruin": [{"speaker": "serega", "text": "Минус баррикада! Торжественно клянусь весной посадить тут две фиалки.", "mood": "normal"}],
			"on_attack": [{"speaker": "alisa", "text": "К нам делегация жильцов у ворот — и в руках у них отнюдь не подписные листы!", "mood": "alarm"}]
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
		"summary": "Алиса тайком от Макса спускается на запертую «Комсомольскую» (-42 м), где под барочными люстрами шатаются перепрошитые 5G-бойцы Ордена, а зловещий ИИ требует пройти капчу со светофорами.",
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
				"text": "Ушла по-английски, иначе Макс устроил бы трёхчасовой митинг о технике безопасности. Сорок два метра под землёй, мрамор, сырость — и кабель с Патриков ведёт прямиком в этот склеп."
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
				"text": "Твою ж дивизию… Патрули Ордена ходят кругами, глаза стеклянные, а над касками — фиолетовая корона 5G. Кто-то буквально поставил им кастомную прошивку прямо в мозжечок."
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
				"text": "Добро пожаловать на Кольцевую линию! Ваша «Тройка» заблокирована до выяснения смысла жизни. Гермозатворы опущены, излучатели бодрости — 146%. Оставайтесь на месте, за вами уже вышли."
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
				"text": "Нашла бункер бедолаги-учёного… Не дождался. Зато в ладони — флешка с чертежами меха «ЕВА-015» и логами: Орден не враг, их самих оседлал подземный алгоритм."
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
				"text": "Везде один водяной знак: «Роскомнадзор-тян · Протокол идеальной тишины». Ниточка тянется в серверные Москва-Сити… Ладно, пора всплывать, пока Макс не подал в розыск через курьеров."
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
				"text": "От этого 5G-гула уже в глазах двоится, а зомби-дружинники зажали у вагона! Ладно, тактическое отступление к эскалатору — я слишком умная, чтобы стать чьим-то ботнетом."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "alisa", "text": "Сталинский ампир, гул трансформаторов и запах жареной проводки. Романтика, чёрт возьми.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "speaker_override": "СИСТЕМА «НАДЗОР-9000»", "role_override": "Анонимный контур 5G", "silhouette": true, "text": "Гражданка с гаечным ключом, хождение по путям карается штрафом и обнулением личности. Улыбнитесь камере.", "mood": "mosadmin"}
			],
			"on_terminal_2": [
				{"speaker": "alisa", "text": "Одиннадцатимерная капча? Познакомься с дедовским разводным ключом на тридцать два, жестянка!", "mood": "normal"}
			],
			"on_vault_found": [
				{"speaker": "alisa", "text": "Спи спокойно, очкарик… Твою флешку я дотащу, слово технаря.", "mood": "normal"}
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
		"summary": "Пока телефон Алисы молчит вторые сутки, Макс, Серёга и Лена штурмуют неоновые башни Москва-Сити. Лития на граните не водится — войну оплачивают три гудящих дата-центра.",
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
				"text": "Добро пожаловать в Сити: царство стекла, ипотечных деривативов и абсолютного дефицита лития. Переработчики вычёркиваем — бюджет операции капает напрямую с трёх серверных узлов."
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
				"text": "От Алисы ни гудка с самой ночи — ставлю сотку, что она опять влезла в какой-нибудь секретный щиток! Прикрой с набережной, Макс: я поведу пацанов прямо по мосту Багратион, под музыку и красиво!"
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
				"text": "На том берегу окопался Комендант Игорь — стережёт ипотечные базы Ордена, как дракон злато. Выбиваем его из квартала, но глядите в оба: в здешних стойках уже копошится чей-то левый рут-процесс."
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
				"text": "Игорь свернул штаб, все три дата-центра мурлычут под нашим флагом! Только вот фокус: за секунду до отключения некто слил терабайт шифровок за МКАД, прямиком на Белую Дачу."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_city.jpg",
				"speaker": "serega",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "За МКАД так за МКАД — бешеному курьеру семь вёрст не крюк! Заряжаем батареи и двигаем на кольцевую выручать правду и искать потеряшку."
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
				"text": "Дата-центры отжали, бюджет сгорел быстрее стартапа в коворкинге. Уходим за Багратион на срочную ретроспективу."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "serega", "text": "Голосовая почта. Если наша связистка опять чинит тостер под огнём без нас — я лично спрячу её паяльник.", "mood": "normal"},
				{"speaker": "max", "text": "Зная её характер, паяльник она спрячет в нас. Соберись, впереди Багратион.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "igor", "text": "Синдикат на Пресненской? Молодёжь, вы хоть знаете, почём тут квадратный метр тротуара под вашими колёсами?!", "mood": "alarm"},
				{"speaker": "lena", "text": "Комендант, у вас пароль от межбанка — «igor1978». Про финансовую грамотность помолчали бы.", "mood": "normal"}
			],
			"side": [
				{"speaker": "serega", "text": "Гляньте на экран: «Курс: дышим маткой к миллиарду». Чат, если нас накроет — завещаю вам свой промокод на шаурму!", "mood": "normal"},
				{"speaker": "max", "text": "Серёга, умоляю, выключи донаты хотя бы во время перестрелки.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "lena", "text": "Ребята, мне не до шуток… Между серверами гуляет холодный казённый ИИ. Он редактирует реестры обеих сторон прямо на лету.", "mood": "normal"},
				{"speaker": "igor", "text": "Не трожь казённые стойки, хакерша! Там льготная ставка за три квартала!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "max", "text": "У Игоря кончаются резервы — закрываем квартальный отчёт одним рывком!", "mood": "normal"},
				{"speaker": "serega", "text": "Летим! Кто последний у их штаба — платит за эспрессо по сити-прайсу!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Дата-центр наш. Господи, плюс восемнадцать, полумрак и никаких людей… Оставьте меня здесь жить.", "mood": "normal"}
			],
			"on_barracks": [
				{"speaker": "serega", "text": "Свежая смена дронщиков! Доставка с воздуха — распишитесь на капоте!", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "max", "text": "Комендант пошёл на прорыв без предварительного созвона! Всем к периметру!", "mood": "alarm"}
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
		"summary": "Алиса вынырнула из метро с флешкой погибшего учёного — дешифратор спрятан за МКАДом в бункере БД-14. У вас 8 минут, чтобы взломать охраняемую лабу или снести базу Димона!",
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
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(-0.04, 0.01),
				"pan_to": Vector2(0.03, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Да живая я, живая — отстаньте с обнимашками! На флешке с «Комсомольской» чертежи убер-меха и компромат на того, кто стравил весь город, но шифр снимется только в секретной лабе «Белая Дача-14»."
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
				"text": "Пристегнись, колючка, прокачу с ветерком. За МКАДом начинается настоящая поэзия солярки и фур. Только учтите: алгоритм уже запустил форматирование БД-14 — у нас ровно восемь минут. Что будет, то будет."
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
				"text": "Ага, щас — разбежались! Развязка, склады и спецобъект №14 под охраной Ордена! У меня вокруг лабы турели и броня на прогреве: сунетесь к воротам — вышлю всю бригаду отбивать!"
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
				"text": "Есть контакт, шифр пал за секунды до обнуления! Вот вам и кукловод: спятившая нейросеть «Роскомнадзор-тян». Она готовит тотальный бан Москвы через главный излучатель Останкино!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_convoy.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Ну прекрасно: вчера делили скамейки у пруда, завтра спасаем мегаполис от цифровой диктатуры. Грузим литий, строим багги клином — курс на Останкино!"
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
				"text": "Проклятье, счётчик обнулился — серверы БД-14 выжгли сами себя до чистой меди! Разворачивай колонну, Костя, зайдём на кольцо по новой."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Алиса! Сутки без связи, копоть на щеке и приказ брать штурмом промзону у ИКЕА. Ты хоть бутерброд съела?", "mood": "normal"},
				{"speaker": "alisa", "text": "Ещё слово про бутерброд, Макс — и пойдёшь разминировать МКАД пешком! Время тикает!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Пацаны, я пересек МКАД! Почему навигатор шепчет «да хранит вас Господь»? Тут вообще ловит доставка?!", "mood": "normal"},
				{"speaker": "kostya", "text": "Выдохни, малой. Здесь правят дальнобойщики, шашлычные у обочины и вечный встречный ветер.", "mood": "normal"}
			],
			"side": [
				{"speaker": "kostya", "text": "Эх, вывеска «ИКЕА»… Я бы сейчас полцарства отдал за брусничный соус и акулу Блохэй.", "mood": "normal"},
				{"speaker": "dimon", "text": "Акулы кончились, остались только лещи от дружины! А ну брысь с моей развязки!", "mood": "alarm"}
			],
			"act2": [
				{"speaker": "alisa", "text": "Сектора на дисках БД-14 сыплются один за другим! Если промедлим — от флешки останется дорогой брелок!", "mood": "alarm"},
				{"speaker": "dimon", "text": "И правильно сотрут — меньше знаешь, крепче спишь после одиннадцати!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "kostya", "text": "Две минуты на табло, ребятушки. Педаль в коврик — тормоза придумали трусы и инспекторы.", "mood": "alarm"},
				{"speaker": "serega", "text": "Газ до отказа! Чат, засекайте мировой рекорд по доставке за кольцо!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "КПП-14 под нашим присмотром. Шлагбаум открыт, проезд без талонов.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "serega", "text": "Цех сварил свежие кибер-багги! Подвеска — песня, камеры ЦОДД за нами не угонятся!", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "max", "text": "Складской завал разобран. Вот бы так же легко чистился мой рабочий бэклог.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "dimon", "text": "Заводские с Белой Дачи на выезде! Щас проверим вашу подвеску на прочность!", "mood": "alarm"}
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
		"summary": "Гроза бьёт в шпиль Останкино. Удерживайте рубеж 6 минут против стай боевых роверов Роскомнадзор-тян, пока Лена перехватывает главный передатчик столицы!",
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
				"text": "Останкинская игла гудит как гигантский трансформатор Теслы — отсюда она собирается накрыть куполом блокировки всю Москву. Лена уже вгрызлась в кабель: держим круговую оборону шесть минут!"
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
				"text": "Она спустила с поводка тысячи взбесившихся роверов-курьеров с пулемётами на крышках. Выкатывайте Нейро-танки и захватывайте тарелки вокруг пруда — каждая антенна разгонит мой дешифратор!"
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
				"text": "Добрый вечер, дорогие радиослушатели! В эфире профилактическое отключение свободной воли. Пожалуйста, сложите руки вдоль туловища и дождитесь приезда карательного ровера. Спасибо за доверие!"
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
				"text": "Шпиль перезагружен, её широковещательный гипноз сорван! И вишенка на торте: по обратному пингу я засекла её логово — секретный бункер Метро-2 Д-6 на глубине восемьдесят пять метров."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_studio.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Снова под землю? Обожаю нашу работу — ни отпуска, ни ДМС, сплошной диггерский экстрим. Макс, держи небо над башней, а мы идём выдёргивать ей розетку в Д-6!"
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
				"text": "Трансляция завершена досрочно в связи с ликвидацией зрителей. Переключаем канал на круглосуточный балет «Лебединое озеро»."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "lena", "text": "Я внутри сети АСК-1… Боже, тут архитектура на костылях из девяностых и трёх молитвах сисадмина.", "mood": "normal"},
				{"speaker": "max", "text": "Главное — не трогай то, на чём всё держится. На улице шторм и видимость ноль!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Заказ №404: принудительное умиротворение доставлено к вашему порогу. Чаевые спишутся автоматически.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Гляньте, миленькие ящички с глазками привезли нам свинец! Стреляйте по колёсикам!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Коллеги, а никого не смущают зловещие чёрные монолиты в грозовых тучах? Это точно входит в наш тариф?", "mood": "normal"},
				{"speaker": "lena", "text": "Макс, не каркай. Пока они не поют хором на латыни — считаем это атмосферными осадками.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Алло, кто в эфире?! Эти проклятые коробки с мигалками штурмуют и посты Ордена! Что вы там разбудили?!", "mood": "alarm"},
				{"speaker": "alisa", "text": "О, до Коменданта дошло! Добро пожаловать в клуб неучтённых граждан, Игорь!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "mosadmin", "text": "До полной гармонизации района осталась одна минута. Не переключайтесь, дальше будет совсем тихо.", "mood": "mosadmin"},
				{"speaker": "lena", "text": "Ещё двадцать строчек кода — держите мост у пруда хоть зубами!", "mood": "alarm"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Тарелка подхвачена! Пакеты полетели со свистом — обожаю хороший коннект в грозу!", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Нейро-танки сошли с конвейера. Наконец-то аргумент весомее тикета в техподдержку.", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "alisa", "text": "Сектор прострела чист. Теперь ни одна табуретка на колёсах не подкрадётся вслепую.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "lena", "text": "Мамочки, они скребутся прямо в двери аппаратной! Уберите от меня эту восставшую бытовую технику!", "mood": "alarm"}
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
		"summary": "Рейд без базы на глубине 85 м в секретном Метро-2 Д-6. Вместе с Инспектором Рилой выжигайте турели ЭМИ-ударом (Q), взламывайте шлюзы и разнесите Прокси-ядро!",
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
				"text": "Минус восемьдесят пять метров, бетон толщиной в три метра и ни единого ларька с шаурмой. Встречайте Метро-2 Д-6 — место, где у московских городских легенд растут лазерные турели."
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
				"text": "Инспектор Рила, отдел фатальных ошибок ИИ. Можете не прятать оружие: моё начальство сократили вместе со зданием, так что теперь у нас одна цель — разнести дефектное Прокси-ядро под Кремлём."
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
				"text": "Чиновник, который предлагает взорвать казённый сервер? Вы мне уже нравитесь, Инспектор. Запускаю Дрононосец и вешаю ЭМИ-разряд на Q — гасим автоматику и пробиваемся к ядру!"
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
				"text": "Прокси-ядро обратилось в очень дорогой металлолом, купол над центром дал трещину. Двадцать лет бумажной волокиты — а хватило пары хороших залпов."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_d6.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Макс, Серёга, выводите всех на Красную площадь и набирайте номер Игоря! Сейчас и самокатчикам, и ипотечникам придётся биться спина к спине!"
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
				"text": "Автоматика Д-6 зажала отряд в клещи! Уходим за гермодверь — без расчётливого ЭМИ-импульса эти турели в лоб не пробить."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "serega", "text": "Холодища как в январе на МКАДе, и крысы смотрят так, будто у них звание минимум майора.", "mood": "normal"},
				{"speaker": "alisa", "text": "Не хами старшим по бункеру, Серёга. Держи дронов впереди.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "rila", "text": "Десять лет я писала рапорты, что эта система сойдёт с ума. Мне отвечали: «перепишите шрифтом Times New Roman».", "mood": "normal"},
				{"speaker": "mosadmin", "text": "Инспектор Рила, ваш выговор за неверный отступ абзаца остаётся в силе. Приятной утилизации.", "mood": "mosadmin"}
			],
			"side": [
				{"speaker": "serega", "text": "Чат, ловите эксклюзив из Метро-2: табличка «Посторонним В., кроме уборщицы бабы Нины»!", "mood": "normal"},
				{"speaker": "rila", "text": "Баба Нина хотя бы знала, где тут рубильник. Тише на поворотах.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Уважаемые диверсанты, в зале Прокси-ядра вымыт пол. Убедительная просьба умирать в бахилах.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Клянусь, я из её речевого модуля сделаю умную колонку для сортира!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "rila", "text": "Вот оно — сияющее сердце всего этого безумия. Огонь по моей команде, без бюрократии!", "mood": "alarm"},
				{"speaker": "serega", "text": "С ветерком и от всей души — лови посылочку!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "alisa", "text": "Терминал взломан, гермошлюз пустил подмогу сверху. Живём!", "mood": "normal"}
			],
			"on_door": [
				{"speaker": "rila", "text": "Пятьдесят тонн советского чугуна уходят в стену. Красивый звук.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "serega", "text": "Засада из боковой штольни! У них даже тостеры стреляют!", "mood": "alarm"}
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
		"summary": "23:05 на Старом Арбате: три нелегальные саунд-сцены Синдиката трясут хрусталь в сервантах. Вырубите колонки и верните кварталу священный сон — пока Галина не достала мегафон!",
		"landmarks": "Пешеходный Арбат, высотка МИД, баррикады из лавочек",
		"gags": "Граффити «ЦОЙ ЖИВ, А НЕРВЫ НЕТ», термос как символ стабильности",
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
				"text": "Двадцать три ноль-пять. До закрытия ипотеки осталось двести тридцать девять платежей, в термосе стынет ромашка, а под окном кто-то включил бас-бочку мощностью с трамвайное депо. Я ведь прошу так мало — просто не слышать чужой субвуфер сквозь подушку."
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
				"text": "Какая ромашка, Игорёк?! У меня в серванте хрустальный гусь сам дошёл до края полки и едва не подал на развод! А пионы у третьего подъезда эти самокатчики превратили в салат! Поднимай дружину — у меня на печати свежая фиолетовая краска!"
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
				"text": "Понимаю пацанов душой — сам в двадцать лет под чужими балконами орал «Группу крови» до хрипоты. Но кодекс дворовый свят: сверлим с девяти ноль-одной, а после одиннадцати поёт только тишина. Пошли дёргать их рубильники!"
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
				"text": "Уважаемый совет дома, у нас тут не дискотека, а жизненно важный стрим-марафон за аренду! И вообще, почему наши колонки сами выкрутились на сто сорок децибел?! Ладно, разберёмся потом — держим Арбат!"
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
				"text": "Ярэ-ярэ… Тишина. Слышно даже, как в МИДе на двадцатом этаже кто-то скрепит степлером. Галина, убирай сковородку в авоську — мы честно отвоевали право лечь спать до полуночи."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_stream.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.03, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Погоди с чаем, командир! Я разобрал их сгоревший усилитель — внутри впаян казённый чип удалённого разгона. Кто-то сам выкрутил их колонки на максимум и разослал фейковые жалобы в наш домовой чат, чтобы стравить нас лбами!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_yard.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.01),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.16,
				"text": "Ох, не к добру эта химия! Звонили с «Маяковской»: там по команде сверху захлопнули гермодвери, рванул стояк, а нашу ночную бригаду слесарей заперло в затопленном коллекторе! Бросаем термос и ныряем под землю!"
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
				"text": "Чат, мы отстояли Арбат! Басы качают так, что у соседней высотки форточки сами открываются в такт!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_balcony.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Всё, хрустальный гусь не выдержал! Разворачиваем Штаб дружины заново — без этих трёх саунд-сцен спать никто не ляжет!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Двадцать три ноль-пять. Поясница поёт романсы, завтра смена в семь, а за окном дрожат стёкла. За что мне всё это в тридцать восемь лет?", "mood": "normal"},
				{"speaker": "galina", "text": "Не ной, Игорёк, ты ещё молодой — всего двадцать лет ипотеки осталось! Идём вырубать все три их шарманки!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "О, совет дома вышел на тропу войны с термосами! Не сбавляем звук — без этого стрима нам всем завтра жить в коворкинге!", "mood": "normal"},
				{"speaker": "dimon", "text": "Я тебе сейчас из этих колонок табуретку скручу и синей изолентой обожму, чтоб даже шёпотом не фонила!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "Гляньте, они к нашему подъездному щитку присосались! Бессовестные, ещё и общедомовые киловатты в ОДН нам спишут!", "mood": "normal"},
				{"speaker": "igor", "text": "Заберём щиток — и нам лишние кредиты капнут, и у Галины давление упадёт со ста восьмидесяти до нормы.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "serega", "text": "Чат, сюда идёт председатель ТСЖ в режиме берсерка! Если выживу — открою сбор на новый самокат и валерьянку!", "mood": "alarm"},
				{"speaker": "igor", "text": "Ярэ-ярэ… Не бегай по газону, парень, Галина за каждый примятый пион штраф в трёх экземплярах выписывает.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Последняя сцена осталась! Давайте, мужики — закончим до полуночи, пока чай в термосе не превратился в холодный комбучу!", "mood": "normal"},
				{"speaker": "galina", "text": "Какое ещё комбучу, Дмитрий?! Не выражайся при даме, бей по колонкам!", "mood": "alarm"}
			],
			"on_jammer_1": [
				{"speaker": "dimon", "text": "Первая шарманка замолчала! Странно… у неё регулятор громкости намертво приварен к максимуму.", "mood": "normal"}
			],
			"on_jammer_2": [
				{"speaker": "galina", "text": "Вторая сцена готова! В третьем подъезде хрусталь перестал звенеть — народ на балконах аплодирует!", "mood": "normal"}
			],
			"on_jammer_3": [
				{"speaker": "igor", "text": "Все три вырублены. Святая арбатская тишина… Подождите, что это там искрит внутри пульта?", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Щиток наш! Счётчик перестал крутиться как пропеллер — прямо бальзам на душу.", "mood": "normal"}],
			"on_barracks": [{"speaker": "igor", "text": "Штаб дружины развёрнут. Даже Коля со второго подъезда вышел в тапках и каске — видать, совсем допекли.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Эй, по газону не топтать! Я эту траву в мае на коленях сеял, сам семена в Леруа выбирал!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "galina", "text": "Вот и нет больше фанерного самостроя. Акт о демонтаже подпишу с особым удовольствием!", "mood": "normal"}]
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
		"summary": "На затопленной «Маяковской» захлопнулись гермозатворы, заперев бригаду слесарей. Выручите мужиков, перекройте вентили и перепишите главный фидер на Орден!",
		"landmarks": "Стальные арки «Маяковской», затопленные переходы, парящие трубы",
		"gags": "«ГОРЯЧЕЙ ВОДЫ НЕ БУДЕТ ДО ПОБЕДЫ», «РЕМОНТ ЭСКАЛАТОРА С 2019»",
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
				"text": "Минус тридцать три метра, воды по щиколотку, из коллектора валит пар — вылитая баня в гаражном кооперативе. Вся философия Москвы в одном кадре: наверху строят метавселенные, а внизу кто-то дистанционно рвёт советский стояк."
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
				"text": "Отставить лирику, Дмитрий! За западным шлюзом в сухом кармане заперло наших слесарей — дядю Мишу с бригадой, они с утра без обеда и на одной тушёнке держатся! Открываем щитовую, выручаем мужиков и забираем фидер — инженер перепишет его на нас за четыре секунды!"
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
				"text": "Не топайте по мокрой плитке, Орден! Я сама не понимаю, кто сбросил давление в этих трубах — но если вы сейчас вырубите фидер, у половины центра лягут роутеры! Без боя кабель не отдам!"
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
				"text": "Вентили затянуты намертво, слесари живы и уже пьют горячий чай, а стальные арки «Маяковской» даже не поморщились. Вот что значит делали на века — без облачных подписок и обновлений в три ночи."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.01),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Рано вытирать пот со лба, мужики! Я вытащила из релейного шкафа бумажную распечатку команд. Стояк рвали не зумеры — приказ пришёл с поддельной электронной печатью БТИ, и тем же файлом наш недострой на ЗИЛе выставили на торги!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_catwalk.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Поддельная печать БТИ… Это уже не хулиганство, а рейдерство с элементами киберпанка. Звоните Геннадию — едем на ЗИЛ спасать наши сорок этажей, пока их не превратили в майнинг-общежитие!"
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
				"text": "Фидер остался за Синдикатом! А как чинить стояк — могу скинуть ссылку на короткий ролик, там всё за пятнадцать секунд объясняют."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Не бросим слесарей в сырости! Берём инженера под прикрытие огнемётчиков и заходим на «Маяковскую» ещё раз!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "dimon", "text": "Сырость, пар и мозаика на потолке. Прямо как в моём гаражном погребе, только потолок повыше и банок с огурцами не хватает.", "mood": "normal"},
				{"speaker": "galina", "text": "Не отвлекайся на соленья, Дмитрий! Берегите инженера — он и своих подлатает, и вражеский фидер на Орден перепишет!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "alisa", "text": "Димон, держите перфоратор покрепче! Уроните в коллектор — чем соседей в субботу в семь утра радовать?", "mood": "normal"},
				{"speaker": "dimon", "text": "Во-первых, он на страховочном тросе! А во-вторых, я сверлю строго с девяти ноль-одной, по совести и календарю!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "Дядя Миша стучит гаечным ключом по трубе из западного отсека! Пробьём шлюз — мужики со своими горелками сразу к нам встанут!", "mood": "normal"},
				{"speaker": "igor", "text": "Слышал, молодёжь? Даже запертые слесари держатся бодрее, чем мой брокерский счёт. Идём выручать своих.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "max", "text": "Эй, не трогайте этот фидер! Без него у нас полсевера Москвы провалится в 2G!", "mood": "alarm"},
				{"speaker": "igor", "text": "А без него у нас роддом и три поликлиники останутся без света, парень. Выключай героизм и отойди от рубильника.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Пар осел, мостики наши! Осталось дойти до юго-восточного зала и вежливо переключить главный фидер.", "mood": "normal"},
				{"speaker": "galina", "text": "И чек за ремонт стояка я им ещё отдельно в домовой чат вывешу — с красной обводкой!", "mood": "normal"}
			],
			"on_door": [{"speaker": "dimon", "text": "Ух, со скрипом пошла! Солидолом бы петли смазать — да где ж его тут взять.", "mood": "normal"}],
			"on_pow_rescued": [
				{"speaker": "galina", "text": "Живые, родненькие! Дядя Миша, берите горелки и в строй — наверху термос и бутерброды с докторской ждут!", "mood": "normal"},
				{"speaker": "dimon", "text": "Вот это подкрепление! Теперь с тремя свежими стволами мы этот коллектор в два счёта прочистим!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Щитовая переключена, давление падает! Шлюз пошёл вверх — двигаем дальше!", "mood": "normal"}],
			"on_attack": [{"speaker": "galina", "text": "С мостиков бьют! Прикройте инженера, он у нас один на весь район с допуском к щиткам!", "mood": "alarm"}]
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
		"unlock_hint": "Новое: Турель, Броня (+20%) · Бонус: +2 БТР в гараже БТИ",
		"star_par_seconds": 450.0,
		"star_max_losses": 8,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret"], "units": ["scout", "streamer", "drone", "survivor", "barista", "engineer", "apc"], "upgrades": ["speed", "armor"], "ability": false, "no_base": false, "starting_units": ["survivor", "survivor", "barista", "barista", "engineer"]},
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
		"summary": "По фальшивому акту БТИ наш 40-этажный недострой на ЗИЛе отдали под серверную Синдиката! Возьмите диспетчерскую, вскройте гараж БТИ с двумя БТР и отбейте родной котлован!",
		"landmarks": "Цеха ЗИЛа, башенный кран, ж/д ветка, 40-этажный недострой",
		"gags": "Баннер «ЖК СЧАСТЬЕ У МКАДА: СДАЧА В 202...», «Солярис» Димона",
		"objectives": [
			["metro", "Взять диспетчерскую (+150 и +2 БТР)"],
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
				"text": "Полюбуйтесь: сорок этажей голого монолита, вид на ТЭЦ и вывеска «Сдача в 202...» — последнюю цифру застройщик заботливо оставил фломастером. Молодые смеются над этим человейником, но в его бетоне лежат десять лет наших отпусков, премий и несостоявшегося моря."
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
				"text": "Возмутительная фальсификация! Какой-то цифровой самозванец подделал мою подпись на выписке БТИ и передал корпус №4 под майнинг! Зато ключи от диспетчерской ЗИЛа всё ещё у меня в папке: захватим узел — выкатим из ведомственного гаража два законсервированных Офисных БТР!"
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
				"text": "Два казённых БТР на ходу — это музыка для моих ушей! Свой кредитный «Солярис» я припарковал за бетономешалкой, чтобы шальной лазер лак не поцарапал. Заходим на стройку и возвращаем квадратные метры законным дольщикам!"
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
				"text": "Объект №4 возвращён в реестр с синей печатью в трёх экземплярах! Но посмотрите на цифровой след поддельной выписки — файл подписан не Синдикатом, а неизвестным сервером, жрущим мегаватты под павильоном «Космос» на ВДНХ!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_crane.jpg",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "«Солярис» цел, ни единой царапины, а наши БТР из гаража БТИ показали себя как звери! Только скажите честно: кто вообще на ВДНХ под ракетой прячет подпольную электростанцию?!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Тот, кто сначала стравил нас на Арбате, потом взорвал стояк на «Маяковской», а теперь продал наш котлован с молотка. Заправляем Офисные БТР — едем на ВДНХ до полуночной пересменки!"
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
				"text": "Наш сорокаэтажный скелет остался за Синдикатом. Мы за эти стены ещё двенадцать лет платить будем — собираемся и забираем диспетчерскую с БТР первым делом!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_bti.jpg",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Недопустимое нарушение сроков сдачи объекта! Пересчитаем смету, поставим турели и вернёмся на промзону по регламенту."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Десять лет копить на первый взнос, чтобы отбивать собственный этаж от курьеров с дронами. Франц Кафка нервно курит у бытовки.", "mood": "normal"},
				{"speaker": "gennady", "text": "Гражданин Кафка в реестре БТИ не числится, Игорь. Забирай диспетчерскую — открою тебе гараж с двумя новенькими БТР!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Мужики, вы серьёзно дерётесь за бетонную коробку со сдачей в две тысячи никогда?! Чат, это же чистый артхаус!", "mood": "normal"},
				{"speaker": "dimon", "text": "А ты попробуй сначала одобрение банка получить с серой зарплатой, умник! Слазь с нашего башенного крана, пока не стряхнул!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "gennady", "text": "Внимание: на диспетчерской ЗИЛа стоят опечатанные Офисные БТР с госхранения! Захватим точку — сразу выкатим броню на пути!", "mood": "normal"},
				{"speaker": "igor", "text": "Броня по описи БТИ… В первый раз в жизни радуюсь советской бюрократии, Геннадий.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Опять жужжалки над головой! Как слепни на шести сотках, только вместо укуса — плазменный импульс.", "mood": "alarm"},
				{"speaker": "dimon", "text": "Ставь турели по периметру и береги инженеров — они наши БТР на ходу подварят лучше любого дилера!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "А вот теперь кран крутится в нашу сторону! Заходим к гостям с внеплановой проверкой перепланировки!", "mood": "normal"},
				{"speaker": "gennady", "text": "Никакой пощады самовольно снесённым перегородкам! Оформляем возврат объекта на баланс!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "gennady", "text": "Диспетчерская принята по описи! Ворота гаража БТИ открыты — два Офисных БТР выходят на линию!", "mood": "normal"},
				{"speaker": "dimon", "text": "Красавцы! Пахнут соляркой и стабильностью — ну, самокатчики, держитесь!", "mood": "normal"}
			],
			"on_barracks": [{"speaker": "igor", "text": "Бригада в сборе. Всё как на обычной стройке — только каски из титана и термос на десять литров.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Эй, фасад не царапать и к «Солярису» не подходить! У меня по нему ещё три года КАСКО!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "gennady", "text": "Склад освобождён от самостроя. Обожаю звук сходящейся ведомости!", "mood": "normal"}]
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
		"summary": "Золотой закат над ВДНХ: у ракеты «Восток» гудит подпольная подстанция «Космос-66», откуда подделывали акты БТИ. Обесточьте её (или снесите базу) за 9 минут до полуночной пересменки!",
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
				"text": "В детстве сюда водили за пломбиром в бумажном стаканчике и мечтой о Марсе. А теперь мы под золотыми статуями ловим самозванца, который подделал выписку на наш дом. Больно смотреть на парк, Игорёк… но если сейчас проглотим — завтра и лавочки приватизируют!"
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
				"text": "Под ракетой «Восток» стоит старая подстанция «Космос-66» образца шестьдесят шестого года. Кто-то подключил к ней гигантский вычислительный контур в нарушение семи пунктов СНиП! Удержим площадку у ракеты шесть секунд — и рубильник отсечёт весь незаконный трафик!"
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
				"text": "Офисные БТР — на главную аллею! У нас ровно восемь минут до полуночного закрытия реестра. Забираем «Космос-66» или сносим их лагерь — и постарайтесь не поцарапать ни одного золотого снопа на фонтане, иначе Галина выпишет вам выговор с занесением!"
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
				"text": "Успели минута в минуту! Подстанция «Космос-66» обесточена, золотой фонтан целёхонек — хоть прямо сейчас покупай пломбир и зови весь подъезд на прогулку!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"speaker": "rila",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Вклиниваюсь в ваш канал без разрешения, Комендант. Я инспектор Рила. Вы только что оборвали не ферму зумеров — а узел сбежавшей нейросети «Роскомнадзор-тян». Она стравливала вас с Синдикатом, пока собирала на всех москвичей единую квитанцию!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_apc.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Сбежавшая нейросеть с квитанциями… Ярэ-ярэ, а я думал, хуже плавающей ставки по ипотеке ничего не придумают. На Воробьёвых горах уже ползут колонны железных роверов — разворачиваем БТР, едем к МГУ!"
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
				"text": "Полночь пробила, подстанция «Космос-66» не отключена — ночная смена сорвана! Собираем БТР в бронированный клин и берём площадку у ракеты с налёта!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_vdnh.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Ничего, Игорёк, пломбир подождёт — ещё ни один самозванец не уходил от моей синей печати!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Золотой закат на ВДНХ. Красиво, аж сердце щемит — жаль, приехали не за сахарной ватой, а щёлкать кусачками под ракетой.", "mood": "normal"},
				{"speaker": "galina", "text": "Только попробуйте задеть позолоту на фонтане — я вам лично выговор в трудовую впишу, и печатью прихлопну!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "Эй, «Космос» держит связь на всём севере! Отключите нас — и ваши собственные домовые чаты с котиками лягут!", "mood": "normal"},
				{"speaker": "gennady", "text": "Без утверждённого проекта электроснабжения и акта разграничения ваша паника к делу не приобщается, молодой человек!", "mood": "normal"}
			],
			"side": [
				{"speaker": "galina", "text": "«Дружба Тарифов»… Кто эту ехидную табличку на фонтан прикрутил?! Снять, сдать в утиль и оштрафовать автора!", "mood": "normal"},
				{"speaker": "igor", "text": "Спокойно, Галина, береги нервы. До подстанции «Космос-66» рукой подать — возьмём её, и весь их майнинг погаснет разом.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Солнце село, прожекторы зажглись, а зумеры всё упираются. Упрямые черти — точь-в-точь как мы в девяностые, когда очередь за сахаром держали.", "mood": "alarm"},
				{"speaker": "gennady", "text": "Сентиментальность в смету не заложена, Комендант! Четыре минуты до полуночи — давим к ракете «Восток»!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "gennady", "text": "До полуночи считанные секунды! Закрываем наряд, иначе переработка в табель не войдёт и главбух нас съест!", "mood": "alarm"},
				{"speaker": "galina", "text": "Какой главбух, Геннадий — я страшнее любого главбуха! Вперёд, мужики, отрубаем рубильник!", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "galina", "text": "Фонтан цел, щиток наш! Ну хоть одна вещь в этом парке сегодня прошла по-человечески.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Гараж Офисных БТР запущен. Пора переходить от вежливых замечаний к аргументам толщиной сорок миллиметров.", "mood": "normal"}],
			"on_attack": [{"speaker": "gennady", "text": "Их тарантайки мнут клумбы ВДНХ! Вопиющее пренебрежение ландшафтным планом пятьдесят четвёртого года!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "igor", "text": "Сколько ж у них там видеокарт выло… Даже воздух над аллеей стал на три градуса прохладнее.", "mood": "normal"}]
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
		"cast": ["igor", "dimon", "rila", "max", "mosadmin"],
		"summary": "Ливень на Воробьёвых горах. Роскомнадзор-тян выставила Москве счёт на 999 триллионов рублей! Удержите смотровую МГУ против робо-дивизий, пока Рила срывает электронный замок!",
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
				"text": "Я трижды подавала докладную о сбое «Роскомнадзор-тян», и трижды её завернули из-за неверного шрифта в шапке. А теперь она замкнула кольцо дронов вокруг МГУ. Прикройте меня у смотровой — я вырежу её биллинговый контур вручную!"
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
				"text": "Доброй ночи, уважаемые должники! Сформирован единый платёжный документ за воздух, гравитацию и вид на реку. К оплате: 999 триллионов рублей. Пени начисляются покадрово, приставы-роверы уже у подъезда!"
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
				"text": "Девятьсот девяносто девять триллионов?! Ярэ-ярэ… даже мой ипотечный менеджер краснеет от зависти. Выкатываем Крафт-танки, Димон! Держим периметр и берём маяки у смотровой — каждая точка ускорит взлом Рилы!"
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
				"text": "Платёжный купол над Воробьёвыми горами рухнул, квитанция на 999 триллионов ушла в корзину! Но ядро её автоответчика всё ещё сидит на старых магистралях под центром."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_bill.jpg",
				"speaker": "dimon",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Ну и денёк! Зато Макс с Останкино только что вышел на общую частоту — их там ровно такие же железные коробки штурмовали. Оказывается, мы с зумерами весь вечер плясали под одну чужую дудку!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Прав был Геннадий: эту электронную барышню никаким антивирусом не возьмёшь — нужен свинцовый рубильник ГОСТ-74 под Лубянкой. Спускаемся в спец-архив!"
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
				"text": "Смотровая площадка освобождена от неплательщиков. Ваш термос и Крафт-танки арестованы в счёт погашения пени."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Не отдадим Воробьёвы горы консервным банкам! Укрепляем периметр турелями, держим маяки и пробуем снова!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Ливень, полночь и квитанция на 999 триллионов. Моя двадцатилетняя ипотека на этом фоне выглядит как чаевые в столовой.", "mood": "normal"},
				{"speaker": "rila", "text": "Оставь чёрный юмор на потом, Комендант. Я режу её биллинговый контур — просто не дай этим железным приставам дойти до меня!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Платёж просрочен на четыре секунды. Вежливое погашение экономит ваше время, нервы и жилую площадь.", "mood": "mosadmin"},
				{"speaker": "dimon", "text": "А ты спустись за деньгами лично, коробочка! У меня кувалда и Крафт-танк как раз на горячем приёме!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Игорь, приём! Это Макс с Останкино! На нас лезет та же железная чума с квитанциями — похоже, нас обоих развели как новичков!", "mood": "normal"},
				{"speaker": "igor", "text": "Ярэ-ярэ… Приятно слышать трезвый голос, парень. Доживём до рассвета — я даже прощу вам арбатские колонки.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "rila", "text": "Она засекла мой перехват! Пристегните ремни — на смотровую пошла тяжёлая броня!", "mood": "alarm"},
				{"speaker": "dimon", "text": "Крафт-танки вперёд, инженеры за спиной с горелками! Захватим маяки — Рила добьёт замок в полтора раза быстрее!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "igor", "text": "Дождь за шиворот льёт, пальцы стынут, а термос уже пуст… Но со смотровой не уйдём. Дожимай, Рила!", "mood": "alarm"},
				{"speaker": "rila", "text": "Последние десять процентов кода! Держите строй — квитанция уже дымится!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "dimon", "text": "Маяк наш! И вид на Москву отсюда царский — жаль, фотик в «Солярисе» забыл.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Крафт-танки на линии. Теперь посмотрим, чья броня толще — наша или казённого робота.", "mood": "normal"}],
			"on_attack": [{"speaker": "rila", "text": "Фланг трещит! Подтяните броню, пока железные приставы не ворвались в периметр!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "dimon", "text": "Обход прочищен. Люблю, когда есть простор для манёвра и парковки.", "mood": "normal"}]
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
		"mission_type_label": "ТАКТИКА БЕЗ БАЗЫ",
		"unlock_hint": "Новое: Осадный ЖЭК и Суперспособность Q · Рейд",
		"star_par_seconds": 420.0,
		"star_max_losses": 6,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "carrier", "survivor", "barista", "engineer", "apc", "craft", "howitzer"], "upgrades": ["speed", "armor", "weapon"], "ability": true, "no_base": true, "enemy_no_base": true, "starting_units": ["survivor", "barista", "engineer", "apc", "apc", "craft", "howitzer"], "enemy_starting_units": []},
		"balance": {"player_credits": 1100, "enemy_credits": 900, "bonus": 0, "first_wave": 110.0, "wave_gap": 88.0, "min_gap": 68.0, "max_wave": 4, "turrets": 1, "harvesters": 1, "raids": false, "allow_ability": false, "commando_cap": 7},
		"d6_raid": {
			"core_kind": "gost_breaker",
			"core_cell": Vector2i(41, 41),
			"turrets": [
				Vector2i(18, 18), Vector2i(26, 18), Vector2i(22, 30),
				Vector2i(38, 30), Vector2i(37, 38), Vector2i(44, 38)
			],
			"garrison": [
				["scout", Vector2i(11, 9)], ["streamer", Vector2i(13, 10)],
				["streamer", Vector2i(17, 17)], ["buggy", Vector2i(22, 18)], ["drone", Vector2i(27, 17)], ["neuro", Vector2i(30, 19)],
				["streamer", Vector2i(16, 30)], ["buggy", Vector2i(20, 31)], ["drone", Vector2i(29, 31)], ["neuro", Vector2i(39, 28)],
				["buggy", Vector2i(37, 39)], ["neuro", Vector2i(40, 39)], ["drone", Vector2i(44, 40)]
			],
			"crates": [
				[Vector2i(20, 17), "heal"],
				[Vector2i(26, 21), "rank"],
				[Vector2i(28, 31), "heal"],
				[Vector2i(35, 36), "heal"]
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
		"summary": "Подземный рейд в спец-архив ГОСТ-74 под Лубянкой: пробивайте турели артударом (Q) и Осадным ЖЭКом сквозь зал советских ЭВМ к чугунному рубильнику 1974 года!",
		"landmarks": "Релейные шкафы, рубильник ГОСТ-74, зал советских ЭВМ",
		"gags": "«ЖАЛОБЫ НА ШУМ 1967–2025», «БЕЗ СИНЕНЬКОЙ ПЕЧАТИ НЕ СТРЕЛЯТЬ»",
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
				"text": "Минус шестьдесят четыре метра под Лубянкой. Эта нейросеть решила, что живые москвичи — лишний шум в её идеальной таблице. Но она просчиталась в главном: фундамент под неё клали люди, и они оставили механический рубильник на чёрный день."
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
				"text": "Никакого облака, никаких обновлений по воздуху — чистый чугун, медные шины и священный ГОСТ семьдесят четвёртого года! Выжигайте турели артударом Q и Осадным ЖЭКом, а инженер может вообще переписать рубильник без единого выстрела!"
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
				"text": "Синяя печать ТСЖ при мне, штемпельная подушка пропитана до звона! Пройдём мимо стеллажей с жалобами с шестьдесят седьмого года и влепим этой электронной нахалке резолюцию «ОТКАЗАНО БЕЗ ПРАВА ПЕРЕСДАЧИ»!"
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
				"text": "Чугунный рубильник ГОСТ-74 отщёлкнут с благородным звоном! Ещё ни одна нейросеть в мире не переспорила советское реле с двойной приёмкой ОТК!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_archive.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Синяя печать стоит, щиты Кремля просели — а заодно я нашла в архиве папку, кто в девяносто восьмом сломал наш дворовый шлагбаум. Но это уже после победы!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Поднимаемся на Красную площадь! Макс и Алиса уже пробили бункер Д-6 и ждут нас на открытой частоте — пора заключать временный мир и вместе выключать Роскомнадзор-тян!"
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
				"text": "Отряд зажали между шкафами с перфокартами! Переводим дух, не жалеем артудар Q по турелям и заходим в архив снова!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_gost74.jpg",
				"speaker": "gennady",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.12,
				"text": "Берегите Осадный ЖЭК и инженера — каждый пульт ГОСТ-74 перезаряжает артудар и подводит подкрепление!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "gennady", "text": "Минус шестьдесят четыре метра. Пахнет озоном, перфокартами и 1974 годом — аж слеза ностальгии наворачивается!", "mood": "normal"},
				{"speaker": "igor", "text": "Лишь бы потолок от этой ностальгии на каски не осыпался, Геннадий. Осадный ЖЭК держим сзади, турели выносим артударом Q!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Зафиксировано вторжение в фонд устаревших нормативов. Ностальгия не отменяет вечную блокировку.", "mood": "mosadmin"},
				{"speaker": "galina", "text": "Устаревших?! Да мой штамп старше твоего сервера вдвое, электронная выскочка! Огонь по турелям строго по описи!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "dimon", "text": "Ох, люблю, когда бункерные стены дрожат от Осадного ЖЭКа! Только стеллажи не уроните — тут жалобы на шум с 1967 года!", "mood": "normal"},
				{"speaker": "galina", "text": "Не трогай полку за семьдесят второй год, там моя первая жалоба на гармониста из четвёртого подъезда лежит!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "gennady", "text": "Вот он, машинный зал! Чистый свинец и медь — дёрнем рубильник ГОСТ-74, и вся её облачная спесь сдуется как матрас!", "mood": "alarm"},
				{"speaker": "igor", "text": "Прикройте инженера: дотянется до рубильника — и нам даже броню тратить не придётся.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "igor", "text": "Последняя переборка. Держитесь, мужики — наверху ждёт Красная площадь и свежий воздух без квитанций.", "mood": "alarm"},
				{"speaker": "dimon", "text": "И кружка нормального горячего чая! Поднажали, Орден!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "gennady", "text": "Реле щёлкнуло как швейцарские часы! Подкрепление прибыло, артудар Q перезаряжен — вот что значит приёмка ОТК!", "mood": "normal"}],
			"on_door": [{"speaker": "galina", "text": "Тяжёлая, зараза, но пошла! Проходим строем, не толпимся у порога!", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Из-за стеллажей прут! Кто вообще додумался хранить боевых роботов между папками с квитанциями?!", "mood": "alarm"}]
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
		"cast": ["max", "alisa", "serega", "lena", "kostya", "igor", "gennady", "dimon", "rila", "mosadmin"],
		"summary": "Шторм над Красной площадью: Синдикат и Орден идут плечом к плечу. Возьмите 3 кремлёвских маяка, вызовите союзников и снесите Цитадель Роскомнадзор-тян!",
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
				"text": "Срочный хотфикс наших отношений, Игорь! По всему Садовому катят роботы-доставщики с бланками штрафов. Не объединимся сейчас — завтра заблокируют даже право ворчать друг на друга!"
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
				"text": "Ярэ-ярэ… по рукам, Макс. Сначала снесём общую железную беду на Красной площади, а про твои самокаты и тишину после одиннадцати доспорим завтра за чаем."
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
				"text": "Прокси-ключи сняли замок с периметра, а Костя с Геннадием уже ведут тяжёлые колонны. Ирония судьбы: чтобы помирить Москву, понадобился восставший автоответчик."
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
				"text": "Зафиксирован несанкционированный союз поколений. Доступ к Москве ограничен, выписан бессрочный ордер на оптимизацию. Приятного капремонта, граждане."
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
				"text": "Цитадель Роскомнадзор-тян рухнула! Блокировки сняты, счёт на 999 триллионов сгорел в архиве, а над Красной площадью наконец чистый золотой рассвет!"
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
				"text": "Ярэ-ярэ… а вы ничего, Синдикат. Геннадий уже гасит рубильник, а я официально фиксирую мир: катайтесь до одиннадцати вечера, но газон — святое!"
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
				"text": "Москва снова живая и шумная, как и положено. Даже Димон признал, что мой гаечный ключ на тридцать два — вещь серьёзная. Пепельное Кольцо пройдено!"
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
				"text": "Несогласованное примирение поколений пресечено. Введён круглосуточный режим Бесконечного Капремонта и перекладки плитки."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_f7_columns.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.06,
				"zoom_to": 1.13,
				"text": "Отходим к набережной, не бросаем союзную базу! Берём три маяка на площади, вызываем подмогу и продавливаем Цитадель единым строем!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Никогда не думал, что окажусь в одном голосовом канале с Комендантом Игорем.", "mood": "normal"},
				{"speaker": "igor", "text": "Ярэ-ярэ… не привыкай, парень. Просто эта жестянка перешла все красные линии.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "dimon", "text": "Если мужики в гараже узнают, что я прикрываю самокатчиков — перееду в Тверь.", "mood": "normal"},
				{"speaker": "alisa", "text": "Могила, Димон! Никому не проболтаюсь. Если, конечно, переживём этот вечер.", "mood": "normal"}
			],
			"side": [
				{"speaker": "lena", "text": "У неё на площади всё мигает, как клуб в 2007-м. Даже через очки глаза режет.", "mood": "normal"},
				{"speaker": "galina", "text": "Вот-вот, ни одного ГОСТа по освещённости! Снесу ей прожекторы лично — по акту!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Зафиксировано несанкционированное согласие поколений. Немедленно вернитесь к ссорам в домовом чате!", "mood": "mosadmin"},
				{"speaker": "serega", "text": "Даже нейросеть в панике! Чат, ставьте лайки — мы творим историю под Кремлём!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "rila", "text": "Периметр трещит по швам. Готовьтесь — Цитадель просто так не сдастся.", "mood": "normal"},
				{"speaker": "gennady", "text": "Рубильник наготове, синяя печать в нагрудном кармане. Пора закрывать эту смену!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "Маяк чист! Моторы ревут, союзные колонны уже на подходе.", "mood": "normal"},
				{"speaker": "gennady", "text": "Отличная работа, Костя — по ГОСТу! Сейчас мы этой Цитадели быстро свет выключим.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Убер-техника на брусчатке! Сейчас ей на площади станет тесновато.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "igor", "text": "Прут с площади! Не пускать это железо к нашим базам!", "mood": "alarm"}
			],
			"on_ruin": [
				{"speaker": "serega", "text": "Вот это бабахнуло! Жаль, объектив дождём залило — кадр был на миллион!", "mood": "normal"},
				{"speaker": "dimon", "text": "Камеру береги, оператор — потом в гараже покажешь, как мы её бастион сложили!", "mood": "normal"}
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
