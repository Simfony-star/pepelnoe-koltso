extends RefCounted

# Persistent in-game achievements stored in user://pepelnoe_achievements.json
# and evaluated retroactively & live from StatsStore + CampaignStore.

const PATH := "user://pepelnoe_achievements.json"
const StatsStore := preload("res://scripts/stats_store.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")

const DEFS: Array[Dictionary] = [
	{
		"id": "first_win",
		"title": "Первый заказ доставлен",
		"desc": "Победить в любом матче или миссии кампании",
		"icon": "win",
		"accent": Color("#5cb8ff")
	},
	{
		"id": "syndicate_vet",
		"title": "Курьер года",
		"desc": "Одержать 3 победы за Синдикат Самоката",
		"icon": "syndicate",
		"accent": Color("#5cb8ff")
	},
	{
		"id": "order_vet",
		"title": "Ипотека без просрочек",
		"desc": "Одержать 3 победы за Орден Ипотеки",
		"icon": "order",
		"accent": Color("#ecad7e")
	},
	{
		"id": "blitzkrieg",
		"title": "Доставка за 5 минут",
		"desc": "Победить в схватке быстрее чем за 5:00",
		"icon": "speed",
		"accent": Color("#58e0b0")
	},
	{
		"id": "survival_5",
		"title": "Ночная смена у МКАД",
		"desc": "Дожить до 5-й волны в режиме Выживание",
		"icon": "wave",
		"accent": Color("#ecad7e")
	},
	{
		"id": "survival_10",
		"title": "Бессмертный самокат",
		"desc": "Дожить до 10-й волны в режиме Выживание",
		"icon": "wave_gold",
		"accent": Color("#ffd166")
	},
	{
		"id": "renovator",
		"title": "Программа реновации",
		"desc": "Расчистить 15 руин на картах Москвы",
		"icon": "ruins",
		"accent": Color("#ecad7e")
	},
	{
		"id": "loot_hunter",
		"title": "Охотник за гуманитаркой",
		"desc": "Подобрать 20 ящиков снабжения",
		"icon": "crates",
		"accent": Color("#58e0b0")
	},
	{
		"id": "campaign_branch",
		"title": "Хозяин ветки метро",
		"desc": "Пройти все 6 миссий за любую фракцию",
		"icon": "metro",
		"accent": Color("#5cb8ff")
	},
	{
		"id": "protocol_451",
		"title": "Протокол 451 отменён",
		"desc": "Пройти финал кампании у Кремля и открыть Роскомнадзор-тян",
		"icon": "rkn",
		"accent": Color("#ff3578")
	},
	{
		"id": "three_star_hero",
		"title": "Отличник по ГОСТу",
		"desc": "Собрать 20 звёзд в сюжетной кампании",
		"icon": "stars",
		"accent": Color("#ffd166")
	},
	{
		"id": "full_stars",
		"title": "Легенда Пепельного кольца",
		"desc": "Собрать все 39 из 39 звёзд в сюжетной кампании",
		"icon": "crown",
		"accent": Color("#ffd95e")
	}
]


static func load_unlocked() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var u: Variant = (parsed as Dictionary).get("unlocked", {})
		if u is Dictionary:
			return (u as Dictionary).duplicate()
	return {}


static func save_unlocked(unlocked: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"unlocked": unlocked}))
	f.close()


static func is_unlocked(id: String, cache: Dictionary = {}) -> bool:
	var u: Dictionary = cache if not cache.is_empty() else load_unlocked()
	return u.has(id)


static func unlocked_count(cache: Dictionary = {}) -> int:
	var u: Dictionary = cache if not cache.is_empty() else load_unlocked()
	var n := 0
	for d: Dictionary in DEFS:
		if u.has(str(d.id)):
			n += 1
	return n


static func total_campaign_stars(progress: Dictionary) -> int:
	var comp: Dictionary = progress.get("completed", {})
	var st_dict: Dictionary = progress.get("stars", {})
	var seen := {}
	var total := 0
	for k: Variant in st_dict.keys():
		var sid := str(k)
		seen[sid] = true
		total += clampi(int(st_dict[k]), 0, 3)
	for k: Variant in comp.keys():
		var cid := str(k)
		if bool(comp[k]) and not seen.has(cid):
			total += 1
	return total


static func evaluate_all(extra_wave: int = 0) -> Array[Dictionary]:
	var st := StatsStore.load_stats()
	var prog := CampaignStore.load_progress()
	var unlocked := load_unlocked()

	var wins_0 := int(st.get("wins_0", 0))
	var wins_1 := int(st.get("wins_1", 0))
	var wins_2 := int(st.get("wins_2", 0))
	var total_wins := wins_0 + wins_1 + wins_2
	var best_time := int(st.get("best_time_s", 0))
	var best_wave := maxi(int(st.get("best_survival_wave", 0)), extra_wave)
	var ruins := int(st.get("ruins_cleared", 0))
	var crates := int(st.get("crates_picked", 0))

	var comp_count := CampaignStore.completed_count(prog)
	var total_stars := total_campaign_stars(prog)
	var z_all := true
	var m_all := true
	for idx in range(1, 7):
		if not CampaignStore.is_completed("z%d" % idx, prog):
			z_all = false
		if not CampaignStore.is_completed("m%d" % idx, prog):
			m_all = false
	var f7_done := CampaignStore.is_completed("f7", prog)

	var met := {
		"first_win": total_wins >= 1 or comp_count >= 1,
		"syndicate_vet": wins_0 >= 3,
		"order_vet": wins_1 >= 3,
		"blitzkrieg": best_time > 0 and best_time <= 300,
		"survival_5": best_wave >= 5,
		"survival_10": best_wave >= 10,
		"renovator": ruins >= 15,
		"loot_hunter": crates >= 20,
		"campaign_branch": z_all or m_all,
		"protocol_451": f7_done,
		"three_star_hero": total_stars >= 20,
		"full_stars": comp_count >= 13 and total_stars >= 39
	}

	var newly: Array[Dictionary] = []
	var now := int(Time.get_unix_time_from_system())
	for d: Dictionary in DEFS:
		var aid := str(d.id)
		if bool(met.get(aid, false)) and not unlocked.has(aid):
			unlocked[aid] = now
			newly.append(d)

	if not newly.is_empty():
		save_unlocked(unlocked)
	return newly
