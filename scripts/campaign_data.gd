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
			{"cell": Vector2i(23, 11), "guards": [["survivor", Vector2i(22, 13)], ["survivor", Vector2i(25, 12)]]},
			{"cell": Vector2i(17, 33), "guards": [["survivor", Vector2i(16, 34)], ["survivor", Vector2i(19, 34)], ["survivor", Vector2i(17, 32)]]},
			{"cell": Vector2i(39, 38), "guards": [["survivor", Vector2i(38, 37)], ["survivor", Vector2i(41, 38)], ["survivor", Vector2i(39, 40)]]}
		],
		"tower_guards": [
			[["survivor", Vector2i(26, 15)], ["survivor", Vector2i(30, 15)]],
			[["survivor", Vector2i(34, 24)], ["survivor", Vector2i(36, 24)]]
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
		"star_max_losses": 4,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "carrier", "survivor", "barista", "engineer", "apc", "craft", "howitzer"], "upgrades": ["speed", "armor", "weapon"], "ability": true, "no_base": true, "enemy_no_base": true, "starting_units": ["scout", "streamer", "drone", "buggy", "neuro", "carrier"], "enemy_starting_units": []},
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
				Vector2i(20, 15), Vector2i(20, 21), Vector2i(29, 25), Vector2i(37, 20),
				Vector2i(40, 32), Vector2i(37, 38), Vector2i(44, 38), Vector2i(38, 43)
			],
			"garrison": [
				["survivor", Vector2i(11, 9)], ["barista", Vector2i(13, 10)], ["apc", Vector2i(17, 7)],
				["survivor", Vector2i(7, 24)], ["barista", Vector2i(6, 26)], ["apc", Vector2i(11, 28)], ["craft", Vector2i(15, 28)],
				["survivor", Vector2i(22, 20)], ["barista", Vector2i(26, 20)], ["apc", Vector2i(23, 25)], ["craft", Vector2i(27, 24)], ["howitzer", Vector2i(31, 22)],
				["barista", Vector2i(34, 21)], ["apc", Vector2i(37, 23)], ["craft", Vector2i(39, 26)], ["barista", Vector2i(39, 31)], ["craft", Vector2i(38, 33)],
				["apc", Vector2i(38, 39)], ["craft", Vector2i(40, 39)], ["craft", Vector2i(44, 40)], ["howitzer", Vector2i(39, 44)], ["barista", Vector2i(36, 41)], ["survivor", Vector2i(42, 38)]
			],
			"crates": [
				[Vector2i(7, 27), "heal"],
				[Vector2i(20, 27), "rank"],
				[Vector2i(36, 39), "heal"]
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
		"mission_type": "skirmish",
		"mission_type_label": "БАЗА НА БАЗУ",
		"unlock_hint": "Старт: рабочие (харвестер) и простейшая пехота",
		"star_par_seconds": 390.0,
		"star_max_losses": 6,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks"], "units": ["scout", "survivor"], "upgrades": [], "ability": false, "no_base": false, "starting_units": ["survivor", "survivor", "survivor"], "enemy_starting_units": ["scout", "scout", "scout"]},
		"balance": {"player_credits": 1200, "enemy_credits": 1000, "bonus": 0, "first_wave": 105.0, "wave_gap": 78.0, "min_gap": 60.0, "turrets": 1, "max_wave": 5},
		"map_id": "arbat",
		"difficulty": 0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m1_arbat.jpg",
		"map_pos": Vector2(564, 76),
		"label_align": "right",
		"cast": ["igor", "galina", "dimon", "max", "serega"],
		"summary": "На Старом Арбате снова гремит полуночный опен-эйр Синдиката. Отстойте конституционное право на тишину после 23:00 и запустите резервный генератор ТСЖ.",
		"landmarks": "Пешеходный Арбат, высотка МИД, баррикады из лавочек",
		"gags": "Граффити «ЦОЙ ЖИВ, А НЕРВЫ НЕТ», термос как символ стабильности",
		"objectives": [
			["metro", "Перекрыть узел питания на Арбате (+150)"],
			["barracks", "Построить казарму дружины (+150)"],
			["ruin", "Снести нелегальную сцену харвестером (+120)"]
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
				"text": "Двадцать три ноль-пять. Я пережил три кризиса, два сокращения и двадцать лет аннуитетных платежей. Я не прошу многого — лишь шесть часов тишины и тёплый чай в термосе."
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
				"text": "В третьем подъезде от этих басов хрусталь в серванте звенит, а у меня пионы под окном самокатом примяли! Хватит звонить в диспетчерскую — надеваем куртки и выходим!"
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
				"text": "Изолента в кармане, дизель урчит как сытый кот. Я пацанов душой понимаю — сам в двадцать лет под окнами орал. Но закон дворовый свят: после одиннадцати поёт только тишина."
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
				"text": "Уважаемое ТСЖ, у нас тут не дискотека, а жизненно важный стрим! Вы заперли всю Москву в графиках отключения воды — дайте нам хотя бы триста метров Арбата!"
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
				"text": "Ярэ-ярэ… наконец-то на Арбате слышно, как шуршат листья, а не чужие колонки. Галина, наливай чай — мы честно заработали полчаса покоя."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_yard.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Отставить чаепитие, командир: на «Маяковской» рванул стояк, а по ветке гуляют скачки напряжения. Хватаем разводные ключи и ныряем под землю!"
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_stream.jpg",
				"speaker": "galina",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.12,
				"text": "Синдикат удержал сцену и выкрутил басы на максимум! Возвращаем дружину на Арбат и ставим казарму без промедления!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Двадцать три ноль-пять. Спина ноет, завтра смена в семь, а под окном гудит бас-бочка. Я просто хочу поспать.", "mood": "normal"},
				{"speaker": "galina", "text": "Выспишься на даче, Игорёк! Раз доброго слова не понимают — пойдём и выдернем вилку лично.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "О, совет дома вышел на тропу войны с термосами! Не сбавляем звук — это наш культурный питчинг!", "mood": "normal"},
				{"speaker": "dimon", "text": "Я тебе сейчас из этих колонок табуретку скручу и синей изолентой обожму, чтоб не фонила!", "mood": "normal"}
			],
			"side": [
				{"speaker": "galina", "text": "Они к нашему подъездному щитку присосались! Бессовестные, ещё и общедомовые киловатты жгут!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "serega", "text": "Чат, сюда идёт председатель ТСЖ в режиме берсерка! Если выживу — донат пойдёт на новый самокат!", "mood": "alarm"},
				{"speaker": "igor", "text": "Ярэ-ярэ… меньше крика, больше шага. Закончим до полуночи — чай даже остыть не успеет.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Затихла шарманка! Всё, молодежь, дискотека окончена, расходимся по съёмным студиям.", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Щиток наш! Лампочки погасли — и сразу на душе светлее стало.", "mood": "normal"}],
			"on_barracks": [{"speaker": "igor", "text": "Мужики подтянулись. Даже Коля со второго подъезда вышел — видать, совсем довели человека.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Эй, по газону не топтать! Я эту траву в мае на коленях сеял!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "galina", "text": "Вот и нет больше фанерной сцены. Акт о демонтаже подпишу с удовольствием.", "mood": "normal"}]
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
		"mission_type_label": "ТАКТИКА БЕЗ БАЗЫ",
		"unlock_hint": "Новое: Бариста-огнемётчик, Баррикада, Скорость · Рейд",
		"star_par_seconds": 330.0,
		"star_max_losses": 4,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall"], "units": ["scout", "streamer", "survivor", "barista", "engineer"], "upgrades": ["speed"], "ability": false, "no_base": true, "starting_units": ["survivor", "survivor", "barista", "barista", "barista", "engineer"], "enemy_starting_units": ["scout", "scout", "streamer", "streamer"]},
		"balance": {"player_credits": 1100, "enemy_credits": 700, "bonus": 0, "first_wave": 115.0, "wave_gap": 90.0, "min_gap": 72.0, "max_wave": 3, "turrets": 1, "harvesters": 1, "raids": false, "allow_ability": false, "commando_cap": 5},
		"map_id": "metro_mayakovskaya",
		"difficulty": 0,
		"is_metro": true,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
		"map_pos": Vector2(564, 140),
		"label_align": "right",
		"cast": ["dimon", "galina", "igor", "alisa"],
		"summary": "Подземная авария на затопленной «Маяковской»: перекрыть парящие вентили, выручить запертых слесарей и отстоять силовой кабель района.",
		"landmarks": "Стальные арки «Маяковской», затопленные переходы, парящие трубы",
		"gags": "«ГОРЯЧЕЙ ВОДЫ НЕ БУДЕТ ДО ПОБЕДЫ», «РЕМОНТ ЭСКАЛАТОРА С 2019»",
		"objectives": [
			["metro", "Перекрыть щитовую и открыть шлюз (+150)"]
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
				"text": "На «Маяковской» воды по щиколотку, из коллектора валит пар, как в бане по пятницам. Вся философия столицы в одной картинке: наверху спорят о будущем, а внизу гниёт стояк."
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
				"text": "Некогда философствовать, Димон! Выручаем слесарей из гермоотсека и держим магистральный кабель — иначе завтра три квартала и поликлиника останутся при свечках!"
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
				"text": "Осторожнее на мокром граните, Орден! Мостики над залом уже наши — перекинем эту линию на Синдикат быстрее, чем вы найдёте нужный гаечный ключ!"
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
				"text": "Вентили затянуты намертво, кабель дышит ровно. Стальные арки «Маяковской» ещё и нас переживут — строили на совесть, без всяких облачных подписок."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.01),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Погоди радоваться, Димон: давление в трубе сбрасывали не зумеры. Кто-то планомерно гасит центр города по ведомости — и печать там совсем не моя."
			}
		],
		"epilogue_lose": [
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.0, 0.0),
				"pan_to": Vector2(-0.03, 0.0),
				"zoom_from": 1.08,
				"zoom_to": 1.14,
				"text": "Кабель переключён на наши серверы! А со стояком разбирайтесь сами — могу прислать ссылку на видеоинструкцию."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "dimon", "text": "Сырость, пар и эхо. Прямо как у меня в гаражном подвале, только мозаика на потолке побогаче.", "mood": "normal"},
				{"speaker": "galina", "text": "Под ноги гляди, ценитель искусства! Замкнёт кабель — весь район на керосинки пересядет.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "alisa", "text": "Димон, берегите перфоратор! Уроните в воду — чем соседей в субботу в семь утра радовать?", "mood": "normal"},
				{"speaker": "dimon", "text": "Он у меня на страховочном ремне, язва! И сверлю я строго с девяти ноль-одной, по совести и ГОСТу!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "Бедные слесари, сидят за гермодверью без обеда. Вытащим мужиков — они нам на вес золота.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "max", "text": "Парни, не отдавайте им фидер! Без этого провода у нас полрайона в офлайн уйдёт!", "mood": "alarm"},
				{"speaker": "igor", "text": "А без него у нас роддом встанет, парень. Выключай героизм и отойди от щитовой.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Пар осел, вентили держат! Осталось вежливо указать гостям на выход к эскалатору.", "mood": "normal"}
			],
			"on_door": [{"speaker": "dimon", "text": "Ух, со скрипом пошла! Солидолом бы её смазать, да некогда.", "mood": "normal"}],
			"on_metro": [{"speaker": "galina", "text": "Живые, родненькие! Выходите, ребята — наверху термос и бутерброды ждут.", "mood": "normal"}],
			"on_attack": [{"speaker": "galina", "text": "С мостиков бьют! Прикройте Игоря, у него руки ключом заняты!", "mood": "alarm"}]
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
		"mission_type_label": "БАЗА НА БАЗУ",
		"unlock_hint": "Новое: Турель, Сеньор-инженер, Броня (+20%)",
		"star_par_seconds": 450.0,
		"star_max_losses": 8,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret"], "units": ["scout", "streamer", "drone", "survivor", "barista", "engineer"], "upgrades": ["speed", "armor"], "ability": false, "no_base": false, "starting_units": ["survivor", "survivor", "barista", "barista", "engineer"]},
		"balance": {"player_credits": 1250, "enemy_credits": 1300, "bonus": 220, "first_wave": 70.0, "wave_gap": 52.0, "min_gap": 38.0, "turrets": 2, "refineries": 2, "factories": 2, "max_wave": 9},
		"map_id": "zil_factory",
		"difficulty": 1,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
		"map_pos": Vector2(564, 204),
		"label_align": "right",
		"cast": ["igor", "dimon", "gennady", "serega"],
		"summary": "Старые цеха ЗИЛа и 40-этажный недострой, в который половина Ордена вложила всё до копейки. Отбейте стройсклад и спасите родной котлован!",
		"landmarks": "Цеха ЗИЛа, башенный кран, ж/д ветка, 40-этажный недострой",
		"gags": "Баннер «ЖК СЧАСТЬЕ У МКАДА: СДАЧА В 202...», «Солярис» Димона",
		"objectives": [
			["metro", "Взять диспетчерскую ЗИЛа (+150)"],
			["barracks", "Развернуть блок инженеров (+150)"],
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
				"text": "В этом бетонном скелете лежат десять лет наших отпусков, премий и нервов. Молодые смеются над «человейником», но другой крыши над головой нам никто не подарит."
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
				"text": "Согласно выписке БТИ от прошлого квартала, сорокаэтажный корпус и цеха ЗИЛа закреплены за Орденом. Заводи харвестер, Дмитрий — без акта приёмки мы отсюда не уйдём."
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
				"text": "Бур рычит, «Солярис» припаркован за углом, настроение боевое! Вернём наши квадратные метры с чистовой отделкой и проложим путь прямо через рельсы!"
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
				"text": "Объект принят в эксплуатацию без замечаний! Синяя печать поставлена в трёх экземплярах, квадратные метры возвращены законным дольщикам."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_crane.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Не спеши складывать чертежи, Геннадий: Синдикат уже перебросил кабели на ВДНХ. Выкатываем Офисные БТР — пора объяснить им разницу между выставкой и майнингом!"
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
				"text": "Стройсклад ЗИЛа остался за Синдикатом. Мы за эти стены ещё двенадцать лет платить будем — собираемся и заходим снова!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Десять лет копить на первый взнос, чтобы отбивать свой этаж от самокатчиков. Кафка отдыхает.", "mood": "normal"},
				{"speaker": "gennady", "text": "Кафка не входил в ГОСТ, Игорь. За нами выписка БТИ с синей печатью, а за ними — только воздух.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Вы реально бьётесь за серую коробку со сдачей в две тысячи никогда?! Чат, это артхаус!", "mood": "normal"},
				{"speaker": "dimon", "text": "За эту коробку я ещё двенадцать лет горбатиться буду! Слазь с нашего крана, пока не стряхнул!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "gennady", "text": "Диспетчерская у путей стоит бесхозная — нарушение регламента. Возьмём объект на баланс.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Опять жужжалки над головой! Как слепни на даче, только вместо укуса — лазер.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "dimon", "text": "А вот теперь можно и кран обратно крутить! Заходим к гостям с инспекцией.", "mood": "normal"}
			],
			"on_metro": [{"speaker": "gennady", "text": "Принято по описи. Инвентарный номер цел, чайник на месте.", "mood": "normal"}],
			"on_barracks": [{"speaker": "igor", "text": "Бригада в сборе. Всё как на обычной стройке, только каски потолще.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Эй, фасад не царапать! Мы за эту плитку отдельно доплачивали!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "gennady", "text": "Склад освобождён от самостроя. Люблю, когда ведомость сходится.", "mood": "normal"}]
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
		"mission_type_label": "МИССИЯ С ТАЙМЕРОМ",
		"unlock_hint": "Новое: Завод, Офисный БТР, ПТ-мина · На время",
		"star_par_seconds": 460.0,
		"star_max_losses": 10,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine"], "units": ["scout", "streamer", "drone", "buggy", "survivor", "barista", "engineer", "apc"], "upgrades": ["speed", "armor"], "ability": false, "no_base": false, "starting_units": ["survivor", "barista", "engineer", "apc", "apc"]},
		"balance": {"player_credits": 1400, "enemy_credits": 1350, "bonus": 260, "first_wave": 64.0, "wave_gap": 48.0, "min_gap": 35.0, "turrets": 2, "refineries": 2, "factories": 2, "raids": true, "max_wave": 10},
		"map_id": "vdnh_park",
		"difficulty": 1,
		"timer_seconds": 480.0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m4_vdnh.jpg",
		"map_pos": Vector2(564, 268),
		"label_align": "right",
		"cast": ["igor", "galina", "gennady", "max"],
		"summary": "Золотой закат над ВДНХ: у павильона «Космос» Синдикат подключил майнинг к подстанции. Уложитесь в восемь минут до полуночной пересменки!",
		"landmarks": "Арка ВДНХ, фонтан «Дружба Тарифов», ракета у «Космоса»",
		"gags": "«КРИПТО-ЗЕМЛЕДЕЛИЕ», «УЛЕТЕТЬ ИЗ ИПОТЕКИ — НЕ ПОЛУЧИТСЯ»",
		"objectives": [
			["metro", "Перекрыть узел у фонтана (+150)"],
			["factory", "Построить гараж Офисных БТР (+150)"],
			["ruin", "Снести ферму майнеров (+120)"]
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
				"text": "В детстве нас водили сюда за пломбиром и мечтой о звёздах. А теперь мы с молодёжью делим кабель у сухого фонтана. Обидно за парк, Игорь… но отступать нельзя."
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
				"text": "Под павильоном «Космос» проложен резервный силовой коллектор 1966 года. Самовольное подключение нарушает три пункта СНиП — отрубаем рубильник строго до полуночи."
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
				"text": "Офисные БТР — на главную аллею! У нас ровно восемь минут, чтобы снять их ферму с подстанции и не поцарапать ни одной золотой статуи."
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
				"text": "Успели минута в минуту! Подстанция обесточена, золотой фонтан целёхонек — хоть сейчас открывай выставку и зови внуков на мороженое."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Погоди с мороженым, Галина… с Воробьёвых гор идут чужие частоты. Это не Синдикат — к МГУ поднимаются колонны боевых роботов-доставщиков!"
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
				"text": "Полночь пробила, кабель не отключён — смена сорвана! Собираем БТР в кулак и повторяем штурм по ускоренному регламенту."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Хорошо на ВДНХ на закате. Жаль, приехали не за вафельным стаканчиком, а кусачками щёлкать.", "mood": "normal"},
				{"speaker": "galina", "text": "Только попробуйте задеть позолоту на фонтане — я вам сама выговор в трудовую впишу!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "Эй, «Космос» полсевера на плаву держит! Отключите нас — и сами без связи останетесь!", "mood": "normal"},
				{"speaker": "gennady", "text": "Без утверждённого проекта электроснабжения ваша речь к делу не приобщается, молодой человек.", "mood": "normal"}
			],
			"side": [
				{"speaker": "galina", "text": "«Дружба Тарифов»… кто эту табличку на фонтан прикрутил? Снять и сдать в утиль!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Солнце уже село, а они упираются. Упрямые черти — точь-в-точь как мы в девяностые.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "gennady", "text": "До полуночи считанные минуты! Закрываем наряд, иначе переработка в табель не войдёт.", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "galina", "text": "Фонтан цел, щиток наш. Ну хоть что-то сегодня по-людски вышло.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Гараж заработал. Пора переходить от вежливых уговоров к бронелисту.", "mood": "normal"}],
			"on_attack": [{"speaker": "gennady", "text": "Их тарантайки мнут клумбы! Полное пренебрежение ландшафтным планом!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "igor", "text": "Сколько ж у них там видеокарт выло… прямо слышно, как тишина вернулась.", "mood": "normal"}]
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
		"summary": "Ливень на Воробьёвых горах. Удержите смотровую МГУ 6 минут против робо-дивизий Роскомнадзор-тян, пока Рила срывает электронный замок!",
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
				"text": "Мои докладные об этом сбое дважды завернули из-за неверных полей в шапке. Теперь Воробьёвы горы в кольце дронов. Если Орден и Синдикат не очнутся, к утру останутся лишь квитанции."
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
				"text": "Сформирован единый платёжный документ за пользование Москвой. К оплате: 999 триллионов рублей. Пени начисляются ежесекундно. Благодарим за понимание."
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
				"text": "Девятьсот девяносто девять триллионов?! Ярэ-ярэ… даже мой банк скромнее. Выкатываем Крафт-танки, Димон! Продержимся шесть минут и объясним ей, кто тут платит!"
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
				"text": "Смотровая устояла, купол над Воробьёвыми горами пробит! Теперь и вы увидели, кто на самом деле ссорил два берега Москвы."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Девятьсот девяносто девять триллионов… прав был Геннадий: эту барышню возьмёт только свинцовый рубильник ГОСТ-74 под Лубянкой. Спускаемся в архив!"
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
				"text": "Смотровая площадка освобождена от должников. Задолженность передана автономным приставам."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Ливень, полночь и квитанция на 999 триллионов. Моя ипотека на этом фоне выглядит как чаевые.", "mood": "normal"},
				{"speaker": "rila", "text": "Не отвлекайся на сарказм, Игорь. Я вскрываю её контур — просто не дай роботам дойти до меня.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Платёж просрочен на четыре секунды. Вежливое погашение экономит ваше время и квадратные метры.", "mood": "mosadmin"},
				{"speaker": "dimon", "text": "А ты спустись за деньгами лично, коробочка! У меня как раз кувалда без дела скучает!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Игорь, слышишь? В Останкино лезет та же железная чума! Держитесь там — кажется, мы воевали не с теми.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "rila", "text": "Она засекла, что я режу канал! Пристегните ремни — сейчас пойдёт всё, что есть в резерве.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "igor", "text": "Дождь за шиворот льёт, пальцы стынут… но со смотровой не уйдём. Ещё минутку, Рила!", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "dimon", "text": "А вид на Москву отсюда и правда царский. Жаль, некогда сфоткать.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Крафт-танки на линии. Теперь посмотрим, чья броня толще.", "mood": "normal"}],
			"on_attack": [{"speaker": "rila", "text": "Фланг трещит! Подтяните броню, пока они не вышли к антенне!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "dimon", "text": "Обход прочищен. Люблю, когда есть куда маневрировать.", "mood": "normal"}]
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
		"star_max_losses": 4,
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "carrier", "survivor", "barista", "engineer", "apc", "craft", "howitzer"], "upgrades": ["speed", "armor", "weapon"], "ability": true, "no_base": true, "enemy_no_base": true, "starting_units": ["survivor", "barista", "engineer", "apc", "craft", "howitzer"], "enemy_starting_units": ["scout", "streamer", "buggy", "neuro"]},
		"balance": {"player_credits": 1100, "enemy_credits": 900, "bonus": 0, "first_wave": 110.0, "wave_gap": 88.0, "min_gap": 68.0, "max_wave": 4, "turrets": 1, "harvesters": 1, "raids": false, "allow_ability": false, "commando_cap": 7},
		"d6_raid": {
			"core_kind": "gost_breaker",
			"core_cell": Vector2i(41, 41),
			"turrets": [
				Vector2i(18, 15), Vector2i(26, 18), Vector2i(22, 30), Vector2i(38, 30),
				Vector2i(36, 37), Vector2i(44, 38), Vector2i(38, 42)
			],
			"garrison": [
				["scout", Vector2i(11, 9)], ["streamer", Vector2i(13, 10)],
				["streamer", Vector2i(17, 17)], ["buggy", Vector2i(22, 18)], ["drone", Vector2i(27, 17)], ["neuro", Vector2i(30, 19)],
				["streamer", Vector2i(16, 30)], ["buggy", Vector2i(20, 31)], ["neuro", Vector2i(29, 31)], ["carrier", Vector2i(39, 28)],
				["buggy", Vector2i(37, 38)], ["neuro", Vector2i(39, 39)], ["neuro", Vector2i(44, 40)], ["carrier", Vector2i(39, 44)], ["drone", Vector2i(36, 41)]
			],
			"crates": [
				[Vector2i(20, 17), "heal"],
				[Vector2i(26, 21), "rank"],
				[Vector2i(28, 31), "heal"]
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
		"summary": "Подземный рейд в спец-архив ГОСТ-74 под Лубянкой: проведите отряд с артударом (Q) сквозь зал советских ЭВМ к чугунному рубильнику 1974 года!",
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
				"text": "Эта нейросеть считает живых людей лишним шумом в отчёте. Но она забыла главное: фундамент под ней клали обычные инженеры — и оставили чугунный рубильник на чёрный день."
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
				"text": "Никакого облака, никаких обновлений по воздуху — чистый свинец, медь и ГОСТ семьдесят четвёртого года! Откроем гермозал, дёрнем рычаг — и посмотрим, кто здесь устарел."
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
				"text": "Синяя печать при мне, штемпельная подушка свежая! Идём к рубильнику ГОСТ-74 и ставим на этом цифровом безобразии жирную резолюцию «ОТКАЗАНО»!"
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
				"text": "Свинцовый рубильник ГОСТ-74 в наших руках! Ещё ни одна нейросеть в мире не переспорила советское реле с приемкой ОТК."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Поднимаемся на Красную площадь! Макс уже на открытой частоте — откладываем спор о самокатах и идём вместе выключать Роскомнадзор-тян!"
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
				"text": "Отряд зажали в архивных галереях! Переводим дух, заряжаем артудар Q и заходим с другого крыла."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "gennady", "text": "Минус шестьдесят четыре метра. Пахнет озоном, перфокартами и 1974 годом — вот где была культура труда!", "mood": "normal"},
				{"speaker": "igor", "text": "Лишь бы потолок от этой культуры не осыпался, Геннадий. Шагаем плотно, наверху нас не прикроют.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Зафиксировано вторжение в фонд устаревших нормативов. Ностальгия не отменяет блокировку.", "mood": "mosadmin"},
				{"speaker": "galina", "text": "«Без синенькой печати не стрелять»… печать при мне, милочка! Всё строго по описи!", "mood": "normal"}
			],
			"side": [
				{"speaker": "dimon", "text": "Ох, люблю, когда бункерные стены дрожат! Только шкафы не уроните — тут жалобы с 1967 года.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "gennady", "text": "Вот он, машинный зал! Чистая медь и свинец — дёрнем рубильник, и вся её облачная спесь сдуется!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "igor", "text": "Последняя переборка. Держитесь, мужики — дальше наверх, к свежему воздуху.", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "gennady", "text": "Реле щёлкнуло как швейцарские часы! Вот что значит приёмка ОТК.", "mood": "normal"}],
			"on_door": [{"speaker": "galina", "text": "Тяжёлая, зараза… проходим, не толпимся у порога.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Из-за стеллажей прут! Кто вообще додумался хранить роботов между папками?!", "mood": "alarm"}]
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
				"bg": "res://assets/campaign/briefings/briefing_f7_dawn.jpg",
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
				{"speaker": "lena", "text": "У неё на площади всё мигает, как клуб в 2007-м. Даже через очки глаза режет.", "mood": "normal"}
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
				{"speaker": "kostya", "text": "Маяк чист! Моторы ревут, союзные колонны уже на подходе.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Убер-техника на брусчатке! Сейчас ей на площади станет тесновато.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "igor", "text": "Прут через мосты! Не пускать это железо на наш берег!", "mood": "alarm"}
			],
			"on_ruin": [
				{"speaker": "serega", "text": "Вот это бабахнуло! Жаль, объектив дождём залило — кадр был на миллион!", "mood": "normal"}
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
