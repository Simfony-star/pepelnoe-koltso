extends RefCounted

# Persistent player statistics & records saved to user://pepelnoe_stats.json
# (automatically persisted in browser IndexedDB on Godot Web exports).

const PATH := "user://pepelnoe_stats.json"
const SETTINGS_PATH := "user://pepelnoe_settings.json"
const ALLOWED_SPEEDS := [1.0, 1.5, 2.0]


static func load_stats() -> Dictionary:
	var base := {
		"wins_0": 0, "wins_1": 0, "wins_2": 0, "losses": 0,
		"best_time_s": 0, "best_survival_wave": 0,
		"ruins_cleared": 0, "crates_picked": 0
	}
	if not FileAccess.file_exists(PATH):
		return base
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return base
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in base:
			if parsed.has(k):
				base[k] = int(parsed[k])
	return base


static func save_stats(data: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


static func record_match(won: bool, faction: int, elapsed_s: float, survival: bool, waves: int) -> Dictionary:
	var d := load_stats()
	if survival:
		d["best_survival_wave"] = maxi(int(d.best_survival_wave), waves)
	elif won:
		var key := "wins_%d" % clampi(faction, 0, 2)
		d[key] = int(d.get(key, 0)) + 1
		var sec := maxi(1, roundi(elapsed_s))
		if int(d.best_time_s) == 0 or sec < int(d.best_time_s):
			d["best_time_s"] = sec
	else:
		d["losses"] = int(d.losses) + 1
	save_stats(d)
	return d


static func add_counter(key: String, delta: int = 1) -> void:
	var d := load_stats()
	d[key] = int(d.get(key, 0)) + delta
	save_stats(d)


static func _normalize_speed(raw: Variant) -> float:
	var val := float(raw)
	if not is_finite(val) or val <= 0.0:
		return 1.0
	var best_spd := 1.0
	var best_diff := INF
	for opt: float in ALLOWED_SPEEDS:
		var d_spd := absf(val - opt)
		if d_spd < best_diff:
			best_diff = d_spd
			best_spd = opt
	return best_spd


static func _sanitize_settings(raw: Dictionary) -> Dictionary:
	var base := {
		"music_muted": false,
		"music_volume": 0.72,
		"sfx_volume": 1.0,
		"game_speed": 1.0,
		"locale": "ru"
	}
	if raw.has("music_muted"):
		base["music_muted"] = bool(raw["music_muted"])
	if raw.has("music_volume"):
		base["music_volume"] = clampf(float(raw["music_volume"]), 0.0, 1.0)
	if raw.has("sfx_volume"):
		base["sfx_volume"] = clampf(float(raw["sfx_volume"]), 0.0, 1.0)
	if raw.has("game_speed"):
		base["game_speed"] = _normalize_speed(raw["game_speed"])
	if raw.has("locale"):
		var loc := str(raw["locale"]).to_lower()
		base["locale"] = "en" if loc == "en" else "ru"
	return base


static func load_settings() -> Dictionary:
	var defaults := _sanitize_settings({})
	if not FileAccess.file_exists(SETTINGS_PATH):
		return defaults
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return defaults
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return _sanitize_settings(parsed as Dictionary)
	return defaults


static func save_settings(data: Dictionary) -> void:
	var clean := _sanitize_settings(data)
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(clean))
	f.close()
