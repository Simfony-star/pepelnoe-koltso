extends RefCounted

# Deterministic Daily Ops ("Сводка дня") scenario generator keyed by UTC date (YYYY-MM-DD).
# Every player worldwide gets the same Moscow district, faction matchup, difficulty, and tactical mutator.

const MAPS := [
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

const CODENAMES := [
	"Операция «Горячий стояк»",
	"Операция «Плитка-2049»",
	"Операция «Лавандовый шторм»",
	"Операция «Синяя печать»",
	"Операция «Ночной курьер»",
	"Операция «Тариф Пиковый»",
	"Операция «Промзона 404»",
	"Операция «Кольцевой рубеж»"
]

const MUTATORS: Array[Dictionary] = [
	{
		"id": "lithium_boom",
		"title": "Литиевая лихорадка",
		"desc": "2400 кр. на старте и удвоенный запас лития на карте"
	},
	{
		"id": "blitz_motors",
		"title": "Турбо-доставка",
		"desc": "Двигатели +15% и Орудия +20% активны со старта у всех сторон"
	},
	{
		"id": "drone_swarm",
		"title": "Ударный авангард",
		"desc": "Усиленный стартовый отряд и быстрая перезарядка супероружия"
	},
	{
		"id": "iron_gost",
		"title": "Броня по ГОСТу",
		"desc": "Броня +20% со старта и укреплённый периметр противника"
	},
	{
		"id": "crisis",
		"title": "Ключевая ставка 99%",
		"desc": "Дефицитный старт 650 кр. и ускоренный сброс ящиков снабжения"
	},
	{
		"id": "titan_escort",
		"title": "Тяжёлый аргумент",
		"desc": "Элитный тяжёлый танк в стартовом отряде и 1750 кр."
	}
]


static func today_utc_key() -> String:
	var d := Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [int(d.get("year", 2026)), int(d.get("month", 1)), int(d.get("day", 1))]


static func _hash_u32(seed_str: String) -> int:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(seed_str.to_utf8_buffer())
	var bytes := ctx.finish()
	if bytes.size() < 8:
		return 0
	return (int(bytes[0]) << 24) | (int(bytes[1]) << 16) | (int(bytes[2]) << 8) | int(bytes[3])


static func spec_for_date(date_key: String) -> Dictionary:
	var key := date_key.strip_edges()
	if key.is_empty():
		key = today_utc_key()
	var h0 := absi(_hash_u32("pk_daily_v14_" + key))
	var h1 := absi(_hash_u32("pk_daily_v14_b_" + key))
	var h2 := absi(_hash_u32("pk_daily_v14_c_" + key))

	var map_entry: Array = MAPS[h0 % MAPS.size()]
	var player_fac := (h0 / 7) % 2
	var enemy_fac := 2 if ((h1 % 3) == 0) else (1 - player_fac)
	var diff := 1 + ((h1 / 5) % 2) # 1 (Нормис) or 2 (Душнила)
	var mut: Dictionary = MUTATORS[h2 % MUTATORS.size()]
	var cname: String = str(CODENAMES[(h0 + h2) % CODENAMES.size()])

	return {
		"date_key": key,
		"codename": cname,
		"map_id": str(map_entry[0]),
		"map_title": str(map_entry[1]),
		"player_faction": player_fac,
		"enemy_faction": enemy_fac,
		"difficulty": diff,
		"mutator_id": str(mut.id),
		"mutator_title": str(mut.title),
		"mutator_desc": str(mut.desc)
	}
