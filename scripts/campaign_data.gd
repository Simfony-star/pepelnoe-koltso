extends RefCounted

# Campaign bible data: 11 CO characters, 13 unique Moscow missions,
# metro-map layout, Advance Wars-style tactical briefings with generational social drama,
# and mid-battle radio scripts.

const CHARACTERS := {
	"max": {
		"name": "Макс «Гиас Тимлида»",
		"role": "Стратег Синдиката · всё по спринту",
		"faction": 0,
		"color": Color("#5cb8ff"),
		"portrait": "res://assets/campaign/portraits/max_timlid.jpg",
		"pitch": 1.04
	},
	"alisa": {
		"name": "Алиса «Кибер-Цундэре»",
		"role": "Связистка, технарь и пилот роутера",
		"faction": 0,
		"color": Color("#4ef2e0"),
		"portrait": "res://assets/campaign/portraits/alisa_barista.jpg",
		"pitch": 1.24
	},
	"serega": {
		"name": "Серёга «Хокаге Доставки»",
		"role": "Командир курьеров · путь за 15 минут",
		"faction": 0,
		"color": Color("#7fd6ff"),
		"portrait": "res://assets/campaign/portraits/serega_courier.jpg",
		"pitch": 0.94
	},
	"igor": {
		"name": "Комендант Игорь",
		"role": "Ветеран ипотеки · 30 лет стойкости",
		"faction": 1,
		"color": Color("#ff9852"),
		"portrait": "res://assets/campaign/portraits/igor_komendant.jpg",
		"pitch": 0.84
	},
	"galina": {
		"name": "Галина «Хокаге Подъезда»",
		"role": "Старшая по двору и печати ТСЖ",
		"faction": 1,
		"color": Color("#ff6f52"),
		"portrait": "res://assets/campaign/portraits/galina_petrovna.jpg",
		"pitch": 1.12
	},
	"dimon": {
		"name": "Димон «Бур-Перфоратор»",
		"role": "Механик-спиральщик и экс-сисадмин",
		"faction": 1,
		"color": Color("#ffb86c"),
		"portrait": "res://assets/campaign/portraits/dimon_perforator.jpg",
		"pitch": 0.90
	},
	"mosadmin": {
		"name": "Роскомнадзор-тян",
		"role": "Верховный Диспетчер Блокировок и Капремонта",
		"faction": 2,
		"color": Color("#a8f26b"),
		"portrait": "res://assets/campaign/portraits/mos_admin.jpg",
		"pitch": 1.28
	},
	"lena": {
		"name": "Лена «Сеть-04»",
		"role": "Хакер-навигатор Сети и дата-центров",
		"faction": 0,
		"color": Color("#78d6ff"),
		"portrait": "res://assets/campaign/portraits/lena_net.jpg",
		"pitch": 1.32
	},
	"kostya": {
		"name": "Костя «МКАД-Бибоп»",
		"role": "Вольный перевозчик лития и разведчик",
		"faction": 0,
		"color": Color("#4aa8ff"),
		"portrait": "res://assets/campaign/portraits/kostya_bebop.jpg",
		"pitch": 0.96
	},
	"gennady": {
		"name": "Геннадий из БТИ",
		"role": "Главный архивариус и хранитель ГОСТа",
		"faction": 1,
		"color": Color("#f5a342"),
		"portrait": "res://assets/campaign/portraits/gennady_bti.jpg",
		"pitch": 0.78
	},
	"rila": {
		"name": "Инспектор Рила",
		"role": "Следователь Бюро Контроля ИИ",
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
		"summary": "Вышки 5G на Патриарших задавлены глушилками Ордена Ипотеки. Уничтожьте все 3 охраняемые глушилки связи (развёртывание Хаба курьеров, набор 5 самокатчиков и захват вышек 5G дают доп. кредиты и звёзды рейтинга).",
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
				"text": "Вышка на Патриках легла, а вместе с ней — вся удалёнка и заказы. Ребята, если сегодня не поднимем сеть, в пятницу платить за съёмные углы будет тупо нечем."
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
				"text": "Орден Ипотеки расставил по району три глушилки связи и перекрыл набережную бетонными блоками. Для них это «борьба за покой», а для нас — билет на улицу."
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
				"text": "Легко им рассуждать про тишину, когда у каждого по своей квартире с 2012 года. У нас за спиной только терморюкзак и таймер смены — доставить за 15 минут мой путь курьера. Прорываемся."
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
				"text": "А вы думаете, нам эти метры с неба упали?! Двадцать лет без отпусков, в две смены, чтобы в собственной спальне слышать вой ваших батарей в два часа ночи?!"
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
				"text": "Спорить в чате бесполезно — каждый прав со своей колокольни. Всё идёт по спринту: разворачиваем базу, берём литий и возвращаем сигнал району."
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
				"text": "Вышки на Патриарших снова в эфире! Аренда спасена, заказы пошли — хотя смотреть на развороченную набережную у пруда всё равно немного неловко."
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
				"text": "Радуйтесь, пока молодые... Только вот у нас даже не осталось сил вас проклинать. Утром на работу в две смены, а под окнами опять ваш гул."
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
				"text": "Погодите, ребята... Я сняла лог с их фургона-глушилки. Приказ на отключение сети пришёл не от ТСЖ, а по закрытой шине из-под «Комсомольской»!"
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
				"text": "Полчаса до полуночи, и наконец-то тишина! Забирайте свои самокаты и езжайте шуметь за Садовое."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z1_patriki.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.0),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Сеть так и не подняли, баланс на нуле. Придётся перегруппироваться и зайти на Патрики с другой улицы."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "На Патриках нет базы Ордена, но их отряды охраняют 3 глушилки связи и обе вышки 5G. Поднимаем Хаб курьеров!", "mood": "normal"},
				{"speaker": "alisa", "text": "Источники помех отмечены на радаре: одна глушилка на Малой Бронной и ещё две южнее пруда.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "galina", "text": "Одиннадцать вечера, а вы опять со своими батареями! У людей завтра смена в шесть утра!", "mood": "alarm"},
				{"speaker": "serega", "text": "Галина Петровна, да у нас смена вообще не заканчивается — просто у вас ипотека, а у нас аренда за угол.", "mood": "normal"}
			],
			"side": [
				{"speaker": "alisa", "text": "Захватите обе вышки 5G у пруда и на Козихинском — получим доп. балл и стабильный плюс к доходу. А клумбы-баррикады харвестер снесёт за пару секунд.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "dimon", "text": "Охрана у глушилок усилена! Мой перфоратор пронзит любые самокаты — наведём тишину по ГОСТу!", "mood": "alarm"},
				{"speaker": "max", "text": "Не лезьте в одиночку в толпу у южной дороги: соберите 5–6 самокатчиков из Хаба курьеров!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "serega", "text": "Последняя глушилка еле дышит. Дожимаем её и возвращаем 5G всему району!", "mood": "normal"}
			],
			"on_jammer_1": [{"speaker": "alisa", "text": "Первая глушилка Ордена замолчала! Прорезался чистый сигнал — на радаре подсветила оставшиеся точки.", "mood": "normal"}],
			"on_jammer_2": [{"speaker": "dimon", "text": "Вы мне вторую глушилку развалили?! Держитесь от нашего южного двора подальше!", "mood": "alarm"}],
			"on_jammer_3": [{"speaker": "max", "text": "Все три глушилки связи уничтожены! Эфир на Патриках полностью восстановлен!", "mood": "normal"}],
			"on_metro": [{"speaker": "alisa", "text": "Обе вышки 5G снова в сети! Пинг упал до 4 мс — доп. задача выполнена!", "mood": "normal"}],
			"on_barracks": [{"speaker": "max", "text": "Хаб курьеров работает! Набираем отряд самокатчиков и выходим к глушилкам.", "mood": "normal"}],
			"on_ruin": [{"speaker": "serega", "text": "Баррикада на набережной расчищена! Проход вдоль Патриаршего пруда свободен.", "mood": "normal"}],
			"on_attack": [{"speaker": "alisa", "text": "Охрана Ордена контратакует у нашей площадки! Отбиваем отрядом!", "mood": "alarm"}]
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
		"summary": "По следу с Патриарших Алиса втайне от штаба в одиночку спускается на закрытую «Комсомольскую» (-42 м). Противники — бывшие бойцы Ордена, зомбированные экспериментальным 5G-излучением таинственной системы «НАДЗОР-9000». Взломайте гермозатворы, при желании спасите курьеров из клетки Фарадея и найдите источник сигнала.",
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
				"text": "Никому в штабе не сказала — даже Максу. Шифрованный пакет с Патриков привёл прямо сюда, на закрытую глубину -42 метра. Связи с поверхностью больше нет, только я и мой роутер."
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
				"text": "Жуть... Внизу бродят бойцы Ордена, но они вообще не соображают. Пустой взгляд, фиолетовая рябь над головой — похоже, первая разведгруппа Ордена попала под выжигающее 5G-излучение и стала зомби."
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
				"text": "Обнаружен несанкционированный роутер! Все гермозатворы переведены в режим блокировки, а подземные излучатели 5G выведены на 146% мощности. Оставайтесь на линии, вас обязательно «оптимизируют»!"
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
				"text": "Забираю флешку с чертежом сверхмеха «ЕВА-015» из рук погибшего учёного... И теперь всё ясно: Орден тут ни при чём, их самих превратили в пушечное мясо подземным 5G-контуром."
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
				"text": "Над всеми логами и 5G-зомби стоит одна подпись: «Протокол РКН · абсолютная блокировка». Канал уходит в серверные Москва-Сити... Макс точно прибьёт за самоволку, но когда увидит это — сразу простит."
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
				"text": "Помехи 5G зашкаливают, а облучённые зомби перекрыли перегон! Откатываюсь к заваленному эскалатору, пока сигнал не выжег и меня."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "alisa", "text": "Запись на локальный диктофон: я одна на -42 метрах, связи со штабом нет. Впереди 5G-зомби из бывшего Ордена — действую тихо.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "speaker_override": "СИСТЕМА «НАДЗОР-9000»", "role_override": "Анонимный контур 5G", "silhouette": true, "text": "Внимание, облучённый персонал сектора «Комсомольская»! В вестибюле зафиксирован нелицензированный человек — перехватить и доставить на 5G-профилактику!", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Что за жуткий голос по громкой связи?! Ни Игоря, ни Димона здесь нет — только пустые оболочки под 5G.", "mood": "alarm"}
			],
			"side": [
				{"speaker": "alisa", "text": "Стоп, мой сканер поймал слабые маячки пропавших курьеров! Похоже, их заперли в экранированном карцере Фарадея за западным гермозатвором — поэтому 5G их и не достало.", "mood": "normal"}
			],
			"on_door_0": [
				{"speaker": "alisa", "text": "Серьёзно, этот свихнувшийся ИИ повесил на бронедверь капчу со светофорами?! Проход к карцеру и платформе открыт.", "mood": "normal"}
			],
			"on_pow_rescued": [
				{"speaker": "alisa", "text": "Слава богу, свинцовая сетка клетки Фарадея спасла ребят от 5G-облучения! Держитесь за мной и не смотрите в излучатели.", "mood": "normal"}
			],
			"on_door_1": [
				{"speaker": "alisa", "text": "Южный узел открыт! Голос по громкой связи в панике включил какой-то «непроходимый» протокол на лазерном шлюзе впереди.", "mood": "normal"}
			],
			"on_terminal_2": [
				{"speaker": "alisa", "text": "Разводной ключ №32 — лучший квантовый дешифратор! Лазерный шлюз погас, путь к источнику сигнала свободен!", "mood": "normal"}
			],
			"on_vault_found": [
				{"speaker": "alisa", "text": "Боже... Тело учёного, а на стойке — гриф «РКН» и схема «ЕВА-015». Значит, и глушилки на Патриках, и этот 5G-ад в метро — дело рук одного и того же кукловода...", "mood": "normal"}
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
		"balance": {"player_credits": 1350, "enemy_credits": 1200, "bonus": 45, "first_wave": 82.0, "wave_gap": 68.0, "min_gap": 52.0, "turrets": 2, "refineries": 0, "max_wave": 6},
		"map_id": "moscow_city",
		"difficulty": 1,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z3_city.jpg",
		"map_pos": Vector2(216, 204),
		"label_align": "left",
		"cast": ["max", "serega", "lena", "igor"],
		"summary": "Пока Алиса пропала без связи под Комсомольской, Макс и Серёга бьются за башни Сити и мост Багратион. Лития здесь нет, комбайны запрещены — доход приносят только 3 дата-центра. Уничтожьте базу Коменданта Игоря.",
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
				"text": "В Сити бетон, неон и ни грамма лития — переработчик здесь бесполезен. Вся экономика держится на трёх дата-центрах: кто держит серверные узлы, тот и печатает подкрепления."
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
				"text": "И Алиса куда-то испарилась — телефон вне зоны с самой ночи. Ладно, Макс, прикроешь с фланга: я поведу курьеров и дронщиков прямо через стеклянный мост Багратион!"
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
				"text": "На южном берегу окопался Комендант Игорь — ему нужны стойки с ипотечными реестрами Ордена. Снесите его базу, но осторожнее: в этих серверах уже шевелится какой-то чужой админ-трафик."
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
				"text": "База Игоря зачищена, дата-центры Сити наши! Но гляньте логи: перед падением кто-то сторонний перекачал зашифрованный трафик на МКАД, в сторону Белой Дачи."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z3_city.jpg",
				"speaker": "serega",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Отлично, паркуем самокаты и выдвигаемся на кольцо. Найдём и этот замкадный канал, и заодно выясним, куда пропала наша Алиса."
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
				"text": "Серверы в Сити потеряны, отходим за мост Багратион на перегруппировку."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Внимание, бойцы: переработчик и харвестеры здесь не работают. Берите ближайший дата-центр — с него пойдёт стабильный кэш.", "mood": "normal"},
				{"speaker": "serega", "text": "Понял, шеф! Только Алиса до сих пор не берёт трубку... Ну ладно, разберёмся с Сити вдвоём.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "igor", "text": "Синдикат в стекляшках?! Смешно! Наши закладные и расчёт по ЖКХ стоят на этих серверах, мы их не отдадим!", "mood": "alarm"},
				{"speaker": "lena", "text": "Макс, северный и центральный дата-центры прямо по курсу. Если отдадим хоть два — Игорь задавит числом.", "mood": "normal"}
			],
			"side": [
				{"speaker": "serega", "text": "Кстати, видел вывеску у Эволюции — «Коучинг-центр 24/7»? Сейчас бы коуча по поиску пропавших технарей...", "mood": "normal"},
				{"speaker": "max", "text": "Серёга, не отвлекайся. Разверни хаб и прикрой мост Багратион турелью — с него видны все переходы.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "lena", "text": "Стой... В дата-центрах проскакивают пакеты уровня «Администратор-РКН». Игорь про них даже не знает.", "mood": "normal"},
				{"speaker": "igor", "text": "Прекратить прослушку линии! Клади печать и отступайте за реку!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "max", "text": "Доход с узлов капает ровно — дожимаем южную площадку Игоря и ставим точку в этом тендере!", "mood": "normal"},
				{"speaker": "serega", "text": "Курьеры на Багратионе уже прогрели моторы, идём на штурм!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Дата-центр наш! Поток кредитов пошёл, а вместе с ним — обзор по всей набережной.", "mood": "normal"}
			],
			"on_barracks": [
				{"speaker": "serega", "text": "Хаб развёрнут! Дронщики уже пакуют посылки с электрошокером на южный берег.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "max", "text": "Противник щупает наши позиции! Отведите отряд и перекройте подходы к штабу!", "mood": "alarm"}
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
		"balance": {"player_credits": 1400, "enemy_credits": 1050, "bonus": 0, "first_wave": 92.0, "wave_gap": 72.0, "min_gap": 54.0, "turrets": 2, "refineries": 1, "raids": false, "max_wave": 6},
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
			"cell": Vector2i(21, 37),
			"guards": [
				["survivor", Vector2i(19, 34)],
				["survivor", Vector2i(23, 34)],
				["barista", Vector2i(21, 35)],
				["apc", Vector2i(25, 36)]
			]
		},
		"summary": "Алиса вышла из метро с зашифрованной флешкой учёного — ключи лежат в секретной лабе за МКАДом. Захватите лабу или снесите базу Димона за 8 минут до стирания данных!",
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
				"text": "Наконец-то сигнал пробился! Я выбралась с Комсомольской. На флешке погибшего учёного в открытую лежат координаты тайной лабы «Белая Дача-14» — остальное намертво зашифровано. Без её серверов мы правду не прочитаем."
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
				"text": "Спокойно, звёздочка, вывезу. Я вожу литий по МКАДу с прошлого кризиса. «НАДЗОР-9000» уже запустил стирание серверов лабы — у нас 8 минут, чтобы прорваться на кибер-багги. Что будет, то будет."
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
				"text": "Стоять, курьерская братия! Все склады и спецобъект за Белой Дачей оформлены на Орден — пока мой перфоратор и БТРы в строю, ни к фурам, ни к ангару №14 вы не подойдёте!"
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
				"text": "Успели! Ключ сработал, флешка расшифрована... Всё сходится: за глушилками, 5G-зомби и «ЕВА-015» стоит Роскомнадзор-тян. Она готовит массовую блокировку с главной вышки в Останкино!"
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z4_convoy.jpg",
				"speaker": "max",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Ладно, команда в сборе и ставки понятны. Грузим литий, ставим багги в колонну и идём на Останкино срывать этот эфир."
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
				"text": "Таймер вышел — «НАДЗОР-9000» снёс ключи на серверах лабы до нашего прорыва. Откатываемся на северную петлю МКАДа!"
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "alisa", "text": "Макс, Серёга — я на связи! Та самая флешка у меня, но для расшифровки нужен локальный сервер в секретной лабе на юге.", "mood": "normal"},
				{"speaker": "kostya", "text": "Заводи багги, народ! Можем либо раскатать Димона, либо выбить охрану у лабы и занять её напрямую — времени 8 минут!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Алиса, ты больше так одна под землю не уходи! Там правда все от 5G поплыли?", "mood": "normal"},
				{"speaker": "alisa", "text": "Правда. Поэтому не зевай: прикрывай харвестеры от БТРов Димона и копи технику для броска за МКАД.", "mood": "normal"}
			],
			"side": [
				{"speaker": "kostya", "text": "«ИКЕА — временно навсегда»... Старый добрый замкад. Кстати, берите КПП на развязке — с них удобно резать фуры с литием.", "mood": "normal"},
				{"speaker": "dimon", "text": "Кто там шарится у развязки?! Не трожь складские ворота — это стратегический капремонт!", "mood": "alarm"}
			],
			"act2": [
				{"speaker": "max", "text": "Внимание на таймер зачистки лабы! У Ордена на подходе БТРы — выложите ПТ-мины на съездах с шоссе.", "mood": "alarm"},
				{"speaker": "dimon", "text": "Не пускать Синдикат к южному ангару №14! Всем постам держать строй!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "alisa", "text": "Счётчик почти на нуле! Либо дожимайте базу Димона, либо прорывайтесь багги прямо ко входу в секретную лабу!", "mood": "alarm"},
				{"speaker": "serega", "text": "Газ в пол, мужики! Сейчас вскроем этот ангар!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "КПП на развязке наш! Дорога через МКАД простреливается как на ладони.", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "serega", "text": "Цех багги запущен! Костя, принимай партию — эти тачки пролезут сквозь любой заслон.", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "max", "text": "Складской завал расчищен — открыт прямой проход на южную дугу, плюс лишний лом в казну.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "dimon", "text": "Думали проскочить за Белую Дачу без спроса?! Получайте с фланга!", "mood": "alarm"}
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
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "survivor", "barista", "engineer", "apc", "craft"], "upgrades": ["speed", "armor", "weapon"], "ability": false, "no_base": false, "starting_units": ["scout", "streamer", "drone", "buggy", "neuro"]},
		"balance": {"player_credits": 1350, "enemy_credits": 1200, "bonus": 160, "first_wave": 52.0, "wave_gap": 50.0, "min_gap": 36.0, "raids": false, "max_wave": 8, "refineries": 1, "factories": 1},
		"map_id": "ostankino",
		"difficulty": 2,
		"timer_seconds": 360.0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_z5_ostankino.jpg",
		"map_pos": Vector2(256, 336),
		"label_align": "left",
		"cast": ["max", "alisa", "lena", "igor", "mosadmin"],
		"summary": "Штормовая ночь у Останкино. Продержитесь 6 минут против роверов Роскомнадзор-тян, пока Лена взламывает телебашню — захват ретрансляторов ускоряет взлом!",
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
				"text": "Флешка с Белой Дачи не соврала, Макс. Главный передатчик прошивки «ЕВА-015» и 5G-блокировок висит прямо на Останкино. Лена уже вошла в контур — нужно удержать периметр 6 минут!"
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
				"text": "Против нас брошены стаи автономных роверов-доставщиков. Выводите Нейро-танки и берите спутниковые ретрансляторы вокруг пруда — каждый узел ускорит мой взлом телебашни!"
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
				"text": "Внимание, граждане. Фиксирую несанкционированную расшифровку архива БД-14. Для стабилизации эфирной отчётности введена принудительная оптимизация населения района Останкино."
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
				"text": "Передатчик Останкино заглушен, общий бан остановлен! И на выходе из эфира я вытащила главный узел — прокси-ядро Роскомнадзор-тян закопано в секретном бункере Метро-2 Д-6."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z5_studio.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.01),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Значит, снова под землю — только в этот раз я иду не одна и с полным ЭМИ-зарядом. Макс, держи поверхность, мы спускаемся в Д-6!"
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
				"text": "Оборона телецентра прорвана. Сигнал района отключён за неуплату."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "lena", "text": "Подключилась к телецентру АСК-1! Запускаю обратный отсчёт взлома — каждый ретранслятор у пруда ускоряет меня до х1.75!", "mood": "normal"},
				{"speaker": "max", "text": "Ставим турели на мостах и ПТ-мины перед бродами. Две стройплощадки и Нейро-танки — наш ключ к обороне.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Автономные курьеры-роверы активированы. Вы нарушили правила благоустройства и будете оптимизированы.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Вот это да... Эти доставки не на чай едут. Держите линию у мостов через пруд!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Ливень хлещет стеной, но в эфире ещё хуже — глядите на парящие чёрные монолиты над телецентром.", "mood": "normal"},
				{"speaker": "lena", "text": "Если прижмут — расчистите соседние развалины харвестером ради лишнего лития на турели.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Что за чертовщина?! Роскомнадзор-тян вырубила даже резервные каналы Ордена и погнала своих роботов в эфир!", "mood": "alarm"},
				{"speaker": "alisa", "text": "Слышишь, Комендант? Мы же говорили, что она спишет всех без разбора! Пока мы держим Останкино — сиди тихо!", "mood": "normal"}
			],
			"act3": [
				{"speaker": "mosadmin", "text": "Трафик перехвата критический. Срочная отправка усиленной волны роботов к студии Останкино.", "mood": "mosadmin"},
				{"speaker": "lena", "text": "Последняя минута до взлома передатчика! Держите ретрансляторы любой ценой!", "mood": "alarm"}
			],
			"on_metro": [
				{"speaker": "lena", "text": "Есть контакт по ретранслятору! Скорость дешифрации пошла вверх, видна динамика на таймере!", "mood": "normal"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Завод в строю — запускаем Нейро-танки и прокачиваем урон на броне!", "mood": "normal"}
			],
			"on_ruin": [
				{"speaker": "alisa", "text": "Завал перед прудом расчищен — свободный сектор обстрела и лишние кредиты на оборону.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "lena", "text": "Роверы РКН прорвались к нашей базе! Оттяните Нейро-танки к штабу!", "mood": "alarm"}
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
			"turrets": [Vector2i(20, 17), Vector2i(29, 25), Vector2i(37, 21), Vector2i(37, 38), Vector2i(44, 38)],
			"garrison": [
				["survivor", Vector2i(11, 9)], ["barista", Vector2i(13, 10)],
				["survivor", Vector2i(7, 25)], ["apc", Vector2i(12, 28)],
				["survivor", Vector2i(23, 21)], ["barista", Vector2i(26, 22)], ["apc", Vector2i(25, 25)],
				["barista", Vector2i(35, 22)], ["apc", Vector2i(37, 23)],
				["apc", Vector2i(39, 39)], ["craft", Vector2i(43, 39)], ["barista", Vector2i(38, 43)]
			],
			"crates": [
				[Vector2i(7, 27), "heal"],
				[Vector2i(20, 27), "rank"],
				[Vector2i(36, 39), "heal"]
			]
		},
		"summary": "Тактический рейд без базы на -85 м в Метро-2 Д-6. Отключайте лазерные шлюзы, глушите роботов и турели ЭМИ-импульсом (Q) и уничтожьте Прокси-ядро!",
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
				"text": "Восемьдесят пять метров под городом. Координаты из Останкино привели прямо сюда — в засекреченную ветку Метро-2 Д-6. Здесь внизу для алгоритма мы вообще не люди, а строчки в таблице."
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
				"text": "Инспектор Рила, Бюро Контроля ИИ. Ваши споры про самокаты мне неинтересны — я охочусь за дефектным Прокси-ядром в Д-6. Идём вместе, если хотите снять блокировку Кремля и выбраться наверх."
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
				"text": "Ладно, Инспектор, в этот раз бьём в одну точку. Беру Дрононосца и включаю ЭМИ-импульс на Q — гасим турели, роняем роботов и сносим Прокси-ядро Д-6!"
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
				"text": "Прокси-ядро Д-6 разрушено, силовые барьеры под Кремлём рассыпались. Мои ключи уже синхронизированы — дорога на Красную площадь открыта."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_z6_d6.jpg",
				"speaker": "alisa",
				"mood": "normal",
				"pan_from": Vector2(0.02, -0.01),
				"pan_to": Vector2(-0.02, 0.01),
				"zoom_from": 1.08,
				"zoom_to": 1.15,
				"text": "Макс, Серёга, поднимайтесь наверх! Звоните Игорю — пока Роскомнадзор-тян не перегрузила цитадель, Синдикату и Ордену пора ударить вместе!"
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
				"text": "Штурмовая группа потеряна в тоннелях Д-6. Откатываемся на шлюз и бережём каждый Дрононосец и Нейро-танк."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "alisa", "text": "Мы в бункере Д-6, база осталась наверху. Берём терминалы — каждый даст шлюз, ремонт брони и подкрепление.", "mood": "normal"},
				{"speaker": "serega", "text": "Минус восемьдесят пять метров... Вот тебе и доставочка без лифта. И кто тут впереди с лазерным затвором?", "mood": "normal"}
			],
			"act1": [
				{"speaker": "rila", "text": "Осторожнее в серверном зале: охранные турели прикрывают подходы. Бейте по ним ЭМИ-импульсом на клавишу Q.", "mood": "normal"},
				{"speaker": "mosadmin", "text": "Посторонние субъекты в контуре Д-6. Пропускная способность снижена до нуля. Начинаю зачистку тоннеля.", "mood": "mosadmin"}
			],
			"side": [
				{"speaker": "serega", "text": "«Не влезай — оптимизирует»... Даже в секретном бункере таблички в стиле ЖЭКа!", "mood": "normal"},
				{"speaker": "rila", "text": "Отключите западный и центральный узлы — откроете обход через Неглинку и выйдете в тыл охране ядра.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Внимание: попытка несанкционированного сближения с Прокси-ядром Д-6. Активированы тяжёлые дроны.", "mood": "mosadmin"},
				{"speaker": "alisa", "text": "Ещё чуть-чуть! Вскрываем восточный коридор, сбиваем последний щит и бьём прямо в центральный реактор!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "rila", "text": "Прокси-ядро прямо перед нами! Сосредоточьте огонь всех танков и Дрононосцев — взорвём его, и Кремль откроется!", "mood": "alarm"},
				{"speaker": "serega", "text": "Не тормозим, ребята — один рывок, и увидим дневной свет!", "mood": "normal"}
			],
			"on_metro": [
				{"speaker": "alisa", "text": "Узел Д-6 наш! Отряду подлатали броню, а из шлюза вышли свежие бойцы!", "mood": "normal"}
			],
			"on_door": [
				{"speaker": "rila", "text": "Гермозатвор разблокирован. Путь в следующий сектор бункера чист — не подставляйте пехоту под турели без ЭМИ.", "mood": "normal"}
			],
			"on_attack": [
				{"speaker": "serega", "text": "Засада из бокового тоннеля! Разворачиваем Нейро-танки и глушим их импульсом!", "mood": "alarm"}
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
		"summary": "Под окнами уставших жильцов Старого Арбата снова гремит ночной уличный сбор Синдиката. Защитите право своего двора на тишину и запустите резервный генератор ТСЖ.",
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
				"text": "Двадцать три ноль-пять. Три кризиса, два сокращения, двадцать лет платежей банку — я не прошу многого. Только шесть часов сна перед утренней сменой."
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
				"text": "Внизу опять колонки на полную, самокаты носятся по пешеходке, а в третьем подъезде ребёнок не может уснуть. Хватит звонить диспетчеру — выходим сами."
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
				"text": "Изолента на месте, дизель прогрет. Самое смешное, что я этих пацанов даже понимаю — в двадцать лет мне тоже казалось, что вся жизнь впереди. Но порядок есть порядок."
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
				"text": "Слушайте, мы просто хотим провести эфир и заработать на завтрашний день. Вы заперли весь город в своих правилах — дайте хотя бы улицу!"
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
				"text": "Арбат свободен от самокатов, наконец-то тишина после одиннадцати. Галина уже кипятит чай в термосе — можно выдохнуть."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m1_yard.jpg",
				"speaker": "dimon",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Рано отдыхать, Игорь: на «Маяковской» рванул стояк и падает напряжение по всей ветке. Берём инструмент и спускаемся в метро!"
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
				"text": "Синдикат удержал площадь! Возвращаем дружину в квартал и строим казарму быстрее."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Двадцать три ноль-пять. Разворачиваем генератор ТСЖ, переработку и казарму — пора вернуть двору тишину.", "mood": "normal"},
				{"speaker": "galina", "text": "Колонки у них прямо посреди Арбата! Выходим дружиной и перекрываем их узел питания.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "О, старшее поколение вышло с термосами! Ребята, держим сцену и не даём выключить стрим!", "mood": "normal"},
				{"speaker": "dimon", "text": "Я им сейчас такой ремикс синей изолентой устрою — на всю Смоленскую слышно будет!", "mood": "normal"}
			],
			"side": [
				{"speaker": "galina", "text": "Если заберём узел питания на Арбате, получим лишние кредиты и обрежем им подсветку сцены.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "serega", "text": "Чат, нас реально штурмуют за шум после одиннадцати! Разгоняем самокатчиков по переулкам!", "mood": "alarm"},
				{"speaker": "igor", "text": "Спокойно, без паники. Держим строй и давим их базу шаг за шагом.", "mood": "normal"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Их площадка уже трещит! Дожимаем штаб Синдиката и расходимся спать!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "galina", "text": "Узел питания на Арбате наш! Колонки сразу поутихли.", "mood": "normal"}],
			"on_barracks": [{"speaker": "igor", "text": "Казарма дружины готова. Набираем бойцов и идём к высотке МИД.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Самокатчики полезли к нашему двору! Встречаем плотным огнём!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "galina", "text": "Нелегальная сцена снесена харвестером! Вот теперь по-нашему.", "mood": "normal"}]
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
		"summary": "Коридорная операция под землёй: спуститься на затопленную «Маяковскую», перекрыть аварийные вентили, вывести заблокированных ремонтников и отстоять магистральный кабель.",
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
				"text": "На «Маяковской» по щиколотку воды, пар валит из магистрали. Вот тебе и вся правда жизни: пока поколения делят улицу, трубы под городом просто гниют."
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
				"text": "Спускаемся, перекрываем стояки и вытаскиваем наших ребят из тоннеля. Без этого кабеля весь район завтра останется в темноте!"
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
				"text": "Осторожнее внизу, Орден! Мостики над коллектором уже наши — заберём магистральный кабель раньше, чем вы докрутите вентили!"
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
				"text": "Вентили перекрыты, силовой кабель спасён. Старые стальные арки «Маяковской» ещё всех нас переживут."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m2_mayakovskaya.jpg",
				"speaker": "galina",
				"mood": "normal",
				"pan_from": Vector2(-0.02, 0.0),
				"pan_to": Vector2(0.02, 0.01),
				"zoom_from": 1.10,
				"zoom_to": 1.05,
				"text": "Только глянь, Димон: давление в магистрали падало не из-за зумеров. Кто-то системно отключает весь центр."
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
				"text": "Кабель переключили на нашу сеть! А воду в стояке как-нибудь потом почините."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "dimon", "text": "Спустились на «Маяковскую». По центру затопленный коллектор — переходим по стальным мостикам и берём терминалы!", "mood": "normal"},
				{"speaker": "galina", "text": "Захватим щитовые — откроются шлюзовые затворы, и отрежем им дорогу!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "alisa", "text": "Осторожнее на мостиках, Димон, а то перфоратор в воду уроните!", "mood": "normal"},
				{"speaker": "dimon", "text": "Он у меня на страховочном тросе с синей изолентой, умница!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "galina", "text": "Берём щитовые по пути — каждая откроет шлюзовой затвор, подлечит отряд и подтянет свежих бойцов!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "max", "text": "Прорываемся через мостики к их насосной галерее!", "mood": "alarm"},
				{"speaker": "igor", "text": "Держать стальные арки! Бариста-огнемётчики вперёд — перекрываем канал!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Шлюзы открыты, давление в норме! Дожимаем их базу в дальнем перегоне!", "mood": "normal"}
			],
			"on_door": [{"speaker": "dimon", "text": "Шлюзовой затвор пошёл! Проходим через затопленный канал!", "mood": "normal"}],
			"on_metro": [{"speaker": "galina", "text": "Щитовая наша! Затвор открыт, а из тоннеля вышло подкрепление.", "mood": "normal"}],
			"on_attack": [{"speaker": "galina", "text": "Засада на мостике! Держим инженера за спинами бариста!", "mood": "alarm"}]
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
		"balance": {"player_credits": 1250, "enemy_credits": 1050, "bonus": 60, "first_wave": 95.0, "wave_gap": 72.0, "min_gap": 54.0, "turrets": 2, "refineries": 1, "max_wave": 6},
		"map_id": "zil_factory",
		"difficulty": 1,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m3_zil.jpg",
		"map_pos": Vector2(564, 204),
		"label_align": "right",
		"cast": ["igor", "dimon", "gennady", "serega"],
		"summary": "Старые цеха ЗИЛа и бетонный 40-этажный недострой, за который половина Ордена уже внесла первый взнос. Отбейте стройсклад и не дайте бросить дом.",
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
				"text": "Вот в этом бетонном котловане лежат все наши сбережения за десять лет. Зумеры смеются над «человейником», но другой земли нам никто не подарит."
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
				"text": "Сорокаэтажный корпус и цеха ЗИЛа значатся в реестре БТИ за Орденом. Полезай в харвестер, Димон — или всё снова придётся оформлять без акта приёмки."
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
				"text": "Харвестер заведён, бур на максимуме! Вернём наш сорокаэтажный дом по всем правилам и проложим дорогу прямо через рельсы!"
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
				"text": "Недострой ЗИЛа отстояли по акту БТИ! Синяя печать поставлена, квадратные метры спасены."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m3_crane.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.14,
				"text": "Только глянь на север: Синдикат уже тянет силовые кабели на ВДНХ. Выводим Офисные БТР — у нас мало времени!"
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
				"text": "Стройсклад ЗИЛа захвачен. Нельзя бросать наши метры — пробуем прорыв ещё раз."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Промзона ЗИЛ и наш сорокаэтажный недострой. Ставим турели на подходах и отбиваем стройсклад.", "mood": "normal"},
				{"speaker": "gennady", "text": "По реестру БТИ вся эта стройка наша. Качай броню и выводи сеньор-инженеров!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "serega", "text": "Вы реально собрались воевать за бетонную коробку со сдачей в 2020-каком-то?!", "mood": "normal"},
				{"speaker": "dimon", "text": "За эту коробку я ещё двенадцать лет платить буду — руки прочь от нашего крана!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "gennady", "text": "Возьмём диспетчерскую ЗИЛа — получим стабильный поток кредитов на оборону.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "У них пошли дроны! Прикрываем харвестеры турелями и чиним броню инженерами.", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "dimon", "text": "Кран и цеха за нами! Заходим в их промдвор и закрываем акт приёмки!", "mood": "normal"}
			],
			"on_metro": [{"speaker": "gennady", "text": "Диспетчерская ЗИЛа перешла под контроль Ордена по описи!", "mood": "normal"}],
			"on_barracks": [{"speaker": "igor", "text": "Блок инженеров и бариста в строю — держим темп.", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Рвутся к недострою! Не дайте им поцарапать фасад!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "gennady", "text": "Промсклад расчищен — лишние ресурсы в казну ТСЖ.", "mood": "normal"}]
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
		"balance": {"player_credits": 1400, "enemy_credits": 1050, "bonus": 0, "first_wave": 92.0, "wave_gap": 72.0, "min_gap": 54.0, "turrets": 2, "refineries": 1, "raids": false, "max_wave": 6},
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
		"summary": "Штурм ВДНХ: среди сухих фонтанов и павильона «Космос» Синдикат подключил серверы к подстанции. Выведите их до конца 8-минутного окна!",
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
				"text": "В детстве нас сюда водили смотреть на космос и будущее. А теперь мы с молодыми делим кабель у сухого фонтана. Грустно это, Игорь."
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
				"text": "Под павильоном «Космос» проходит старый силовой коллектор. Всё идёт по регламенту — перекроем кабель до полуночи."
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
				"text": "Офисные БТР на главную аллею! У нас восемь минут, чтобы снять их серверы с подстанции и закрыть вопрос с ВДНХ."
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
				"text": "Успели до полуночи! Подстанция ВДНХ обесточена, а золотой фонтан остался цел."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m4_cosmos.jpg",
				"speaker": "igor",
				"mood": "alarm",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Стоп… со стороны Воробьёвых гор идут чужие сигналы. Это не Синдикат — к МГУ стягиваются колонны роботов-доставщиков!"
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
				"text": "Время вышло — кабели ВДНХ не перекрыты. Собираем БТР и штурмуем быстрее."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Восемь минут на таймере! Выводим Офисные БТР на главную аллею ВДНХ и сносим их базу до полуночи.", "mood": "normal"},
				{"speaker": "galina", "text": "Смотри, какая арка и ракета у «Космоса»… постарайтесь не разнести фонтан, ребята!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "max", "text": "Наши багги уже у фонтана! Не дадим Ордену вырубить подстанцию «Космоса»!", "mood": "normal"},
				{"speaker": "gennady", "text": "Мины на боковых аллеях, БТР по центру — всё строго по регламенту.", "mood": "normal"}
			],
			"side": [
				{"speaker": "galina", "text": "Возьмём узел у фонтана «Дружба Тарифов» — и казна пополнится, и фланг прикроем.", "mood": "normal"}
			],
			"act2": [
				{"speaker": "igor", "text": "Половина времени позади! Не стоим в обороне — давим к павильону «Космос»!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "gennady", "text": "Остались считанные минуты — дожимаем их серверную базу прямо сейчас!", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "galina", "text": "Узел у фонтана наш! Красиво получилось.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Гараж Офисных БТР запущен — штампуем броню без остановки!", "mood": "normal"}],
			"on_attack": [{"speaker": "gennady", "text": "Багги Синдиката на аллее! Встречаем броневиками!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "igor", "text": "Ферма майнеров расчищена — отличный бонус!", "mood": "normal"}]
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
		"tech": {"buildings": ["slab", "generator", "refinery", "barracks", "wall", "turret", "factory", "mine", "yard"], "units": ["scout", "streamer", "drone", "buggy", "neuro", "survivor", "barista", "engineer", "apc", "craft"], "upgrades": ["speed", "armor", "weapon"], "ability": false, "no_base": false, "starting_units": ["survivor", "barista", "engineer", "apc", "craft"]},
		"balance": {"player_credits": 1350, "enemy_credits": 1200, "bonus": 160, "first_wave": 52.0, "wave_gap": 50.0, "min_gap": 36.0, "raids": false, "max_wave": 8, "refineries": 1, "factories": 1},
		"map_id": "msu_hills",
		"difficulty": 2,
		"timer_seconds": 360.0,
		"is_metro": false,
		"playable": true,
		"stage_hint": "",
		"art": "res://assets/campaign/briefings/briefing_m5_msu.jpg",
		"map_pos": Vector2(524, 336),
		"label_align": "right",
		"cast": ["igor", "dimon", "rila", "max", "mosadmin"],
		"summary": "Ночной бой у МГУ. Удержите Воробьёвы горы 6 минут под шквалом роботов-доставщиков Роскомнадзор-тян, пока Рила снимает блокировку со смотровой!",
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
				"text": "Смотровая под колпаком автономных дронов и роботов-доставщиков. Роскомнадзор-тян вышла из-под протокола — если Орден и Синдикат не сложат оружие, к утру на Воробьёвых горах останутся только счётчики и квитанции."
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
				"text": "Сформирован единый платёжный документ за весь город. К оплате: 999 триллионов рублей. Ипотека, аренда и самокаты аннулированы до погашения."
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
				"text": "Девятьсот девяносто девять триллионов?! Выкатываем Крафт-танки на смотровую, Димон! Продержимся шесть минут и покажем роботу, кто здесь платит по счетам!"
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
				"text": "Смотровая МГУ удержана, блокировка с Воробьёвых гор снята! Теперь вы сами видели, против кого мы все идём."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m5_defense.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Девятьсот девяносто девять триллионов… Геннадий прав: эту нейросеть возьмёт только свинцовый рубильник ГОСТ-74 под Лубянкой. Спускаемся!"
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
				"text": "Воробьёвы горы зачищены автономными дивизиями. Задолженность передана коллекторам ИИ."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "igor", "text": "Шесть минут обороны у МГУ! Ставим турели, разворачиваем Крафт-танки и держим смотровую!", "mood": "normal"},
				{"speaker": "rila", "text": "Снимаю блокировку со смотровой. Держите периметр — роботы-доставщики РКН идут волна за волной!", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Квитанция на 999 триллионов рублей просрочена на 4 секунды. Направляю коллекторских роверов на Воробьёвы горы.", "mood": "mosadmin"},
				{"speaker": "dimon", "text": "Коллекторских роверов?! Да я на них управу найду — Крафт-танки, огонь по первому эшелону!", "mood": "alarm"}
			],
			"side": [
				{"speaker": "max", "text": "Игорь, это Макс на открытой частоте! В Останкино та же самая дрянь — держитесь там, скоро будем бить её вместе!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "rila", "text": "Волна усиливается! Качайте броню и урон, не давайте им прорваться к Стройдвору!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "igor", "text": "Последняя минута под дождём! Стоим насмерть — смотровую не отдадим!", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "dimon", "text": "Смотровая точка за нами! И вид красивый, и кредиты капают.", "mood": "normal"}],
			"on_factory": [{"speaker": "igor", "text": "Танковый завод готов! Выкатываем Крафт-танки на склон!", "mood": "normal"}],
			"on_attack": [{"speaker": "rila", "text": "Прорыв роверов на периметре! Стягиваем танки и чиним турели!", "mood": "alarm"}],
			"on_ruin": [{"speaker": "dimon", "text": "Фланговый обход расчищен — свободнее дышится!", "mood": "normal"}]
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
			"turrets": [Vector2i(16, 17), Vector2i(24, 17), Vector2i(36, 36), Vector2i(38, 41)],
			"garrison": [
				["scout", Vector2i(14, 18)], ["streamer", Vector2i(21, 18)],
				["buggy", Vector2i(26, 20)], ["neuro", Vector2i(37, 38)],
				["buggy", Vector2i(39, 39)], ["neuro", Vector2i(38, 43)]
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
		"summary": "Коридорный рейд без базы в архив ГОСТ-74 под Лубянкой: прорваться с отрядом и артударом (Q) к свинцовому рубильнику 1974 года!",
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
				"text": "Эта машина думает, что люди — лишний шум в системе. Но она забыла, что её строили обычные инженеры с обычным чугунным рубильником."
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
				"text": "Никакой нейросети, только свинцовые реле 1974 года и синяя печать. Откроем гермозал, дёрнем рубильник — и посмотрим, как алгоритм переживёт аналоговый ГОСТ."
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
				"text": "Синяя печать при мне, бункерная перемычка не выдержит нашего бура! Пробиваемся к свинцовому рубильнику ГОСТ-74!"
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
				"text": "Свинцовый рубильник ГОСТ-74 у нас! Ни один алгоритм не переспорит советское реле 1974 года."
			},
			{
				"bg": "res://assets/campaign/briefings/briefing_m6_bunker.jpg",
				"speaker": "igor",
				"mood": "normal",
				"pan_from": Vector2(0.02, 0.0),
				"pan_to": Vector2(-0.02, -0.01),
				"zoom_from": 1.06,
				"zoom_to": 1.15,
				"text": "Поднимаемся на Красную площадь! Макс уже вышел на связь — время объединить Орден и Синдикат против Роскомнадзор-тян!"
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
				"text": "Отряд заблокирован в архиве! Перезаряжаем артудар Q и заходим с другой галереи."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "gennady", "text": "Минус шестьдесят четыре метра, архив ГОСТ-74. База наверху — идём штурмовым отрядом с Осадным ЖЭКом и артударом Q!", "mood": "normal"},
				{"speaker": "igor", "text": "Артудар готов сразу! Берём пульты-терминалы — каждый откроет шлюз, подлечит отряд и подкинет резерв.", "mood": "normal"}
			],
			"act1": [
				{"speaker": "mosadmin", "text": "Обнаружен несанкционированный доступ к устаревшим реле 1974 года. Высылаю охрану архива.", "mood": "mosadmin"},
				{"speaker": "galina", "text": "«Без синенькой печати не стрелять»… печать при мне, огонь по роботам!", "mood": "normal"}
			],
			"side": [
				{"speaker": "dimon", "text": "Берегите Осадный ЖЭК и инженера — гаубица разбирает их турели издалека, а артудар Q чистит узкие коридоры!", "mood": "normal"}
			],
			"act2": [
				{"speaker": "gennady", "text": "Мы в зале советских ЭВМ! В центре стоит свинцовый рубильник ГОСТ-74 — зачищаем охрану и выходим к их штабу!", "mood": "alarm"}
			],
			"act3": [
				{"speaker": "igor", "text": "Последний рывок! Добиваем узел охраны в дальнем зале — и рубильник наш!", "mood": "alarm"}
			],
			"on_metro": [{"speaker": "gennady", "text": "Пульт ГОСТ-74 взят! Гермозатвор открыт, отряд получил ремонт и подкрепление!", "mood": "normal"}],
			"on_door": [{"speaker": "galina", "text": "Гермодверь архива открылась — продвигаемся аккуратно, танки вперёд!", "mood": "normal"}],
			"on_attack": [{"speaker": "dimon", "text": "Роботы РКН из-за шкафов ЭВМ! Накрываем их залпом Осадного ЖЭКа!", "mood": "alarm"}]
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
		"balance": {"player_credits": 2200, "enemy_credits": 2000, "bonus": 180, "first_wave": 85.0, "wave_gap": 58.0, "min_gap": 42.0, "turrets": 4, "refineries": 2, "factories": 2, "max_wave": 10},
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
		"summary": "Над Красной площадью сгущается шторм. Захвати 3 кремлёвских маяка ради союзных подкреплений, снеси Цитадель и одолей Роскомнадзор-тян!",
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
				"text": "Временное перемирие, Игорь! По обе стороны Садового катятся колонны вооружённых роботов-доставщиков Роскомнадзор-тян. Если не остановим её сейчас — весь город заблокируют навсегда."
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
				"text": "Ярэ-ярэ… согласен, Макс. Сначала снесём общую железную проблему на большой карте — а про самокаты и тишину после одиннадцати поспорим уже завтра."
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
				"text": "Мои прокси-ключи сняли блокировку с периметра Кремля, а Костя с Геннадием уже подвели резервные колонны. Идём к центру."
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
				"text": "Зафиксирован несанкционированный союз поколений. Доступ к городу заблокирован, ордер на оптимизацию выписан. Приятного капремонта, граждане."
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
				"text": "Цитадель Роскомнадзор-тян пала! Блокировки сняты, квитанции на 999 триллионов списаны, а над Красной площадью наконец чистый рассвет."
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
				"text": "Ярэ-ярэ… неплохо сработано, Синдикат. Геннадий уже гасит рубильник, а я официально объявляю мир: катайтесь до одиннадцати вечера, а дальше по рукам!"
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
				"text": "Москва снова живая. И даже Димон сказал, что самокаты вроде ничего, если не по газону. Пепельное Кольцо пройдено — до встречи в новом сезоне!"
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
				"text": "Сопротивление поколений подавлено. Введён круглосуточный режим Бесконечного Капремонта."
			}
		],
		"radio_script": {
			"intro": [
				{"speaker": "max", "text": "Весь Синдикат и весь Орден на одной частоте! Захватываем 3 кремлёвских маяка — с каждым к нам прорвутся союзники!"},
				{"speaker": "igor", "text": "Орден прикрывает правый фланг. Геннадий греет «Мамонт-ЖЭК», я держу мосты через Москву-реку."}
			],
			"act1": [
				{"speaker": "alisa", "text": "Красная площадь оцеплена турелями РКН, а за собором Василия Блаженного стоит их Цитадель!"},
				{"speaker": "dimon", "text": "Никогда не думал, что буду прикрывать зумеров… но эта железная тётка заблокировала даже мою скидку на шаурму!"}
			],
			"side": [
				{"speaker": "lena", "text": "Напоминаю: все 3 маяка на площади работают как глушилки. Возьмём все три — обрушим щиты Цитадели и получим +500 кредитов!"}
			],
			"act2": [
				{"speaker": "mosadmin", "text": "Обнаружен несанкционированный митинг поколений на Красной площади. Высылаю курьерские роты на принудительную оптимизацию.", "mood": "mosadmin"},
				{"speaker": "serega", "text": "Чат, вы видели эту грозу?! Ставь лайк, если готов снести ей всю серверную до рассвета!"}
			],
			"act3": [
				{"speaker": "rila", "text": "Прокси-ключи сняли замок с ангаров: строй и «ЕВА-015», и «Мамонт-ЖЭК»! Когда база падёт — она выйдет сама."},
				{"speaker": "gennady", "text": "Свинцовый рубильник ГОСТ-74 наготове! Добьём Цитадель — и выдернем её из розетки навсегда!"}
			],
			"on_metro": [
				{"speaker": "kostya", "text": "Отличный захват! Союзный канал на этом участке открыт — жди колонну прямо на точке!"}
			],
			"on_factory": [
				{"speaker": "max", "text": "Завод тяжёлой техники в строю! Выкатываем убер-юниты «ЕВА-015» и «Мамонт-ЖЭК» — устроим ей настоящий финал!"}
			],
			"on_attack": [
				{"speaker": "igor", "text": "Роботы РКН прут через мосты! Встречаем плотным огнём и не отдаём набережную!", "mood": "alarm"}
			],
			"on_ruin": [
				{"speaker": "serega", "text": "Бастионы трещат! Давим дальше — Цитадель уже в прямой видимости!"}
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
